#!/usr/bin/env python3
# Part of the GW2 UI Vanilla (1.12.1 + ClassicAPI) port tooling. See Games/Vanilla/README.md.
"""Rewrite forward slashes to backslashes in the file="..." attributes of every XML file on the Vanilla load path.

The 1.12 client does not treat "/" as a path separator: a <Texture file="Interface/AddOns/..."/> is drawn as a
solid green "Solid Texture". Every WoW client accepts backslashes, so the rewrite is safe for all flavors.
Lua paths are handled at run time (Games/Vanilla/Compat/widgets.lua).

    python tools/vanilla/fix_xml_paths.py           rewrite
    python tools/vanilla/fix_xml_paths.py --check   exit 1 when a file still needs it
"""
import os
import re
import sys

ADDON = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
TOC = os.path.join(ADDON, "GW2_UI_ClassicAPI.toc")
ATTR = re.compile(r'(\bfile\s*=\s*")([^"]*)(")')


def xml_files():
    seen, order = set(), []

    def walk(rel):
        key = rel.lower()
        if key in seen:
            return
        seen.add(key)
        path = os.path.join(ADDON, rel)
        if not os.path.exists(path):
            return
        order.append(rel)
        with open(path, "rb") as f:
            src = f.read().decode("utf-8", "replace")
        folder = os.path.dirname(rel)
        for m in re.finditer(r'<Include\b[^>]*?\bfile\s*=\s*"([^"]+)"', src):
            walk(os.path.normpath(os.path.join(folder, m.group(1).replace("\\", os.sep))))

    with open(TOC, encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if line and not line.startswith("#") and line.lower().endswith(".xml"):
                walk(os.path.normpath(line.replace("\\", os.sep)))
    return order


def main():
    check = "--check" in sys.argv
    changed_files = changed_attrs = 0
    for rel in xml_files():
        path = os.path.join(ADDON, rel)
        with open(path, "rb") as f:
            raw = f.read()
        text = raw.decode("utf-8")
        count = [0]

        def fix(m):
            if "/" not in m.group(2):
                return m.group(0)
            count[0] += 1
            return m.group(1) + m.group(2).replace("/", "\\") + m.group(3)

        new = ATTR.sub(fix, text)
        if count[0]:
            changed_files += 1
            changed_attrs += count[0]
            if not check:
                with open(path, "wb") as f:
                    f.write(new.encode("utf-8"))
    verb = "need fixing" if check else "rewritten"
    print("%d file attributes in %d XML files %s" % (changed_attrs, changed_files, verb))
    if check and changed_attrs:
        sys.exit(1)


if __name__ == "__main__":
    main()
