#!/usr/bin/env bash
set -euo pipefail

echo "Stopping QuotaBar..."
pkill -x QuotaBar 2>/dev/null || true
sleep 0.3

if [ -d "/Applications/QuotaBar.app" ]; then
  rm -rf "/Applications/QuotaBar.app"
  echo "Removed /Applications/QuotaBar.app"
fi

LAUNCH_AGENT="$HOME/Library/LaunchAgents/com.quotabar.app.plist"
if [ -f "$LAUNCH_AGENT" ]; then
  rm -f "$LAUNCH_AGENT"
  echo "Removed LaunchAgent: $LAUNCH_AGENT"
fi

echo "Done. Optional: run 'defaults delete com.quotabar.app' to also clear saved preferences."
