# Part of the GW2 UI Vanilla (1.12.1 + ClassicAPI) port tooling. See Games/Vanilla/README.md.
"""Check every XML on a TOC's load path against the 1.12 + ClassicAPI file resolution rules.

Rules (from the engine notes in ClassicAPI src/xml/ScriptPath.cpp and the client's FrameXML.log):
  <Include file>  joined onto the XML's folder; `\\..\\` in the joined path is collapsed by the engine;
                  a forward slash anywhere is not understood ("Couldn't open").
  <Script file>   no backslash: joined onto the XML's folder.
                  with a backslash: loaded as given (root relative) if that file exists, otherwise ClassicAPI
                  retries <xml folder> + value WITHOUT collapsing `..` in the value -> a `..` there fails.
                  forward slashes fail.
"""
import os, re, sys

ADDON = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(ADDON)))  # game folder: root-relative paths resolve against it


def cond_ok(line):
    for c in re.findall(r"\[([^\]]+)\]", line):
        parts = c.replace(",", " ").split()
        if parts[0] == "AllowLoadGameType" and "vanilla" not in parts[1:]:
            return False
        if parts[0] == "ExcludeLoadGameType" and "vanilla" in parts[1:]:
            return False
        if parts[0] not in ("AllowLoadGameType", "ExcludeLoadGameType", "AllowLoadTextLocale"):
            return False
    return True


def collapse(p):
    # engine: drop "dir\..\"
    while True:
        n = re.sub(r"[^\\]+\\\.\.\\", "", p, count=1)
        if n == p:
            return p
        p = n


def exists(rel):
    return os.path.exists(os.path.join(ROOT, rel))


problems = []
seen = set()


def walk_xml(rel):  # rel: game-root relative, backslashes
    if rel.lower() in seen:
        return
    seen.add(rel.lower())
    full = os.path.join(ROOT, rel)
    src = open(full, "rb").read().decode("utf-8", "replace")
    src = re.sub(r"<!--.*?-->", "", src, flags=re.S)
    folder = rel.rsplit("\\", 1)[0] + "\\"
    for m in re.finditer(r"<(Include|Script)\b[^>]*?\bfile\s*=\s*\"([^\"]+)\"", src):
        kind, val = m.group(1), m.group(2)
        line = src.count("\n", 0, m.start()) + 1
        where = "%s:%d" % (rel, line)
        if "/" in val:
            problems.append((where, kind, val, "forward slash"))
            continue
        if kind == "Include":
            target = collapse(folder + val)
            if not exists(target):
                problems.append((where, kind, val, "missing " + target))
                continue
            walk_xml(target)
        else:
            if "\\" not in val:
                target = folder + val
            elif exists(val):
                target = val
            else:
                target = folder + val
                if ".." in val:
                    problems.append((where, kind, val, "'..' in a Script path is not resolved"))
                    continue
            if not exists(target):
                problems.append((where, kind, val, "missing " + target))


def main(toc):
    base = "Interface\\AddOns\\GW2_UI\\"
    for raw in open(toc, encoding="utf-8").read().splitlines():
        line = raw.strip()
        if not line or line.startswith("#") or not cond_ok(line):
            continue
        f = re.sub(r"\s*\[.*$", "", line).strip()
        if "/" in f:
            problems.append((toc, "TOC", f, "forward slash"))
            continue
        if f.lower().endswith(".xml"):
            if exists(base + f):
                walk_xml(base + f)
            else:
                problems.append((toc, "TOC", f, "missing"))
        elif not exists(base + f):
            problems.append((toc, "TOC", f, "missing"))
    for p in problems:
        print("%-70s %-7s %-55s %s" % p)
    print("xml files walked: %d, problems: %d" % (len(seen), len(problems)))


main(sys.argv[1] if len(sys.argv) > 1 else os.path.join(ADDON, "GW2_UI_ClassicAPI.toc"))
