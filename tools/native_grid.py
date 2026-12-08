"""Recover the true pixel grid of an AI 'pixel art' image: find the cell size and phase, sample each cell."""
import sys, os
import numpy as np
from PIL import Image, ImageFilter, ImageDraw

def period_phase(a, axis):
    d = np.abs(np.diff(a, axis=axis)).sum(1 - axis)
    n = np.arange(len(d))
    best = max(((abs((d * np.exp(2j * np.pi * n / p)).sum()), p) for p in np.arange(7, 16, 0.02)))
    p = best[1]
    ph = np.angle((d * np.exp(2j * np.pi * n / p)).sum())
    off = (-ph / (2 * np.pi) * p) % p   # edge positions ~ off + k*p
    return p, off

def period_phase_fixed(a, axis, p):
    d = np.abs(np.diff(a, axis=axis)).sum(1 - axis)
    n = np.arange(len(d))
    return (-np.angle((d * np.exp(2j * np.pi * n / p)).sum()) / (2 * np.pi) * p) % p


def native(path):
    rgb = np.asarray(Image.open(path).convert("RGB")).astype(int)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    mag = ((r > 70) & (b > 70) & (g < 0.45 * np.minimum(r, b)) & (abs(r - b) < 80)) | ((r > 150) & (b > 150) & (g < 0.7 * np.minimum(r, b)))
    L = rgb.mean(2)
    px, ox = period_phase(L, 1)
    py, oy = period_phase(L, 0)
    if max(px, py) / min(px, py) > 1.2:   # one axis locked onto a harmonic: trust the larger
        p = max(px, py)
        if px != p:
            px, ox = p, period_phase_fixed(L, 1, p)
        else:
            py, oy = p, period_phase_fixed(L, 0, p)
    xs = np.arange(ox + 1 + px / 2, rgb.shape[1] - 1, px)
    ys = np.arange(oy + 1 + py / 2, rgb.shape[0] - 1, py)
    out = np.zeros((len(ys), len(xs), 4), np.uint8)
    for j, y in enumerate(ys):
        for i, x in enumerate(xs):
            y0, x0 = int(y - py * 0.25), int(x - px * 0.25)
            blk = rgb[y0:int(y + py * 0.25) + 1, x0:int(x + px * 0.25) + 1].reshape(-1, 3)
            m = mag[y0:int(y + py * 0.25) + 1, x0:int(x + px * 0.25) + 1].ravel()
            if m.mean() > 0.5:
                continue
            out[j, i, :3] = np.median(blk[~m], 0); out[j, i, 3] = 255
    im = Image.fromarray(out, "RGBA")
    return im.crop(im.getbbox()), (px, py)

def finish(im):
    w, h = im.size
    pad = Image.new("RGBA", (w + 4, h + 4)); pad.alpha_composite(im, (2, 1))
    sh = Image.new("RGBA", pad.size); ImageDraw.Draw(sh).ellipse([w * 0.18 + 2, h - 4, w * 0.9 + 2, h + 3], fill=(8, 6, 10, 110))
    sh.alpha_composite(pad)
    return sh

if __name__ == "__main__":
    src, dst = sys.argv[1], sys.argv[2]; os.makedirs(dst, exist_ok=True)
    for f in sorted(os.listdir(src)):
        im, p = native(os.path.join(src, f))
        finish(im).save(os.path.join(dst, f)); print(f, im.size, [round(v, 2) for v in p])
