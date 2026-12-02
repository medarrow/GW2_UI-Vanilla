# Part of the GW2 UI Vanilla (1.12.1 + ClassicAPI) port tooling. See Games/Vanilla/README.md.
"""Classify missing globals by how they are used across the vanilla load path.
Output: classify.json {name: {kind, guardedAnywhere, files:[...], n}}"""
import os, re, sys, json, collections
T = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, T)
from scan import S
from scan import read, analyze, strip, toc_files, ADDON

P = json.load(open(os.path.join(S, "provided.json")))
G = set(P["globals"]); TB = {k: set(v) for k, v in P["tables"].items()}
toc = sys.argv[1]
files = toc_files(toc)
luas = [p for p, k in files if k == "lua"]
xmls = [p for p, k in files if k == "xml"]
own_g = set()
data = {}
for p in luas:
    src = read(p)
    gr, gw, ms, fs, loc = analyze(src)
    data[p] = (strip(src), gr, loc)
    own_g.update(gw)
for p in xmls:
    src = re.sub(r"<!--.*?-->", "", read(p), flags=re.S)
    for m in re.finditer(r"\bname\s*=\s*\"([^\"$]+)\"", src):
        own_g.add(m.group(1))

out = {}
for p, (s, gr, loc) in data.items():
    rel = os.path.relpath(p, ADDON)
    for name in gr:
        if name in G or name in own_g or name in TB:
            continue
        n = re.escape(name)
        e = out.setdefault(name, {"call": 0, "index": 0, "method": 0, "bare": 0, "guard": 0, "files": []})
        e["files"].append(rel)
        for m in re.finditer(r"(?<![\w.:])" + n + r"\b\s*(.?)", s):
            c = m.group(1)
            if c == "(":
                e["call"] += 1
            elif c == ".":
                e["index"] += 1
            elif c == ":":
                e["method"] += 1
            elif c == "[":
                e["index"] += 1
            else:
                e["bare"] += 1
        if (re.search(r"(?:\bnot\s+|\bif\s+|\belseif\s+|\band\s+|\bor\s+|\(\s*)" + n + r"\s*(?:\bthen\b|\band\b|\bor\b|\)|~=\s*nil|==\s*nil)", s)
                or re.search(r"_G\." + n + r"\b|_G\[\"" + n, s)):
            e["guard"] += 1
json.dump(out, open(os.path.join(S, "classify.json"), "w"), indent=0)
kinds = collections.Counter()
for name, e in out.items():
    isstr = re.match(r"^[A-Z0-9_]+$", name) is not None
    k = "string" if isstr else ("func" if e["call"] and not e["index"] and not e["method"] else ("object" if e["index"] or e["method"] else "bare"))
    e["kind"] = k
    kinds[(k, "guarded" if e["guard"] else "unguarded")] += 1
json.dump(out, open(os.path.join(S, "classify.json"), "w"), indent=0)
for k, v in sorted(kinds.items()):
    print(k, v)
if len(sys.argv) > 2:
    want = sys.argv[2]
    g = sys.argv[3] if len(sys.argv) > 3 else "unguarded"
    names = sorted(n for n, e in out.items() if e["kind"] == want and (bool(e["guard"]) == (g == "guarded")))
    print(" ".join(names))
