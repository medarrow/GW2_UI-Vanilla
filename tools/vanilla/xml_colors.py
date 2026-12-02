"""Generates Games/Vanilla/Compat/xmlcolors.lua from the XML files the Vanilla TOC loads.

Modern clients read a <Color> inside a <Texture file="..."> as the texture's vertex colour. 1.12 (and
ClassicAPI, which only tints atlas textures this way) ignores it, so those textures draw untinted: the black
health globe background and the dark talent rank labels came out white. This script collects every such
texture with the path the Lua code would use to reach it (parentKeys, or $parent names) per template and per
named frame; Compat/xmlcolors.lua applies them after the frames are created.

    python tools/vanilla/xml_colors.py
"""
import os
import re
import xml.etree.ElementTree as ET

ADDON = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
TOC = os.path.join(ADDON, "GW2_UI_ClassicAPI.toc")
OUT = os.path.join(ADDON, "Games", "Vanilla", "Compat", "xmlcolors.lua")

# elements that are frames (can hold <Layers> and <Frames>)
FRAME_TAGS = {
    "Frame", "Button", "CheckButton", "StatusBar", "Slider", "EditBox", "ScrollFrame", "MessageFrame",
    "ScrollingMessageFrame", "Model", "PlayerModel", "DressUpModel", "Cooldown", "GameTooltip", "SimpleHTML",
    "ColorSelect", "MovieFrame", "Minimap", "TabardModel", "CinematicModel", "ModelScene", "EventFrame",
    "DropdownButton", "ItemButton", "UnitButton", "ContainedAlertFrame", "Line",
}


def local(tag):
    return tag.split("}", 1)[-1]


def toc_xml_files():
    files = []
    with open(TOC, encoding="utf-8", errors="replace") as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            if line.lower().endswith(".xml"):
                files.append(os.path.join(ADDON, line.replace("\\", os.sep)))
    seen, ordered = set(), []

    def visit(path):
        path = os.path.normpath(path)
        if path in seen or not os.path.exists(path):
            return
        seen.add(path)
        ordered.append(path)
        try:
            root = ET.parse(path).getroot()
        except ET.ParseError as e:
            print("cannot parse", os.path.relpath(path, ADDON), e)
            return
        for el in root.iter():
            if local(el.tag) == "Include" and el.get("file"):
                visit(os.path.join(os.path.dirname(path), el.get("file").replace("\\", os.sep)))

    for f in files:
        visit(f)
    return ordered


def color_of(tex):
    for child in tex:
        if local(child.tag) == "Color":
            if child.get("color"):
                return None  # a named global colour: rare, left alone
            def num(k, d):
                v = child.get(k)
                return float(v) if v is not None else d
            return (num("r", 1.0), num("g", 1.0), num("b", 1.0), num("a", 1.0))
    return None


def key_of(el):
    """how the parent reaches this element: its parentKey, or its $parent name"""
    if el.get("parentKey"):
        return el.get("parentKey")
    name = el.get("name")
    if name and name.startswith("$parent"):
        return name  # resolved at run time against the parent's name
    return None


templates = {}     # name -> element
named_frames = []  # non-virtual frames with a global name
anonymous = 0


def collect(el, prefix, out, stack):
    """entries [(path, color)] of a frame element, its inherited templates and its children"""
    global anonymous
    for inherit in (el.get("inherits") or "").split(","):
        inherit = inherit.strip()
        if inherit and inherit in templates and inherit not in stack:
            collect(templates[inherit], prefix, out, stack | {inherit})
    for child in el:
        tag = local(child.tag)
        if tag == "Layers":
            for layer in child:
                for tex in layer:
                    if local(tex.tag) != "Texture" or not tex.get("file"):
                        continue
                    color = color_of(tex)
                    if not color or color == (1.0, 1.0, 1.0, 1.0):
                        continue
                    key = key_of(tex)
                    if key:
                        out.append((prefix + [key], color))
                    elif tex.get("name"):
                        out.append(([":" + tex.get("name")], color))  # a global name
                    else:
                        anonymous += 1
        elif tag == "Frames":
            for sub in child:
                if local(sub.tag) not in FRAME_TAGS:
                    continue
                key = key_of(sub)
                if key:
                    collect(sub, prefix + [key], out, stack)
                elif sub.get("name"):
                    collect(sub, [":" + sub.get("name")], out, stack)
    return out


def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def main():
    files = toc_xml_files()
    roots = []
    for path in files:
        try:
            roots.append(ET.parse(path).getroot())
        except ET.ParseError:
            continue
    for root in roots:
        for el in root:
            if local(el.tag) in FRAME_TAGS and el.get("name"):
                if el.get("virtual") == "true":
                    templates[el.get("name")] = el
                else:
                    named_frames.append(el)

    lines = [
        "-- generated by tools/vanilla/xml_colors.py from the XML files of GW2_UI_ClassicAPI.toc, do not edit",
        "-- path entries: parentKeys from the frame, \"$parentX\" for a name below the parent, \":Name\" for a global",
        "local GW = select(2, ...)",
        "GW.VanillaXmlColors = { templates = {",
    ]
    count = 0
    for name in sorted(templates):
        entries = collect(templates[name], [], [], {name})
        if not entries:
            continue
        count += len(entries)
        body = ", ".join("{%s, %g, %g, %g, %g}" % ("{" + ", ".join(lua_str(p) for p in path) + "}", *c) for path, c in entries)
        lines.append("    [%s] = {%s}," % (lua_str(name), body))
    lines.append("}, frames = {")
    for el in named_frames:
        entries = collect(el, [], [], set())
        if not entries:
            continue
        count += len(entries)
        body = ", ".join("{%s, %g, %g, %g, %g}" % ("{" + ", ".join(lua_str(p) for p in path) + "}", *c) for path, c in entries)
        lines.append("    [%s] = {%s}," % (lua_str(el.get("name")), body))
    lines.append("} }")
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    print("%d XML files, %d coloured textures written, %d anonymous ones skipped -> %s"
          % (len(files), count, anonymous, os.path.relpath(OUT, ADDON)))


if __name__ == "__main__":
    main()
