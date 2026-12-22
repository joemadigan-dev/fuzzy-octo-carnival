#!/bin/bash
# One-off setup for running the Super6 player on a Mac at 10:00 on Tuesdays and Saturdays.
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
  <key>StartCalendarInterval</key><array>
    <dict><key>Weekday</key><integer>2</integer><key>Hour</key><integer>10</integer><key>Minute</key><integer>0</integer></dict>
    <dict><key>Weekday</key><integer>6</integer><key>Hour</key><integer>10</integer><key>Minute</key><integer>0</integer></dict>
  </array>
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
echo "Installed. It will run at 10:00 on Tuesdays and Saturdays. Log: $DIR/logs/super6.log"
if [ -n "$SKIP_TEST" ]; then
  echo "Skipping the test run (SKIP_TEST is set)."
  exit 0
fi
echo
echo "Running a test now (stops before Submit Predictions)..."
SUPER6_USERNAME="$(security find-generic-password -s super6-player -a username -w)" \
SUPER6_PASSWORD="$(security find-generic-password -s super6-player -a password -w)" \
DRY_RUN=true node play.mjs || true
echo
echo "Done. Screenshots of the test are in $DIR/artifacts"
