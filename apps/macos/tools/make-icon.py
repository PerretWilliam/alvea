"""Renders Alvéa's icon (Ruche app icon family, pixel version): a honey squircle holding three pillars of comb
cells, the kanban columns. To do: closed wax cells. Doing: open cells with a bee (an agent) at work in each.
Done: a cell full of honey, then empty slots.

Usage, from apps/macos:  python3 tools/make-icon.py   -> Icon.icns and ../../docs/icon.png
Needs rsvg-convert (brew install librsvg) and iconutil (macOS). Stdlib only.
Pixel art on a grid (plate 55 x 55 cells): edit the grids and positions below, never the PNGs.
"""
import shutil, subprocess, tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
APP = HERE.parent
COL = {                                   # ruche-theme tokens.json (mascot palette, brand.iconGradient, brand wood)
    "C": "#FFFFFF", "c": "#FFF7E6", "e": "#FFEDCC", "w": "#C9A46A",          # wax: rim light, fill, lower half, edge
    "H": "#FFB52E", "h": "#E07A12", "Y": "#FFE08A", "B": "#3D2410",          # honey body, shade, highlight, stripe
    "K": "#2A1A0B", "P": "#FF8F5A", "g": "#8A4A05", "d": "#C77A1C",          # eye, blush, glyph, wood
}
GRAD = ["#FFC742", "#FCB43A", "#F8A031", "#F48C28", "#F07B1F", "#EB6E17"]  # iconGradient in pixel steps
BEE = [                                   # the Ruche logo bee at 11 x 11, seen from the front
    ".h.......h.",
    "..h.....h..",
    "ww..HHH..ww",
    "wcwHHHHHwcw",
    "wccHKHKHccw",
    ".wwHHHHHww.",
    "..HPHHHPH..",
    "..BBBBBBB..",
    "..HHHHHHh..",
    "...BBBBB...",
    "....hhh....",
]
# Pixel comb texture tile (16 x 20), the one from ruche-theme/brand/identity.
_OUT = [{7, 8, 9}, {5, 6, 10, 11}, {3, 4, 12, 13}, {1, 2, 14, 15}]
COMB = {(x, i) for i, xs in enumerate(_OUT) for x in xs} | {(x, 13 - i) for i, xs in enumerate(_OUT) for x in xs}
COMB |= {(0, y) for y in range(4, 10)} | {(8, y) for y in range(14, 20)}


# Apple's macOS icon grid: the shape is 824 x 824 at (100, 100) on 1024, corner radius ~185. The plate must match it
# exactly, or macOS 26 puts the icon in a grey frame. So the plate is the pixel grid clipped by that smooth shape.
SQ0, SQS = 7, 55                          # plate cells: 55 x 55 from (7, 7)
K = 824 / SQS                             # output px per grid cell at 1024
VIEW = f"{SQ0 - 100 / K:.4f} {SQ0 - 100 / K:.4f} {1024 / K:.4f} {1024 / K:.4f}"
PLATE = {(SQ0 + x, SQ0 + y) for x in range(SQS) for y in range(SQS)}


def flat_hex(w, h):
    """Flat-top pixel hexagon, w x h (transpose of a pointy-top one with 2:1 sides)."""
    out = set()
    for x in range(w):
        s = min(2 * min(x, w - 1 - x) + 1, h // 2)
        out |= {(x, y) for y in range(h // 2 - s, h // 2 + s + 1)}
    return out


def runs(cells):
    d, rows = [], {}
    for x, y in cells:
        rows.setdefault(y, []).append(x)
    for y, xs in sorted(rows.items()):
        xs.sort()
        start = prev = xs[0]
        for x in xs[1:] + [None]:
            if x != prev + 1:
                d.append(f"M{start} {y}h{prev - start + 1}v1h-{prev - start + 1}z")
                start = x
            prev = x
    return "".join(d)


def inside(cells):
    return {p for p in cells if all((p[0] + a, p[1] + b) in cells for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)))}


def draw():
    px, shadow = {}, set()

    def put(cells, k, cast=True):
        for p in cells:
            px[p] = k
        if cast:
            shadow.update((x, y + 1) for x, y in cells)

    def wax(cells):
        top, bot = min(y for _, y in cells), max(y for _, y in cells)
        for x, y in cells:
            k = "c" if y <= (top + bot) / 2 else "e"
            if (x, y - 1) not in cells:
                k = "C"
            if (x, y + 1) not in cells or (x + 1, y) not in cells:
                k = "w"
            put({(x, y)}, k)

    def honey(cells):
        for x, y in cells:
            k = "H"
            if (x, y - 1) not in cells and ((x - 1, y) not in cells or (x - 1, y - 1) not in cells):
                k = "Y"
            if (x, y + 1) not in cells or (x + 1, y) not in cells:
                k = "h"
            put({(x, y)}, k)

    # Three pillars: 15 x 13 cells, columns nested by half a cell, 1 px gaps; the block is 41 x 48, centred.
    cw, ch, pitch_x, pitch_y, x0, y0 = 15, 13, 13, 14, 14, 10
    for i, kinds in enumerate(("www", "bbg", "hgg")):          # w wax, b bee at work, h honey, g empty slot
        for j, k in enumerate(kinds):
            x, y = x0 + i * pitch_x, y0 + j * pitch_y + (i % 2) * 7
            cell = {(x + a, y + b) for a, b in flat_hex(cw, ch)}
            if k == "w":
                wax(cell)
            elif k == "h":
                honey(cell)
            elif k == "b":
                wax(cell)
                put(inside(cell), "g", cast=False)
                for b, row in enumerate(BEE):
                    for a, v in enumerate(row):
                        if v != ".":
                            px[(x + 2 + a, y + 1 + b)] = v
            else:
                put(cell, "d", cast=False)
                put(inside(cell), "h", cast=False)
    return px, shadow


def svg(size):
    top = SQ0
    bg = "".join(f'<path fill="{c}" d="{runs([p for p in PLATE if GRAD[min(5, (p[1] - top) * 6 // SQS)] == c])}"/>' for c in GRAD)
    tex = f'<path fill="#8C3800" fill-opacity="0.09" d="{runs({p for p in PLATE if (p[0] % 16, p[1] % 20) in COMB})}"/>'
    px, shadow = draw()
    sh = f'<path fill="#732900" fill-opacity="0.32" d="{runs((shadow - set(px)) & PLATE)}"/>'
    body = "".join(f'<path fill="{COL[k]}" d="{runs([p for p, v in px.items() if v == k])}"/>' for k in sorted(set(px.values())))
    clip = f'<clipPath id="sq"><rect x="{SQ0}" y="{SQ0}" width="{SQS}" height="{SQS}" rx="{SQS * 185 / 824:.3f}"/></clipPath>'
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{VIEW}" width="{size}" height="{size}" '
            f'shape-rendering="crispEdges"><defs>{clip}</defs><g clip-path="url(#sq)">{bg}{tex}{sh}{body}</g></svg>')


def png(size, dest, tmp):
    src = Path(tmp) / "icon.svg"
    src.write_text(svg(size))
    subprocess.run(["rsvg-convert", "-w", str(size), "-h", str(size), "-o", str(dest), str(src)], check=True)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as tmp:
        iconset = Path(tmp) / "Icon.iconset"
        iconset.mkdir()
        for base in (16, 32, 128, 256, 512):
            png(base, iconset / f"icon_{base}x{base}.png", tmp)
            png(base * 2, iconset / f"icon_{base}x{base}@2x.png", tmp)
        subprocess.run(["iconutil", "-c", "icns", str(iconset), "-o", str(APP / "Icon.icns")], check=True)
        shutil.copy(iconset / "icon_256x256@2x.png", APP.parents[1] / "docs" / "icon.png")
    print("Icon.icns, docs/icon.png")
