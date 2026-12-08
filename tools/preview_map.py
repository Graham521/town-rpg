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
    def art(rel):
        return Image.open(os.path.join(ROOT, rel)).convert("RGBA")
    TREES = ["props/pine_variant_a", "props/pine_variant_b", "props/pine_variant_a", "props/pine_dead", "props/pine_variant_b", "placeholder/nature/oak"]
    BOULDERS = ["props/boulder_variant", "props/rock_chunk"]
    DECOR = ["props/rock_small", "props/bush", "props/rock_flat", "props/stump", "props/bush", "props/bones", "placeholder/nature/flowers", "placeholder/nature/mushrooms", "placeholder/nature/tall_grass", "placeholder/nature/log"]
    fire = (16, 32)
    story = [(23, 9), (21, 8), (30, 15), fire, (26, 6), (28, 10), (19, 10), (27, 12), (6, 25), (38, 28)]
    def whole(n):
        return Image.open(os.path.join(ROOT, "art/characters/whole", n)).crop((0, 0, 64, 64))
    items = []  # (sort_y, image, x, y)
    def wholef(n, f):
        return Image.open(os.path.join(ROOT, "art/characters/whole", n)).crop((f * 64, 0, f * 64 + 64, 64))
    for n, (cx, cy), f in [("knight_anchor.png", (8, 4), 0), ("elder.png", (21, 8), 0), ("warrior.png", (26, 6), 0),
                           ("brigand.png", (15, 31), 7), ("dark_knight_captain.png", (18, 32), 2), ("wolf.png", (16, 34), 4),
                           ("brigand_archer.png", (14, 31), 6), ("bandit_torch.png", (17, 30), 0), ("skeleton.png", (5, 26), 0),
                           ("giant_rat.png", (38, 28), 2), ("farmer.png", (19, 10), 6), ("merchant.png", (27, 12), 2),
                           ("spearman.png", (20, 7), 0), ("archer.png", (30, 4), 0)]:
        items.append((cy * T + 16, wholef(n, f), cx * T + 16 - 32, cy * T + 16 - 62 - H[cy][cx] * L))
    def prop(rel, cx, cy):
        im = art(rel)
        items.append((cy * T + 28, im, cx * T + 16 - im.width // 2, cy * T + 28 - im.height + 4 - H[cy][cx] * L))
    prop("art/props/campfire.png", *fire)
    prop("art/props/ruined_pillar.png", 5, 24)
    for rel, (cx, cy) in [("art/placeholder/props/signpost.png", (28, 10)), ("art/placeholder/props/cart.png", (19, 30)),
                          ("art/placeholder/props/gravestone.png", (6, 25)), ("art/town/barrel.png", (19, 6)), ("art/town/crate.png", (18, 6)), ("art/town/barrel.png", (28, 6))]:
        prop(rel, cx, cy)
    for col in (21, 26):
        im = art("art/town/torch_wall.png")
        items.append((6 * T - 2, im, col * T + 16 - im.width // 2, 6 * T - 2 - im.height - 8))
    if doll:
        items.append((9 * T + 16, doll, 23 * T + 16 - 32, 9 * T + 16 - 62))
    for y in range(h):
        for x in range(w):
            hh = abs((x * 73856093) ^ (y * 19349663))
            name_ = None
            if K[y][x] == "t":
                name_ = TREES[hh % len(TREES)]
            elif K[y][x] == "b":
                name_ = BOULDERS[hh % len(BOULDERS)]
            elif K[y][x] == "g" and hh % 19 == 0 and not any(abs(x - a) <= 2 and abs(y - b) <= 2 for a, b in story):
                name_ = DECOR[(hh // 19) % len(DECOR)]
            if name_:
                prop("art/%s.png" % name_, x, y)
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
