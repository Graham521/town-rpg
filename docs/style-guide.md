# Style guide

**Status: placeholder.** The art style hasn't been picked yet. When Justin chooses one of the five
mockups, this file becomes the rules every piece of art follows, and the art pipeline in
`art/README.md` gets its TBD values from here.

## Leading direction (not final)

**HD-2D:** pixel-art characters and props in a lit 3D scene (real-time lights, shadows, depth of
field), with a **moodier, less cozy** feel. Justin is leaning this way but hasn't locked it in.
If it's confirmed, the open questions include sprite size, how the 3D scene is built in Godot,
and how layered gear sprites sit in that scene.

## Other candidates considered

Other looks mocked up: painted 2D, cutout/skeletal 2D, low-poly 3D, pixel art with shader effects.

Pixel styles mocked up:

| Style | Character size |
|---|---|
| A: Cozy | 16×32 |
| B: Chibi | 32×32 |
| C: Heroic | 32×48 |
| D: Dark fantasy | 32×48 |
| E: Hi-bit | 48×64 |

## Fixed requirements (whatever style wins)

- 3/4 top-down view.
- Gear (armour, weapons) must visibly change the character and read as an upgrade.
- Characters use layered paper-doll sheets (body plus one sheet per gear slot).
- Final art is AI-generated, then cleaned up to the grid and palette below.

## To fill in once the style is picked

- **Chosen style:**
- **Tile size:**
- **Character frame size:**
- **Palette:** (hex values, and a palette image in `art/references/`)
- **Outline:** (colour, thickness, inside or outside)
- **Shading and light direction:**
- **Shadows:**
- **Reference images:** (files in `art/references/`)
- **AI prompt template:** (the wording to reuse for every generation)
