#!/usr/bin/env python3
"""Convert GW2 UI's PNG/JPG art to uncompressed TGA for the Vanilla 1.12.1 (ClassicAPI) flavor.

The 1.12 client only decodes BLP and *uncompressed* TGA, and only power-of-two textures up to 1024px.
This writes <name>.tga next to every <name>.png / <name>.jpg below Textures/ so that the extension-less
path the Vanilla flavor asks for (see Games/Vanilla/Compat/textures.lua) resolves to it.

    python tools/vanilla_textures.py            convert everything that is missing or out of date
    python tools/vanilla_textures.py --force    reconvert everything
    python tools/vanilla_textures.py --clean    remove every TGA this script generated
    python tools/vanilla_textures.py --check    only report what would be done

Requires Pillow (pip install pillow). Generated files are listed in Textures/.vanilla-generated.txt.
"""
import argparse
import os
import re
import sys

try:
    from PIL import Image
except ImportError:
    sys.exit("Pillow is required: pip install pillow")

ROOT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "Textures")
MANIFEST = os.path.join(ROOT, ".vanilla-generated.txt")
MAX_SIZE = 1024


def pot(n):
    """nearest power of two, at most MAX_SIZE"""
    p = 1
    while p * 2 <= n:
        p *= 2
    if n - p > p * 2 - n:
        p *= 2
    return max(1, min(p, MAX_SIZE))


def is_uncompressed_tga(path):
    try:
        with open(path, "rb") as f:
            header = f.read(18)
        return len(header) == 18 and header[2] in (2, 3)
    except OSError:
        return False


def convert(src, dst):
    im = Image.open(src)
    has_alpha = im.mode in ("RGBA", "LA", "PA") or (im.mode == "P" and "transparency" in im.info)
    im = im.convert("RGBA" if has_alpha else "RGB")
    w, h = im.size
    nw, nh = pot(w), pot(h)
    if (nw, nh) != (w, h):
        im = im.resize((nw, nh), Image.LANCZOS)
    if is_mask(dst) and im.mode == "RGBA":
        # ClassicAPI multiplies the masked texture by the mask's colour as well as its alpha (seen in game with
        # /gwv tex): the modern masks are black with an alpha shape and would turn everything they clip black.
        r, g, b, a = im.split()
        if max(r.getextrema()[1], g.getextrema()[1], b.getextrema()[1]) == 0:
            white = Image.new("L", im.size, 255)
            im = Image.merge("RGBA", (white, white, white, a))
    if is_ramp_mask(dst) and im.mode == "RGBA":
        # the status bar ramps: modern clients draw them CLAMPTOWHITE plus a transparent overflow mask right of
        # the edge; ClassicAPI only clamps (a mask repeats its edge pixels outside its rectangle) and the bars use
        # the ramp alone there. A transparent last column hides the fill right of the edge on every row.
        r, g, b, a = im.split()
        a.paste(0, (im.size[0] - 1, 0, im.size[0], im.size[1]))
        im = Image.merge("RGBA", (r, g, b, a))
    im.save(dst, format="TGA", compression=None)
    return (w, h), (nw, nh)


def is_ramp_mask(path):
    return "barmask" + os.sep + "ramp" in os.path.relpath(path, ROOT).lower()


def ramp_edge_missing(path):
    """a converted bar ramp whose last column still has opaque pixels"""
    try:
        im = Image.open(path)
        if im.mode != "RGBA":
            return False
        a = im.getchannel("A")
        x = im.size[0] - 1
        return any(a.getpixel((x, y)) for y in range(im.size[1]))
    except OSError:
        return False


ADDON = os.path.dirname(ROOT)
# paths the code builds at run time, so they cannot be found by scanning for literals
DYNAMIC_REFS = ["talents/art/legacy/%d" % i for i in range(1, 13)]


def missing_texture_refs():
    """Textures/... paths (without extension) referenced by the Lua/XML code that have no image file"""
    pat = re.compile(r'Interface[\\/]+AddOns[\\/]+GW2_UI[\\/]+(textures[\\/][^"\'\]\n:|%]+)', re.I)
    refs = set(DYNAMIC_REFS)
    for d, _, files in os.walk(ADDON):
        if os.sep + "tools" in d or os.sep + "." in d:
            continue
        for f in files:
            if not f.endswith((".lua", ".xml")):
                continue
            with open(os.path.join(d, f), encoding="utf-8", errors="replace") as fh:
                for m in pat.finditer(fh.read()):
                    rel = re.sub(r"[\\/]+", "/", m.group(1)).strip("/")
                    base, ext = os.path.splitext(rel)
                    if ext.lower() not in (".png", ".jpg", ".tga", ".blp", ""):
                        continue
                    if base.endswith(("_", "/", "-")):
                        continue
                    refs.add(base[len("textures/"):])
    out = []
    for rel in sorted(refs):
        full = os.path.join(ROOT, rel.replace("/", os.sep))
        if os.path.isdir(full):
            continue
        if not any(os.path.exists(full + e) for e in (".png", ".jpg", ".tga", ".blp", ".PNG", ".TGA")):
            out.append(rel.replace("/", os.sep))
    return out


# textures the code uses as masks although their name does not say so (found by scanning for <MaskTexture file=
# and mask:SetTexture); a black one turns everything it clips black on ClassicAPI
MASKS_BY_USE = {"talents/passive_border.tga"}


def is_mask(path):
    rel = os.path.relpath(path, ROOT).lower()
    return "mask" in rel or rel.replace(os.sep, "/") in MASKS_BY_USE


def black_mask(path):
    """a converted mask that still has the black colour of the original"""
    try:
        im = Image.open(path)
        if im.mode != "RGBA":
            return False
        r, g, b, _ = im.split()
        return max(r.getextrema()[1], g.getextrema()[1], b.getextrema()[1]) == 0
    except OSError:
        return False


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--force", action="store_true")
    ap.add_argument("--clean", action="store_true")
    ap.add_argument("--check", action="store_true")
    args = ap.parse_args()

    generated = set()
    if os.path.exists(MANIFEST):
        with open(MANIFEST, encoding="utf-8") as f:
            generated = {line.strip() for line in f if line.strip()}

    if args.clean:
        removed = 0
        for rel in sorted(generated):
            p = os.path.join(ROOT, rel)
            if os.path.exists(p):
                os.remove(p)
                removed += 1
        if os.path.exists(MANIFEST):
            os.remove(MANIFEST)
        print("removed %d generated TGA files" % removed)
        return

    done = skipped = kept = resized = 0
    total_bytes = 0
    for d, _, files in os.walk(ROOT):
        names = {f.lower() for f in files}
        for f in sorted(files):
            base, ext = os.path.splitext(f)
            if ext.lower() not in (".png", ".jpg", ".jpeg"):
                continue
            src = os.path.join(d, f)
            dst = os.path.join(d, base + ".tga")
            rel = os.path.relpath(dst, ROOT).replace(os.sep, "/")
            # a PNG and a JPG with the same base name: the PNG wins
            if ext.lower() != ".png" and (base.lower() + ".png") in names:
                continue
            exists = os.path.exists(dst)
            if exists and rel not in generated:
                # hand-made TGA shipped with the addon: keep it when the client can read it
                if is_uncompressed_tga(dst) and not args.force:
                    kept += 1
                    continue
            if exists and not args.force and rel in generated and os.path.getmtime(dst) >= os.path.getmtime(src) \
                    and not (is_mask(dst) and black_mask(dst)) \
                    and not (is_ramp_mask(dst) and ramp_edge_missing(dst)):
                skipped += 1
                total_bytes += os.path.getsize(dst)
                continue
            if args.check:
                done += 1
                continue
            before, after = convert(src, dst)
            if before != after:
                resized += 1
                print("resized %s %dx%d -> %dx%d" % (rel, before[0], before[1], after[0], after[1]))
            generated.add(rel)
            done += 1
            total_bytes += os.path.getsize(dst)

    # TGAs shipped without a PNG/JPG twin: the 1.12 client cannot read RLE-compressed ones, re-save them
    # uncompressed in place (same pixels, readable by every client)
    rle = 0
    for d, _, files in os.walk(ROOT):
        for f in sorted(files):
            if not f.lower().endswith(".tga"):
                continue
            p = os.path.join(d, f)
            rel = os.path.relpath(p, ROOT).replace(os.sep, "/")
            if rel in generated or is_uncompressed_tga(p):
                continue
            rle += 1
            if not args.check:
                im = Image.open(p)
                im.load()
                im = im.convert("RGBA" if im.mode in ("RGBA", "LA", "P") else "RGB")
                im.save(p, format="TGA", compression=None)
    print("%s %d RLE-compressed shipped TGA files as uncompressed" % ("would re-save" if args.check else "re-saved", rle))

    # textures the code refers to that the addon does not ship: modern clients draw nothing, 1.12 draws solid
    # green. A transparent 8x8 placeholder makes 1.12 draw nothing as well.
    placeholders = 0
    for rel in missing_texture_refs():
        dst = os.path.join(ROOT, rel + ".tga")
        relp = os.path.relpath(dst, ROOT).replace(os.sep, "/")
        if os.path.exists(dst):
            continue
        placeholders += 1
        if not args.check:
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            Image.new("RGBA", (8, 8), (0, 0, 0, 0)).save(dst, format="TGA", compression=None)
            generated.add(relp)
    print("%s %d transparent placeholders for missing textures" % ("would write" if args.check else "wrote", placeholders))

    if not args.check:
        with open(MANIFEST, "w", encoding="utf-8", newline="\n") as f:
            f.write("\n".join(sorted(generated)) + "\n")
    print("%s %d, up to date %d, existing hand-made TGA kept %d, resized %d, generated size %.0f MB" % (
        "would convert" if args.check else "converted", done, skipped, kept, resized, total_bytes / 2 ** 20))


if __name__ == "__main__":
    main()
