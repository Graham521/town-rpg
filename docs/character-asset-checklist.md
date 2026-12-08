# Character asset production checklist

Every character asset in the first batch, from [`CHARACTER_ASSET_SPEC.md`](../CHARACTER_ASSET_SPEC.md).
Tick a box when that step is done. **Batch 1** = the pilot (spec section 13); **batch 2** = everything else.

Style D (limited-frame): idle 2, walk 4, slash 4, bow 4, hurt 2, death 4. Full layer = 20 frames per direction (80 for S, W, N, E); hand items = 16 per direction (64).

Each row's steps:

1. **Generated (4 dir):** raw art for S, W, N, E is in `art/incoming/`.
2. **Cleaned:** keyed, 1:1 pixels, packed into 96×96 sheets on the anchor.
3. **Validated:** passes the spec's section 11 checklist.
4. **In game:** wired into `data/items.json` and tested by Justin.
5. **Icon:** 32×32 in `art/ui/icons/<item_id>.png` (bodies and hair use a portrait later; not needed now).


## Bodies

| Batch | Item id | What | Animations | Generated (4 dir) | Cleaned | Validated | In game | Icon |
|---|---|---|---|---|---|---|---|---|
| 1 | `male` | Male base body (the rig) | idle, walk, slash, bow, hurt, death | ☐ | ☐ | ☐ | ☐ | n/a |
| 2 | `female` | Female base body (same silhouette as male) | idle, walk, slash, bow, hurt, death | ☐ | ☐ | ☐ | ☐ | n/a |

## Hair

| Batch | Item id | What | Animations | Generated (4 dir) | Cleaned | Validated | In game | Icon |
|---|---|---|---|---|---|---|---|---|
| 1 | `hair_short` | Short hair | idle, walk, slash, bow, hurt, death | ☐ | ☐ | ☐ | ☐ | ☐ stock icon exists: `hair_short.png` |
| 2 | `hair_long` | Long hair | idle, walk, slash, bow, hurt, death | ☐ | ☐ | ☐ | ☐ | ☐ stock icon exists: `hair_long.png` |
| 2 | `hair_tied` | Tied-back hair | idle, walk, slash, bow, hurt, death | ☐ | ☐ | ☐ | ☐ | ☐ stock icon exists: `hair_tied.png` |

## Head

| Batch | Item id | What | Animations | Generated (4 dir) | Cleaned | Validated | In game | Icon |
|---|---|---|---|---|---|---|---|---|
| 2 | `leather_cap` | Leather cap (hair shows) | idle, walk, slash, bow, hurt, death | ☐ | ☐ | ☐ | ☐ | ☐ stock icon exists: `leather_cap.png` |
| 2 | `iron_helm` | Iron helmet (hides hair) | idle, walk, slash, bow, hurt, death | ☐ | ☐ | ☐ | ☐ | ☐ stock icon exists: `iron_helm.png` |
| 2 | `gilded_helm` | Gilded helmet (hides hair) | idle, walk, slash, bow, hurt, death | ☐ | ☐ | ☐ | ☐ | ☐ stock icon exists: `gilded_helm.png` |

## Chest

| Batch | Item id | What | Animations | Generated (4 dir) | Cleaned | Validated | In game | Icon |
|---|---|---|---|---|---|---|---|---|
| 1 | `tunic` | Basic tunic | idle, walk, slash, bow, hurt, death | ☐ | ☐ | ☐ | ☐ | ☐ stock icon exists: `villager_tunic.png (rename to tunic.png)` |
| 2 | `chainmail` | Chainmail | idle, walk, slash, bow, hurt, death | ☐ | ☐ | ☐ | ☐ | ☐ stock icon exists: `chainmail.png` |
| 2 | `gilded_plate` | Gilded plate armour | idle, walk, slash, bow, hurt, death | ☐ | ☐ | ☐ | ☐ | ☐ stock icon exists: `gilded_plate.png` |

## Legs

| Batch | Item id | What | Animations | Generated (4 dir) | Cleaned | Validated | In game | Icon |
|---|---|---|---|---|---|---|---|---|
| 1 | `cloth_pants` | Cloth pants and shoes | idle, walk, slash, bow, hurt, death | ☐ | ☐ | ☐ | ☐ | ☐ stock icon exists: `cloth_trousers.png (rename)` |
| 2 | `leather_boots` | Plain trousers + leather boots | idle, walk, slash, bow, hurt, death | ☐ | ☐ | ☐ | ☐ | ☐ stock icon exists: `leather_boots.png` |
| 2 | `plate_greaves` | Plate greaves | idle, walk, slash, bow, hurt, death | ☐ | ☐ | ☐ | ☐ | ☐ stock icon exists: `plate_greaves.png` |

## Main hand

| Batch | Item id | What | Animations | Generated (4 dir) | Cleaned | Validated | In game | Icon |
|---|---|---|---|---|---|---|---|---|
| 1 | `rusty_sword` | Rusty sword | idle, walk, slash, hurt, death | ☐ | ☐ | ☐ | ☐ | ☐ stock icon exists: `rusty_sword.png` |
| 2 | `iron_sword` | Iron sword | idle, walk, slash, hurt, death | ☐ | ☐ | ☐ | ☐ | ☐ stock icon exists: `iron_sword.png` |
| 2 | `epic_sword` | Epic glowing sword | idle, walk, slash, hurt, death | ☐ | ☐ | ☐ | ☐ | ☐ stock icon exists: `epic_sword.png` |
| 1 | `bow` | Bow (two-handed, hides off hand) | idle, walk, bow, hurt, death | ☐ | ☐ | ☐ | ☐ | ☐ stock icon exists: `bow.png` |
| 2 | `spear` | Spear (uses slash; thrust if added) | idle, walk, slash, hurt, death | ☐ | ☐ | ☐ | ☐ | ☐ stock icon exists: `spear.png` |

## Off hand

| Batch | Item id | What | Animations | Generated (4 dir) | Cleaned | Validated | In game | Icon |
|---|---|---|---|---|---|---|---|---|
| 1 | `wood_shield` | Wooden shield | idle, walk, slash, hurt, death | ☐ | ☐ | ☐ | ☐ | ☐ stock icon exists: `wood_shield.png` |
| 2 | `iron_shield` | Iron shield | idle, walk, slash, hurt, death | ☐ | ☐ | ☐ | ☐ | ☐ stock icon exists: `iron_shield.png` |

## Back

| Batch | Item id | What | Animations | Generated (4 dir) | Cleaned | Validated | In game | Icon |
|---|---|---|---|---|---|---|---|---|
| 2 | `cloak` | Cloak | idle, walk, slash, bow, hurt, death | ☐ | ☐ | ☐ | ☐ | ☐ stock icon exists: `cloak.png` |

## Totals

| | Layers | Frames (4 dir) |
|---|---|---|
| First playable (male body + rusty sword, no bow) | 2 | 128 |
| Batch 1 (pilot outfit) | 7 | ~500 |
| Batch 2 | 15 | ~1,140 |
| **All** | **22** | **~1,650** |

## Also before or alongside batch 1

- [x] Decided: Style D limited-frame animation; spear uses `slash` (a 4-frame `thrust` can be added later).
- [ ] Code PR (spec section 7): 96×96 frames, one sheet per animation, rows = directions (S, W, N, E filled), impact events, hair and back slots, per-direction draw order, `data/animations.json`, item ids renamed.
- [ ] Cleanup tools: pixel-grid recovery, magenta key, anchor packing, layer extraction (body subtraction), validator.
- [ ] ChatGPT Style D placeholder sheets (spec section 12): male base + sword first, then NPCs, enemies and party outfits.
