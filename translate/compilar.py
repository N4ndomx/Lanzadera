#!/usr/bin/env python3
"""Compila translate/*.po a package/contents/locale (sin necesitar gettext).

Para añadir un idioma, copia es.po como, por ejemplo, fr.po y traduce los msgstr.
Solo admite entradas sencillas: msgid y msgstr, sin plurales.
"""
import ast
import re
import struct
import sys
from pathlib import Path

root = Path(__file__).resolve().parent
domain = "plasma_applet_" + sys.argv[1]

for po in sorted(root.glob("*.po")):
    entries, key, current = {}, None, None
    for line in po.read_text(encoding="utf-8").splitlines():
        m = re.match(r'(msgid|msgstr)?\s*(".*")$', line.strip())
        if not m:
            continue
        if m[1] == "msgid":
            key, current = "", "id"
        elif m[1] == "msgstr":
            entries[key], current = "", "str"
        text = ast.literal_eval(m[2])
        if current == "id":
            key += text
        else:
            entries[key] += text

    items = sorted((k.encode(), v.encode()) for k, v in entries.items() if v)
    n = len(items)
    offset = 28 + 16 * n
    tables, data = [], b""
    for column in (0, 1):
        for item in items:
            tables.append(struct.pack("<II", len(item[column]), offset + len(data)))
            data += item[column] + b"\0"
    header = struct.pack("<7I", 0x950412DE, 0, n, 28, 28 + 8 * n, 0, 0)

    out = root.parent / "package/contents/locale" / po.stem / "LC_MESSAGES"
    out.mkdir(parents=True, exist_ok=True)
    for old in out.glob("*.mo"):
        old.unlink()
    (out / f"{domain}.mo").write_bytes(header + b"".join(tables) + data)
