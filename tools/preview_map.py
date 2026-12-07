"""Renders a map file the way the game draws it (same row-by-row height rules),
so map and art changes can be checked without opening Godot.
  python3 tools/preview_map.py maps/darkwood_edge.txt out.png
"""
import os, sys
from PIL import Image, ImageDraw
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
T, L = 32, 16


def load_map(p):
    sec, H, K = None, [], []
    for line in open(p):
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        if line in ("[height]", "[kind]"):
            sec = line; continue
        (H if sec == "[height]" else K).append(line)
    return [[int(c) for c in r] for r in H], K


def tex(name):
    p = os.path.join(ROOT, "art", "tiles", name + ".png")
    return Image.open(p).convert("RGBA")


def main(mp, out, doll=None):
    H, K = load_map(mp)
    h, w = len(H), len(H[0])
    tiles = {n: tex(n) for n in ("grass", "dirt", "rock", "wall_top", "stairs", "cliff_face", "wall_face", "water")}
    name = {"d": "dirt", "r": "rock", "w": "wall_top", "s": "stairs", "~": "water"}
    maxl = max(max(r) for r in H)
    img = Image.new("RGBA", (w * T, h * T + maxl * L), (8, 6, 10, 255))
    oy = maxl * L
    pine = Image.open(os.path.join(ROOT, "art/props/pine.png"))
    boulder = Image.open(os.path.join(ROOT, "art/props/boulder.png"))
    def whole(n):
        return Image.open(os.path.join(ROOT, "art/characters/whole", n)).crop((0, 0, 64, 64))
    items = []  # (sort_y, image, x, y)
    for n, (cx, cy) in [("knight_anchor.png", (8, 4)), ("elder.png", (21, 8)), ("warrior.png", (26, 6))]:
        items.append((cy * T + 16, whole(n), cx * T + 16 - 32, cy * T + 16 - 62 - H[cy][cx] * L))
    if doll:
        items.append((9 * T + 16, doll, 23 * T + 16 - 32, 9 * T + 16 - 62))
    for y in range(h):
        for x in range(w):
            if K[y][x] in "tb":
                im = pine if K[y][x] == "t" else boulder
                items.append((y * T + 28, im, x * T + 16 - im.width // 2, y * T + 28 - im.height + 4 - H[y][x] * L))
    rows = [(y * T, "row", y) for y in range(h)]
    draw_list = sorted(rows + [(s, "item", i) for i, s in enumerate(it[0] for it in items)], key=lambda t: (t[0], t[1] != "row"))
    d = ImageDraw.Draw(img)
    for sy, kind, idx in draw_list:
        if kind == "item":
            _, im, x, yy = items[idx]
            img.alpha_composite(im, (x, yy + oy))
            continue
        y = idx
        for x in range(w):
            lvl = H[y][x]
            front = H[y + 1][x] if y + 1 < h else 0
            v = (x * 7 + y * 13)
            if lvl > front:
                fn = "wall_face" if K[y][x] == "w" else "cliff_face"
                t = tiles[fn]; nv = t.width // T
                for k in range(lvl - front):
                    img.alpha_composite(t.crop(((v % nv) * T, 0, (v % nv) * T + T, L)), (x * T, y * T + T - lvl * L + k * L + oy))
                d.line([(x * T, y * T + T - front * L + oy), (x * T + T - 1, y * T + T - front * L + oy)], fill=(18, 14, 18))
            kk = K[y][x]
            t = tiles[name.get(kk, "grass")]; nv = t.width // T
            top = t.crop(((v % nv) * T, 0, (v % nv) * T + T, T))
            b = min(1.06, 0.9 + 0.06 * lvl)
            top = Image.eval(top, lambda c: min(255, int(c * b)))
            img.alpha_composite(top, (x * T, y * T - lvl * L + oy))
            if lvl:
                tx, ty = x * T, y * T - lvl * L + oy
                if y > 0 and H[y - 1][x] < lvl: d.line([(tx, ty), (tx + T - 1, ty)], fill=(18, 14, 18))
                if x > 0 and H[y][x - 1] < lvl: d.line([(tx, ty), (tx, ty + T - 1)], fill=(18, 14, 18))
                if x < w - 1 and H[y][x + 1] < lvl: d.line([(tx + T - 1, ty), (tx + T - 1, ty + T - 1)], fill=(18, 14, 18))
    img.save(out)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
