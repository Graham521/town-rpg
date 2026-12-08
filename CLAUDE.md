# CLAUDE.md: read this first

This is the handoff note for every Claude session that works on this game. Read it before you
change anything, and update the **Status** section at the end of each build layer.

## The game

- **What it is:** a top-down town RPG. The player explores, talks to townsfolk, takes quests and
  gears up. Town workers do the gathering (the player never chops or mines); quests open up
  gathering sites.
- **Design doc (source of truth):** https://claude.ai/artifact/DSMkUpe6WM6Vrx3nKuzuDg
  Design decisions live there. Don't change them in code. If something in the doc looks wrong or
  unclear, ask Justin.
- **Engine:** Godot **4.7**, standard build (not .NET), GDScript. Keep `config/features` in
  `project.godot` at 4.7.
- **Who tests:** Justin plays every change on his own PC in Godot before merging. Claude sessions
  can't run Godot, so say clearly in each PR what to test and how.

## Build order

The game is built one step at a time, following the 14-step build order in the design doc and the
approved plan (https://claude.ai/artifact/WpSGDQhrZ6ZUhj96D6DP9d). Each step is its own thread and
its own pull request.

| Step | Status |
|---|---|
| 1. Foundation: height-level terrain, explored-area camera, fog, paper-doll player, inventory (I), run and jump | **Done** (tested by Justin) |
| 2. Explore: talk to Brom, loot the chest on the ridge (25 Gold + Rusty Sword) | **Built, waiting on Justin's test** |
| 3. Home base: starting camp with a town hall, tents and 3 villagers to talk to (Brom, Garrick, Mara) | **Built, waiting on Justin's test** |
| 4. Combat: FFT-style grid tactics with tile heights, in place where you stand (moved back by Justin, Dec 2026) | Next |
| 5 to 14 | Not started. See the design doc |

## Status

- The Godot project is at the repo root (`project.godot`, `main.tscn`, `scripts/`, `maps/`,
  `data/`, `art/`, `tools/`). The README lists controls and what to test.
- Justin's art in use: PixelLab mannequin (player base body), village elder (Brom), warrior (gate
  guard), knight (tower guard), his grass, dirt, stone and water tiles, and a ChatGPT stock batch
  (props, decor, chest, icons, brigand camp enemies; town buildings saved in `art/town/` for later).
  Wall faces, stairs and cliff faces are still placeholder.
- **Gear has no art right now.** The old blocky gear didn't fit the PixelLab body and was moved to
  `tools/old_placeholders/`. Gear still equips and adds stats. Real layers come from PixelLab's
  paper-doll mode on the same mannequin.

## Art

- **Style (decided Dec 2026):** high-angle top-down dark pixel art, gritty and muted, dark
  outlines, crisp pixels. 32×32 tiles, characters about 64 px tall in 64×64 frames, 8 facings.
  Real stacked height levels (walls, towers, hills) you can walk on, in exploring and combat.
  Justin's PixelLab knight is the style anchor. HD-2D was dropped. `docs/style-guide.md` is older
  than this decision; the design doc's Art section wins.
- **Gear must visibly change the character.** The player and ALL villagers (any villager can be
  recruited) are paper dolls: one shared base body plus one sheet per gear slot (body, legs,
  chest, head, main hand, off hand, cape). Whole sprites only for monsters, animals and unique
  enemies. See `art/README.md`.
- **Art comes from Justin** (PixelLab, ChatGPT). He drops raw files in `art/incoming/`; sessions
  convert and wire them in (`tools/import_pixellab.py`, key out magenta backgrounds, never blur or
  box-downscale), they don't redraw them.

## Working rules

1. **One task per thread, one pull request per task.** Justin reviews and merges every PR. Never
   push straight to `main`.
2. **Change only what the task asks.** Keep diffs small and on topic.
3. **Ask before refactoring**, renaming, moving files, or touching anything unrelated to the task.
4. **Don't change design decisions.** The design doc wins. Ask if you think it should change.
5. **Don't redo the art direction.** Style choices go through Justin and `docs/style-guide.md`.
6. **Keep the game runnable** at the end of every PR, and list how to test it in the PR description.
7. **At the end of each layer,** update the Build order table and Status section above in the
   same PR.
8. Put new art in the folders `art/README.md` describes, using its naming rules.

## Repo layout

| Path | What's there |
|---|---|
| `project.godot`, `main.tscn` | The Godot project (open `project.godot` in Godot 4.7) |
| `scripts/` | GDScript: `world/` (map, terrain, camera, chest), `characters/`, `ui/`, `data/` |
| `maps/` | Text maps (height grid + kind grid) |
| `data/items.json` | Gear and items |
| `art/` | Game art in place; `art/incoming/` holds Justin's raw drops. Rules in `art/README.md` |
| `tools/` | Python helpers (art import, map preview, old placeholders) |
| `docs/` | Style guide and other notes |
