# Town RPG

A top-down town RPG made in Godot 4.7. Start with [CLAUDE.md](CLAUDE.md) for the build order,
status and working rules, and [art/README.md](art/README.md) for how art goes in.

## Current prototype: Step 3, Home base

Steps 1 to 3 of the 14-step build order in the Game Design Document (combat moved to step 4).

**Step 3, Home base:** you start in the camp north of the town wall: a **town hall**, four
**tents** around a fire, a well, and **3 villagers you can talk to** (E): **Brom** the elder in
front of the hall, **Garrick** the smith at his anvil, and **Mara** who keeps the stores. All
placeholder art from the ChatGPT sheets (tents drawn in code).

**Step 2, Explore:** go out the gate to the forest, find the **chest** up on the ridge east of
the path (ramp or jump), loot **25 Gold and a Rusty Sword**, and equip the sword from the
inventory (I). Brom and Garrick say something new afterwards.

**Step 1, Foundation** set up the base every later step builds on:

- **High-angle camera** that follows you up close and zooms out **only as far as you've explored**.
- **Terrain with real height levels**: the town wall, a watchtower, a forest ledge and a hill,
  joined by stairs and ramps. Height lives in the map data, so movement (and combat in step 3)
  use the same rule.
- **Fog** over land you haven't explored yet.
- **Paper-doll character**: the player is built from 7 stacked gear layers. Press **I** for the
  inventory and click items to equip or take them off; each piece changes on the character.
- **Run and jump**: hold Shift to run, Space to jump. A jump climbs one level onto a ledge, hill
  or rock (walls and towers still need stairs), and you can drop down off ledges.
- **Whole-sprite NPCs**: Brom (your PixelLab village elder) by the gate, your PixelLab warrior beside the gate, and your PixelLab knight guarding the tower.
- **Your art**: grass, dirt, stone and water tiles (a small pond to the south-east), and the PixelLab mannequin as the player. Gear has no art on the character for now, but the inventory shows each item's icon (see `art/README.md`).
- **Placeholder outfits**: until real gear layers exist, the player wears a whole ChatGPT outfit picked by chest armour: Linen Tunic = villager, Mail Shirt = soldier, Gilded Plate = hero (F2 gives all test gear). Take the chest armour off to see the Style D base body (2-frame idle). An archer stands on the wall and a spearman by the gate.
- **Placeholder sheet extras**: farmer and merchant outside the gate, a skeleton and gravestone by the ruined pillar, a brigand archer and torch bandit in the camp, a giant rat by the pond, a signpost, a cart, oak trees and flowers/mushrooms/logs. More cut-outs (buildings, props, UI) wait in `art/placeholder/` for later steps.
- **ChatGPT stock art**: mixed pines, rocks, bushes, stumps, a new chest, torches and barrels by the gate, and a brigand camp to the south-west (brigand, dark knight captain, wolf). They just stand there until combat in step 3.
- **Combat preview** (C): the camera pulls back and your movement range appears on the terrain,
  respecting heights. Real turn-based combat comes in step 3.

Some art is still placeholder (wall faces, stairs, cliff faces). Swap any image by saving a new PNG with the
same name: see `art/README.md`.

## How to play it

1. Install **Godot 4.7** (standard version, not .NET) from https://godotengine.org/download
2. Download this repo (Code > Download ZIP, or `git pull` in your clone) and unzip it if needed.
3. In Godot's Project Manager click **Import**, pick `project.godot`, then **Import & Edit**.
4. Press **F5** (or ▶ top right).

## Controls

| Key | Does |
|---|---|
| WASD or arrow keys | Move (8 directions) |
| Shift (hold) | Run |
| Space | Jump |
| E | Talk, open chests. E or Space moves dialogue on |
| I | Inventory: click a bag item to equip it, click an equipped item to take it off. I or Esc closes |
| F2 | Testing only: put one of every gear item in your bag |
| Mouse wheel, or - and = | Zoom out and in |
| Tab | Jump to the overview of everything explored, Tab again to come back |
| C | Combat preview on and off |

## Things to test

**Step 3**

1. You start in the plaza by the fire. Walk around the town hall and the tents: you can't walk
   through them, and walking behind the hall hides you.
2. Talk to Brom, Garrick and Mara (stand next to each, E). They turn to face you.
3. Walk south through the gate to the forest; the guards stand by the gate and on the wall.

**Step 2**

1. Talk to Brom (stand next to him, E). He turns to face you.
2. Find the chest on the ridge. You need to be up on the ridge next to it for the E prompt.
3. Open it: you get "+25 Gold" and "Rusty Sword" popups and a message. Gold shows top left.
4. Press I and click the Rusty Sword to equip it: the wooden club goes back in the bag and the
   sword shows on your character. Gold shows in the inventory too.
5. Talk to Brom again: new lines.

**Foundation (still worth a quick check)**

1. **Height:** go out the gate and south down the path, then east to the raised ledge. Walking into its edge
   stops you; the ramp on its west side walks you up. Now **jump** (Space while moving into the
   edge) to hop up anywhere. Jump again onto the rocky hill. Walk off the edge to drop down.
2. **Wall:** the stairs west of the gate (on the forest side of the wall) lead up onto the wall top. Walk along it
   to the tower, where the second knight stands. Walk in front of and behind the tower and trees:
   they should cover you correctly.
3. **Walls need stairs:** try jumping onto the wall from the forest: you shouldn't get up.
   You also can't jump down off the wall (too high). The rock outcrop in the south-west has no
   stairs but you can jump onto it.
4. **Run:** hold Shift. Running and jumping together should feel snappy; tell me what to tune
   (speed, jump height, air time are at the top of `scripts/characters/player.gd`).
5. **Fog and zoom:** at the start you can barely zoom out. Explore, then zoom out again: the
   limit grows with what you've seen. Tab shows everything explored.
6. **Inventory:** press I. Click bag items to equip them (the old piece goes back to the bag),
   click equipped items to take them off. The preview, Armor and Damage update. Close with I.
7. **Combat preview:** press C on the ground, on the ledge and on the wall. The blue outline
   should follow the height rule (no range through cliffs, only via stairs).

Tell me anything that looks or feels wrong, plus any red errors in Godot's Output panel.

## What's where

| File | What it does |
|---|---|
| `maps/darkwood_edge.txt` | The map: a height grid and a kind grid (grass, path, rock, wall, stairs, tree, boulder). Edit it to change the map |
| `data/items.json` | Every gear piece: name, slot, rarity, stats and which image it uses |
| `scripts/main.gd` | Builds the scene, starting gear, controls |
| `scripts/world/map_data.gd` | Loads the map; the height rule (`can_step`), fog, movement range |
| `scripts/world/terrain.gd`, `terrain_row.gd` | Draws tiles, cliff and wall faces, fog and the range outline, row by row so depth works |
| `scripts/world/camera_rig.gd` | Follow camera, zoom limits from explored area, overview, combat pull-back |
| `scripts/characters/paper_doll.gd` | Layered character with swappable gear |
| `scripts/characters/whole_sprite.gd` | One-image characters (NPCs, villagers, enemies) |
| `scripts/characters/player.gd` | Walking, running and jumping on the height map |
| `scripts/data/item_db.gd` | Reads `data/items.json` |
| `scripts/ui/hud.gd` | On-screen info, gold, the E prompt, the dialogue box, equipped gear |
| `scripts/ui/inventory_window.gd` | The I inventory: character preview, equipment slots, bag, gold |
| `scripts/characters/npc.gd` | Villagers you talk to (Brom's lines are in `main.gd`) |
| `scripts/world/loot_chest.gd` | Chests that open once and give gold and items |
| `tools/make_placeholders.py` | Regenerates the placeholder art (overwrites real art, don't run it now) |
| `tools/import_pixellab.py` | Turns a PixelLab export folder into a game sprite sheet |
| `tools/preview_map.py` | Renders a map to a PNG without opening Godot |
