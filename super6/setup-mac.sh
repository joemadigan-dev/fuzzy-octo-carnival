#!/bin/bash
# Setup for running the Super6 player on a Mac on Tuesdays and Saturdays.
# Stores each account's login in the macOS Keychain (never in a file) and
# installs a launchd job per account. If the Mac is asleep at the run time,
# launchd runs the job when it wakes.
#
# Options (environment variables):
#   PROFILE=name   set up an extra account (default: the original account)
#   HOUR=11        run hour (default 10)
#   GOLDEN_GOAL=5  Golden Goal minute (default 3)
#   RESET_LOGIN=1  ask for the login again
#   SKIP_TEST=1    don't do the test login at the end
set -e
cd "$(dirname "$0")"
DIR="$(pwd)"
HOUR="${HOUR:-10}"
GOLDEN_GOAL="${GOLDEN_GOAL:-3}"
if [ -n "$PROFILE" ]; then
  case "$PROFILE" in *[!a-z0-9]*) echo "PROFILE must be lowercase letters/numbers"; exit 1;; esac
  SERVICE="super6-player-$PROFILE"; LABEL="com.super6.player.$PROFILE"; LOG="logs/$PROFILE.log"
  ART="$DIR/artifacts/$PROFILE"; NAME="the \"$PROFILE\" account"
else
  SERVICE="super6-player"; LABEL="com.super6.player"; LOG="logs/super6.log"
  ART="$DIR/artifacts"; NAME="the original account"
fi

export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
if ! command -v node >/dev/null; then
  echo "Node.js is needed first. Opening the download page: install the LTS version, then run this again."
  open "https://nodejs.org/en/download" 2>/dev/null || true
  exit 1
fi
npm install --silent
npx playwright install chromium

# Asks for the login only if this account's isn't in the Keychain yet (or RESET_LOGIN=1).
if [ -n "$RESET_LOGIN" ] || ! security find-generic-password -s "$SERVICE" -a password >/dev/null 2>&1; then
  echo "Login for $NAME:"
  read -r -p "Super6 username or email: " U
  read -r -s -p "Super6 PIN/password: " P; echo
  security add-generic-password -U -s "$SERVICE" -a username -w "$U"
  security add-generic-password -U -s "$SERVICE" -a password -w "$P"
  unset U P
else
  echo "Using the login already saved in the Keychain for $NAME."
fi
chmod +x run-mac.sh

PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
cat > "$PLIST" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key><array><string>$DIR/run-mac.sh</string>${PROFILE:+<string>$PROFILE</string>}</array>
  <key>EnvironmentVariables</key><dict><key>GOLDEN_GOAL</key><string>$GOLDEN_GOAL</string></dict>
  <key>StartCalendarInterval</key><array>
    <dict><key>Weekday</key><integer>2</integer><key>Hour</key><integer>$HOUR</integer><key>Minute</key><integer>0</integer></dict>
    <dict><key>Weekday</key><integer>6</integer><key>Hour</key><integer>$HOUR</integer><key>Minute</key><integer>0</integer></dict>
  </array>
  <key>StandardErrorPath</key><string>$DIR/logs/launchd${PROFILE:+-$PROFILE}.err</string>
</dict></plist>
PL
mkdir -p logs
# Older versions could echo the password into the log on an error: wipe a log that holds it.
for f in "$LOG" "logs/launchd${PROFILE:+-$PROFILE}.err"; do
  [ -f "$f" ] && security find-generic-password -s "$SERVICE" -a password -w | grep -qFf - "$f" && : > "$f" && echo "Cleared $f"
done
launchctl unload "$PLIST" 2>/dev/null || true
launchctl load "$PLIST"
echo "Installed $NAME: runs at $HOUR:00 on Tuesdays and Saturdays, Golden Goal $GOLDEN_GOAL. Log: $DIR/$LOG"
if [ -n "$SKIP_TEST" ]; then
  echo "Skipping the test run (SKIP_TEST is set)."
  exit 0
fi
echo
echo "Running a test now (stops before Submit Predictions)..."
SUPER6_USERNAME="$(security find-generic-password -s "$SERVICE" -a username -w)" \
SUPER6_PASSWORD="$(security find-generic-password -s "$SERVICE" -a password -w)" \
GOLDEN_GOAL="$GOLDEN_GOAL" ARTIFACTS_DIR="$ART" DRY_RUN=true node play.mjs || true
echo
echo "Done. Screenshots of the test are in $ART"
