#!/usr/bin/env bash
# Re-sign the official Nuvio IPA with a free Apple ID and install it on a paired iPad (cable or same network).
# Usage: ./resign.sh [path/to.ipa]     (default: newest GitHub release, betas included; newest ipa/*.ipa if that fails)
# Free-account signatures expire after 7 days: re-run this weekly.
set -euo pipefail
cd "$(dirname "$0")"
# Team ID = OU of the "Apple Development" cert (the ID in the cert's name is the user ID, not the team)
TEAM_ID="${NUVIO_TEAM_ID:-$(security find-certificate -c "Apple Development" -p 2>/dev/null | openssl x509 -noout -subject 2>/dev/null | sed -nE 's/.*OU ?= ?([A-Z0-9]{10}).*/\1/p')}"
[ -n "$TEAM_ID" ] || { echo "Could not read Team ID from the Apple Development certificate" >&2; exit 1; }
BUNDLE_ID="${NUVIO_BUNDLE_ID:-tv.nuvio.resigned.$(echo "$TEAM_ID" | tr 'A-Z' 'a-z')}"

# Prints the path of the newest released IPA, downloading it into ipa/ if missing. Checksum must match GitHub's.
fetch_latest() {
  local name url digest tmp
  read -r name url digest < <(curl -fsSL --max-time 30 'https://api.github.com/repos/NuvioMedia/NuvioMobile/releases?per_page=10' |
    jq -r '[.[] | select(.draft|not)] | sort_by(.published_at) | reverse
           | [.[].assets[] | select(.name|endswith(".ipa"))][0] | "\(.name) \(.browser_download_url) \(.digest)"') || return 1
  [[ $name =~ ^nuvio-[A-Za-z0-9._-]+\.ipa$ && $digest == sha256:* ]] || return 1
  if [ "sha256:$(shasum -a 256 "ipa/$name" 2>/dev/null | cut -d' ' -f1)" != "$digest" ]; then
    tmp=$(mktemp -d) || return 1
    echo "Downloading $name" >&2
    curl -fSL --progress-bar -o "$tmp/$name" "$url" || return 1
    [ "sha256:$(shasum -a 256 "$tmp/$name" | cut -d' ' -f1)" = "$digest" ] || { echo "Checksum mismatch for $name" >&2; return 1; }
    mkdir -p ipa && mv "$tmp/$name" "ipa/$name" || return 1
  fi
  echo "ipa/$name"
}
IPA="${1:-}"
if [ -z "$IPA" ] && ! IPA=$(fetch_latest); then
  echo "WARNING: could not fetch the latest release, using the newest local IPA" >&2
  IPA=$(ls -t ipa/*.ipa | head -1)
fi
echo "Using $IPA"
WORK=build; rm -rf "$WORK"; mkdir -p "$WORK"

# shortcut: picks the first Apple Development identity; fine with one Apple ID in Xcode, pass NUVIO_TEAM_ID if you add more.
IDENTITY=$(security find-identity -v -p codesigning | awk '/Apple Development/ {print $2; exit}')
[ -n "$IDENTITY" ] || { echo "No 'Apple Development' identity in keychain: add your Apple ID in Xcode > Settings > Accounts" >&2; exit 1; }

# real devices list as "available (paired)" or "connected"; take the UDID column, skip simulators
DEVICE="${DEVICE:-$(xcrun devicectl list devices 2>/dev/null | awk '/(available|connected)/ && !/simulated/ && /iPad|iPhone/ {for(i=1;i<=NF;i++) if ($i ~ /^[0-9A-F]{8}-[0-9A-F]{16}$|^[0-9A-F-]{36}$/) {print $i; exit}}')}"
if [ "${SKIP_DEVICE:-0}" != 1 ]; then
  [ -n "$DEVICE" ] || { echo "No iPad connected/trusted (xcrun devicectl list devices)" >&2; exit 1; }
  echo "== 1/5 provisioning profile via stub app ($BUNDLE_ID)"
  # Xcode reuses a cached profile and keeps its old expiry, so set ours aside to get a fresh 7 days.
  PROFILES="$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"; OLD="$WORK/old-profiles"; mkdir -p "$OLD"
  for f in "$PROFILES"/*.mobileprovision; do
    [ -f "$f" ] || continue
    if security cms -D -i "$f" 2>/dev/null | grep -F ".$BUNDLE_ID<" >/dev/null; then mv "$f" "$OLD/"; fi
  done
  (cd stub && NUVIO_BUNDLE_ID="$BUNDLE_ID" NUVIO_TEAM_ID="$TEAM_ID" xcodegen generate --quiet)
  NUVIO_BUNDLE_ID="$BUNDLE_ID" NUVIO_TEAM_ID="$TEAM_ID" xcodebuild -quiet -project stub/NuvioProfileStub.xcodeproj \
    -scheme NuvioProfileStub -configuration Debug -destination "id=$DEVICE" \
    -derivedDataPath "$WORK/stub-dd" -allowProvisioningUpdates -allowProvisioningDeviceRegistration build ||
    { find "$OLD" -type f -exec mv {} "$PROFILES/" \; ; exit 1; }
  PROFILE=$(find "$WORK/stub-dd" -name embedded.mobileprovision -path '*NuvioProfileStub.app*' | head -1)
else
  PROFILE="${PROFILE:-}"
fi

echo "== 2/5 unpack $IPA"
unzip -q "$IPA" -d "$WORK/x"
APP=$(ls -d "$WORK"/x/Payload/*.app)
rm -rf "$APP/PlugIns" "$APP/_CodeSignature"   # widget extension uses Nuvio's own team ID; a free team can't sign it
/usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $BUNDLE_ID" "$APP/Info.plist"

echo "== 3/5 entitlements"
if [ -n "$PROFILE" ]; then
  security cms -D -i "$PROFILE" > "$WORK/profile.plist"
  /usr/libexec/PlistBuddy -x -c 'Print :Entitlements' "$WORK/profile.plist" > "$WORK/ent.plist"
  PTEAM=$(/usr/libexec/PlistBuddy -c 'Print :TeamIdentifier:0' "$WORK/profile.plist")
  [ "$PTEAM" = "$TEAM_ID" ] || { echo "Profile team $PTEAM != $TEAM_ID" >&2; exit 1; }
  cp "$PROFILE" "$APP/embedded.mobileprovision"
else
  # test mode only: sign without a profile to check the signing mechanics
  printf '<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd"><plist version="1.0"><dict><key>application-identifier</key><string>%s.%s</string><key>com.apple.developer.team-identifier</key><string>%s</string><key>get-task-allow</key><true/></dict></plist>' "$TEAM_ID" "$BUNDLE_ID" "$TEAM_ID" > "$WORK/ent.plist"
fi

echo "== 4/5 sign"
find "$APP/Frameworks" -maxdepth 1 \( -name '*.framework' -o -name '*.dylib' \) -print0 |
  while IFS= read -r -d '' f; do codesign -f -s "$IDENTITY" --timestamp=none "$f" >/dev/null; done
codesign -f -s "$IDENTITY" --timestamp=none --entitlements "$WORK/ent.plist" "$APP"
codesign --verify --deep --strict "$APP"
echo "signed: $(codesign -dvv "$APP" 2>&1 | grep -E '^(Identifier|TeamIdentifier)=' | tr '\n' ' ')"

if [ "${SKIP_DEVICE:-0}" != 1 ]; then
  echo "== 5/5 install on $DEVICE"
  xcrun devicectl device install app --device "$DEVICE" "$APP"
  echo "Installed. Expires in 7 days: $(/usr/libexec/PlistBuddy -c 'Print :ExpirationDate' "$WORK/profile.plist")"
else
  echo "== 5/5 skipped (SKIP_DEVICE=1)"
fi
