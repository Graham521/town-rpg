extends Node2D
## Step 3, Home base (on top of Foundation + Explore): the map from res://maps/darkwood_edge.txt
## with real height levels, the high-angle camera, fog, a paper-doll player who can run
## and jump, the I inventory, the home base camp (town hall, tents, Brom, Garrick and Mara to
## talk to) north of the wall, and a loot chest up on the ledge in the forest south of the gate.

const MAP_PATH := "res://maps/darkwood_edge.txt"
const REVEAL_RADIUS := 7
const START_CELL := Vector2i(25, 13)    # in the home base plaza
const PREVIEW_STEPS := 4
const BROM_CELL := Vector2i(22, 9)      # in front of the town hall
const CHEST_CELL := Vector2i(30, 31)
const TEST_GEAR_KEY := KEY_F2

## Starting outfit (slot -> item id). Edit freely.
const START_GEAR := {
	"body": "base_body", "legs": "cloth_trousers", "chest": "linen_tunic",
	"head": "messy_hair", "main_hand": "wooden_club", "off_hand": "", "cape": "",
}

var map: MapData
var terrain: Terrain
var world: Node2D
var player: Player
var cam: CameraRig
var hud: Hud
var inventory: InventoryWindow
var gold := 0
var chest_looted := false
var _interact_target: Node = null
## Props and NPCs with the cell they stand on; hidden until that cell is explored.
var _hidden_things: Array = []


func _ready() -> void:
	_setup_input()
	RenderingServer.set_default_clear_color(Color(0.03, 0.025, 0.04))
	map = MapData.load_from_file(MAP_PATH)

	# Everything in "world" is drawn back to front by its Y position on the ground.
	world = Node2D.new()
	world.y_sort_enabled = true
	add_child(world)

	terrain = Terrain.new()
	add_child(terrain)
	terrain.setup(map, world)
	_place_props()

	player = Player.new()
	player.map = map
	player.position = map.cell_center(START_CELL)
	world.add_child(player)
	for slot in START_GEAR.keys():
		player.doll.equip(slot, START_GEAR[slot])
	player.cell_changed.connect(_on_player_cell)
	player.doll.equipment_changed.connect(_update_outfit)
	_update_outfit()

	_place_whole("res://art/characters/whole/knight_anchor.png", Vector2i(8, 20), 0)   # guard on the tower
	_place_whole("res://art/characters/whole/warrior.png", Vector2i(26, 22), 0)   # guard beside the gate
	_place_whole("res://art/characters/whole/spearman.png", Vector2i(20, 23), 0)  # second gate guard
	_place_whole("res://art/characters/whole/archer.png", Vector2i(30, 20), 0)    # archer on the wall
	_place_home_base()
	_place_chest()
	_place_enemies()

	cam = CameraRig.new()
	cam.map = map
	cam.target = player
	add_child(cam)
	cam.make_current()

	hud = Hud.new()
	add_child(hud)
	player.doll.equipment_changed.connect(func(): hud.set_gear(player.doll.equipped))
	hud.set_gear(player.doll.equipped)

	hud.set_gold(gold)

	inventory = InventoryWindow.new()
	inventory.doll = player.doll
	add_child(inventory)
	inventory.closed.connect(func(): player.frozen = false)

	map.explored_changed.connect(func(_a: int, _b: int): _update_hidden())
	map.reveal(START_CELL, REVEAL_RADIUS)
	_update_hidden()
	cam.snap_to_target()


func _process(_delta: float) -> void:
	hud.set_info(player.cell, map.level_at(player.cell), map.kind_at(player.cell), cam.zoom.x)
	_interact_target = null
	if not hud.is_dialogue_open() and not inventory.visible:
		_interact_target = _nearest_interactable()
	hud.set_prompt("" if _interact_target == null else _interact_target.prompt_text())


## Something you can use: next to you (including diagonally) and on your level.
func _nearest_interactable() -> Node:
	if player.is_jumping():
		return null
	for n in get_tree().get_nodes_in_group("interactable"):
		var c: Vector2i = n.cell
		if not n.can_interact():
			continue
		if absi(c.x - player.cell.x) <= 1 and absi(c.y - player.cell.y) <= 1 \
				and map.level_at(c) == map.level_at(player.cell):
			return n
	return null


func _on_player_cell(c: Vector2i) -> void:
	map.reveal(c, REVEAL_RADIUS)
	if cam.in_combat:
		_show_range()


func _unhandled_input(event: InputEvent) -> void:
	if inventory.visible:
		return
	if hud.is_dialogue_open():
		if event.is_action_pressed("interact") or event.is_action_pressed("jump"):
			hud.advance_dialogue()
			if not hud.is_dialogue_open():
				player.frozen = false
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("interact"):
		if _interact_target != null:
			_interact_target.interact(self)
			if hud.is_dialogue_open():
				player.frozen = true
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			cam.zoom_in()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cam.zoom_out()
	elif event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).keycode
		if k == KEY_EQUAL or k == KEY_KP_ADD:
			cam.zoom_in()
		elif k == KEY_MINUS or k == KEY_KP_SUBTRACT:
			cam.zoom_out()
		elif k == KEY_TAB:
			cam.toggle_overview()
		elif k == KEY_C:
			_toggle_combat_preview()
		elif k == KEY_I:
			player.frozen = true
			inventory.gold = gold
			inventory.open()
		elif k == TEST_GEAR_KEY:
			_give_test_gear()


## Combat preview: the camera pulls back around you and your move range appears
## on the terrain (respecting heights, stairs and blocked cells). Real combat is step 3.
func _toggle_combat_preview() -> void:
	if cam.in_combat:
		cam.exit_combat()
		terrain.range_cells = {}
		terrain.redraw_all()
	else:
		cam.enter_combat(player.global_position + Vector2(0, -24))
		_show_range()


func _show_range() -> void:
	terrain.range_cells = map.reachable(player.cell, PREVIEW_STEPS)
	terrain.redraw_all()


## The home base: a town hall, tents round a fire, and 3 villagers you can talk to.
## Layout lives in maps/darkwood_edge.txt rows 0-19 (the plaza is the dirt square).
const TOWN_HALL_CELL := Vector2i(24, 7)    # bottom-centre of the building
const TOWN_FIRE := Vector2i(24, 11)
const TENTS := [Vector2i(13, 10), Vector2i(35, 10), Vector2i(13, 15), Vector2i(35, 15)]
const SMITH_CELL := Vector2i(29, 12)
const MARA_CELL := Vector2i(19, 12)


func _place_home_base() -> void:
	# Town hall: block its footprint (and the cells hidden behind it).
	_place_prop("res://art/placeholder/buildings/town_hall.png", TOWN_HALL_CELL)
	for y in range(TOWN_HALL_CELL.y - 4, TOWN_HALL_CELL.y + 1):
		for x in range(TOWN_HALL_CELL.x - 3, TOWN_HALL_CELL.x + 4):
			map.set_occupied(Vector2i(x, y), true)
	for i in range(TENTS.size()):
		var c: Vector2i = TENTS[i]
		_place_prop("res://art/placeholder/buildings/%s.png" % ("tent" if i % 2 == 0 else "tent_dark"), c)
		for dy in [-1, 0]:
			for dx in [-1, 0, 1]:
				map.set_occupied(c + Vector2i(dx, dy), true)
	for pr in [["res://art/props/campfire.png", TOWN_FIRE], ["res://art/town/well.png", Vector2i(20, 9)],
			["res://art/placeholder/props/anvil.png", SMITH_CELL + Vector2i(1, 0)],
			["res://art/town/barrel.png", Vector2i(16, 12)], ["res://art/town/crate.png", Vector2i(32, 12)]]]:
		if _place_prop(pr[0], pr[1]):
			map.set_occupied(pr[1], true)

	_place_npc("Brom", "res://art/characters/whole/elder.png", BROM_CELL, 0, [
		"Ah, you're up. Good. Welcome to what passes for a town.",
		"One hall, a few tents and the three of us. It's a start.",
		"Leave the chopping and the mining to the workers, once we have some. Out there is your job.",
		"Old Tomas stashed a chest up on the ridge, out the south gate and east of the path. Take whatever's inside.",
		"No stairs up there, mind. You'll have to find the ramp, or jump.",
	], [
		"Found the chest, did you? That sword's seen better days.",
		"Garrick can fix it up, once he has a proper forge. For now, stay sharp.",
	])
	_place_npc("Garrick", "res://art/characters/whole/blacksmith.png", SMITH_CELL, 2, [
		"Garrick. I was the smith in the old town, before... well.",
		"An anvil and a fire, that's all I've got. Bring me iron and a roof and I'll make you real gear.",
	], [
		"That rusty thing? Keep it oiled. I'll do better when the forge is built.",
	])
	_place_npc("Mara", "res://art/characters/whole/woman_villager.png", MARA_CELL, 6, [
		"Hello! I'm Mara. I keep the stores and count the sacks.",
		"Food for a week, maybe two. Wood and stone we've barely got.",
		"Brom says more people will come once the walls look safe.",
	], [])


func _place_npc(npc_name: String, art: String, c: Vector2i, facing: int, lines: Array,
		after: Array) -> Npc:
	var npc := Npc.new()
	npc.npc_name = npc_name
	npc.cell = c
	npc.art_path = art
	npc.facing = facing
	npc.position = map.cell_center(c)
	npc.lines.assign(lines)
	npc.lines_after_chest.assign(after)
	world.add_child(npc)
	npc.set_lift(map.level_at(c) * MapData.LEVEL_PX)
	map.set_occupied(c, true)
	_hidden_things.append([npc, c])
	return npc


func _place_chest() -> void:
	var chest := LootChest.new()
	chest.cell = CHEST_CELL
	chest.gold = 25
	chest.items = ["rusty_sword"]
	chest.position = map.cell_center(CHEST_CELL)
	world.add_child(chest)
	chest.set_lift(map.level_at(CHEST_CELL) * MapData.LEVEL_PX)
	chest.looted.connect(_on_chest_looted)
	map.set_occupied(CHEST_CELL, true)
	_hidden_things.append([chest, CHEST_CELL])


func _on_chest_looted(found_gold: int, items: Array[String]) -> void:
	chest_looted = true
	gold += found_gold
	hud.set_gold(gold)
	var parts: Array[String] = []
	var delay := 0.0
	if found_gold > 0:
		parts.append("%d Gold" % found_gold)
		_float_text("+%d Gold" % found_gold, Color8(240, 200, 90), delay)
		delay += 0.35
	for id in items:
		inventory.bag.append(id)
		var item_name := str(ItemDB.get_item(id).get("name", id))
		parts.append("a " + item_name)
		_float_text(item_name, ItemDB.rarity_color(id), delay)
		delay += 0.35
	hud.show_dialogue("Chest", ["You found " + " and ".join(parts) + ".", "Press I to open your inventory and equip it."])
	player.frozen = true


## Pickup text that rises from the player and fades.
func _float_text(text: String, color: Color, delay: float) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("outline_size", 4)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.z_index = 100
	l.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	l.position = player.global_position + Vector2(-40, -90 - player.lift)
	l.custom_minimum_size = Vector2(80, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.modulate.a = 0.0
	add_child(l)
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_property(l, "modulate:a", 1.0, 0.1)
	tw.parallel().tween_property(l, "position:y", l.position.y - 30, 1.2)
	tw.tween_property(l, "modulate:a", 0.0, 0.4)
	tw.tween_callback(l.queue_free)


## Debug: F2 puts one of every item from data/items.json in the bag, for testing gear.
func _give_test_gear() -> void:
	for id in ItemDB.items().keys():
		var sid := str(id)
		if str(ItemDB.get_item(sid).get("slot", "")) == "body":
			continue
		if player.doll.equipped.values().has(sid) or inventory.bag.has(sid):
			continue
		inventory.bag.append(sid)
	_float_text("Test gear added", Color(0.8, 0.8, 1.0), 0.0)


## Trees and boulders come from the map's t and b cells (a mix of pine art). Small decor
## (rocks, bushes, stumps, bones) is scattered on grass by a fixed pattern, so it's the same
## every run. Stumps block; the rest you can walk over.
const TREE_ART := ["res://art/props/pine_variant_a.png", "res://art/props/pine_variant_b.png",
		"res://art/props/pine_variant_a.png", "res://art/props/pine_dead.png", "res://art/props/pine_variant_b.png",
		"res://art/placeholder/nature/oak.png"]
const BOULDER_ART := ["res://art/props/boulder_variant.png", "res://art/props/rock_chunk.png"]
const DECOR_ART := ["res://art/props/rock_small.png", "res://art/props/bush.png", "res://art/props/rock_flat.png",
		"res://art/props/stump.png", "res://art/props/bush.png", "res://art/props/bones.png",
		"res://art/placeholder/nature/flowers.png", "res://art/placeholder/nature/mushrooms.png",
		"res://art/placeholder/nature/tall_grass.png", "res://art/placeholder/nature/log.png"]
const DECOR_EVERY := 19      # about one grass cell in this many gets decor
const CAMP_FIRE := Vector2i(16, 48)


func _place_props() -> void:
	for y in range(map.height):
		for x in range(map.width):
			var c := Vector2i(x, y)
			var k := map.kind_at(c)
			var h := absi(x * 73856093 ^ y * 19349663)
			var path := ""
			if k == MapData.KIND_TREE:
				path = TREE_ART[h % TREE_ART.size()]
			elif k == MapData.KIND_BOULDER:
				path = BOULDER_ART[h % BOULDER_ART.size()]
			elif k == MapData.KIND_GRASS and h % DECOR_EVERY == 0 and not _near_story_spot(c):
				path = DECOR_ART[(h / DECOR_EVERY) % DECOR_ART.size()]
				if path.ends_with("stump.png"):
					map.set_occupied(c, true)
			if path != "":
				_place_prop(path, c)
	# Torches on the wall either side of the gate, a few barrels and crates, and a brigand camp
	# in the south-west (they just stand there until combat arrives in step 3).
	for col in [21, 26]:
		var t := _place_prop("res://art/town/torch_wall.png", Vector2i(col, 21))
		if t:
			t.position.y = 22 * MapData.TILE - 2   # on the wall face, in front of the wall row
			t.offset.y = -t.texture.get_height() - 8
	for pr in [["res://art/town/barrel.png", Vector2i(19, 22)], ["res://art/town/crate.png", Vector2i(18, 22)],
			["res://art/town/barrel.png", Vector2i(28, 22)]]:
		if _place_prop(pr[0], pr[1]):
			map.set_occupied(pr[1], true)
	if _place_prop("res://art/props/campfire.png", CAMP_FIRE):
		map.set_occupied(CAMP_FIRE, true)
	_place_prop("res://art/props/ruined_pillar.png", Vector2i(5, 40))
	map.set_occupied(Vector2i(5, 40), true)
	# ChatGPT placeholder sheet extras
	for pr in [["res://art/placeholder/props/signpost.png", Vector2i(28, 26)],
			["res://art/placeholder/props/cart.png", Vector2i(19, 46)],
			["res://art/placeholder/props/gravestone.png", Vector2i(6, 41)]]:
		if _place_prop(pr[0], pr[1]):
			map.set_occupied(pr[1], true)


func _near_story_spot(c: Vector2i) -> bool:
	if c.y <= 19 and c.x >= 12 and c.x <= 36:
		return true   # keep the home base clear of random decor
	for spot in [START_CELL, BROM_CELL, CHEST_CELL, CAMP_FIRE, Vector2i(26, 22), Vector2i(28, 26),
			Vector2i(6, 41), Vector2i(38, 44)]:
		if absi(c.x - spot.x) <= 2 and absi(c.y - spot.y) <= 2:
			return true
	return false


## A prop standing on cell c, bottom of the image on the ground. Hidden until explored.
func _place_prop(path: String, c: Vector2i) -> Sprite2D:
	if not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path)
	var s := Sprite2D.new()
	s.texture = tex
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.centered = false
	s.offset = Vector2(-tex.get_width() / 2.0, -tex.get_height() + 4 - map.level_at(c) * MapData.LEVEL_PX)
	s.position = map.cell_center(c) + Vector2(0, MapData.TILE / 2.0 - 4)
	world.add_child(s)
	_hidden_things.append([s, c])
	return s


func _place_enemies() -> void:
	_place_whole("res://art/characters/whole/brigand.png", CAMP_FIRE + Vector2i(-1, -1), 7)
	_place_whole("res://art/characters/whole/dark_knight_captain.png", CAMP_FIRE + Vector2i(2, 0), 2)
	_place_whole("res://art/characters/whole/wolf.png", CAMP_FIRE + Vector2i(0, 2), 4)
	_place_whole("res://art/characters/whole/brigand_archer.png", CAMP_FIRE + Vector2i(-2, -1), 6)
	_place_whole("res://art/characters/whole/bandit_torch.png", CAMP_FIRE + Vector2i(1, -2), 0)
	_place_whole("res://art/characters/whole/skeleton.png", Vector2i(5, 42), 0)    # by the ruined pillar
	_place_whole("res://art/characters/whole/giant_rat.png", Vector2i(38, 44), 2)  # by the pond


## Placeholder looks until real paper-doll gear exists: the player wears a whole ChatGPT outfit
## picked from the chest armour. Delete this (and PaperDoll.outfit_path) once gear layers are in.
const OUTFITS := {
	"linen_tunic": "res://art/characters/whole/villager.png",
	"gilded_plate": "res://art/characters/whole/hero.png",
	"mail_shirt": "res://art/characters/whole/soldier.png",
}
## No chest armour = the Style D base body (art/characters/paperdoll/body/base_body.png).
const DEFAULT_OUTFIT := ""


func _update_outfit() -> void:
	var chest := str(player.doll.equipped.get("chest", ""))
	var path: String = OUTFITS.get(chest, DEFAULT_OUTFIT)
	if player.doll.outfit_path != path:
		player.doll.set_outfit(path)


func _place_whole(path: String, c: Vector2i, facing: int) -> WholeSprite:
	var w := WholeSprite.new()
	w.art_path = path
	w.facing = facing
	w.position = map.cell_center(c)
	world.add_child(w)
	w.set_lift(map.level_at(c) * MapData.LEVEL_PX)
	map.set_occupied(c, true)
	_hidden_things.append([w, c])
	return w


func _update_hidden() -> void:
	for pair in _hidden_things:
		var node: Node2D = pair[0]
		node.visible = map.is_explored(pair[1])


func _setup_input() -> void:
	var binds := {
		"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"run": [KEY_SHIFT], "jump": [KEY_SPACE], "interact": [KEY_E],
	}
	for action in binds.keys():
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key in binds[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
