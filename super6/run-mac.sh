#!/bin/bash
# Runs the Super6 player on a Mac for one account, reading its login from the
# macOS Keychain. Called by launchd (see setup-mac.sh).
#   run-mac.sh            -> the original account (Keychain service "super6-player")
#   run-mac.sh <profile>  -> another account (Keychain service "super6-player-<profile>")
# GOLDEN_GOAL is set per account in its launchd job.
cd "$(dirname "$0")"
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
PROFILE="$1"
if [ -n "$PROFILE" ]; then
  SERVICE="super6-player-$PROFILE"; LOG="logs/$PROFILE.log"; export ARTIFACTS_DIR="$(pwd)/artifacts/$PROFILE"
else
  SERVICE="super6-player"; LOG="logs/super6.log"
fi
export SUPER6_USERNAME="$(security find-generic-password -s "$SERVICE" -a username -w)"
export SUPER6_PASSWORD="$(security find-generic-password -s "$SERVICE" -a password -w)"
export GOLDEN_GOAL="${GOLDEN_GOAL:-3}"
mkdir -p logs
# caffeinate keeps the Mac awake until the run finishes.
caffeinate -i node play.mjs >> "$LOG" 2>&1
