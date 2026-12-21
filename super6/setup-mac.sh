#!/bin/bash
# One-off setup for running the Super6 player on a Mac every day at 10:00.
# Stores the login in the macOS Keychain (never in a file) and installs a
# launchd job. If the Mac is asleep at 10:00, launchd runs it when it wakes.
set -e
cd "$(dirname "$0")"
DIR="$(pwd)"

command -v node >/dev/null || { echo "Node.js is needed first: https://nodejs.org (LTS installer)"; exit 1; }
npm install
npx playwright install chromium

read -r -p "Super6 username or email: " U
read -r -s -p "Super6 password: " P; echo
security add-generic-password -U -s super6-player -a username -w "$U"
security add-generic-password -U -s super6-player -a password -w "$P"
unset U P
chmod +x run-mac.sh

PLIST="$HOME/Library/LaunchAgents/com.super6.player.plist"
cat > "$PLIST" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>com.super6.player</string>
  <key>ProgramArguments</key><array><string>$DIR/run-mac.sh</string></array>
  <key>StartCalendarInterval</key><dict><key>Hour</key><integer>10</integer><key>Minute</key><integer>0</integer></dict>
  <key>StandardErrorPath</key><string>$DIR/logs/launchd.err</string>
</dict></plist>
PL
mkdir -p logs
launchctl unload "$PLIST" 2>/dev/null || true
launchctl load "$PLIST"
echo "Installed. It will run daily at 10:00. Log: $DIR/logs/super6.log"
echo "Test now with: launchctl start com.super6.player"
