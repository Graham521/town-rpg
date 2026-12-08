"""Remove leftover magenta (#FF00FF) background and pink fringe from AI art.

usage: python tools/key_magenta.py <in.png> <out.png>
A pixel goes transparent when red and blue are both well above green (magenta-ish).
"""
import sys
from PIL import Image


def key(src, dst):
    im = Image.open(src).convert("RGBA")
    px = im.load()
    w, h = im.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            if r - g > 70 and b - g > 70 and abs(r - b) < 90:
                px[x, y] = (0, 0, 0, 0)
    im.save(dst)


if __name__ == "__main__":
    key(sys.argv[1], sys.argv[2])
