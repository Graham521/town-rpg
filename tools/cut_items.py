"""Cut separate objects (props, buildings, icons) out of a magenta sheet.

usage: python tools/cut_items.py <sheet.png> x0 y0 x1 y1 <out_dir> name1 name2 ...
Finds every connected non-magenta blob inside the box (ignoring small text labels),
orders them row by row, left to right, and saves each crop with its name.
"""
import sys
from collections import deque
from pathlib import Path
import numpy as np
from PIL import Image


def mask(a):
    r, g, b = (a[..., i].astype(int) for i in range(3))
    return ~((r - g > 50) & (b - g > 50) & (np.abs(r - b) < 110))


def components(m, step=2):
    sm = m[::step, ::step]
    h, w = sm.shape
    lab = np.zeros(sm.shape, int)
    boxes = []
    for y in range(h):
        for x in range(w):
            if sm[y, x] and not lab[y, x]:
                n = len(boxes) + 1
                q = deque([(y, x)]); lab[y, x] = n
                y0 = y1 = y; x0 = x1 = x
                while q:
                    cy, cx = q.popleft()
                    y0, y1, x0, x1 = min(y0, cy), max(y1, cy), min(x0, cx), max(x1, cx)
                    for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        ny, nx = cy + dy, cx + dx
                        if 0 <= ny < h and 0 <= nx < w and sm[ny, nx] and not lab[ny, nx]:
                            lab[ny, nx] = n; q.append((ny, nx))
                boxes.append((x0 * step, y0 * step, (x1 + 1) * step, (y1 + 1) * step))
    return boxes


def is_label(box, a):
    x0, y0, x1, y1 = box
    if y1 - y0 > 26:
        return False
    px = a[y0:y1, x0:x1].reshape(-1, 3).astype(int)
    light = ((px.min(1) > 170)).mean()
    return light > 0.15 or (y1 - y0 < 8)


def main():
    src = sys.argv[1]
    x0, y0, x1, y1 = map(int, sys.argv[2:6])
    out = Path(sys.argv[6]); names = sys.argv[7:]
    out.mkdir(parents=True, exist_ok=True)
    a = np.asarray(Image.open(src).convert("RGB"))[y0:y1, x0:x1]
    m = mask(a)
    boxes = [b for b in components(m) if (b[2] - b[0]) * (b[3] - b[1]) > 120 and not is_label(b, a)]
    # row by row: group by vertical centre
    boxes.sort(key=lambda b: (b[1] + b[3]) / 2)
    rows, cur = [], []
    for b in boxes:
        if cur and (b[1] + b[3]) / 2 - (cur[-1][1] + cur[-1][3]) / 2 > 30:
            rows.append(cur); cur = []
        cur.append(b)
    if cur:
        rows.append(cur)
    ordered = [b for r in rows for b in sorted(r, key=lambda b: b[0])]
    print(len(ordered), "objects")
    rgba = np.dstack([a, (m * 255).astype(np.uint8)])
    for i, b in enumerate(ordered):
        name = names[i] if i < len(names) else f"item_{i}"
        im = Image.fromarray(rgba[b[1]:b[3], b[0]:b[2]].copy(), "RGBA")
        im.crop(im.getbbox()).save(out / f"{name}.png")
        print(name, b)


if __name__ == "__main__":
    main()
