# Part of the GW2 UI Vanilla (1.12.1 + ClassicAPI) port tooling. See Games/Vanilla/README.md.
"""Build the precise set of names the 1.12 client + ClassicAPI provide."""
import os, re, json, sys
T = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, T)
from scan import S
from scan import read, analyze, strip, walk

CAPI = os.path.join(S, "capi-src")
TWUI = os.path.join(S, "twui", "Interface", "FrameXML")

g, tables, enums, methods, templates = set(), {}, {}, set(), set()
src_of = {}

# stock C
for line in read(os.path.join(CAPI, "docs", "raw_globals.txt")).splitlines():
    m = re.match(r"\s+\d+:\s+0x[0-9A-Fa-f]+\s+(\w+)", line)
    if m:
        g.add(m.group(1)); src_of[m.group(1)] = "stockC"
for line in read(os.path.join(CAPI, "docs", "raw_methods.txt")).splitlines():
    m = re.match(r"\s+\d+:\s+0x[0-9A-Fa-f]+\s+(\w+)", line)
    if m:
        methods.add(m.group(1))

# ClassicAPI C++
for p in walk(os.path.join(CAPI, "src"), (".cpp", ".h")):
    if os.sep + "embed" + os.sep in p:
        continue
    s = read(p)
    for m in re.finditer(r"Register(?:GlobalFunction|GlobalAlias)\(\s*\"(\w+)\"", s):
        g.add(m.group(1)); src_of[m.group(1)] = "capiC"
    for m in re.finditer(r"RegisterTableFunction\(\s*\"(\w+)\"\s*,\s*\"(\w+)\"", s):
        tables.setdefault(m.group(1), set()).add(m.group(2))
    for m in re.finditer(r"RegisterIntegerEnum\(\s*\"(\w+)\"\s*,\s*\"(\w+)\"\s*,\s*(\w+)", s):
        arr = m.group(3)
        am = re.search(re.escape(arr) + r"\s*\[\s*\]\s*=\s*\{(.*?)\};", s, flags=re.S)
        vals = {}
        if am:
            for e in re.finditer(r"\{\s*\"(\w+)\"\s*,\s*([^}]+?)\s*\}", am.group(1)):
                vals[e.group(1)] = e.group(2)
        enums.setdefault(m.group(2), {}).update(vals)
    for m in re.finditer(r"RegisterConstants\(\s*\"(\w+)\"", s):
        tables.setdefault("Constants", set()).add(m.group(1))
    if "RegisterFrameMethods" in s or "MethodEntry" in s:
        for m in re.finditer(r"\{\s*\"([A-Z]\w+)\"\s*,\s*&?\s*\w", s):
            methods.add(m.group(1))


def lua_defs(root, origin):
    for p in walk(root, (".lua",)):
        s0 = read(p)
        gr, gw, ms, fs, loc = analyze(s0)
        for n in gw:
            if n not in g:
                g.add(n); src_of[n] = origin
        s = strip(s0)
        for m in re.finditer(r"function\s+(\w+)[.:](\w+)", s):
            if m.group(1) not in loc:
                tables.setdefault(m.group(1), set()).add(m.group(2))
            methods.add(m.group(2))
        for m in re.finditer(r"^\s*(\w+)\.(\w+)\s*=", s, flags=re.M):
            if m.group(1) not in loc:
                tables.setdefault(m.group(1), set()).add(m.group(2))
        for m in re.finditer(r"^\s*(\w+)\s*=\s*\{", s, flags=re.M):
            # table literal members
            name = m.group(1)
            if name in loc:
                continue
            depth, i = 0, m.end() - 1
            j = i
            while j < len(s):
                if s[j] == "{":
                    depth += 1
                elif s[j] == "}":
                    depth -= 1
                    if depth == 0:
                        break
                j += 1
            body = s[i:j]
            for k in re.finditer(r"[{,;]\s*(\w+)\s*=", body):
                tables.setdefault(name, set()).add(k.group(1))
        for m in re.finditer(r"[\w\]]\.(\w+)\s*=\s*function", s):
            methods.add(m.group(1))
        for m in re.finditer(r"^\s*(\w+)\s*=\s*function", s, flags=re.M):
            methods.add(m.group(1))
    for p in walk(root, (".xml",)):
        s = read(p)
        s = re.sub(r"<!--.*?-->", "", s, flags=re.S)
        for m in re.finditer(r"<(\w+)\b([^>]*)>", s):
            attrs = m.group(2)
            nm = re.search(r"\bname\s*=\s*\"([^\"]+)\"", attrs)
            if not nm:
                continue
            name = nm.group(1)
            if re.search(r"virtual\s*=\s*\"true\"", attrs) or re.search(r"intrinsic\s*=\s*\"true\"", attrs):
                templates.add(name)
            if "$" not in name:
                if name not in g:
                    g.add(name); src_of[name] = origin + "XML"
        # $parent children of named non-virtual frames are too costly to resolve; record suffixes
        for m in re.finditer(r"parentKey\s*=\s*\"([^\"]+)\"", s):
            methods.add(m.group(1))


lua_defs(TWUI, "stock")
lua_defs(os.path.join(CAPI, "src", "embed", "AddOns", "!!!ClassicAPI"), "capiLua")
# enums defined in embedded lua as Enum.X = {...} are picked up as tables["Enum"] members
for k in tables.get("Enum", ()):
    enums.setdefault(k, {})

std = "assert error getfenv setfenv getmetatable setmetatable ipairs pairs next pcall xpcall print rawequal rawget rawset select tonumber tostring type unpack loadstring string table math coroutine date time format gsub strfind strlen strsub strlower strupper strrep strchar strbyte tinsert tremove getn sort floor ceil abs max min random mod sqrt sin cos tan asin acos atan atan2 deg rad exp log log10 frexp ldexp foreach foreachi gfind gmatch strmatch strjoin strsplit strtrim wipe _G this arg1 arg2 arg3 arg4 arg5 arg6 arg7 arg8 arg9 event debugstack geterrorhandler seterrorhandler bit hooksecurefunc collectgarbage gcinfo newproxy PI arg debugprofilestop strrev strconcat strlenutf8 strcmputf8i strsplittable strreplace scrub difftime debuglocals securecall securecallfunction issecure Enum Constants UIParent WorldFrame self".split()
for n in std:
    g.add(n); src_of.setdefault(n, "std")

json.dump({"globals": sorted(g), "src": src_of, "tables": {k: sorted(v) for k, v in tables.items()},
           "enums": enums, "methods": sorted(methods), "templates": sorted(templates)},
          open(os.path.join(S, "provided.json"), "w"), indent=0)
print(len(g), "globals;", len(tables), "tables;", len(enums), "enums;", len(methods), "methods;", len(templates), "templates")
