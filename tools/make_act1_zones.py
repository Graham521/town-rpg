"""Builds the Act 1 zones (darkwood_deep, old_crypt) and adds Act 1 things to home_camp.
Run once from the repo root: python3 tools/make_act1_zones.py
After that, edit the zones in game with the map editor (F1); don't rerun this (it overwrites them)."""
import json, os, random

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
A = "res://art/"


def write_zone(zid, title, H, K, data):
    d = os.path.join(ROOT, "zones", zid)
    os.makedirs(d, exist_ok=True)
    with open(os.path.join(d, "map.txt"), "w") as f:
        f.write("# %s. Made by tools/make_act1_zones.py; edit with the map editor (F1).\n" % title)
        f.write("# [height] digits 0-9; [kind] g grass, d dirt, r rock, w wall, s stairs, t tree, b boulder, ~ water.\n")
        f.write("[height]\n" + "\n".join("".join(str(c) for c in r) for r in H) + "\n")
        f.write("[kind]\n" + "\n".join("".join(r) for r in K) + "\n")
    data["name"] = title
    with open(os.path.join(d, "zone.json"), "w") as f:
        json.dump(data, f, indent=2)


def enemy(unit, c, group, facing=0):
    return {"type": "enemy", "unit": unit, "cell": list(c), "group": group, "facing": facing}


def prop(art, c, **kw):
    d = {"type": "prop", "art": A + art, "cell": list(c)}
    d.update(kw)
    return d


# ------------------------------------------------------------ Darkwood Deep
random.seed(7)
W, Hh = 40, 36
H = [[0] * W for _ in range(Hh)]
K = [["g"] * W for _ in range(Hh)]
for y in range(Hh):
    for x in range(W):
        edge = min(x, y, W - 1 - x, Hh - 1 - y)
        if edge < 2 or random.random() < (0.16 if edge > 4 else 0.45):
            K[y][x] = "t"
# winding path from the north edge to the crypt
path = []
x = 20
for y in range(0, 31):
    if y in (8, 15, 22):
        x += 2 if y != 15 else -3
    path.append((x, y))
for (px, py) in path:
    for dx in (-1, 0, 1):
        if 0 <= px + dx < W:
            K[py][px + dx] = "d"
# clearing for the wolves and the cache
for y in range(14, 23):
    for x in range(6, 16):
        if K[y][x] == "t":
            K[y][x] = "g"
for y in range(23, 30):
    for x in range(5, 12):
        if K[y][x] == "t":
            K[y][x] = "g"
# scout ledge (height 1) with a ramp
for y in range(9, 14):
    for x in range(25, 32):
        K[y][x] = "g"
        H[y][x] = 1
for x in range(25, 32):
    K[14][x] = "g"
K[14][25] = "s"
K[13][25] = "s"
# crypt hill: rock, height 1-2, entrance at the bottom
for y in range(27, 34):
    for x in range(24, 36):
        K[y][x] = "r"
        H[y][x] = 1
for y in range(28, 32):
    for x in range(27, 33):
        H[y][x] = 2
for y in range(30, 34):
    for x in range(20, 26):
        K[y][x] = "d"
        H[y][x] = 0
K[30][24] = "s"
K[30][23] = "d"
path_end = path[-1]
dark = {
    "start": [20, 1], "random_decor": True, "no_decor": [],
    "things": [
        {"type": "exit", "cell": [20, 0], "to": "home_camp"},
        {"type": "exit", "cell": [22, 33], "to": "old_crypt"},
        prop("props/ruined_pillar.png", (21, 31)), prop("props/ruined_pillar.png", (24, 33)),
        prop("placeholder/props/signpost.png", (18, 3)),
        enemy("wolf", (9, 17), "wolf_pack", 6), enemy("wolf", (12, 19), "wolf_pack", 4),
        enemy("wolf", (8, 20), "wolf_pack", 2), enemy("giant_wolf", (11, 16), "wolf_pack", 0),
        prop("props/bones.png", (10, 18), blocks=False),
        enemy("brigand", (27, 11), "darkwood_scouts", 2), enemy("brigand_archer", (29, 10), "darkwood_scouts", 2),
        enemy("brigand", (30, 12), "darkwood_scouts", 2),
        {"type": "chest", "id": "hunter_cache", "cell": [7, 26], "gold": 30, "items": ["mail_chausses"]},
        prop("placeholder/props/cart.png", (9, 27)),
        enemy("giant_rat", (33, 20), "darkwood_rats", 4), enemy("giant_rat", (34, 21), "darkwood_rats", 4),
    ],
}
write_zone("darkwood_deep", "Darkwood Deep", H, K, dark)

# ------------------------------------------------------------ Old Crypt
W, Hh = 30, 26
H = [[2] * W for _ in range(Hh)]
K = [["w"] * W for _ in range(Hh)]


def floor(x0, y0, x1, y1, h=0):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            K[y][x] = "r"
            H[y][x] = h


floor(12, 18, 17, 24)        # entrance hall
floor(3, 10, 26, 16)         # great hall
floor(13, 2, 16, 9)          # corridor north
floor(8, 1, 21, 5)           # guardian's chamber
floor(11, 1, 18, 3, 1)       # raised dais
for x in range(11, 19):
    K[4][x] = "s"
    H[4][x] = 0
for (x, y) in [(6, 12), (6, 14), (11, 12), (11, 14), (18, 12), (18, 14), (23, 12), (23, 14)]:
    K[y][x] = "w"
    H[y][x] = 2
crypt = {
    "start": [14, 23], "random_decor": False, "no_decor": [],
    "things": [
        {"type": "exit", "cell": [14, 24], "to": "darkwood_deep"},
        enemy("skeleton", (5, 11), "crypt_west", 6), enemy("skeleton", (8, 15), "crypt_west", 6),
        enemy("skeleton", (4, 13), "crypt_west", 6),
        enemy("skeleton", (21, 11), "crypt_east", 2), enemy("skeleton", (25, 15), "crypt_east", 2),
        enemy("giant_rat", (22, 15), "crypt_east", 2),
        enemy("dark_knight", (15, 2), "crypt_guardian", 0), enemy("skeleton", (12, 2), "crypt_guardian", 0),
        enemy("skeleton", (17, 2), "crypt_guardian", 0),
        {"type": "chest", "id": "crypt_hoard", "cell": [14, 1], "gold": 80, "items": ["gilded_shield"]},
        prop("props/bones.png", (13, 20), blocks=False), prop("props/bones.png", (9, 11), blocks=False),
        prop("props/bones.png", (20, 16), blocks=False), prop("placeholder/props/gravestone.png", (9, 2)),
        prop("placeholder/props/gravestone.png", (20, 2)), prop("props/ruined_pillar.png", (3, 10)),
        prop("props/ruined_pillar.png", (26, 10)),
        prop("town/torch_wall.png", (13, 17), blocks=False, wall_mount=True),
        prop("town/torch_wall.png", (16, 17), blocks=False, wall_mount=True),
    ],
}
write_zone("old_crypt", "The Old Crypt", H, K, crypt)

# ------------------------------------------------------------ Home camp additions
p = os.path.join(ROOT, "zones", "home_camp", "zone.json")
z = json.load(open(p))
things = []
for t in z["things"]:
    art = t.get("art", "")
    if t["type"] == "figure":
        base = art.split("/")[-1].replace(".png", "")
        c = t["cell"]
        if c[1] >= 44 and base in ("brigand", "dark_knight_captain", "wolf", "brigand_archer", "bandit_torch"):
            unit = {"dark_knight_captain": "dark_knight_captain"}.get(base, base)
            if base == "dark_knight_captain":
                unit = "brigand"   # the camp boss is a tough brigand here; the captain leads the Black Banner later
                t = {"type": "enemy", "unit": "bandit_torch", "art": art, "cell": c, "group": "brigand_camp", "facing": t["facing"]}
            else:
                t = {"type": "enemy", "unit": unit, "cell": c, "group": "brigand_camp", "facing": t["facing"]}
        elif base == "skeleton":
            t = {"type": "enemy", "unit": "skeleton", "cell": c, "group": "pillar_skeleton", "facing": t["facing"]}
        elif base == "giant_rat":
            t = {"type": "enemy", "unit": "giant_rat", "cell": c, "group": "pond_rats", "facing": t["facing"]}
        elif base in ("knight_anchor", "warrior", "spearman", "archer"):
            t["ally"] = True
    things.append(t)
plots = [("plot_west_1", (7, 9), [4, 3]), ("plot_west_2", (7, 17), [4, 3]), ("plot_east_1", (41, 9), [4, 3]),
         ("plot_east_2", (41, 17), [4, 3]), ("plot_south_1", (19, 17), [3, 2]), ("plot_south_2", (30, 17), [3, 2])]
things = [t for t in things if t["type"] not in ("plot", "bed") and not (t["type"] == "exit" and t.get("to") == "darkwood_deep")]
for pid, c, size in plots:
    things.append({"type": "plot", "id": pid, "cell": list(c), "size": size})
things.append({"type": "bed", "cell": [13, 11]})
things.append({"type": "bed", "cell": [35, 11]})
things.append({"type": "exit", "cell": [24, 51], "to": "darkwood_deep"})
z["things"] = things
z["no_decor"] = [[12, 0, 25, 20], [5, 6, 6, 5], [5, 14, 6, 5], [39, 6, 6, 5], [39, 14, 6, 5]]
json.dump(z, open(p, "w"), indent=2)
print("ok")
