"""Generates the Foundation step's PLACEHOLDER art (original, code-drawn).

Real art replaces any of these by saving a PNG with the same name and size layout.
Run from the project folder:  python3 tools/make_placeholders.py
Needs Pillow (pip install pillow).

Layouts (see art/README.md):
  tiles        32x32, variants side by side in one strip
  faces        32x16 per height level (cliff and wall fronts)
  paper-doll   64x64 frames, 8 columns (S, SW, W, NW, N, NE, E, SE) x 2 rows (idle, step)
"""
import math, os, random, sys
from PIL import Image, ImageDraw, ImageFilter, ImageSequence

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
ART = os.path.join(ROOT, "art")
OUTLINE = (18, 14, 18, 255)
T = 32
FACE = 16


def save(img, *parts):
    p = os.path.join(ART, *parts)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    img.save(p)


def noise_tile(rng, base, var, spots=()):
    im = Image.new("RGBA", (T, T))
    p = im.load()
    for y in range(T):
        for x in range(T):
            k = rng.uniform(-var, var)
            p[x, y] = tuple(max(0, min(255, int(c + k))) for c in base) + (255,)
    d = ImageDraw.Draw(im)
    for col, n, size in spots:
        for _ in range(n):
            x, y = rng.randrange(T), rng.randrange(T)
            d.rectangle([x, y, x + size - 1, y + size - 1], fill=col)
    return im


def tuft(d, x, y, col, hi):
    d.point([(x, y), (x - 1, y + 1), (x + 1, y + 1), (x, y + 1)], fill=col)
    d.point([(x, y - 1)], fill=hi)


def strip(tiles):
    s = Image.new("RGBA", (T * len(tiles), tiles[0].height))
    for i, t in enumerate(tiles):
        s.paste(t, (i * T, 0))
    return s


def make_tiles():
    rng = random.Random(7)
    grass = []
    for i in range(4):
        t = noise_tile(rng, (52, 60, 34), 6, [((44, 52, 30), 10, 2), ((62, 70, 40), 8, 2)])
        d = ImageDraw.Draw(t)
        for _ in range(5 + i):
            tuft(d, rng.randrange(2, 30), rng.randrange(2, 29), (74, 86, 44), (96, 108, 58))
        grass.append(t)
    save(strip(grass), "tiles", "grass.png")
    dirt = []
    for i in range(4):
        t = noise_tile(rng, (74, 60, 46), 7, [((60, 48, 38), 12, 2), ((92, 78, 60), 6, 1), ((104, 96, 88), 3, 2)])
        dirt.append(t)
    save(strip(dirt), "tiles", "dirt.png")
    rock = []
    for i in range(2):
        t = noise_tile(rng, (78, 76, 72), 8, [((60, 58, 56), 14, 2), ((96, 94, 88), 8, 2)])
        rock.append(t)
    save(strip(rock), "tiles", "rock.png")
    # flagstone wall top
    wall = []
    for i in range(2):
        t = noise_tile(rng, (88, 84, 80), 5)
        d = ImageDraw.Draw(t)
        for y in (0, 16):
            d.line([(0, y), (31, y)], fill=(54, 50, 50))
            off = 8 if (y // 16 + i) % 2 else 0
            for x in (off, off + 16):
                d.line([(x % 32, y), (x % 32, y + 15)], fill=(54, 50, 50))
        wall.append(t)
    save(strip(wall), "tiles", "wall_top.png")
    # stairs: 4 steps, lighter edge on each
    st = noise_tile(rng, (92, 88, 82), 4)
    d = ImageDraw.Draw(st)
    for k in range(4):
        y = k * 8
        d.rectangle([0, y, 31, y + 1], fill=(124, 120, 112))
        d.rectangle([0, y + 6, 31, y + 7], fill=(50, 46, 46))
    save(st, "tiles", "stairs.png")
    # cliff face (earth and rock) and wall face (bricks), 32x16 per level
    cl = []
    for i in range(2):
        f = Image.new("RGBA", (T, FACE))
        p = f.load()
        for y in range(FACE):
            for x in range(T):
                band = (y + (x * 3 + i * 5) % 7 // 3) // 4
                base = [(92, 80, 64), (78, 68, 56), (66, 58, 50), (56, 50, 46)][min(band, 3)]
                k = rng.uniform(-6, 6)
                p[x, y] = tuple(int(c + k) for c in base) + (255,)
        d = ImageDraw.Draw(f)
        for _ in range(4):
            x = rng.randrange(T)
            d.line([(x, rng.randrange(4)), (x + rng.randint(-2, 2), FACE - 1)], fill=(44, 38, 36))
        cl.append(f)
    save(strip(cl), "tiles", "cliff_face.png")
    wf = Image.new("RGBA", (T, FACE), (70, 66, 64, 255))
    d = ImageDraw.Draw(wf)
    for row in range(2):
        y = row * 8
        d.line([(0, y), (31, y)], fill=(40, 36, 38))
        off = 0 if row % 2 == 0 else 8
        for x in range(off, 32, 16):
            d.line([(x, y), (x, y + 7)], fill=(40, 36, 38))
        d.line([(0, y + 1), (31, y + 1)], fill=(92, 88, 84))
    save(wf, "tiles", "wall_face.png")


def outline(layer):
    a = layer.getchannel("A").point(lambda v: 255 if v > 0 else 0)
    ring = a.filter(ImageFilter.MaxFilter(3))
    o = Image.new("RGBA", layer.size, OUTLINE)
    o.putalpha(ring)
    o.alpha_composite(layer)
    return o


def make_props():
    rng = random.Random(3)
    pine = Image.new("RGBA", (64, 96))
    d = ImageDraw.Draw(pine)
    d.rectangle([29, 78, 35, 93], fill=(64, 46, 36))
    for k, (w, y) in enumerate([(30, 66), (26, 52), (21, 39), (16, 27), (10, 16)]):
        c = [(30, 48, 36), (34, 54, 40), (38, 60, 44), (42, 66, 48), (46, 72, 52)][k]
        d.polygon([(32 - w, y + 14), (32 + w, y + 14), (32, y - 10)], fill=c)
        d.polygon([(32, y - 10), (32 + w, y + 14), (32 + w // 2, y + 14)], fill=tuple(v - 8 for v in c))
    save(outline(pine), "props", "pine.png")
    b = Image.new("RGBA", (32, 32))
    d = ImageDraw.Draw(b)
    d.ellipse([3, 9, 29, 30], fill=(86, 84, 80))
    d.ellipse([6, 10, 22, 22], fill=(108, 104, 98))
    d.ellipse([14, 20, 29, 30], fill=(66, 64, 62))
    save(outline(b), "props", "boulder.png")


# ---------------------------------------------------------------- paper doll
DIRS = 8
SX = [0, -0.7, -1, -0.7, 0, 0.7, 1, 0.7]       # how far the figure is turned sideways
BACK = [False, False, False, True, True, True, False, False]


def shade(c, f):
    return tuple(max(0, min(255, int(v * f))) for v in c[:3]) + (255,)


class Fig:
    """Shared body geometry for one direction and one animation frame."""

    def __init__(self, d, frame):
        self.d, self.f = d, frame
        self.sx, self.back = SX[d], BACK[d]
        self.cx = 32
        self.turn = 1 - 0.4 * abs(self.sx)       # torso narrows when seen from the side
        self.bob = 1 if frame == 1 else 0

    def torso_box(self):
        w = 11 * self.turn
        return (self.cx - w, 30 + self.bob, self.cx + w, 47 + self.bob)

    def head_c(self):
        return (self.cx + 2 * self.sx, 20 + self.bob)

    def hand(self, which):
        """which = +1 right hand, -1 left hand (character's own sides)."""
        # character's right is screen-left when facing the camera
        facing = -1 if not self.back else 1
        x = self.cx + which * facing * 12 * self.turn + self.sx * 4 * (1 if which > 0 else -0.3)
        return (x, 45 + self.bob)

    def legs(self):
        step = 2 if self.f == 1 else 0
        w = 5 * self.turn
        return [(self.cx - w - 1, 47, self.cx - 1, 61 - step), (self.cx + 1, 47, self.cx + w + 1, 61)]


def new():
    return Image.new("RGBA", (64, 64))


def sheet(draw_fn):
    s = Image.new("RGBA", (64 * DIRS, 64 * 2))
    for f in range(2):
        for d in range(DIRS):
            im = new()
            draw_fn(ImageDraw.Draw(im), Fig(d, f))
            s.alpha_composite(outline(im), (64 * d, 64 * f))
    return s


SKIN = (196, 150, 118)


def body(d, g):
    x0, y0, x1, y1 = g.torso_box()
    d.rectangle([x0 + 1, y0, x1 - 1, y1], fill=shade(SKIN, 0.85))
    for lx0, ly0, lx1, ly1 in g.legs():
        d.rectangle([lx0, ly0, lx1, ly1], fill=shade(SKIN, 0.8))
    for which in (1, -1):
        hx, hy = g.hand(which)
        d.rectangle([hx - 2, 32 + g.bob, hx + 2, hy], fill=shade(SKIN, 0.9))
    hx, hy = g.head_c()
    d.ellipse([hx - 8, hy - 9, hx + 8, hy + 8], fill=SKIN)
    if not g.back:
        ex = hx + g.sx * 3
        for e in ((-3, 0), (3, 0)) if abs(g.sx) < 0.9 else ((2 * g.sx, 0),):
            d.rectangle([ex + e[0] - 1, hy, ex + e[0], hy + 1], fill=(40, 28, 26))


def legs_item(col, boot, plate=False):
    def fn(d, g):
        for lx0, ly0, lx1, ly1 in g.legs():
            d.rectangle([lx0, ly0, lx1, ly1 - 4], fill=col)
            d.rectangle([lx0, ly1 - 5, lx1 + 1, ly1], fill=boot)
            if plate:
                d.rectangle([lx0, ly0 + 5, lx1, ly0 + 7], fill=shade(col, 1.3))
    return fn


def chest_item(col, pattern=None, trim=None, pauldrons=False):
    def fn(d, g):
        x0, y0, x1, y1 = g.torso_box()
        d.rectangle([x0, y0, x1, y1 + 2], fill=col)
        d.rectangle([x0, y0, x0 + 2, y1 + 2], fill=shade(col, 0.75))
        if pattern == "mail":
            for yy in range(int(y0) + 1, int(y1) + 2, 2):
                for xx in range(int(x0) + 1 + (yy % 4) // 2, int(x1), 3):
                    d.point((xx, yy), fill=shade(col, 1.35))
        for which in (1, -1):
            hx, hy = g.hand(which)
            d.rectangle([hx - 3, y0 + 1, hx + 3, y0 + 8], fill=col)
        d.rectangle([x0, y1 - 3, x1, y1 - 1], fill=(70, 46, 32))  # belt
        if trim:
            d.rectangle([g.cx - 1, y0 + 2, g.cx + 1, y1 - 4], fill=trim)
            d.line([(x0, y0), (x1, y0)], fill=trim)
        if pauldrons:
            for which in (1, -1):
                hx, _ = g.hand(which)
                d.ellipse([hx - 5, y0 - 2, hx + 5, y0 + 6], fill=shade(col, 1.15), outline=trim)
    return fn


def head_item(kind):
    def fn(d, g):
        hx, hy = g.head_c()
        if kind == "hair":
            d.pieslice([hx - 9, hy - 11, hx + 9, hy + 6], 180, 360, fill=(70, 46, 30))
            if g.back:
                d.ellipse([hx - 8, hy - 9, hx + 8, hy + 7], fill=(70, 46, 30))
            d.point([(hx - 6, hy - 1), (hx + 6, hy - 1), (hx, hy - 10)], fill=(92, 62, 40))
        elif kind == "nasal":
            d.pieslice([hx - 9, hy - 11, hx + 9, hy + 8], 180, 360, fill=(132, 134, 140))
            d.rectangle([hx - 9, hy - 3, hx + 9, hy - 1], fill=(96, 98, 104))
            if g.back:
                d.ellipse([hx - 8, hy - 9, hx + 8, hy + 6], fill=(124, 126, 132))
            elif abs(g.sx) < 0.9:
                d.rectangle([hx + g.sx * 3 - 1, hy - 3, hx + g.sx * 3 + 1, hy + 4], fill=(110, 112, 118))
        else:  # great helm, closed, gold trim
            d.rectangle([hx - 9, hy - 10, hx + 9, hy + 8], fill=(168, 168, 176))
            d.rectangle([hx - 9, hy - 10, hx - 6, hy + 8], fill=(130, 130, 138))
            if not g.back:
                d.rectangle([hx - 7 + g.sx * 2, hy - 1, hx + 7 + g.sx * 2, hy], fill=(30, 26, 30))
            d.line([(hx + g.sx * 2, hy - 10), (hx + g.sx * 2, hy + 8)], fill=(214, 172, 70))
    return fn


def bald_grey(d, g):
    """Brom: an old villager, grey hair ring and beard."""
    hx, hy = g.head_c()
    grey = (150, 146, 140)
    d.arc([hx - 9, hy - 9, hx + 9, hy + 8], 150, 390, fill=grey, width=3)
    if not g.back:
        d.pieslice([hx - 7 + g.sx * 2, hy + 1, hx + 7 + g.sx * 2, hy + 12], 0, 180, fill=grey)


def weapon_item(kind):
    def fn(d, g):
        hx, hy = g.hand(1)
        out = -1 if (hx < g.cx) else 1
        if kind == "rusty":
            d.rectangle([hx - 3, hy - 1, hx + 3, hy], fill=(90, 70, 50))
            d.line([(hx, hy), (hx + out * 5, hy + 13)], fill=(150, 104, 70), width=2)
            d.point([(hx + out * 2, hy + 5), (hx + out * 4, hy + 10)], fill=(110, 60, 40))
        elif kind == "club":
            d.line([(hx, hy), (hx + out * 4, hy + 12)], fill=(92, 64, 40), width=3)
            d.ellipse([hx + out * 4 - 3, hy + 8, hx + out * 4 + 3, hy + 15], fill=(104, 72, 46))
        else:
            blade = (200, 204, 212) if kind == "sword" else (150, 200, 255)
            d.rectangle([hx - 3, hy - 1, hx + 3, hy], fill=(110, 90, 60) if kind == "sword" else (220, 180, 70))
            d.line([(hx, hy), (hx + out * 6, hy + 16)], fill=blade, width=2)
            if kind == "glow":
                d.line([(hx + out, hy + 2), (hx + out * 6, hy + 15)], fill=(230, 245, 255))
        d.ellipse([hx - 2, hy - 2, hx + 2, hy + 2], fill=SKIN)
    return fn


def shield_item(face, rim, boss):
    def fn(d, g):
        hx, hy = g.hand(-1)
        w = 9 * (1 - 0.5 * abs(g.sx)) + 2
        cy = hy - 6
        if g.back:
            d.ellipse([hx - w, cy - 9, hx + w, cy + 9], fill=(70, 52, 38), outline=rim)
            return
        d.ellipse([hx - w, cy - 9, hx + w, cy + 9], fill=face, outline=rim)
        d.ellipse([hx - 2, cy - 2, hx + 2, cy + 2], fill=boss)
    return fn


def cape_item(col, trim=None):
    def fn(d, g):
        x0, y0, x1, y1 = g.torso_box()
        w = (x1 - x0) / 2 + (3 if g.back else 1)
        d.polygon([(g.cx - w, y0), (g.cx + w, y0), (g.cx + w + 3, 56), (g.cx - w - 3, 56)], fill=col)
        if trim:
            d.line([(g.cx - w - 3, 56), (g.cx + w + 3, 56)], fill=trim, width=2)
        if g.back:
            d.line([(g.cx, y0 + 2), (g.cx, 54)], fill=shade(col, 0.8))
    return fn


def make_paperdoll():
    P = ("characters", "paperdoll")
    save(sheet(body), *P, "body", "base_body.png")
    save(sheet(legs_item((92, 80, 62), (66, 46, 34))), *P, "legs", "cloth_trousers.png")
    save(sheet(legs_item((104, 106, 112), (70, 50, 36))), *P, "legs", "mail_chausses.png")
    save(sheet(legs_item((150, 150, 158), (120, 120, 128), plate=True)), *P, "legs", "plate_greaves.png")
    save(sheet(chest_item((138, 120, 92))), *P, "chest", "linen_tunic.png")
    save(sheet(chest_item((100, 102, 108), pattern="mail")), *P, "chest", "mail_shirt.png")
    save(sheet(chest_item((164, 164, 172), trim=(214, 172, 70), pauldrons=True)), *P, "chest", "gilded_plate.png")
    save(sheet(head_item("hair")), *P, "head", "messy_hair.png")
    save(sheet(head_item("nasal")), *P, "head", "nasal_helm.png")
    save(sheet(head_item("great")), *P, "head", "great_helm.png")
    save(sheet(weapon_item("club")), *P, "main_hand", "wooden_club.png")
    save(sheet(weapon_item("rusty")), *P, "main_hand", "rusty_sword.png")
    save(sheet(weapon_item("sword")), *P, "main_hand", "arming_sword.png")
    save(sheet(weapon_item("glow")), *P, "main_hand", "glowing_longsword.png")
    save(sheet(shield_item((112, 54, 40), (120, 120, 126), (170, 170, 176))), *P, "off_hand", "round_shield.png")
    save(sheet(shield_item((40, 56, 110), (214, 172, 70), (214, 172, 70))), *P, "off_hand", "gilded_shield.png")
    save(sheet(cape_item((112, 34, 30))), *P, "cape", "red_cape.png")
    save(sheet(cape_item((40, 54, 110), (214, 172, 70))), *P, "cape", "royal_cape.png")


def make_brom():
    """Whole sprite for Brom, built from placeholder layers (8 facings, 1 row)."""
    s = Image.new("RGBA", (64 * DIRS, 64))
    for d in range(DIRS):
        frame = new()
        for fn in (body, legs_item((80, 74, 62), (60, 44, 34)), chest_item((96, 84, 110)), bald_grey):
            im = new()
            fn(ImageDraw.Draw(im), Fig(d, 0))
            frame.alpha_composite(outline(im))
        s.alpha_composite(frame, (64 * d, 0))
    save(s, "characters", "whole", "brom.png")


def make_chest():
    """32x32 chest: frame 0 closed, frame 1 open, side by side."""
    s = Image.new("RGBA", (64, 32))
    for f in range(2):
        im = Image.new("RGBA", (32, 32))
        d = ImageDraw.Draw(im)
        d.rectangle([5, 14, 26, 29], fill=(104, 70, 42))
        d.rectangle([5, 14, 26, 16], fill=(80, 54, 34))
        for x in (9, 22):
            d.rectangle([x, 14, x + 1, 29], fill=(120, 118, 112))
        if f == 0:
            d.rectangle([5, 7, 26, 14], fill=(122, 84, 50))
            d.rectangle([14, 12, 17, 17], fill=(200, 170, 80))
        else:
            d.rectangle([5, 3, 26, 9], fill=(84, 58, 36))
            d.rectangle([7, 12, 24, 15], fill=(30, 20, 16))
            d.point([(11, 13), (15, 12), (19, 13)], fill=(230, 196, 90))
        s.alpha_composite(outline(im), (32 * f, 0))
    save(s, "props", "chest.png")


def make_whole(knight_gif=None):
    """Whole-sprite NPCs. The style-anchor knight comes from Justin's PixelLab GIF if given."""
    if knight_gif and os.path.exists(knight_gif):
        frames = [f.convert("RGBA") for f in ImageSequence.Iterator(Image.open(knight_gif))]
        s = Image.new("RGBA", (64 * len(frames), 64))
        for i, f in enumerate(frames):
            s.alpha_composite(f, (64 * i, 0))
        save(s, "characters", "whole", "knight_anchor.png")


if __name__ == "__main__":
    make_tiles()
    make_props()
    make_paperdoll()
    make_brom()
    make_chest()
    make_whole(sys.argv[1] if len(sys.argv) > 1 else None)
    print("placeholders written to", os.path.abspath(ART))
