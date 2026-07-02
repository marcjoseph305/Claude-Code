#!/bin/bash
# One-time setup: installs the daily Garmin HRV → Apple Health sync on macOS.
#
# Usage:
#   1. Clone the repo somewhere you want it to live permanently, e.g.:
#        git clone <repo-url> ~/Developer/garmin-health
#        cd ~/Developer/garmin-health
#   2. Run:
#        bash install_macos.sh
#
# Requires macOS Sonoma (14) or later — the Health app on Mac syncs to iPhone via iCloud.

set -e

INSTALL_DIR="$(cd "$(dirname "$0")" && pwd)"
VENV="$INSTALL_DIR/.venv"
PLIST_NAME="com.garmin.hrv-sync"
PLIST_DEST="$HOME/Library/LaunchAgents/$PLIST_NAME.plist"
ENV_FILE="$INSTALL_DIR/.env"

echo "=== Garmin HRV → Apple Health installer ==="
echo "Install directory: $INSTALL_DIR"

# ── 1. Check Python 3 ────────────────────────────────────────────────────────
if ! command -v python3 &>/dev/null; then
  echo "Error: python3 not found."
  echo "Install via Homebrew:  brew install python"
  exit 1
fi

# ── 2. Create virtualenv and install deps ────────────────────────────────────
echo "Setting up Python virtualenv..."
python3 -m venv "$VENV"
"$VENV/bin/pip" install -q --upgrade pip
"$VENV/bin/pip" install -q -r "$INSTALL_DIR/requirements.txt"
echo "Dependencies installed."

# ── 3. Write .env if missing ─────────────────────────────────────────────────
if [ ! -f "$ENV_FILE" ]; then
  echo ""
  read -p "Garmin email: " GARMIN_EMAIL
  read -sp "Garmin password: " GARMIN_PASSWORD
  echo ""
  cat > "$ENV_FILE" <<EOF
GARMIN_EMAIL=$GARMIN_EMAIL
GARMIN_PASSWORD=$GARMIN_PASSWORD
ANTHROPIC_API_KEY=
API_KEY=
EOF
  echo ".env created at $ENV_FILE"
else
  echo ".env already exists — skipping credential prompt."
fi

# ── 4. Make scripts executable ───────────────────────────────────────────────
chmod +x "$INSTALL_DIR/auto_sync.sh"

# ── 5. Write plist with real paths ───────────────────────────────────────────
mkdir -p "$HOME/Library/LaunchAgents"
sed "s|INSTALL_DIR|$INSTALL_DIR|g" "$INSTALL_DIR/$PLIST_NAME.plist" > "$PLIST_DEST"
echo "LaunchAgent written to: $PLIST_DEST"

# ── 6. Load the LaunchAgent ──────────────────────────────────────────────────
launchctl unload "$PLIST_DEST" 2>/dev/null || true
launchctl load "$PLIST_DEST"

echo ""
echo "Done! HRV will sync to Apple Health every day at 9:00 AM."
echo ""
echo "Run it right now to test:  bash $INSTALL_DIR/auto_sync.sh"
echo "Check logs:                tail -f $INSTALL_DIR/hrv_sync.log"
echo "Uninstall:                 launchctl unload $PLIST_DEST && rm $PLIST_DEST"
