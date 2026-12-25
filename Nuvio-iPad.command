#!/bin/bash
# One click: re-sign + install Nuvio on the plugged-in iPad (free signature lasts 7 days).
cd "$(dirname "$0")" || exit 1
if ./resign.sh; then
  osascript -e 'display notification "Nuvio installed on iPad, good for 7 days" with title "Nuvio"'
  echo; echo "Done. Close this window."
else
  osascript -e 'display notification "Nuvio install failed, see the window" with title "Nuvio"'
  echo; echo "FAILED. Is the iPad plugged in, unlocked and trusted?"; read -r -p "Press Enter to close"
fi
