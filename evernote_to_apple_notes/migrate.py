#!/usr/bin/env python3
"""Migrate Evernote .enex exports into Apple Notes.

Usage:
    python3 migrate.py --input ./enex_exports --dry-run
    python3 migrate.py --input ./enex_exports
    python3 migrate.py --input ./enex_exports --save-attachments ./attachments

See README.md for how to export notebooks from Evernote and for the macOS
Automation permission this script needs the first time it runs.
"""

from __future__ import annotations

import argparse
import json
import subprocess
import sys
import tempfile
from datetime import datetime, timezone
from pathlib import Path
from typing import Dict, List, Optional

from enex_parser import parse_enex
from enml_converter import convert_note_to_html

SCRIPT_DIR = Path(__file__).resolve().parent
JXA_SCRIPT = SCRIPT_DIR / "notes_importer.jxa.js"
BATCH_SIZE = 25


def _enex_date_to_iso(value: Optional[str]) -> Optional[str]:
    """ENEX timestamps look like '20230115T120000Z'."""
    if not value:
        return None
    try:
        dt = datetime.strptime(value, "%Y%m%dT%H%M%SZ").replace(tzinfo=timezone.utc)
        return dt.isoformat()
    except ValueError:
        return None


def build_items(enex_files: List[Path], attachments_dir: Optional[Path]) -> List[dict]:
    items = []
    for path in enex_files:
        for note in parse_enex(path):
            items.append({
                "folder": note.source_notebook,
                "title": note.title,
                "body": convert_note_to_html(note, attachments_dir),
                "created": _enex_date_to_iso(note.created),
            })
    return items


def run_batch(batch: List[dict]) -> dict:
    with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False) as f:
        json.dump({"items": batch}, f)
        payload_path = f.name

    try:
        result = subprocess.run(
            ["osascript", "-l", "JavaScript", str(JXA_SCRIPT), payload_path],
            capture_output=True,
            text=True,
        )
    finally:
        Path(payload_path).unlink(missing_ok=True)

    if result.returncode != 0:
        return {
            "success": 0,
            "failed": [{"title": i["title"], "error": result.stderr.strip()} for i in batch],
        }

    try:
        return json.loads(result.stdout.strip().splitlines()[-1])
    except (json.JSONDecodeError, IndexError):
        return {
            "success": 0,
            "failed": [
                {"title": i["title"], "error": f"Unexpected osascript output: {result.stdout!r} {result.stderr!r}"}
                for i in batch
            ],
        }


def main() -> None:
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter,
    )
    parser.add_argument("--input", required=True, help="A .enex file, or a directory of .enex files")
    parser.add_argument("--dry-run", action="store_true", help="Parse and report only; don't touch Apple Notes")
    parser.add_argument(
        "--save-attachments", metavar="DIR",
        help="Save non-image attachments (PDFs, audio, etc.) to this directory instead of dropping them",
    )
    args = parser.parse_args()

    input_path = Path(args.input)
    if input_path.is_dir():
        enex_files = sorted(input_path.glob("*.enex"))
    elif input_path.is_file():
        enex_files = [input_path]
    else:
        print(f"Error: {input_path} not found", file=sys.stderr)
        sys.exit(1)

    if not enex_files:
        print(f"No .enex files found at {input_path}", file=sys.stderr)
        sys.exit(1)

    attachments_dir = Path(args.save_attachments) if args.save_attachments else None

    print(f"Found {len(enex_files)} .enex file(s):")
    for f in enex_files:
        print(f"  - {f.name}")

    items = build_items(enex_files, attachments_dir)
    print(f"\nParsed {len(items)} note(s) total.")

    by_folder: Dict[str, int] = {}
    for item in items:
        by_folder[item["folder"]] = by_folder.get(item["folder"], 0) + 1
    print("\nNotes per target Apple Notes folder:")
    for folder, count in sorted(by_folder.items()):
        print(f"  {folder}: {count}")

    if args.dry_run:
        print("\nDry run only -- nothing was imported.")
        return

    if sys.platform != "darwin":
        print("\nError: importing into Apple Notes requires running this on macOS.", file=sys.stderr)
        sys.exit(1)

    total_success = 0
    total_failed: List[dict] = []
    for start in range(0, len(items), BATCH_SIZE):
        batch = items[start:start + BATCH_SIZE]
        print(f"\nImporting notes {start + 1}-{start + len(batch)} of {len(items)}...")
        result = run_batch(batch)
        total_success += result.get("success", 0)
        total_failed.extend(result.get("failed", []))

    print(f"\nDone. Imported {total_success} note(s).")
    if total_failed:
        print(f"{len(total_failed)} note(s) failed:")
        for f in total_failed:
            print(f"  - {f['title']}: {f['error']}")


if __name__ == "__main__":
    main()
