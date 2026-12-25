# nuvio-ipad

Re-signs the official Nuvio iOS app with a free Apple ID and installs it on an iPad. The signature lasts 7 days.

```mermaid
flowchart LR
  A[Newest GitHub release] -->|checksum verified| B[ipa/]
  C[stub app] -->|Xcode| D[7-day profile]
  B --> E[re-sign]
  D --> E
  E --> F[install on iPad]
```

## Use

- Weekly: double-click `Nuvio-iPad.command`, or run `./resign.sh`. Betas are included.
- Desktop shortcut with an icon: run `./make-app.sh` once, and again if you move this folder.
- Stay on one version: `./resign.sh ipa/<file>.ipa`
- Needs: Xcode signed in with an Apple ID, `xcodegen`, `jq`, a paired and unlocked iPad.

## Note

Unofficial and not affiliated with NuvioMedia. No app files are included: the script downloads them from the official [NuvioMobile releases](https://github.com/NuvioMedia/NuvioMobile/releases). The home screen widget is removed, because a free Apple ID can't sign it.

## License

MIT, for the scripts here only. Nuvio itself has its own license.
