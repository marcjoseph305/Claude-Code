"""Parse Evernote .enex export files into plain Python data structures."""

from __future__ import annotations

import base64
import hashlib
import xml.etree.ElementTree as ET
from dataclasses import dataclass, field
from pathlib import Path
from typing import List, Optional


@dataclass
class Resource:
    mime: str
    data_b64: str
    file_name: Optional[str]
    md5_hex: str


@dataclass
class Note:
    title: str
    content_enml: str
    created: Optional[str]
    updated: Optional[str]
    tags: List[str] = field(default_factory=list)
    resources: List[Resource] = field(default_factory=list)
    source_notebook: str = ""


def _text(el, tag) -> Optional[str]:
    child = el.find(tag)
    if child is None or child.text is None:
        return None
    return child.text


def parse_enex(path: Path) -> List[Note]:
    """Stream-parse an .enex file, returning one Note per <note> element.

    Uses iterparse so large exports (lots of embedded attachments) aren't
    held fully in memory as a DOM. The target Apple Notes folder is taken
    from the export's filename, since Evernote names notebook exports after
    the notebook by default and per-note notebook names aren't in the ENEX
    schema.
    """
    notebook_name = path.stem
    notes: List[Note] = []

    for _, elem in ET.iterparse(str(path), events=("end",)):
        if elem.tag != "note":
            continue

        title = _text(elem, "title") or "Untitled"
        content_el = elem.find("content")
        content_enml = content_el.text if content_el is not None and content_el.text else ""
        created = _text(elem, "created")
        updated = _text(elem, "updated")
        tags = [t.text for t in elem.findall("tag") if t.text]

        resources: List[Resource] = []
        for res_el in elem.findall("resource"):
            data_el = res_el.find("data")
            if data_el is None or not data_el.text:
                continue
            raw_b64 = "".join(data_el.text.split())
            decoded = base64.b64decode(raw_b64) if raw_b64 else b""
            md5_hex = hashlib.md5(decoded).hexdigest()
            mime = _text(res_el, "mime") or "application/octet-stream"
            file_name = None
            attrs_el = res_el.find("resource-attributes")
            if attrs_el is not None:
                file_name = _text(attrs_el, "file-name")
            resources.append(Resource(
                mime=mime,
                data_b64=raw_b64,
                file_name=file_name,
                md5_hex=md5_hex,
            ))

        notes.append(Note(
            title=title,
            content_enml=content_enml,
            created=created,
            updated=updated,
            tags=tags,
            resources=resources,
            source_notebook=notebook_name,
        ))

        elem.clear()

    return notes
