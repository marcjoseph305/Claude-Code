#!/usr/bin/env python3
"""
Sync Garmin HRV data → Apple Health XML import file.

Usage:
  python sync_hrv.py                     # last 7 days
  python sync_hrv.py --days 30           # last 30 days
  python sync_hrv.py --date 2024-01-15   # single date
  python sync_hrv.py --output my.xml     # custom output filename

Then import into Apple Health:
  macOS  : open garmin_hrv.xml           (Health app opens automatically)
  iPhone : AirDrop or iCloud Drive the .xml → tap to open in Health app
"""

import argparse
import datetime
import os
import sys

from dotenv import load_dotenv

from apple_health_export import hrv_to_apple_health_xml
from garmin_client import GarminClient

load_dotenv()


def date_range(start: datetime.date, days: int) -> list[str]:
    return [(start - datetime.timedelta(days=i)).isoformat() for i in range(days)]


def main():
    parser = argparse.ArgumentParser(description="Sync Garmin HRV → Apple Health XML")
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--days", type=int, default=7, help="Number of past days to sync (default: 7)")
    group.add_argument("--date", type=str, help="Single date to sync (YYYY-MM-DD)")
    parser.add_argument("--output", type=str, default="garmin_hrv.xml", help="Output XML filename")
    args = parser.parse_args()

    email = os.environ.get("GARMIN_EMAIL")
    password = os.environ.get("GARMIN_PASSWORD")
    if not email or not password:
        print("Error: GARMIN_EMAIL and GARMIN_PASSWORD must be set (copy .env.example to .env)")
        sys.exit(1)

    if args.date:
        dates = [args.date]
    else:
        today = datetime.date.today()
        dates = date_range(today, args.days)

    print(f"Connecting to Garmin Connect...")
    garmin = GarminClient(email, password)
    try:
        garmin.connect()
    except Exception as e:
        print(f"Failed to connect: {e}")
        sys.exit(1)

    print(f"Fetching HRV for {len(dates)} day(s)...")
    hrv_records = []
    for date in dates:
        print(f"  {date} ... ", end="", flush=True)
        record = garmin.get_hrv(date)
        if record.get("error"):
            print(f"no data ({record['error']})")
        else:
            avg = record.get("last_night_avg_ms")
            status = record.get("status", "")
            readings_count = len(record.get("readings", []))
            print(f"avg={avg} ms  status={status}  readings={readings_count}")
            hrv_records.append(record)

    if not hrv_records:
        print("No HRV data found for the requested dates.")
        sys.exit(0)

    output_path, records_added = hrv_to_apple_health_xml(hrv_records, args.output)
    print(f"\nExported {records_added} records to: {output_path}")
    print("\nTo import into Apple Health:")
    print("  macOS  : open " + output_path)
    print("  iPhone : AirDrop or iCloud Drive the file → tap to open in Health app")


if __name__ == "__main__":
    main()
