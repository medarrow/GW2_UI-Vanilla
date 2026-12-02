# Part of the GW2 UI Vanilla (1.12.1 + ClassicAPI) port tooling. See Games/Vanilla/README.md.
"""Diff GW2_UI's vanilla load path against provided.json. Usage: scan2.py <toc> <mode> [filter]
modes: globals | members | methods | templates | strings | summary"""
import os, re, sys, json, collections
T = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, T)
from scan import S
from scan import read, analyze, strip, toc_files, ADDON

P = json.load(open(os.path.join(S, "provided.json")))
G = set(P["globals"]); TB = {k: set(v) for k, v in P["tables"].items()}; EN = P["enums"]
M = set(P["methods"]); TP = set(P["templates"])

toc = sys.argv[1]
mode = sys.argv[2] if len(sys.argv) > 2 else "summary"
flt = sys.argv[3] if len(sys.argv) > 3 else None
files = toc_files(toc)
luas = [p for p, k in files if k == "lua"]
xmls = [p for p, k in files if k == "xml"]
for p, k in files:
    if k == "MISSING":
        print("MISSING FILE", os.path.relpath(p, ADDON))

own_g, own_m, own_tp, own_tb = set(), set(), set(), collections.defaultdict(set)
data = {}
for p in luas:
    src = read(p)
    s = strip(src)
    gr, gw, ms, fs, loc = analyze(src)
    data[p] = (s, gr, ms, loc)
    own_g.update(gw)
    for m in re.finditer(r"function\s+[\w.]+[:.](\w+)\s*\(", s):
        own_m.add(m.group(1))
    for m in re.finditer(r"\.(\w+)\s*=", s):
        own_m.add(m.group(1))
    for m in re.finditer(r"[{,]\s*(\w+)\s*=", s):
        own_m.add(m.group(1))
    for m in re.finditer(r"^\s*(\w+)\.(\w+)\s*=", s, flags=re.M):
        own_tb[m.group(1)].add(m.group(2))
    for m in re.finditer(r"function\s+(\w+)[.:](\w+)", s):
        own_tb[m.group(1)].add(m.group(2))
xml_inherits = collections.defaultdict(list)
for p in xmls:
    src = re.sub(r"<!--.*?-->", "", read(p), flags=re.S)
    for m in re.finditer(r"<(\w+)\b([^>]*)>", src):
        attrs = m.group(2)
        nm = re.search(r"\bname\s*=\s*\"([^\"]+)\"", attrs)
        if nm:
            if re.search(r"virtual\s*=\s*\"true\"", attrs):
                own_tp.add(nm.group(1))
            if "$" not in nm.group(1):
                own_g.add(nm.group(1))
        inh = re.search(r"\binherits\s*=\s*\"([^\"]+)\"", attrs)
        if inh:
            for t in re.split(r"[,\s]+", inh.group(1).strip()):
                if t:
                    xml_inherits[t].append(os.path.relpath(p, ADDON))
        mx = re.search(r"\bmixin\s*=\s*\"([^\"]+)\"", attrs)
    for m in re.finditer(r"parentKey\s*=\s*\"([^\"]+)\"", src):
        own_m.add(m.group(1))


def guarded(s, name):
    n = re.escape(name)
    return bool(re.search(r"(?:\bnot\s+|\bif\s+|\belseif\s+|\band\s+|\bor\s+|\(\s*)" + n + r"\s*(?:\bthen\b|\band\b|\bor\b|\)|~=\s*nil|==\s*nil)", s)
                or re.search(n + r"\s+and\s+" + n + r"\b", s) or re.search(r"_G\." + n + r"\b|_G\[\"" + n, s))


res = collections.defaultdict(list)
if mode in ("globals", "strings", "summary"):
    for p, (s, gr, ms, loc) in data.items():
        for name, ln in gr.items():
            if name in G or name in own_g or name in TB:
                continue
            isstr = re.match(r"^[A-Z0-9_]+$", name) is not None
            g = guarded(s, name)
            res[("strings" if isstr else "globals", name)].append((os.path.relpath(p, ADDON), ln, g))
if mode in ("members", "summary"):
    for p, (s, gr, ms, loc) in data.items():
        for m in re.finditer(r"(?<![\w.:])(C_\w+|Enum|Constants|AuraUtil|MenuUtil|Settings|ItemUtil|TableUtil|FrameUtil|ScrollUtil|EventUtil|ColorManager|PixelUtil|ItemLocation|TooltipUtil|MathUtil|AnchorUtil|TimerunningUtil|QuestUtil|EventRegistry|C_Timer|SOUNDKIT|Mixin)\.(\w+)(?:\.(\w+))?", s):
            ns, mem, sub = m.group(1), m.group(2), m.group(3)
            if ns in loc:
                continue
            ln = s.count("\n", 0, m.start()) + 1
            if ns == "Enum":
                if mem not in EN and mem not in own_tb["Enum"]:
                    res[("members", "Enum." + mem)].append((os.path.relpath(p, ADDON), ln, guarded(s, "Enum." + mem)))
                elif sub and EN.get(mem) and sub not in EN[mem] and sub not in TB.get(mem, ()):
                    res[("members", "Enum.%s.%s" % (mem, sub))].append((os.path.relpath(p, ADDON), ln, False))
                continue
            if ns not in TB and ns not in G:
                key = ns
                res[("members", ns + ".*")].append((os.path.relpath(p, ADDON), ln, guarded(s, ns)))
                continue
            if mem not in TB.get(ns, ()) and mem not in own_tb.get(ns, ()):
                full = ns + "." + mem
                res[("members", full)].append((os.path.relpath(p, ADDON), ln, guarded(s, full)))
if mode in ("methods", "summary"):
    for p, (s, gr, ms, loc) in data.items():
        for name, ln in ms.items():
            if name in M or name in own_m:
                continue
            res[("methods", name)].append((os.path.relpath(p, ADDON), ln, bool(re.search(r"\.%s\s*(?:then|and|or|\)|~=)" % re.escape(name), s))))
if mode in ("templates", "summary"):
    for t, where in xml_inherits.items():
        if t not in TP and t not in own_tp:
            for w in where:
                res[("templates", t)].append((w, 0, False))
    for p, (s0, gr, ms, loc) in data.items():
        src = read(p)
        for m in re.finditer(r"CreateFrame\(\s*\"\w+\"\s*,[^,()]*(?:\([^()]*\))?[^,()]*,[^,()]*(?:\([^()]*\))?[^,()]*,\s*\"([^\"]+)\"", src):
            for t in re.split(r"[,\s]+", m.group(1).strip()):
                if t and t not in TP and t not in own_tp:
                    res[("templates", t)].append((os.path.relpath(p, ADDON), src.count("\n", 0, m.start()) + 1, False))
        for m in re.finditer(r"Create(?:FontString|Texture)\([^()]*,\s*\"(\w+)\"\s*\)", src):
            t = m.group(1)
            if t not in G and t not in own_g and t not in TP and t not in own_tp and not t.isupper():
                res[("fontobj", t)].append((os.path.relpath(p, ADDON), src.count("\n", 0, m.start()) + 1, False))

if mode == "summary":
    c = collections.Counter()
    cu = collections.Counter()
    for (kind, name), locs in res.items():
        c[kind] += 1
        if any(not g for _, _, g in locs):
            cu[kind] += 1
    for k in c:
        print("%-10s %5d names, %5d with unguarded use" % (k, c[k], cu[k]))
    sys.exit()

items = [(k, v) for k, v in res.items() if k[0] == mode or (mode == "templates" and k[0] == "fontobj")]
items.sort(key=lambda kv: (-len(kv[1]), kv[0][1]))
for (kind, name), locs in items:
    ung = [l for l in locs if not l[2]]
    if flt == "unguarded" and not ung:
        continue
    if flt and flt not in ("unguarded",) and not any(flt.lower() in l[0].lower() for l in locs):
        continue
    show = ung[:3] if ung else locs[:2]
    print("%s %-42s %3d/%-3d %s" % ("!" if ung else " ", name, len(ung), len(locs), "  ".join("%s:%d" % (a, b) for a, b, _ in show)))
print("TOTAL", len(items))
