#!/bin/bash
# One-time setup: installs the daily Garmin HRV → Apple Health sync on macOS.
# Run once from the project directory:  bash install_macos.sh

set -e

INSTALL_DIR="$(cd "$(dirname "$0")" && pwd)"
PLIST_NAME="com.garmin.hrv-sync"
PLIST_SRC="$INSTALL_DIR/$PLIST_NAME.plist"
PLIST_DEST="$HOME/Library/LaunchAgents/$PLIST_NAME.plist"
ENV_FILE="$INSTALL_DIR/.env"

echo "=== Garmin HRV → Apple Health auto-sync installer ==="
echo "Install directory: $INSTALL_DIR"

# ── 1. Check Python ──────────────────────────────────────────────────────────
if ! command -v python3 &>/dev/null; then
  echo "Error: python3 not found. Install it from python.org or via Homebrew."
  exit 1
fi

# ── 2. Install Python deps ───────────────────────────────────────────────────
echo "Installing Python dependencies..."
pip3 install -q -r "$INSTALL_DIR/requirements.txt"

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
EOF
  echo ".env created."
else
  echo ".env already exists — skipping credential prompt."
fi

# ── 4. Make scripts executable ───────────────────────────────────────────────
chmod +x "$INSTALL_DIR/auto_sync.sh"

# ── 5. Stamp the real install path into the plist ────────────────────────────
sed "s|INSTALL_DIR|$INSTALL_DIR|g" "$PLIST_SRC" > "$PLIST_DEST"
echo "LaunchAgent plist written to: $PLIST_DEST"

# ── 6. Load the LaunchAgent ──────────────────────────────────────────────────
# Unload first in case an old version is loaded
launchctl unload "$PLIST_DEST" 2>/dev/null || true
launchctl load "$PLIST_DEST"

echo ""
echo "Done! The sync will run automatically every day at 9:00 AM."
echo "To run it right now:  bash $INSTALL_DIR/auto_sync.sh"
echo "To check logs:        tail -f $INSTALL_DIR/hrv_sync.log"
echo "To uninstall:         launchctl unload $PLIST_DEST && rm $PLIST_DEST"
