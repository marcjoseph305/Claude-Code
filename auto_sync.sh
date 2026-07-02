#!/bin/bash
# Daily Garmin HRV → Apple Health sync. Run by launchd (see install_macos.sh).

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PYTHON="$SCRIPT_DIR/.venv/bin/python3"
LOG="$SCRIPT_DIR/hrv_sync.log"
XML="$SCRIPT_DIR/garmin_hrv_daily.xml"

{
  echo "=== $(date) ==="
  cd "$SCRIPT_DIR"
  "$PYTHON" sync_hrv.py --days 1 --output "$XML"

  if [ -f "$XML" ]; then
    # On macOS Sonoma+, opening the XML imports it into the Health app automatically,
    # which then syncs to iPhone via iCloud.
    open "$XML"
    echo "Imported $XML into Apple Health."
  fi
} >> "$LOG" 2>&1
