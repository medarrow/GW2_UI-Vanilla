# Part of the GW2 UI Vanilla (1.12.1 + ClassicAPI) port tooling. See Games/Vanilla/README.md.
import sys
from lupa import lua51
L = lua51.LuaRuntime(encoding="latin-1")
ls = L.eval("function(src, name) local f, e = loadstring(src, name) if f then return true end return e end")
bad = 0
for p in sys.argv[1:]:
    src = open(p, "rb").read()
    if src[:3] == b"\xef\xbb\xbf": src = src[3:]
    r = ls(src.decode("latin-1"), "@" + p)
    if r is not True:
        bad += 1; print("SYNTAX", r)
print("checked", len(sys.argv) - 1, "files,", bad, "with syntax errors")
