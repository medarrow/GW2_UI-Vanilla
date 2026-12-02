# Part of the GW2 UI Vanilla (1.12.1 + ClassicAPI) port tooling. See Games/Vanilla/README.md.
import re, os, sys, collections

ADDON = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
# work dir: reference checkouts (capi-src, twui, gs) and the generated json files
S = os.environ.get("GW2_VANILLA_WORK", os.path.join(ADDON, "tools", "vanilla", "work"))
CAPI = os.path.join(S, "capi-src")
TWUI = os.path.join(S, "twui", "Interface")

KW = set("and break do else elseif end false for function if in local nil not or repeat return then true until while".split())


def read(p):
    with open(p, "rb") as f:
        b = f.read()
    if b[:3] == b"\xef\xbb\xbf":
        b = b[3:]
    return b.decode("utf-8", "replace")


def strip(src):
    """remove comments and string contents, keep newlines"""
    out = []
    i, n = 0, len(src)
    while i < n:
        c = src[i]
        if c == "-" and src.startswith("--", i):
            m = re.match(r"--\[(=*)\[", src[i:])
            if m:
                end = src.find("]" + m.group(1) + "]", i)
                end = n if end < 0 else end + 2 + len(m.group(1))
                out.append("\n" * src.count("\n", i, end))
                i = end
            else:
                e = src.find("\n", i)
                i = n if e < 0 else e
            continue
        if c in "\"'":
            j = i + 1
            while j < n and src[j] != c:
                if src[j] == "\\":
                    j += 1
                if j < n and src[j] == "\n":
                    out.append("\n")
                j += 1
            out.append('""')
            i = j + 1
            continue
        if c == "[":
            m = re.match(r"\[(=*)\[", src[i:])
            if m:
                end = src.find("]" + m.group(1) + "]", i)
                end = n if end < 0 else end + 2 + len(m.group(1))
                out.append('""' + "\n" * src.count("\n", i, end))
                i = end
                continue
        out.append(c)
        i += 1
    return "".join(out)


TOK = re.compile(r"[A-Za-z_][A-Za-z0-9_]*|\.\.\.|\.\.|==|~=|<=|>=|\d[\w.]*|\S")


def analyze(src):
    """returns (globals_read: {name: line}, globals_written, methods: {name: line}, fields)"""
    s = strip(src)
    toks = []
    for ln, line in enumerate(s.split("\n"), 1):
        for m in TOK.finditer(line):
            toks.append((m.group(0), ln))
    locals_ = set()
    n = len(toks)
    # collect locals (file-wide approximation)
    i = 0
    while i < n:
        t = toks[i][0]
        if t == "local":
            j = i + 1
            if j < n and toks[j][0] == "function":
                if j + 1 < n:
                    locals_.add(toks[j + 1][0])
            else:
                while j < n and re.match(r"[A-Za-z_]", toks[j][0]) and toks[j][0] not in KW:
                    locals_.add(toks[j][0])
                    j += 1
                    if j < n and toks[j][0] == "<":  # attribs
                        j += 3
                    if j < n and toks[j][0] == ",":
                        j += 1
                    else:
                        break
        elif t == "function":
            j = i + 1
            while j < n and toks[j][0] != "(":
                j += 1
            j += 1
            while j < n and toks[j][0] != ")":
                if re.match(r"[A-Za-z_]", toks[j][0]):
                    locals_.add(toks[j][0])
                j += 1
        elif t == "for":
            j = i + 1
            while j < n and toks[j][0] not in ("in", "="):
                if re.match(r"[A-Za-z_]", toks[j][0]):
                    locals_.add(toks[j][0])
                j += 1
        i += 1
    greads, gwrites, methods, fields = {}, {}, {}, {}
    depth = []
    for i, (t, ln) in enumerate(toks):
        if t in "{":
            depth.append("{")
        elif t == "}":
            if depth:
                depth.pop()
        if not re.match(r"[A-Za-z_]", t) or t in KW:
            continue
        prev = toks[i - 1][0] if i else ""
        nxt = toks[i + 1][0] if i + 1 < n else ""
        if prev == ":":
            methods.setdefault(t, ln)
            continue
        if prev == ".":
            fields.setdefault(t, ln)
            continue
        if prev == "goto" or prev == "::":
            continue
        if nxt == "=" and depth and prev in ("{", ",", ";"):
            continue  # table key
        if t in locals_:
            continue
        if nxt == "=" and prev not in ("=", "(", ",") or (prev == "function" and nxt in ("(", ".", ":")):
            gwrites.setdefault(t, ln)
            if prev == "function":
                continue
            continue
        greads.setdefault(t, ln)
    return greads, gwrites, methods, fields, locals_


def resolve_xml(path, out, seen):
    path = os.path.normpath(path)
    if path.lower() in seen:
        return
    seen.add(path.lower())
    if not os.path.exists(path):
        out.append((path, "MISSING"))
        return
    out.append((path, "xml"))
    src = read(path)
    src = re.sub(r"<!--.*?-->", "", src, flags=re.S)
    base = os.path.dirname(path)
    for m in re.finditer(r"<(Include|Script)\s+file\s*=\s*\"([^\"]+)\"", src):
        p = os.path.normpath(os.path.join(base, m.group(2).replace("\\", os.sep)))
        if m.group(1) == "Include":
            resolve_xml(p, out, seen)
        else:
            out.append((p, "lua" if os.path.exists(p) else "MISSING"))


def toc_files(toc):
    out, seen = [], set()
    for line in read(toc).splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        conds = re.findall(r"\[([^\]]+)\]", line)
        ok = True
        for c in conds:
            parts = c.replace(",", " ").split()
            if parts[0] == "AllowLoadGameType":
                ok = ok and "vanilla" in parts[1:]
            else:
                ok = False
        if not ok:
            continue
        f = re.sub(r"\s*\[.*$", "", line).strip()
        p = os.path.join(ADDON, f.replace("\\", os.sep))
        if p.lower().endswith(".xml"):
            resolve_xml(p, out, seen)
        else:
            out.append((os.path.normpath(p), "lua" if os.path.exists(p) else "MISSING"))
    return out


def walk(root, exts):
    for d, _, fs in os.walk(root):
        for f in fs:
            if f.lower().endswith(exts):
                yield os.path.join(d, f)


def available():
    g, meth = set(), set()
    for name in ("raw_globals.txt",):
        for line in read(os.path.join(CAPI, "docs", name)).splitlines():
            m = re.match(r"\s+\d+:\s+0x[0-9A-Fa-f]+\s+(\w+)", line)
            if m:
                g.add(m.group(1))
    for line in read(os.path.join(CAPI, "docs", "raw_methods.txt")).splitlines():
        m = re.match(r"\s+\d+:\s+0x[0-9A-Fa-f]+\s+(\w+)", line)
        if m:
            meth.add(m.group(1))
    api = read(os.path.join(CAPI, "docs", "API.md"))
    for m in re.finditer(r"`([^`\n]+)`", api):
        for w in re.findall(r"[A-Za-z_][A-Za-z0-9_]*", m.group(1)):
            g.add(w)
            meth.add(w)
    for m in re.finditer(r"^###+ (.*)$", api, flags=re.M):
        for w in re.findall(r"[A-Za-z_][A-Za-z0-9_]*", m.group(1)):
            g.add(w)
            meth.add(w)
    # lua std
    g.update("assert error getfenv setfenv getmetatable setmetatable ipairs pairs next pcall xpcall print rawequal rawget rawset select tonumber tostring type unpack loadstring string table math coroutine date time format gsub strfind strlen strsub strlower strupper strrep strchar strbyte tinsert tremove getn sort floor ceil abs max min random mod sqrt sin cos tan asin acos atan atan2 deg rad exp log log10 frexp ldexp foreach foreachi gfind gmatch strmatch strjoin strsplit strtrim wipe tContains _G this arg1 arg2 arg3 arg4 arg5 arg6 arg7 arg8 arg9 event debugstack geterrorhandler seterrorhandler bit hooksecurefunc collectgarbage gcinfo newproxy PI".split())
    # lua source: classicapi embedded addons + stock UI
    luaroots = [os.path.join(CAPI, "src", "embed", "AddOns"), TWUI]
    for root in luaroots:
        for p in walk(root, (".lua",)):
            src = read(p)
            gr, gw, ms, fs, loc = analyze(src)
            g.update(gw)
            # function X:Method / X.Method definitions
            s = strip(src)
            for m in re.finditer(r"function\s+[\w.]+[:.](\w+)\s*\(", s):
                meth.add(m.group(1))
            for m in re.finditer(r"[\w\]]\.(\w+)\s*=\s*function", s):
                meth.add(m.group(1))
            for m in re.finditer(r"^\s*(\w+)\s*=\s*function", s, flags=re.M):
                meth.add(m.group(1))
        for p in walk(root, (".xml",)):
            src = read(p)
            for m in re.finditer(r"\bname\s*=\s*\"([^\"]+)\"", src):
                nm = m.group(1)
                g.add(nm)
                if "$parent" in nm:
                    pass
            for m in re.finditer(r"parentKey\s*=\s*\"([^\"]+)\"", src):
                meth.add(m.group(1))
    return g, meth


if __name__ == "__main__":
    toc = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ADDON, "GW2_UI.toc")
    files = toc_files(toc)
    missing = [p for p, k in files if k == "MISSING"]
    luas = [p for p, k in files if k == "lua"]
    xmls = [p for p, k in files if k == "xml"]
    print("files: %d lua, %d xml, %d missing" % (len(luas), len(xmls), len(missing)))
    for p in missing:
        print("  MISSING", os.path.relpath(p, ADDON))
    g, meth = available()
    own_g, own_m = set(), set()
    per = {}
    for p in luas:
        src = read(p)
        gr, gw, ms, fs, loc = analyze(src)
        per[p] = (gr, ms, fs)
        own_g.update(gw)
        s = strip(src)
        for m in re.finditer(r"function\s+[\w.]+[:.](\w+)\s*\(", s):
            own_m.add(m.group(1))
        for m in re.finditer(r"\.(\w+)\s*=", s):
            own_m.add(m.group(1))
        for m in re.finditer(r"^\s*(\w+)\s*=\s*function", s, flags=re.M):
            own_m.add(m.group(1))
        for m in re.finditer(r"[{,]\s*(\w+)\s*=", s):
            own_m.add(m.group(1))
    for p in xmls:
        src = read(p)
        for m in re.finditer(r"\bname\s*=\s*\"([^\"$]+)\"", src):
            own_g.add(m.group(1))
        for m in re.finditer(r"parentKey\s*=\s*\"([^\"]+)\"", src):
            own_m.add(m.group(1))
    mode = sys.argv[2] if len(sys.argv) > 2 else "globals"
    if mode == "files":
        for p, k in files:
            print(k, os.path.relpath(p, ADDON))
        sys.exit()
    agg = collections.defaultdict(list)
    for p, (gr, ms, fs) in per.items():
        src = gr if mode == "globals" else ms
        for name, ln in src.items():
            if mode == "globals":
                if name in g or name in own_g:
                    continue
            else:
                if name in meth or name in own_m:
                    continue
            agg[name].append("%s:%d" % (os.path.relpath(p, ADDON), ln))
    for name in sorted(agg, key=lambda k: (-len(agg[k]), k)):
        locs = agg[name]
        print("%-45s %3d  %s" % (name, len(locs), "  ".join(locs[:3])))
    print("TOTAL", len(agg))
