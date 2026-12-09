# Editing guide: zones, dialogue and quests

Everything in this guide is plain files or the in-game editor. You don't need to touch any code.

Always run the game from the Godot editor (F5). Saving from the map editor only works that way.

## Map editor (F1)

Press **F1** in game to open the editor. Press **F1** or **Esc** to go back to playing.

| Do this | How |
| --- | --- |
| Look around | WASD or arrows, middle mouse drag, mouse wheel to zoom |
| Paint ground | **Ground** tool, pick a kind, left click or drag. Right click paints grass |
| Make hills and walls | **Height** tool: left click raises one level, right click lowers. Shift + click sets cells to the level in the box |
| Make a hill you can walk up | Put **Stairs / ramp** (Ground tool) on one edge. Players can also jump up one level |
| Brush size | The brush menu under Ground and Height (1x1 up to 5x5) |
| Place a building or prop | **Object** tool, pick from the list, click. Untick "Blocks walking" for things like flowers |
| Place someone who just stands there | **Character** tool. Press **R** over them to turn them |
| Place a villager you can talk to | **Villager** tool: type a name, pick a look, click. **Save** makes their dialogue file |
| Place enemies | **Enemy** tool: type a group name, pick a type, click. A group fights together; beating it sets `defeated_<group>` |
| Add a building plot | **Plot** tool: set its size, click. Plots in the home camp can be built on |
| Place a chest | **Chest** tool: set the gold and item ids, then click |
| Link two zones | **Exit** tool: pick the zone it leads to, click. Put an exit in the other zone leading back, and you'll arrive next to it |
| Move the player start | **Start** tool (the yellow flag) |
| Remove something | **Erase** tool, or right click with any placing tool |
| Undo | Ctrl+Z |
| Save | Ctrl+S or the Save button |
| New zone | **New zone** button: give it a name and a size |
| Switch zone | The menu at the top of the panel (saves the current zone first) |

Each zone is a folder in `zones/`:

- `map.txt` holds the ground: a height grid and a kind grid. You can edit it by hand too.
- `zone.json` holds the zone's name, the player start, and every placed thing.

The game starts in `home_camp`. To start somewhere else, change `START_ZONE` at the top of `scripts/main.gd`.

## Dialogue

Each villager talks from a text file in `dialogue/`, named after them, such as `dialogue/brom.txt`. After you edit a file, run the game again to hear the new lines. Every file starts with a short reminder of the format.

```
[start ? done:ridge_chest]
Stay sharp out there.
> Goodbye. -> end

[start]
Ah, you're up. Good. Welcome to what passes for a town.
> Who are you? -> who
> Goodbye. -> end

[who]
Brom. I led the old town council, before the war took the town.
-> start
```

- `[start]` is where a conversation begins. You can have several starts with conditions. The game uses the first one, from the top, whose condition is true, so put special cases first.
- `[any_name]` is another part of the conversation. A choice or `->` leads to it.
- Each line of text is one line of speech. Start a line with `Name:` to have someone else say it.
- `> Choice text -> part` gives the player a choice. `-> end` closes the conversation.
- `> Choice text {condition} -> part` only shows that choice when the condition is true.
- `-> part` jumps straight to another part.
- `@set flag` and `@clear flag` turn a flag on or off.
- `@quest start quest_id` starts a quest from `data/quests.json`.
- `@give item_id` gives an item, and `@gold 10` gives gold.

**Conditions** are built from these parts:

- `flag` means the flag is on.
- `!flag` means the flag is off.
- `quest:id` means the quest is in progress.
- `done:id` means the quest is finished.
- `a & b` means both are true.

**Automatic flags** are set by the game:

- `talked_brom` is set after your first talk with Brom. It uses the dialogue file's name.
- `ridge_chest_opened` is set when you open that chest. It's the chest's id plus `_opened`.
- `done_ridge_chest` is set when that quest is finished.

Lines marked **(Placeholder)** are yours to rewrite.

## Quests

Quests live in `data/quests.json`:

```json
"ridge_chest": {
  "name": "The chest on the ridge",
  "giver": "Brom",
  "description": "Brom says Old Tomas left a chest up on the ridge.",
  "steps": [
    {"text": "Find the chest on the ridge south of the gate", "done_when": "ridge_chest_opened"},
    {"text": "Tell Brom what you found", "done_when": "ridge_reported"}
  ],
  "reward": {"gold": 10, "items": []}
}
```

- A dialogue line `@quest start ridge_chest` starts the quest.
- Each step is done when its `done_when` condition is true, in order. It usually names a flag that a chest or a dialogue `@set` turns on.
- When the last step is done, the reward is paid and `done:ridge_chest` becomes true.
- Press **Q** in game for the quest log. The current step of each quest also shows in the top left.

To make a new quest:

1. Add it to `quests.json`.
2. Give someone a line with `@quest start your_id`.
3. Have dialogue or chests set the flags its steps wait for.

## Game data files

All in `data/`. Change the numbers, run again.

| File | What it holds |
| --- | --- |
| `units.json` | Enemy and guard stats: hp, attack, defense, move, speed, range, xp and gold |
| `buildings.json` | What can go on a plot: cost, work, daily output, housing, defense |
| `villagers.json` | Starting villagers, people who may arrive, and what each trait does |
| `events.json` | Things that can happen overnight, how often, and their effects |
| `recipes.json` | What Garrick's forge can make and what it costs |
| `sites.json` | Expedition sites, what they give, and which quest opens them |
| `quests.json` | Quests (see above) |
| `items.json` | Gear: slot, damage or armor, art and icon |

Dialogue actions added for the full game: `@open council`, `@open craft`, `@recruit Name`,
`@dismiss Name`. Conditions added: `can_recruit:Name`, `in_party:Name`, `built:forge`.
Zone things added: `enemy`, `plot`, `bed` (sleep spot), and `"ally": true` on a figure makes a
guard who joins nearby fights.

## Testing without a person (for Claude)

`scripts/debug/autotest.gd` drives the game and saves screenshots. It runs only when the game is started with `-- --autotest=talk` (or `play`, `editor`, `travel`) and `--shots=<folder>`. Normal play never uses it.
