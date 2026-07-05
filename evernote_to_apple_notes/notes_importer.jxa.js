// Imports notes into Apple Notes.
//
// Invoked as: osascript -l JavaScript notes_importer.jxa.js <payload.json>
//
// The payload file is JSON:
//   {"items": [{"folder": str, "title": str, "body": "<html>", "created": "ISO-8601 or null"}, ...]}
//
// Prints a single JSON line to stdout:
//   {"success": n, "failed": [{"title": str, "error": str}, ...]}

ObjC.import('Foundation');

function readFile(path) {
  const data = $.NSString.stringWithContentsOfFileEncodingError(path, $.NSUTF8StringEncoding, null);
  return ObjC.unwrap(data);
}

function run(argv) {
  const payloadPath = argv[0];
  const payload = JSON.parse(readFile(payloadPath));

  const Notes = Application('Notes');
  Notes.includeStandardAdditions = true;

  const account = Notes.defaultAccount();
  const folderCache = {};

  function getFolder(name) {
    const key = name || 'Imported from Evernote';
    if (folderCache[key]) return folderCache[key];

    const existing = account.folders.whose({ name: key });
    let folder;
    if (existing.length > 0) {
      folder = existing[0];
    } else {
      folder = Notes.make({ new: 'folder', withProperties: { name: key }, at: account });
    }
    folderCache[key] = folder;
    return folder;
  }

  let success = 0;
  const failed = [];

  for (const item of payload.items) {
    try {
      const folder = getFolder(item.folder);
      const note = Notes.make({
        new: 'note',
        withProperties: { body: item.body },
        at: folder,
      });
      if (item.created) {
        // Not every macOS version allows overriding creation date via
        // scripting; if it throws, we still keep the note (import time
        // becomes its creation date instead).
        try {
          note.creationDate = new Date(item.created);
        } catch (dateErr) {
          // ignored on purpose
        }
      }
      success += 1;
    } catch (e) {
      failed.push({ title: item.title, error: String(e) });
    }
  }

  return JSON.stringify({ success: success, failed: failed });
}
