#!/bin/bash
# One-off setup for running the Super6 player on a Mac every day at 10:00.
# Stores the login in the macOS Keychain (never in a file) and installs a
# launchd job. If the Mac is asleep at 10:00, launchd runs it when it wakes.
set -e
cd "$(dirname "$0")"
DIR="$(pwd)"

export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
if ! command -v node >/dev/null; then
  echo "Node.js is needed first. Opening the download page: install the LTS version, then run this again."
  open "https://nodejs.org/en/download" 2>/dev/null || true
  exit 1
fi
npm install
npx playwright install chromium

# Asks for the login only if it isn't in the Keychain yet (or RESET_LOGIN=1).
if [ -n "$RESET_LOGIN" ] || ! security find-generic-password -s super6-player -a password >/dev/null 2>&1; then
  read -r -p "Super6 username or email: " U
  read -r -s -p "Super6 password: " P; echo
  security add-generic-password -U -s super6-player -a username -w "$U"
  security add-generic-password -U -s super6-player -a password -w "$P"
  unset U P
else
  echo "Using the Super6 login already saved in the Keychain."
fi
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
# Older versions could echo the password into the log on an error: wipe any log that holds it.
for f in logs/*.log logs/*.err; do
  [ -f "$f" ] && security find-generic-password -s super6-player -a password -w | grep -qFf - "$f" && : > "$f" && echo "Cleared $f"
done
launchctl unload "$PLIST" 2>/dev/null || true
launchctl load "$PLIST"
echo "Installed. It will run daily at 10:00. Log: $DIR/logs/super6.log"
echo
echo "Running a test now (stops before Submit Predictions)..."
SUPER6_USERNAME="$(security find-generic-password -s super6-player -a username -w)" \
SUPER6_PASSWORD="$(security find-generic-password -s super6-player -a password -w)" \
DRY_RUN=true node play.mjs || true
echo
echo "Done. Screenshots of the test are in $DIR/artifacts"
