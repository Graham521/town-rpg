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
  can now run Godot 4.7 in the cloud too: download `Godot_v4.7-stable_linux.x86_64.zip` from the
  godotengine GitHub releases, run `--headless --import`, then the scripted checks in
  `scripts/debug/autotest.gd` under `xvfb-run` with `--rendering-driver opengl3 -- --autotest=talk`
  (or play, editor, travel) and `--shots=<folder>` for screenshots. Run them before every PR, and
  still list in the PR what Justin should test.

## Build order

Work follows the **Town RPG roadmap** (https://claude.ai/artifact/1p3xTT5edr7YB1ZFqwcsbw): 7 phases
of small numbered milestones. Each milestone is its own thread and pull request. The design doc's
14-step list maps onto the phases.

| Milestone | Status |
|---|---|
| Foundation, Explore, Home base (old steps 1 to 3) | Built (PRs 1 and 3) |
| Phase 1: map editor (F1), zones with exits, dialogue files, quests and flags | **Built, waiting on Justin's test** |
| Phases 2 to 7 | **Experiment** on branch `full-game-experiment` (whole loop + Act 1 on placeholder art). Pre-experiment version kept on branch `snapshot-v0-phase1` |

## Status

- The Godot project is at the repo root (`project.godot`, `main.tscn`, `scripts/`, `zones/`,
  `dialogue/`, `data/`, `art/`, `tools/`). The README lists controls and what to test.
- **Content is data, not code.** Maps and everything placed on them live in `zones/<id>/`
  (map.txt + zone.json, written by the in-game map editor), villager talk lives in `dialogue/`,
  quests in `data/quests.json`. Justin edits these himself; `docs/editing-guide.md` explains the
  formats. Don't hard-code NPCs, props or lines in scripts.
- **Game systems (experiment):** `scripts/combat/` (Battle, BattleHud, CombatUnit), `scripts/game/`
  (Town: days, resources, plots, queue, villagers, events, expeditions, raids; SaveGame),
  `scripts/ui/town_window.gd` (council, build, craft, report), `scripts/ui/menu_screen.gd`. Numbers
  live in `data/units.json`, `buildings.json`, `villagers.json`, `events.json`, `recipes.json`,
  `sites.json`. Act 1 zones came from `tools/make_act1_zones.py` (don't rerun; edit in game).
  Autotest scenarios: play, talk, editor, travel, combat, town, act1 (act1 takes ~4 minutes).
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
| `scripts/` | GDScript: `world/` (map, zones, terrain, camera, chest), `story/` (dialogue, flags, quests), `editor/` (map editor), `characters/`, `ui/`, `data/`, `debug/` (autotest) |
| `zones/` | One folder per zone: `map.txt` (height + kind grids) and `zone.json` (placed things) |
| `dialogue/` | One conversation file per villager |
| `data/items.json`, `data/quests.json` | Gear and items; quests |
| `art/` | Game art in place; `art/incoming/` holds Justin's raw drops. Rules in `art/README.md` |
| `tools/` | Python helpers (art import, map preview, old placeholders) |
| `docs/` | Editing guide (zones, dialogue, quests), style guide and other notes |
