# Art folder

Justin's art in use: tiles `grass`, `dirt`, `rock` (his stone), `water`, `dirt_road_ns` (not on
the map yet: it is a single north-south track and the current path wanders diagonally), and the
PixelLab characters: the mannequin player body (`characters/paperdoll/body/base_body.png`), the
village elder (`characters/whole/elder.png`, used for Brom), the warrior gate guard
(`characters/whole/warrior.png`) and the tower knight (`knight_anchor.png`). The rest
(`wall_top`, `stairs`, faces, props) is still **placeholder** from `tools/make_placeholders.py`.
Don't rerun that script now: it would overwrite the real art. The old blocky placeholders are kept in
`tools/old_placeholders/`.

PixelLab exports convert with `python3 tools/import_pixellab.py "<export folder>" <out.png> [--rows 2]`. To swap in real art, save a PNG
with the **same file name and layout**. Godot picks it up next time you run the game.

Style rules (from the design doc): high-angle top-down pixel art, dark and gritty, muted earthy
colours, dark outlines, crisp pixels (never blurry resizing). 32×32 tiles, characters about 64 px tall.

## Tiles: `tiles/`

| File | Size | Notes |
|---|---|---|
| `grass.png`, `dirt.png`, `rock.png`, `wall_top.png` | 32×32 per variant | Put variants side by side (e.g. 128×32 = 4 variants). The game mixes them |
| `stairs.png` | 32×32 | Stairs and ramps between height levels |
| `water.png` | 32×32 | `~` cells on the map. Blocks walking |
| `cliff_face.png`, `wall_face.png` | 32×16 per variant | The front of one height level; stacked for taller drops |

## ChatGPT stock batch (Dec 2026)

Cleaned (leftover magenta keyed out with `tools/key_magenta.py`) and in use: grass variants
(`tiles/grass.png` is now a 4-variant strip; Justin's PixelLab grass is kept as `grass_pixellab.png`),
stone floor as `wall_top.png`, pine/dead pine variants, boulders, rocks, bushes, stumps, bones,
campfire, ruined pillar, chest, barrels, crate, wall torches, 32×32 gear icons in `ui/icons/`
(used by the inventory through each item's `icon` in `data/items.json`), and the brigand, dark
knight captain and wolf whole sprites. Saved for later: `town/` buildings (houses, tavern, forge,
well, fence, watchtower) for the town step, the `town/wall_*` pieces (the game builds walls from
terrain height cells, so these are reference only), and `tiles/mud_wet`, `dirt_road_*`, `water_stock`.

## Placeholder sheets (`placeholder/`, Dec 2026)

Cut from ChatGPT's combined 10-sheet image (`incoming/chatgpt_placeholder_sheets_1-10.png`) with
`tools/cut_items.py` (objects) and `tools/slice_sheet.py` (characters, one row at a time,
`--scale 1.2`). Rough stand-ins to test gameplay; replace freely. Not used: the ground tiles
(bevelled squares that don't tile) and the item icons (the 32×32 set in `ui/icons/` is better).

## Props: `props/`

`pine.png` (64×96), `boulder.png` (32×32), and `chest.png` (two 32×32 frames side by side:
closed, open). The bottom of the image sits on the ground.

## Dropping in new art

Put raw exports in `art/incoming/` (in the GitHub repo) with plain names like `brom.png`,
`chest_closed.png`. Claude crops, resizes to the sizes below, cleans them and moves them into place.

## Paper-doll layers: `characters/paperdoll/<slot>/<item>.png`

Used for the player and honor guard. Every layer of every item uses the **same frame grid**, so
they line up when stacked:

- Frames are **64×64**, feet at the bottom centre (about 2 px above the bottom edge).
- **8 columns** = facing: S, SW, W, NW, N, NE, E, SE.
- **Rows** = animation frames: row 0 idle, row 1 walking step. More rows can be added later.

Slots, drawn bottom to top when facing the camera: `cape`, `body`, `legs`, `chest`, `head`,
`off_hand`, `main_hand` (facing away, the cape goes on top and the hands go behind).
Each item in `data/items.json` points to its image.

**Gear art is missing right now on purpose.** The old blocky gear didn't fit the new PixelLab body,
so it was parked in `tools/old_placeholders/paperdoll/`. Gear still equips and counts for stats;
it just isn't drawn until a real layer exists at the path in `data/items.json` (for example
`head/nasal_helm.png`). Make layers with PixelLab's paper-doll mode on the same mannequin so they
line up, then drop the export in `art/incoming/`.

To add a new item: draw its layer on the body template (`body/base_body.png`), save it in the
slot's folder, and add a line to `data/items.json`.

## Whole sprites: `characters/whole/`

NPCs, monsters and unique enemies (`elder.png`, `warrior.png`, `knight_anchor.png`). Same 64×64 frames: 8 columns for the 8 facings, or a single
64×64 image if it only faces one way.
