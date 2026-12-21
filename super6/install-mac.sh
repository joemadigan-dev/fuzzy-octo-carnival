#!/bin/bash
# One-line installer for the Super6 player on a Mac. Run in Terminal:
#   bash -c "$(curl -fsSL https://raw.githubusercontent.com/joemadigan-dev/fuzzy-octo-carnival/claude/stock-market-dashboard-Ygfdf/super6/install-mac.sh)"
# Downloads the player to ~/super6-player and runs setup-mac.sh.
set -e
DEST="$HOME/super6-player"
TMP="$(mktemp -d)"
echo "Downloading the Super6 player..."
curl -fsSL "https://github.com/joemadigan-dev/fuzzy-octo-carnival/archive/refs/heads/claude/stock-market-dashboard-Ygfdf.tar.gz" | tar xz -C "$TMP"
mkdir -p "$DEST"
cp -R "$TMP"/*/super6/. "$DEST"/
rm -rf "$TMP"
chmod +x "$DEST"/*.sh
cd "$DEST"
./setup-mac.sh
