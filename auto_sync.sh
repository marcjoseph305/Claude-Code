#!/bin/bash
# Daily Garmin HRV → Apple Health sync script.
# Run by launchd (see install_macos.sh to set up the schedule).

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
LOG="$SCRIPT_DIR/hrv_sync.log"
XML="$SCRIPT_DIR/garmin_hrv_daily.xml"

{
  echo "=== $(date) ==="
  cd "$SCRIPT_DIR"
  python3 sync_hrv.py --days 1 --output "$XML"

  # Auto-import into Apple Health (opens silently if Health app is not running)
  if [ -f "$XML" ]; then
    open "$XML"
    echo "Imported $XML into Apple Health."
  fi
} >> "$LOG" 2>&1
