"""Cut a ChatGPT character sheet (characters on flat magenta, one row per character,
columns = front, left, right, back) into game sprites.

usage: python tools/slice_sheet.py <sheet.png> <out_dir> name1 name2 ... [--height 60 | --scale 1.25]
(--scale: fixed size factor, e.g. when slicing one row at a time)

Each name becomes <out_dir>/<name>.png: 8 columns of 64x64 (S, SW, W, NW, N, NE, E, SE),
feet at y=62. Diagonals reuse the side views (SW/NW = W, SE/NE = E) until real ones exist.
Scaling is nearest-neighbour only (crisp, never blurred).
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image

F = 64


def key(rgb):
    r, g, b = rgb[..., 0].astype(int), rgb[..., 1].astype(int), rgb[..., 2].astype(int)
    return ~((r - g > 50) & (b - g > 50) & (np.abs(r - b) < 110))


def bands(v, gap=3):
    out, s, last = [], None, None
    for i, x in enumerate(v):
        if x:
            if s is None:
                s = i
            last = i
        elif s is not None and i - last > gap:
            out.append((s, last + 1)); s = None
    if s is not None:
        out.append((s, last + 1))
    return out


def blobs(path):
    rgb = np.asarray(Image.open(path).convert("RGB"))
    keep = key(rgb)
    rgba = np.dstack([rgb, (keep * 255).astype(np.uint8)])
    rows = []
    for y0, y1 in bands(keep.any(1), gap=6):
        if y1 - y0 < 20:
            continue
        cols = [c for c in bands(keep[y0:y1].any(0), gap=6) if c[1] - c[0] >= 10]
        rows.append([Image.fromarray(rgba[y0:y1, x0:x1], "RGBA") for x0, x1 in cols])
    return rows


def fit(im, height):
    im = im.crop(im.getbbox())
    s = height / im.height
    w = max(1, round(im.width * s))
    if w > F - 2:
        s = (F - 2) / im.width; w = F - 2
    im = im.resize((w, max(1, round(im.height * s))), Image.NEAREST)
    a = np.array(im); a[..., 3] = np.where(a[..., 3] > 127, 255, 0); im = Image.fromarray(a, "RGBA")
    cell = Image.new("RGBA", (F, F))
    cell.alpha_composite(im, ((F - im.width) // 2, 63 - im.height))
    return cell


def main():
    args = sys.argv[1:]
    h = 60
    scale = None
    if "--scale" in args:
        k = args.index("--scale"); scale = float(args[k + 1]); del args[k:k + 2]
    if "--height" in args:
        k = args.index("--height"); h = int(args[k + 1]); del args[k:k + 2]
    src, out, names = args[0], Path(args[1]), args[2:]
    out.mkdir(parents=True, exist_ok=True)
    rows = blobs(src)
    # one scale per sheet: tallest figure -> h, so characters keep their relative sizes
    tallest = max(im.crop(im.getbbox()).height for r in rows for im in r)
    for name, row in zip(names, rows):
        if len(row) != 4:
            print("skip", name, "found", len(row), "figures"); continue
        front, left, right, back = row
        if scale:
            hh = lambda im: round(im.crop(im.getbbox()).height * scale)
        else:
            hh = lambda im: round(h * im.crop(im.getbbox()).height / tallest)
        S, W, E, N = (fit(im, hh(im)) for im in (front, left, right, back))
        sheet = Image.new("RGBA", (F * 8, F))
        for i, c in enumerate([S, W, W, W, N, E, E, E]):
            sheet.paste(c, (i * F, 0))
        sheet.save(out / f"{name}.png"); print("wrote", name)


if __name__ == "__main__":
    main()
