# Character Asset Spec

The permanent technical spec for character art in Town RPG. Give this file to ChatGPT, PixelLab
or any other art tool together with the reference image, and the results can be cleaned up and
put into Godot without redesigning the character system.

- **Status:** v1, December 2026. Approved values are in **bold**. Change them only by editing this
  file in a pull request.
- **Style anchor:** Justin's PixelLab knight (`art/characters/whole/knight_anchor.png`, 64×64,
  8 directions).
- **Checklist of every asset to make:** [`docs/character-asset-checklist.md`](docs/character-asset-checklist.md).
- **Quick start for ChatGPT walking animations:** section 12.

---

## 0. What the game does today (inspected Dec 2026)

This spec was written after reading the current Godot project. What exists:

| File | What it does now |
|---|---|
| `scripts/characters/paper_doll.gd` | `PaperDoll` (Node2D) with **one Sprite2D per slot**: `body, legs, chest, head, main_hand, off_hand, cape`. Frames are **64×64**. Each item is **one PNG**: 8 **columns** = directions (S, SW, W, NW, N, NE, E, SE), **rows** = frames (row 0 idle, row 1 walk step). Feet at (32, 62). Draw order is just two lists, `ORDER_FRONT` and `ORDER_BACK` (back = facing NW, N, NE). |
| `scripts/characters/player.gd` | Picks the direction from movement (`_dir_index`, 8-way) and flips between row 0 and row 1 on a timer to fake a walk. No other animations. |
| `scripts/characters/whole_sprite.gd` | NPCs and enemies: one 64×64 PNG, 8 direction columns, one row (idle only). |
| `scripts/ui/inventory_window.gd` | Inventory icons come from each item's `icon` (32×32); the preview draws the S-facing 64×64 frame of each layer. |
| `data/items.json` | Each item has one `art` path (one sheet), plus `slot`, `rarity`, stats and `icon`. |
| `project.godot` | Nearest filtering by default, 2D pixel snap on. Good for pixel art, no change needed. |

### Conflicts between this spec and the current code

Making the art below will need **one code pull request** afterwards (not done yet; this PR is docs
only). What changes:

1. **Frame size 64×64 → 96×96** (`PaperDoll.FRAME`, the sprite offset, the inventory preview).
   64×64 has no room for swords mid-swing, spears, bows or a body lying down.
2. **Sheet layout flips.** Today: columns = directions, rows = frames, one file per item. New:
   **one file per item per animation, rows = directions, columns = frames.** Animations have
   different frame counts, and this layout handles that cleanly.
3. **One fake walk frame → six named animations** (idle, walk, slash, bow, hurt, death), driven by
   one clock inside `PaperDoll` plus a small `data/animations.json`.
4. **Hair becomes its own layer.** Today hair is a "head" item ("No Helmet" = `messy_hair`), so
   putting on a helmet removes your hair choice. Your list has "Head and hair" as one layer; this
   spec splits it so hairstyle (who you are) and helmet (what you wear) can change independently.
5. **`cape` is renamed `back`** (matches your list; room for quivers later).
6. **Draw order becomes a table with one row per direction** instead of front/back, because the
   sword hand and the shield hand swap sides when you turn.
7. **The body becomes a character choice, not an item** (male / female), so it can't be
   unequipped from the inventory.
8. **Item ids change to the names in section 4** (e.g. `mail_shirt` → `chainmail`). Old items with
   no counterpart (`mail_chausses`, `royal_cape`, `gilded_shield`) are dropped or kept as stat-only
   until art exists.
9. **Whole sprites (NPCs, monsters) are not affected** until they get animations; when they do,
   they use the same 96×96 layout as section 3 (one file per animation).
10. The current PixelLab mannequin body (64×64, idle only) becomes the **reference for proportions**,
    not the production body: it gets regenerated at the size below with all animations.

---

## 1. Canvas and frame size

- **Frame: 96 × 96 px.** Every layer, every animation, every direction uses this size. No
  exceptions, not even for long weapons; it's what keeps the layers aligned.
- **Character height: about 60 px** from the soles of the feet to the top of the head (same as the
  knight and the mannequin), on **32 × 32 px** ground tiles.
- **Why 96:** the body sits in the middle 32–40 px. The extra room is for weapons and poses:
  20 px above the head for an overhead swing, 30+ px to each side for a sword or spear, and 16 px
  under the feet for a body falling over in the death animation. 128 would also work but makes
  AI output harder to keep consistent and wastes memory; 64 is too small.
- **Safe area:** nothing may touch the outer 1 px border of a frame. If a pose needs more than the
  frame, shorten the pose; don't grow the frame.
- **Tools that only make 64×64** (e.g. an old PixelLab character): paste the 64×64 frame into the
  96×96 frame so the feet land on the anchor below (offset +16, +18). The cleanup step does this.

## 2. Pivot and anchor (the one point everything lines up on)

| Point | Coordinates in a 96×96 frame | Rule |
|---|---|---|
| **Ground anchor (pivot)** | **(48, 80)** | The point between the feet, where the character stands. The lowest foot pixels sit on **row y = 79**. In Godot the sprite offset is **(-48, -80)**. |
| Head top (idle, facing S) | y ≈ 20 | ±2 px |
| Shoulders | y ≈ 36 | |
| Waist / belt line | y ≈ 52 | Chest armour must cover down to y ≈ 54 (see 5.4) |
| Knees | y ≈ 66 | |
| Body centre line | x = 48 | ±1 px in idle; walking can sway ±2 |

- The anchor never moves between frames, animations or directions. The body moves *around* it
  (bobbing, lunging, falling) but the frame itself never shifts.
- Every equipment layer uses the same anchor as the body because it's drawn on top of the
  body's exact frames.
- Shadow: the game draws its own shadow at the anchor. **Don't paint shadows** into any layer.

## 3. Animations, frame counts and sheet layout

### 3.1 Animations

| Name (file name) | Frames | Speed | Loops | Event frame | Notes |
|---|---|---|---|---|---|
| **`idle`** | **4** | 6 fps | yes | — | Breathing; shoulders move 1 px. |
| **`walk`** | **6** | 10 fps (run: 14 fps, same frames) | yes | — | Full cycle: contact R, down, pass, contact L, down, pass. |
| **`slash`** | **6** | 12 fps | no | hit = frame 4 | Wind-up (1–2), swing (3–4), follow-through (5), recover (6). One-handed; shield arm stays guarding. Spear uses this too (as a sweep). |
| **`bow`** | **6** | 10 fps | no | release = frame 5 | Raise (1), nock (2), draw (3–4), release (5), recover (6). Two-handed: off-hand item is hidden. |
| **`hurt`** | **3** | 10 fps | no | — | Flinch back, hold, recover. |
| **`death`** | **6** | 8 fps | no, holds last frame | — | Stagger, fall, lie still. The last frame must stay inside the frame and above y = 95. |

Total **31 frames per direction** for a full layer.

- **Spear thrust (decision for you):** this spec has the spear use `slash`. If you want a real
  thrust, add a `thrust` animation (6 frames, hit = frame 4) **before** production starts, because
  the body and every armour layer would need it too (6 more frames per direction each).
- More animations later (run, cast, block) are added as new files with the same rules; nothing
  existing has to be redrawn.

### 3.2 Which layers need which animations

Armour and the body need every animation. Hand items only need the ones they're used in.

| Layer | idle | walk | slash | bow | hurt | death |
|---|---|---|---|---|---|---|
| body, hair, head, chest, legs, back | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| main hand: swords, spear | ✓ | ✓ | ✓ | – | ✓ | ✓ |
| main hand: bow | ✓ | ✓ | – | ✓ | ✓ | ✓ |
| off hand: shields | ✓ | ✓ | ✓ | – (hidden) | ✓ | ✓ |

### 3.3 Directions

- **Row order (fixed forever): 0 S, 1 SW, 2 W, 3 NW, 4 N, 5 NE, 6 E, 7 SE.** This is the order the
  game already uses.
- **Minimum production: 4 directions (S, W, N, E).** Preferred final: all 8.
- **Every sheet always has 8 rows**, even in 4-direction production: fill rows 0, 2, 4, 6 and
  leave rows 1, 3, 5, 7 fully transparent. The game uses the nearest filled direction until the
  diagonals exist. Adding diagonals later = filling empty rows, no renaming, no code change.
- **No mirroring.** Don't make E by flipping W: the sword hand would end up on the wrong side and
  the shield would swap arms. Each direction is drawn on its own.

### 3.4 Sheet layout

- **One PNG per layer, per item, per animation.**
- **Columns = frames** (left to right, frame 1 first). **Rows = directions** (order above).
- Sheet size = (96 × frames) wide, 96 × 8 = **768 px tall**. Examples: `idle.png` 384×768,
  `walk.png` 576×768, `hurt.png` 288×768.
- Sprite sheets, not loose PNGs per frame: fewer files, and Godot slices them with
  `hframes`/`vframes`. (Raw AI output can be loose frames; cleanup packs them into sheets.)

## 4. Layers and slots

| # | Slot (code name) | What it holds | Items in the first batch |
|---|---|---|---|
| 1 | `body` | Base body with skin, face, hands, plain dark undergarment (always present so a gap never shows a hole) | male, female |
| 2 | `legs` | Trousers **and footwear** together | cloth_pants (with shoes), leather_boots (plain trousers + leather boots), plate_greaves |
| 3 | `chest` | Torso armour, sleeves, gloves or gauntlets | tunic, chainmail, gilded_plate |
| 4 | `hair` | Hairstyle (a character choice, not loot) | hair_short, hair_long, hair_tied |
| 5 | `head` | Head gear | leather_cap, iron_helm, gilded_helm |
| 6 | `main_hand` | Weapon in the right hand | rusty_sword, iron_sword, epic_sword, bow, spear |
| 7 | `off_hand` | Item in the left hand | wood_shield, iron_shield |
| 8 | `back` | Cloak (later: quiver) | cloak |

- **Male and female share one silhouette ("the rig").** Shoulders, waist, hips, arm and leg
  positions, hands and feet match pixel for pixel in every frame (±1 px). Faces, hair and body
  details differ *inside* that outline. This is what lets one set of armour fit both bodies.
  If the female body has a different outline, every armour item has to be made twice.
- **Helmets and hair:** each head item says whether hair shows under it: `leather_cap` = hair
  shows (the cap is drawn over the crown and covers the top of any hairstyle); `iron_helm`,
  `gilded_helm` = hair hidden.
- **Bow:** two-handed, so the off-hand item is hidden while a bow is equipped.

## 5. Paper-doll rules

### 5.1 Draw order (bottom → top), per direction

| Facing | Order |
|---|---|
| S | back, body, legs, chest, hair, head, off_hand, main_hand |
| SW, W | back, main_hand, body, legs, chest, hair, head, off_hand |
| NW | main_hand, body, legs, chest, hair, head, back, off_hand |
| N | main_hand, off_hand, body, legs, chest, hair, head, back |
| NE | off_hand, body, legs, chest, hair, head, back, main_hand |
| E, SE | back, off_hand, body, legs, chest, hair, head, main_hand |

Why: the right hand (sword) is on the far side when you face west and the near side when you face
east; the cloak covers the body when you face away.

### 5.2 How layers attach

- Nothing "attaches" at runtime. **Every layer is drawn on top of the exact body frames**, at the
  same pixel positions, so stacking frame N of every layer at the same spot lines up by itself.
- **Weapons follow the hand because they're drawn into each frame where the hand is**, frame by
  frame. There are no hand bones or attach points in code.
- **The body hides things for you:** if part of a weapon or cloak should be hidden behind the body
  in a frame, erase those pixels from that layer's frame. This works because the body is the
  same for every item.

### 5.3 Swapping equipment in game

Equipping an item just swaps that slot's textures; the clock (animation name, frame, direction)
keeps running, so the new item picks up on the same frame. No animation restarts, nothing else
changes.

### 5.4 No gaps between pieces

- The chest layer **overlaps the legs layer by 2–3 px** at the waist (down to y ≈ 54) and is
  drawn on top.
- Sleeves and gloves belong to `chest`, footwear to `legs`, so each joint is covered by exactly
  one piece.
- The body's undergarment means any 1 px seam shows dark cloth, not a hole.
- Helmets cover the whole crown and the hairline.

## 6. File names and folders

```
art/
  characters/
    paperdoll/
      body/male/idle.png, walk.png, slash.png, bow.png, hurt.png, death.png
      body/female/...
      hair/hair_short/...            (same six files)
      head/leather_cap/...
      chest/chainmail/...
      legs/plate_greaves/...
      main_hand/rusty_sword/idle.png, walk.png, slash.png, hurt.png, death.png
      main_hand/bow/idle.png, walk.png, bow.png, hurt.png, death.png
      off_hand/wood_shield/...
      back/cloak/...
    whole/<name>/idle.png, walk.png, ...   (NPCs and monsters once animated)
  ui/icons/<item_id>.png              (32×32)
  incoming/<batch-name>/...           (raw AI output; Claude cleans it and moves it into place)
data/
  items.json                          (item → slot, stats, icon; art folder = paperdoll/<slot>/<item_id>/)
  animations.json                     (frames, fps, loop, event frame per animation)
```

- Lower case, words joined by `_`, no spaces. Item folder name = item id.
- Animation file names are exactly `idle`, `walk`, `slash`, `bow`, `hurt`, `death` (+ `thrust`
  if added).

## 7. Godot implementation (for the follow-up code PR)

Keep the current architecture; it's already the simplest one that works.

- **Node tree:** `Player (CharacterBody2D)` → `Body (Node2D)` → `PaperDoll (Node2D)` → one
  `Sprite2D` per slot (8). The shadow stays a sibling under the body.
- **Sprite2D, not AnimatedSprite2D.** Eight AnimatedSprite2Ds each run their own timer and drift
  apart, and each item would need a SpriteFrames resource. One clock + Sprite2D frames stays in sync.
- **One clock:** `PaperDoll` holds `anim`, `frame`, `facing`. `_process` advances `frame` using
  `animations.json`, then sets every layer's `frame = row * hframes + frame`, where
  `row = facing` (or the nearest filled direction). Every layer gets the same numbers, so they
  can't fall out of step.
- **Textures:** each layer loads `paperdoll/<slot>/<item>/<anim>.png` when the item or the
  animation changes (cached); `hframes` = frame count, `vframes` = 8. If an item is missing an
  animation it should have, the layer hides for that animation and logs a warning.
- **Events:** when the clock passes an event frame (`slash` hit, `bow` release) `PaperDoll` emits
  `anim_event(name)`; combat listens for it. No AnimationPlayer needed. (An AnimationPlayer can
  drive the same `frame` property later for cutscenes; not needed now.)
- **Direction selection:** keep `player.gd`'s `_dir_index` (8-way). With 4-direction art,
  SW/SE fall back to S and NW/NE to N.
- **Import settings** (Import dock, set once as the preset for `art/characters/`): Compress mode
  **Lossless**, Mipmaps **off**, Filter **Nearest** (project default already), Fix Alpha Border
  **on**, Premult Alpha off, Detect 3D off. PNG, RGBA, 8 bit.

## 8. How to make the art with AI

### 8.1 Which tool for what

- **PixelLab: animated body and gear layers.** It makes 4/8-direction characters, animates them,
  and has equipment tools (wear an item, put equipment on an animation, split an outfit into
  separate items, fit hair under headwear), so it's the best fit for aligned paper-doll layers.
  Confirm in the pilot batch that its split items come out on the same canvas and frames as the body.
- **ChatGPT: icons, concept art, and whole-sprite walk cycles for NPCs and monsters** (section 12).
  It can't keep separate gear layers pixel-aligned over 31 frames × 8 directions, so don't use it
  for paper-doll layers.
- **Fallback for any tool that can only draw a dressed character:** generate the dressed animation
  starting from the *exact* base-body frames (same poses), and Claude extracts the gear layer by
  taking only the pixels that differ from the base body, then cleans it up.

### 8.2 The order things are made in (consistency comes from this order)

1. **Base body (male) first, all six animations, all directions.** This is the rig. Nothing else
   starts until it passes validation in game.
2. **Female body** drawn over the male rig's outline (same frames, same silhouette).
3. **Every gear item is made on top of the male body's exact frames**, one item at a time, never
   freehand. That's what keeps the anchor, pose and hand positions identical.
4. **Icons** last (32×32, one per item).

### 8.3 Prompt templates

**Shared style block** (paste at the start of every prompt):

> Pixel art game sprite for a dark, gritty medieval fantasy tactics RPG. High-angle top-down
> three-quarter view (camera about 60° down: you see the top of the head and shoulders and the
> front of the body). Realistic proportions, not chibi. Character about 60 pixels tall.
> 1-pixel dark outline, muted earthy palette (browns, greys, dull greens, worn steel), soft light
> from the top left, high-bit detailed shading, crisp hard pixels with no blur, no anti-aliasing,
> no painted shadow on the ground. Match the attached knight reference in proportions, detail level
> and colours.

**Base body:**

> [style block] A plain base body for a modular equipment system: [male / female] adult, bald or
> short cropped hair, neutral face, wearing only a plain dark-grey undershirt and shorts, bare
> feet, empty hands relaxed at the sides, standing on the ground point. Same silhouette as the
> attached rig [for the female body: attach the male body].
> Animation: [idle / walk / slash / bow / hurt / death] — [description from section 3.1].
> Directions: [S, W, N, E] (or all 8). Canvas 96×96 per frame, feet bottom on row 79, centred at x 48.

**Equipment item on the body:**

> [style block] Using the attached base body animation exactly (same poses, same pixel positions,
> same frames), dress the character in [item: e.g. "worn riveted chainmail shirt with leather
> trim, sleeves to the wrist"]. Change nothing else: same body, same pose, same canvas.
> [For weapons: "held in the right hand, following the hand in every frame".]
> [For shields: "strapped to the left forearm, following it in every frame".]

**Icon:**

> [style block] Inventory icon, 32×32, of [item], three-quarter angle, centred, 1-pixel dark
> outline, transparent background, same colours and materials as the attached sprite.

### 8.4 Delivery rules for any tool

- Transparent background, **or** a flat #FF00FF magenta background with no gradient or glow.
- Hard pixels only. If the tool upscales, Claude finds the real pixel grid and brings it back to
  1:1 with nearest-neighbour. Never resize with smoothing.
- Name raw files `<item>_<anim>_<direction>.png` or put one sheet per animation, and drop them in
  `art/incoming/<batch>/`.

## 9. Cleanup before an asset counts as production-ready

Claude does these (tools to be added under `tools/`):

1. Key out the background (magenta and its pink fringe); alpha is only 0 or 255.
2. Recover the true pixel grid and scale to 1:1 (nearest only).
3. Place each frame in a 96×96 cell on the anchor (48, 80); pack into the sheet layout (3.4).
4. For gear made as a dressed character: subtract the base body to get the layer alone.
5. Check outlines are 1 px and dark; remove stray single pixels.
6. Clamp colours to the shared palette if they drift (optional, for consistency).
7. Run the validation checklist (section 11), make a contact-sheet preview, then wire it into
   `data/items.json`.

## 10. Production volume (so the size of the job is clear)

| | Frames per direction | 4 directions | 8 directions |
|---|---|---|---|
| Full layer (body, hair, head, chest, legs, back) | 31 | 124 | 248 |
| Sword, spear, shield (no `bow`) | 25 | 100 | 200 |
| Bow (no `slash`) | 25 | 100 | 200 |

First batch (2 bodies, 3 hair, 3 head, 3 chest, 3 legs, 1 back = 15 full layers; 5 hand items +
2 shields = 7 partial layers): about **2,560 frames at 4 directions, 5,120 at 8.** That's why the
pilot below comes first.

## 11. Asset validation checklist

A layer is accepted only if every box is ticked:

- [ ] File is at `art/characters/paperdoll/<slot>/<item_id>/<anim>.png` with the exact name.
- [ ] Sheet width = 96 × the animation's frame count; height = 768 (8 rows).
- [ ] Rows in order S, SW, W, NW, N, NE, E, SE; unused diagonal rows are fully transparent.
- [ ] Background fully transparent; no magenta or pink pixels; alpha only 0 or 255.
- [ ] Nothing touches the outer 1 px of any frame.
- [ ] Body: lowest foot pixel on row 79, centred on x = 48 (±1) in every idle frame.
- [ ] Stacked on the base body, every frame lines up: no gaps at waist, neck, wrists or ankles;
      nothing floats off the body.
- [ ] Weapon is in the hand in every frame; shield stays on the left forearm.
- [ ] Helmets, armour, boots and cloak don't jump or slide between frames (only move with the body).
- [ ] Matches the knight reference: outline, palette, light direction, detail level.
- [ ] No ground shadow painted in.
- [ ] Icon exists at `art/ui/icons/<item_id>.png`, 32×32, transparent.
- [ ] Looks right in game: walk all 8 directions, play every animation, swap the item on and off
      mid-animation.

## 12. Quick start: ChatGPT walking animations for the current characters

Use this now for the **whole-sprite** characters already in the game (village elder / Brom,
warrior, knight, brigand, dark knight captain, wolf). They're single images, not layers, so
ChatGPT can do them. (The paper-doll player body should come from PixelLab, section 8.1.)

**Do one character and one direction per request.** Attach that character's current sprite (the
facing you want) as the reference.

> [style block from 8.3]
> Create a 6-frame walking animation of the attached character, facing [south / west / north /
> east], as a single horizontal strip of 6 frames side by side, evenly spaced, each frame the same
> size, on a flat #FF00FF magenta background with no shadow, glow or gradient.
> Keep the character identical in every frame: same size, outfit, colours, outline and proportions
> as the reference. Only the legs, arms and a slight 1-pixel body bob change.
> The feet stay on the same ground line in every frame, and the character doesn't move left or
> right across the frame (it walks in place).
> Frames: 1 right foot forward touching down, 2 weight down on right foot, 3 left leg passing,
> 4 left foot forward touching down, 5 weight down on left foot, 6 right leg passing. Arms swing
> opposite to the legs. [Weapon/shield: stays in the same hand in every frame.]
> Crisp pixel art, hard edges, no blur, no anti-aliasing.

For the wolf, replace the frame list with: "a 6-frame four-legged trot cycle: diagonal leg pairs
move together, head level, tail relaxed."

**What to send back:** save each strip as `<character>_walk_<direction>.png`
(e.g. `brigand_walk_west.png`) in `art/incoming/walk/`. Claude then finds the pixel grid, keys out
the magenta, lines every frame up on the feet anchor, and packs them into
`art/characters/whole/<character>/walk.png` (rows S, SW, W, NW, N, NE, E, SE; diagonals empty
until made).

Start with **S, W, N, E** for one character, check it in game, then do the rest.

## 13. Recommended first production batch (the pilot)

**Goal:** prove the whole pipeline (generation → cleanup → Godot) on a small set before making
thousands of frames.

**Generate together, in this order, all from the same base-body frames:**

1. **Male base body**: all 6 animations, 4 directions (S, W, N, E). Everything else is drawn on these exact frames.
2. **hair_short**: all 6 animations.
3. **tunic** (chest): all 6.
4. **cloth_pants** (legs, with shoes): all 6.
5. **rusty_sword** (main hand): idle, walk, slash, hurt, death.
6. **wood_shield** (off hand): idle, walk, slash, hurt, death.
7. **bow** (main hand): idle, walk, bow, hurt, death.
8. Icons for items 2–7 (the ChatGPT stock icons in `art/ui/icons/` can be used if they pass validation).

That's the villager starter outfit plus both attack types: every animation and every layer type
except head gear and back gets tested. About 870 frames.

**Then:** Claude makes the code PR from section 7 and puts the pilot in game. If it holds up
(swapping sword ↔ bow mid-walk, no gaps, nothing sliding), batch 2 is the rest of the list in
[`docs/character-asset-checklist.md`](docs/character-asset-checklist.md), then the 4 diagonal directions for everything.
