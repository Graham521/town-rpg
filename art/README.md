# Art folder

Characters are built as **layered "paper doll" sprites**: a base body, with each piece of gear
on its own sheet of the exact same size. The game stacks the layers, so a new chestplate or sword
is one new sheet instead of a whole new character, and upgrades show up on the character.

> **Sizes are TBD until the art style is picked.** Anything marked TBD gets filled in from
> `docs/style-guide.md` once Justin chooses a style.

## Folder layout

```
art/
  characters/bodies/   base bodies (skin tones, body types), no gear
  gear/head/           helmets, hats, hoods
  gear/chest/          armour and shirts
  gear/legs/           trousers, leg armour
  gear/feet/           boots
  gear/hands/          gloves, gauntlets
  gear/weapons/        main-hand weapons (swords, axes, staffs)
  gear/offhand/        shields, books, torches
  gear/back/           capes, backpacks
  npcs/                full NPC sprites (one sheet each; NPCs don't change gear)
  monsters/            enemies
  tiles/               ground and wall tilesets
  props/               chests, trees, rocks, furniture, signs
  ui/                  icons, portraits, windows, fonts
  templates/           blank template sheets to copy when making a new sprite
  references/          style reference images to give the AI on every generation
```

## Naming

- Lowercase, words separated by underscores, no spaces: `iron_chest.png`, `brom.png`.
- Gear: `<material or tier>_<slot>`: `leather_head.png`, `iron_chest.png`, `rusty_sword.png`.
- Bodies: `body_<variant>`: `body_light.png`, `body_dark.png`.
- NPCs: their name: `brom.png`.
- Keep the source file next to the export with the same name: `iron_chest.aseprite` (or `.pxo`,
  `.psd`) beside `iron_chest.png`. Raw AI output you might reuse can go beside it as
  `iron_chest_raw.png`.

## Sprite sheet template

Every character, gear and NPC sheet follows the same grid so the layers line up:

| Setting | Value |
|---|---|
| Frame size | **TBD** |
| Rows (one per facing) | down, up, left, right *(left may be a mirrored right; TBD)* |
| Columns (frames per walk cycle) | **TBD** |
| Origin | feet at the bottom centre of each frame |
| Background | transparent |
| Palette | **TBD**, from the style guide |

A gear sheet draws **only that item**, in the same pose and position as the body underneath, on
an otherwise transparent sheet. A blank template sheet will go in `templates/` once the frame
size is fixed.

## Adding art

1. Generate or draw it, using the images in `references/` so it matches the style.
2. Clean it up: fix it to the pixel grid, the frame size and the palette.
3. Save the PNG (and its source file) in the right folder with the right name.
4. Push it, and ask a thread to wire it into the game.

Godot creates a `.import` file next to each PNG when it opens the project. Commit those too.
