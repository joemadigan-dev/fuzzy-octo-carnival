#!/bin/bash
# Runs the Super6 player on a Mac, reading the login from the macOS Keychain.
# Called by launchd every day at 10:00 (see setup-mac.sh).
cd "$(dirname "$0")"
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
export SUPER6_USERNAME="$(security find-generic-password -s super6-player -a username -w)"
export SUPER6_PASSWORD="$(security find-generic-password -s super6-player -a password -w)"
export GOLDEN_GOAL="${GOLDEN_GOAL:-3}"
mkdir -p logs
node play.mjs >> logs/super6.log 2>&1
