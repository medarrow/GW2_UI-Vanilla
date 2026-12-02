# Part of the GW2 UI Vanilla (1.12.1 + ClassicAPI) port tooling. See Games/Vanilla/README.md.
import os, re, sys, argparse
import xml.etree.ElementTree as ET
from lupa import lua51

T = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, T)
from scan import S
from scan import read, analyze, strip, walk, ADDON  # noqa
CAPI = os.path.join(S, "capi-src")
CAPI_ADDON = os.path.join(CAPI, "src", "embed", "AddOns", "!!!ClassicAPI")
TWUI = os.path.join(S, "twui", "Interface", "FrameXML")

ap = argparse.ArgumentParser()
ap.add_argument("--toc", default=os.path.join(ADDON, "GW2_UI_ClassicAPI.toc"))
ap.add_argument("--max", type=int, default=60)
ap.add_argument("--tb", type=int, default=6)
ap.add_argument("--grep", default=None)
ap.add_argument("--quiet-boot", action="store_true", default=True)
ap.add_argument("--show-boot", action="store_true")
ap.add_argument("--ticks", type=int, default=2)
ap.add_argument("--class", dest="cls", default="WARRIOR")
args = ap.parse_args()

L = lua51.LuaRuntime(unpack_returned_tuples=True, encoding="latin-1")
G = L.globals()
H = L.execute(read(os.path.join(T, "wow.lua")).encode("utf-8").decode("latin-1"))


def lstr(s):
    return s.encode("utf-8").decode("latin-1")


def node_to_lua(e):
    tag = e.tag.split("}")[-1] if isinstance(e.tag, str) else None
    if tag is None:
        return None
    t = L.table()
    t["tag"] = tag
    a = L.table()
    for k, v in e.attrib.items():
        k = k.split("}")[-1]
        if k.lower() in ("mixin", "inherits", "parentkey", "virtual", "hidden", "parent", "name", "parentarray", "intrinsic"):
            k = {"parentkey": "parentKey", "parentarray": "parentArray"}.get(k.lower(), k.lower())
        a[k] = lstr(v)
    t["attrs"] = a
    ch = L.table()
    i = 1
    for c in e:
        n = node_to_lua(c)
        if n is not None:
            ch[i] = n
            i += 1
    t["children"] = ch
    if e.text and e.text.strip():
        t["text"] = lstr(e.text)
    return t


def cond_ok(line):
    for c in re.findall(r"\[([^\]]+)\]", line):
        parts = c.replace(",", " ").split()
        if parts[0] == "AllowLoadGameType":
            if "vanilla" not in parts[1:]:
                return False
        elif parts[0] == "ExcludeLoadGameType":
            if "vanilla" in parts[1:]:
                return False
        elif parts[0] == "AllowLoadTextLocale":
            if "enUS" not in parts[1:]:
                return False
        else:
            return False
    return True


def xml_actions(path, out, seen):
    path = os.path.normpath(path)
    if path.lower() in seen:
        return
    seen.add(path.lower())
    if not os.path.exists(path):
        out.append(("missing", path))
        return
    raw = open(path, "rb").read()
    if raw[:3] == b"\xef\xbb\xbf":
        raw = raw[3:]
    try:
        root = ET.fromstring(raw)
    except ET.ParseError as ex:
        try:
            root = ET.fromstring(raw.decode("latin-1").encode("utf-8"))
        except ET.ParseError:
            out.append(("xmlerror", path, str(ex)))
            return
    base = os.path.dirname(path)
    for e in root:
        tag = e.tag.split("}")[-1]
        if tag == "Include" and "/" in e.attrib["file"]:
            out.append(("missing", os.path.join(base, e.attrib["file"])))
        elif tag == "Include":
            xml_actions(os.path.join(base, e.attrib["file"].replace("\\", os.sep)), out, seen)
        elif tag == "Script":
            if "file" in e.attrib and ("/" in e.attrib["file"] or ".." in e.attrib["file"]):
                # 1.12 + ClassicAPI: '..' is not collapsed in a Script path, '/' is not a separator
                out.append(("missing", os.path.normpath(os.path.join(base, e.attrib["file"].replace("\\", os.sep)))))
            elif "file" in e.attrib:
                p = os.path.normpath(os.path.join(base, e.attrib["file"].replace("\\", os.sep)))
                out.append(("lua", p) if os.path.exists(p) else ("missing", p))
            elif e.text and e.text.strip():
                out.append(("luatext", path, e.text))
        else:
            out.append(("node", path, e))


def toc_actions(toc):
    out, seen = [], set()
    base = os.path.dirname(toc)
    for line in read(toc).splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        if not cond_ok(line):
            continue
        f = re.sub(r"\s*\[.*$", "", line).strip()
        p = os.path.join(base, f.replace("\\", os.sep))
        if p.lower().endswith(".xml"):
            xml_actions(p, out, seen)
        else:
            out.append(("lua", os.path.normpath(p)) if os.path.exists(p) else ("missing", os.path.normpath(p)))
    return out


def run_actions(actions, addon, ns, active, origin, root):
    for a in actions:
        if a[0] == "lua":
            src = open(a[1], "rb").read()
            if src[:3] == b"\xef\xbb\xbf":
                src = src[3:]
            H.runfile(lstr(os.path.relpath(a[1], root)), src.decode("latin-1"), addon, ns)
        elif a[0] == "luatext":
            H.runfile(lstr(os.path.relpath(a[1], root)) + "<Script>", lstr(a[2]), addon, ns)
        elif a[0] == "node":
            n = node_to_lua(a[2])
            if n is not None:
                H.call("xml " + os.path.relpath(a[1], root), H.xmlTop, n, lstr(os.path.relpath(a[1], root)), active, origin)
        elif a[0] == "missing":
            print("MISSING FILE:", os.path.relpath(a[1], root))
        elif a[0] == "xmlerror":
            print("XML PARSE ERROR:", os.path.relpath(a[1], root), a[2])


# ---- method set
meths = set()
for line in read(os.path.join(CAPI, "docs", "raw_methods.txt")).splitlines():
    m = re.match(r"\s+\d+:\s+0x[0-9A-Fa-f]+\s+(\w+)", line)
    if m:
        meths.add(m.group(1))
api = read(os.path.join(CAPI, "docs", "API.md"))
for m in re.finditer(r"[a-zA-Z]\w*:(\w+)\(", api):
    meths.add(m.group(1))
for m in sorted(meths):
    H.methods[m] = True

# ---- C stubs
stub = L.eval("function(name) return function() end end")
cnames = set()
for line in read(os.path.join(CAPI, "docs", "raw_globals.txt")).splitlines():
    m = re.match(r"\s+\d+:\s+0x[0-9A-Fa-f]+\s+(\w+)", line)
    if m:
        cnames.add(m.group(1))
# ClassicAPI documented names (headings only)
ns_funcs = set()
for m in re.finditer(r"^###+ (.*)$", api, flags=re.M):
    for code in re.findall(r"`([^`]+)`", m.group(1)):
        mm = re.match(r"([A-Za-z_][\w]*)\.([A-Za-z_]\w*)\s*\(", code)
        if mm and (mm.group(1).startswith("C_") or mm.group(1) in ("AuraUtil", "ItemUtil", "Enum", "Constants", "math", "string", "table", "coroutine", "MenuUtil")):
            ns_funcs.add((mm.group(1), mm.group(2)))
            continue
        mm = re.match(r"([A-Za-z_]\w*)\s*\(", code)
        if mm:
            cnames.add(mm.group(1))
        mm = re.match(r"(Enum|Constants)\.(\w+)$", code)
        if mm:
            ns_funcs.add((mm.group(1), "=" + mm.group(2)))
# also `C_X.Y` anywhere in backticks in api doc
for m in re.finditer(r"`(C_\w+)\.(\w+)", api):
    ns_funcs.add((m.group(1), m.group(2)))
for m in re.finditer(r"\b(Enum)\.(\w+)\.(\w+)", api):
    ns_funcs.add(("Enum", "=" + m.group(2)))

import json
PV = json.load(open(os.path.join(S, "provided.json")))
for n, src in PV["src"].items():
    if src in ("capiC", "stockC"):
        cnames.add(n)
import re as _re
_MP = _re.compile(r"^(Set|Get|Is|Has|Can|Clear|Enable|Disable|Register|Unregister|Create|Add|Remove|Play|Stop|Pause|Resume|Lock|Unlock|Start|Raise|Lower|Hook|Does|Reset|Insert|Scroll|Adjust|Apply|Copy|Desaturate|Toggle|Finish|Restart|Advance|Num)[A-Z]|^(Play|Stop|Pause|Finish|Restart|Raise|Lower|Click|Clear|Enable|Disable)$")
for n in PV["methods"]:
    if _MP.search(n):
        H.methods[n] = True
for tn, members in PV["tables"].items():
    if tn.startswith("C_"):
        for mname in members:
            ns_funcs.add((tn, mname))
permissive_enum = L.eval("function() return setmetatable({}, {__index=function(t,k) local v = 0 rawset(t,k,v) return v end}) end")
for n in sorted(cnames):
    if G[n] is None:
        G[n] = stub(n)
for nsn, fn in sorted(ns_funcs):
    if G[nsn] is None:
        G[nsn] = L.table()
    if fn.startswith("="):
        if G[nsn][fn[1:]] is None:
            G[nsn][fn[1:]] = permissive_enum()
    elif G[nsn][fn] is None:
        G[nsn][fn] = stub(nsn + "." + fn)

L.execute(read(os.path.join(T, "world.lua")).encode("utf-8").decode("latin-1"))
G["H_PLAYERCLASS"] = args.cls
L.execute("local c = H_PLAYERCLASS; local loc = c:sub(1,1)..c:sub(2):lower(); UnitClass = function() return loc, c, 1 end; UnitClassBase = function() return c, 1 end")

# ---- stock FrameXML
H.phase = "stock"
stock = toc_actions(os.path.join(TWUI, "FrameXML.toc"))
run_actions([("lua", os.path.join(TWUI, "GlobalStrings.lua"))], "FrameXML", None, False, "stock", TWUI)
# passive build: all xml nodes first, then lua
run_actions([a for a in stock if a[0] != "lua" and a[0] != "luatext"], "FrameXML", None, False, "stock", TWUI)
run_actions([a for a in stock if a[0] == "lua"], "FrameXML", None, False, "stock", TWUI)
stock_writes = set()
for a in stock:
    if a[0] == "lua":
        gr, gw, ms, fs, loc = analyze(read(a[1]))
        stock_writes.update(gw)
for n in sorted(stock_writes):
    if G[n] is None:
        G[n] = stub(n)
nstock = len(list(H.errors.keys()))

# ---- ClassicAPI embedded addon
H.phase = "capi"
capi = toc_actions(os.path.join(CAPI_ADDON, "!!!ClassicAPI.toc"))
run_actions(capi, "!!!ClassicAPI", L.table(), True, "capi", CAPI_ADDON)
capi_writes = set()
for a in capi:
    if a[0] == "lua":
        gr, gw, ms, fs, loc = analyze(read(a[1]))
        capi_writes.update(gw)
for n in sorted(capi_writes):
    if G[n] is None:
        G[n] = stub(n)
boot_errors = dict(H.errors.items())
if args.show_boot:
    for k, v in list(boot_errors.items())[:80]:
        print("[%s] %s" % (v["phase"], k))
print("boot: %d stock errs, %d total boot errs (ignored)" % (nstock, len(boot_errors)))
H.errors = L.table()
H.nerr = 0

# ---- GW2
H.phase = "gw"
ns = L.table()
acts = toc_actions(args.toc)
run_actions(acts, "GW2_UI", ns, True, "gw", ADDON)
nload = len(list(H.errors.keys()))
H.phase = "events"
H.fire("ADDON_LOADED", "GW2_UI")
H.fire("VARIABLES_LOADED")
H.fire("PLAYER_LOGIN")
H.runTimers(3)
H.fire("PLAYER_ENTERING_WORLD", True, False)
H.runTimers(3)
H.phase = "tick"
for i in range(args.ticks):
    H.tick(0.05)
    H.runTimers(2)

errs = sorted(H.errors.items(), key=lambda kv: kv[1]["order"])
print("GW2: %d distinct errors (%d during file load)" % (len(errs), nload))
shown = 0
for k, v in errs:
    if args.grep and not re.search(args.grep, k + v["tb"]):
        continue
    shown += 1
    if shown > args.max:
        break
    print("\n[%s x%d] %s" % (v["phase"], v["count"], k))
    tb = [l for l in str(v["tb"]).split("\n")[1:] if "wow.lua" not in l and "[C]" not in l and "harness" not in l and "traceback" not in l]
    for l in tb[: args.tb]:
        print("   ", l.strip())
if ns["VanillaLoadErrors"] is not None:
    le = sorted(ns["VanillaLoadErrors"].items())
    print("\nMODULES SKIPPED BY THE SAFE LOADER: %d" % len(le))
    for k, v in le:
        if not args.grep or re.search(args.grep, str(k) + str(v)):
            print("  %-30s %s" % (k, " | ".join(x.strip() for x in str(v).splitlines()[:args.tb + 3] if "wow.lua" not in x and "python" not in x and "tail call" not in x and "vanilla.lua" not in x and x.strip())[:330]))
mt = sorted(H.missingTemplates.items(), key=lambda kv: -kv[1])
if mt:
    print("\nMISSING TEMPLATES:", ", ".join("%s(%d)" % (k, v) for k, v in mt))
notes = sorted(H.log.items(), key=lambda kv: -kv[1])
if notes:
    print("\nNOTES:")
    for k, v in notes[:60]:
        print("  %s x%d" % (k, v))
