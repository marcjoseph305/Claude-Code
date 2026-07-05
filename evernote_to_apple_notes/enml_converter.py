"""Convert Evernote ENML note content into HTML suitable for Apple Notes."""

from __future__ import annotations

import base64
import html
import re
from pathlib import Path
from typing import Dict, Optional

from enex_parser import Note, Resource

_EN_TODO_RE = re.compile(r'<en-todo(?:\s+checked="(?P<checked>true|false)")?\s*/>')
_EN_MEDIA_RE = re.compile(r'<en-media\b([^>]*)/>')
_EN_CRYPT_RE = re.compile(r'<en-crypt\b[^>]*>.*?</en-crypt>', re.DOTALL)
_ATTR_RE = re.compile(r'(\w[\w-]*)\s*=\s*"([^"]*)"')


def _attrs(attr_str: str) -> Dict[str, str]:
    return {m.group(1): m.group(2) for m in _ATTR_RE.finditer(attr_str)}


def _strip_envelope(enml: str) -> str:
    """Drop the XML/DOCTYPE prolog and outer <en-note> wrapper, leaving the
    inner XHTML fragment (which is already valid HTML for Notes' purposes)."""
    body = re.sub(r'^.*?<en-note[^>]*>', "", enml, count=1, flags=re.DOTALL)
    body = re.sub(r'</en-note>\s*$', "", body.strip())
    return body


def _safe_dirname(name: str) -> str:
    return re.sub(r'[^\w\-. ]', "_", name).strip() or "note"


def _save_attachment(attachments_dir: Path, note: Note, res: Resource, name: str) -> None:
    folder = attachments_dir / _safe_dirname(note.title)
    folder.mkdir(parents=True, exist_ok=True)
    (folder / name).write_bytes(base64.b64decode(res.data_b64) if res.data_b64 else b"")


def convert_note_to_html(note: Note, attachments_dir: Optional[Path] = None) -> str:
    """Return a self-contained HTML fragment for the Apple Notes body.

    Images are embedded inline as base64 data URIs, which Notes converts
    into real attachments on import. Other resource types (PDFs, audio,
    etc.) can't be embedded that way; if `attachments_dir` is given they're
    written to disk instead and referenced by filename in the note text, so
    nothing is silently dropped.
    """
    resources_by_hash = {r.md5_hex: r for r in note.resources}
    body = _strip_envelope(note.content_enml)

    body = _EN_CRYPT_RE.sub(
        '<div><i>[Encrypted content could not be migrated automatically]</i></div>',
        body,
    )

    def replace_todo(m: "re.Match[str]") -> str:
        checked = m.group("checked") == "true"
        return "☑ " if checked else "☐ "

    body = _EN_TODO_RE.sub(replace_todo, body)

    def replace_media(m: "re.Match[str]") -> str:
        attrs = _attrs(m.group(1))
        res = resources_by_hash.get(attrs.get("hash", ""))
        if res is None:
            return ""
        if res.mime.startswith("image/"):
            return f'<img src="data:{res.mime};base64,{res.data_b64}" />'
        name = res.file_name or f"attachment.{res.mime.split('/')[-1]}"
        if attachments_dir is not None:
            _save_attachment(attachments_dir, note, res, name)
            return f'<div><i>[Attachment saved separately: {html.escape(name)}]</i></div>'
        return f'<div><i>[Attachment not migrated: {html.escape(name)}]</i></div>'

    body = _EN_MEDIA_RE.sub(replace_media, body)

    title_html = f"<div><b>{html.escape(note.title)}</b></div>"
    tag_html = ""
    if note.tags:
        tag_line = " ".join(f"#{t.replace(' ', '_')}" for t in note.tags)
        tag_html = f"<div>{html.escape(tag_line)}</div>"

    return title_html + body + tag_html
