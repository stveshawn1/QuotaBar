#!/usr/bin/env bash
set -euo pipefail

echo "Stopping AgentHUD..."
pkill -x AgentHUD 2>/dev/null || true
sleep 0.3

if [ -d "/Applications/AgentHUD.app" ]; then
  rm -rf "/Applications/AgentHUD.app"
  echo "Removed /Applications/AgentHUD.app"
fi

LAUNCH_AGENT="$HOME/Library/LaunchAgents/com.agenthud.app.plist"
if [ -f "$LAUNCH_AGENT" ]; then
  rm -f "$LAUNCH_AGENT"
  echo "Removed LaunchAgent: $LAUNCH_AGENT"
fi

echo "Done. Optional: run 'defaults delete com.agenthud.app' to also clear saved preferences."
