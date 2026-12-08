"""Turn a Style D ChatGPT sheet (one character, one animation; 4 rows = S, W, N, E;
columns = frames; flat magenta background) into the game's 96x96 sheet:
rows S, SW, W, NW, N, NE, E, SE (diagonals left empty), columns = frames, feet on (48, 80).

usage: python tools/pack_styleD.py <sheet.png> <out.png> [--height 62] [--legacy64 <out64.png>]
--legacy64 also writes the current game's 64x64 layout (8 facing columns x frame rows; diagonals
copy the nearest side view) so it can be used before the Style D animation code lands.
All figures share one scale (tallest figure -> height), nearest-neighbour only.
"""
import sys
import numpy as np
from PIL import Image

sys.path.insert(0, __file__.rsplit("/", 1)[0])
from slice_sheet import key, bands  # noqa: E402


def figures(path):
    rgb = np.asarray(Image.open(path).convert("RGB"))
    keep = key(rgb)
    rgba = np.dstack([rgb, (keep * 255).astype(np.uint8)])
    rows = []
    for y0, y1 in bands(keep.any(1), gap=6):
        if y1 - y0 < 20:
            continue
        cols = [c for c in bands(keep[y0:y1].any(0), gap=6) if c[1] - c[0] >= 10]
        row = []
        for x0, x1 in cols:
            im = Image.fromarray(rgba[y0:y1, x0:x1].copy(), "RGBA")
            row.append(im.crop(im.getbbox()))
        rows.append(row)
    return rows


def place(im, scale, cell, foot_y):
    w, h = max(1, round(im.width * scale)), max(1, round(im.height * scale))
    im = im.resize((w, h), Image.NEAREST)
    a = np.array(im); a[..., 3] = np.where(a[..., 3] > 127, 255, 0)
    im = Image.fromarray(a, "RGBA")
    c = Image.new("RGBA", (cell, cell))
    c.alpha_composite(im, ((cell - w) // 2, foot_y - h))
    return c


def main():
    a = sys.argv[1:]
    height, legacy = 62, None
    if "--height" in a:
        k = a.index("--height"); height = int(a[k + 1]); del a[k:k + 2]
    if "--legacy64" in a:
        k = a.index("--legacy64"); legacy = a[k + 1]; del a[k:k + 2]
    rows = figures(a[0])
    if len(rows) != 4:
        raise SystemExit(f"expected 4 rows (S, W, N, E), found {len(rows)}")
    frames = len(rows[0])
    tallest = max(im.height for r in rows for im in r)
    scale = height / tallest
    S, W, N, E = rows
    out = Image.new("RGBA", (96 * frames, 96 * 8))
    for row_i, src in [(0, S), (2, W), (4, N), (6, E)]:
        for f, im in enumerate(src[:frames]):
            out.paste(place(im, scale, 96, 80), (f * 96, row_i * 96))
    out.save(a[1]); print("wrote", a[1], out.size, "frames", frames, "scale", round(scale, 3))
    if legacy:
        s64 = min(scale, 60 / tallest)
        leg = Image.new("RGBA", (64 * 8, 64 * frames))
        for col, src in enumerate([S, W, W, W, N, E, E, E]):
            for f, im in enumerate(src[:frames]):
                leg.paste(place(im, s64, 64, 63), (col * 64, f * 64))
        leg.save(legacy); print("wrote", legacy, leg.size)


if __name__ == "__main__":
    main()
