# Evernote → Apple Notes migration

A command-line tool that imports Evernote `.enex` exports into Apple Notes,
including note bodies, checklists, tags (as hashtags), and inline images.

## How it works

1. You export your notebooks from Evernote as `.enex` files (Evernote's
   built-in XML export format — this part has to be done through the
   Evernote app itself, there's no way around it).
2. `migrate.py` parses those files, converts Evernote's note markup (ENML)
   to HTML, and embeds any images as inline data so Apple Notes turns them
   into real attachments.
3. It drives the Notes app via JavaScript for Automation (`osascript -l
   JavaScript`) to create a folder per notebook and a note per Evernote
   note.

Everything except step 3 is plain Python and runs anywhere. Step 3 only
works on macOS, since it talks to the actual Notes app.

## 1. Export your notes from Evernote

In the Evernote desktop app:

- Right-click a notebook → **Export Notes...** → format **ENEX (.enex)**.
- Repeat for each notebook you want to migrate (or select all notes with
  Cmd+A first if you want everything in one file).
- Put the resulting `.enex` files in one folder, e.g. `~/evernote_export/`.

The notebook name becomes the export filename by default, and this tool
uses the filename (minus `.enex`) as the destination folder name in Apple
Notes.

## 2. Preview what will be imported (no macOS required for this step)

```
python3 migrate.py --input ~/evernote_export --dry-run
```

This parses every `.enex` file and prints how many notes were found and
which Apple Notes folder each will land in, without touching Notes at all.
Use this to sanity-check the export before doing a real import.

## 3. Import into Apple Notes (macOS only)

```
python3 migrate.py --input ~/evernote_export
```

The first time you run this, macOS will prompt you to grant your terminal
(or Python) permission to control Notes under **System Settings → Privacy
& Security → Automation**. Approve it, then re-run the command.

Notes are imported in batches of 25 per `osascript` invocation so a lot of
notes can be migrated without one giant script call, and a failure in one
note doesn't stop the whole run — failures are collected and printed at
the end so you can retry just those.

### Attachments

- **Images** are embedded directly in the note body as base64 data and
  Notes converts them into normal attachments on creation.
- **Everything else** (PDFs, audio clips, etc.) can't be embedded the same
  way. By default they're dropped with a placeholder line in the note
  (`[Attachment not migrated: filename]`) so you know something was there.
  Pass `--save-attachments ./attachments` to instead write those files to
  disk (one subfolder per note title) so nothing is lost — you'd then
  attach them manually in Notes.

### What doesn't carry over

- **Encrypted note sections** (`en-crypt`) can't be decrypted
  automatically; they're replaced with a placeholder noting the content
  wasn't migrated. Decrypt those manually in Evernote first if you need
  them.
- **Checklists** become plain "☑ / ☐" prefixed lines rather than live,
  clickable Apple Notes checklist items — Notes' scripting interface
  doesn't expose a way to create true checklist items from HTML.
- **Creation date**: the script attempts to set each note's creation date
  to match the original Evernote note (`note.creationDate = ...` in the
  JXA script). Whether this actually sticks depends on your macOS
  version — some versions treat it as read-only. If it doesn't take,
  notes will just show the import time instead; nothing else is affected.

## Files

- `enex_parser.py` — parses `.enex` XML into `Note`/`Resource` dataclasses.
- `enml_converter.py` — converts ENML note bodies to Apple-Notes-friendly HTML.
- `notes_importer.jxa.js` — JavaScript-for-Automation script that actually
  talks to Notes.app (folder/note creation).
- `migrate.py` — the CLI that ties it all together.
- `tests/` — unit tests for the parser and converter (run with
  `python3 -m unittest discover -s tests`), no macOS required.

## Known limitation of this tool

The parsing and HTML conversion (`enex_parser.py`, `enml_converter.py`) are
covered by unit tests and were verified directly. The Notes.app automation
step (`notes_importer.jxa.js`) was written against Apple's documented
JXA/Notes scripting model but **could not be executed against a real Notes
app** in the environment this was built in, since that requires macOS. The
overall approach (embedding images as base64 in HTML, creating
folders/notes via `Notes.make(...)`) is a well-established pattern for
scripting Notes, but if you hit an error on your first real run, start
with a small `.enex` file (a couple of notes) so it's quick to iterate,
and check the error message printed for the failing note(s) — most likely
culprits are folder/note property names differing slightly across macOS
versions.
