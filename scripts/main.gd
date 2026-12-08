extends Node2D
## Phase 1: the world is made of zones (res://zones/<id>/), each with a map and a list of things
## standing on it, all editable in game with the map editor (F1). Villagers talk from text files
## in res://dialogue/, and quests come from res://data/quests.json. See docs/editing-guide.md.
## Underneath: height levels, the high-angle camera, fog, a paper-doll player who can run and
## jump, the I inventory and a combat preview (C).

const START_ZONE := "home_camp"
const REVEAL_RADIUS := 7
const PREVIEW_STEPS := 4
const TEST_GEAR_KEY := KEY_F2

## Starting outfit (slot -> item id). Edit freely.
const START_GEAR := {
	"body": "base_body", "legs": "cloth_trousers", "chest": "linen_tunic",
	"head": "messy_hair", "main_hand": "wooden_club", "off_hand": "", "cape": "",
}

var zone: ZoneData
var map: MapData
var terrain: Terrain
var world: Node2D
var player: Player
var cam: CameraRig
var hud: Hud
var inventory: InventoryWindow
var state: GameState
var runner: DialogueRunner
var editor: MapEditor
var gold := 0
var _interact_target: Node = null
## Zones visited this session, so exploring (and unsaved editor changes) stay when you come back.
var _zones: Dictionary = {}
var _maps: Dictionary = {}
## Every node built from the zone (props, decor, characters, chests, exits).
var _thing_nodes: Array[Node] = []
## Props and characters with the cell they stand on; hidden until that cell is explored.
var _hidden_things: Array = []
var _exits: Dictionary = {}   # cell -> zone id
var _traveling := false


func _ready() -> void:
	_setup_input()
	RenderingServer.set_default_clear_color(Color(0.03, 0.025, 0.04))

	state = GameState.new()
	state.give_gold.connect(_on_give_gold)
	state.give_item.connect(_on_give_item)
	state.quest_started.connect(func(q: String): hud.toast("New quest: " + state.quest_name(q)); _update_tracker())
	state.quest_step_done.connect(func(_q: String, _t: String): _update_tracker())
	state.quest_finished.connect(func(q: String): hud.toast("Quest complete: " + state.quest_name(q)); _update_tracker())

	cam = CameraRig.new()
	add_child(cam)
	hud = Hud.new()
	add_child(hud)
	hud.set_gold(gold)
	inventory = InventoryWindow.new()
	add_child(inventory)
	inventory.closed.connect(func(): player.frozen = false)

	runner = DialogueRunner.new()
	runner.hud = hud
	runner.state = state
	add_child(runner)
	runner.finished.connect(_on_dialogue_finished)
	hud.on_choice_clicked = runner.click_choice

	editor = MapEditor.new()
	editor.main = self
	add_child(editor)

	enter_zone(START_ZONE, null)
	_update_tracker()

	# Scripted test runs only (see scripts/debug/autotest.gd); never in normal play.
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--autotest="):
			var t: Node = load("res://scripts/debug/autotest.gd").new()
			t.set("main", self)
			add_child(t)


# ---------------------------------------------------------------- zones
func zone_data(zone_id: String) -> ZoneData:
	if not _zones.has(zone_id):
		_zones[zone_id] = ZoneData.load_zone(zone_id)
	return _zones[zone_id]


func zone_map(zone_id: String) -> MapData:
	if not _maps.has(zone_id):
		_maps[zone_id] = MapData.load_from_file(ZoneData.map_path(zone_id))
	return _maps[zone_id]


## Adds a zone made in the editor to this session's list.
func register_zone(z: ZoneData, m: MapData) -> void:
	_zones[z.id] = z
	_maps[z.id] = m


## Builds the zone and puts the player at `arrive` (a Vector2i), or at the zone's start if null.
func enter_zone(zone_id: String, arrive) -> void:
	if world != null:
		if player != null and player.get_parent() == world:
			world.remove_child(player)
		_thing_nodes.clear()
		world.queue_free()
		terrain.queue_free()
	zone = zone_data(zone_id)
	map = zone_map(zone_id)

	# Everything in "world" is drawn back to front by its Y position on the ground.
	world = Node2D.new()
	world.y_sort_enabled = true
	add_child(world)
	move_child(world, 0)
	terrain = Terrain.new()
	add_child(terrain)
	terrain.setup(map, world)
	build_things()

	var c: Vector2i = zone.start if arrive == null else arrive
	if player == null:
		player = Player.new()
		player.map = map
		player.position = map.cell_center(c)
		world.add_child(player)
		for slot in START_GEAR.keys():
			player.doll.equip(slot, START_GEAR[slot])
		player.cell_changed.connect(_on_player_cell)
		player.doll.equipment_changed.connect(_update_outfit)
		player.doll.equipment_changed.connect(func(): hud.set_gear(player.doll.equipped))
		hud.set_gear(player.doll.equipped)
		inventory.doll = player.doll
		_update_outfit()
	else:
		player.map = map
		player.position = map.cell_center(c)
		player.cell = c
		player.lift = map.level_at(c) * MapData.LEVEL_PX
		world.add_child(player)
	cam.map = map
	cam.target = player
	if cam.in_combat:
		_toggle_combat_preview()
	if not map.explored_changed.is_connected(_on_explored):
		map.explored_changed.connect(_on_explored)
	map.reveal(c, REVEAL_RADIUS)
	_update_hidden()
	cam.make_current()
	cam.snap_to_target()
	hud.toast(zone.title)


func _on_explored(_a: int, _b: int) -> void:
	_update_hidden()


## (Re)creates every prop, character, chest and exit from the zone's list. The map editor
## calls this after each change.
func build_things() -> void:
	for n in _thing_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_thing_nodes.clear()
	_hidden_things.clear()
	_exits.clear()
	map.clear_occupied()
	_place_terrain_props()
	for t in zone.things:
		_spawn_thing(t)
	_update_hidden()


func _spawn_thing(t: Dictionary) -> void:
	var c := ZoneData.cell_from(t.get("cell", [0, 0]))
	if not map.in_bounds(c):
		return
	match str(t.get("type", "")):
		"prop":
			var s := _place_prop(str(t.get("art", "")), c)
			if s and bool(t.get("wall_mount", false)):
				# hung on the wall face, in front of the wall row
				s.position.y = (c.y + 1) * MapData.TILE - 2
				s.offset.y = -s.texture.get_height() - 8
			if bool(t.get("blocks", true)):
				for fc in ZoneData.footprint(t):
					map.set_occupied(fc, true)
		"figure":
			_place_whole(str(t.get("art", "")), c, int(t.get("facing", 0)))
		"npc":
			var npc := Npc.new()
			npc.npc_name = str(t.get("name", "Villager"))
			npc.dialogue_id = str(t.get("dialogue", npc.npc_name.to_lower()))
			npc.cell = c
			npc.art_path = str(t.get("art", ""))
			npc.facing = int(t.get("facing", 0))
			npc.position = map.cell_center(c)
			_add_thing(npc, c, true)
			npc.set_lift(map.level_at(c) * MapData.LEVEL_PX)
		"chest":
			var chest := LootChest.new()
			chest.cell = c
			chest.chest_id = str(t.get("id", "chest_%d_%d" % [c.x, c.y]))
			chest.gold = int(t.get("gold", 0))
			for it in t.get("items", []):
				chest.items.append(str(it))
			chest.position = map.cell_center(c)
			_add_thing(chest, c, true)
			chest.set_lift(map.level_at(c) * MapData.LEVEL_PX)
			if state.has_flag(chest.chest_id + "_opened"):
				chest.set_opened()
			chest.looted.connect(_on_chest_looted.bind(chest))
		"exit":
			var ex := ZoneExit.new()
			ex.cell = c
			ex.to_zone = str(t.get("to", ""))
			ex.position = map.cell_center(c) + Vector2(0, -map.level_at(c) * MapData.LEVEL_PX)
			_add_thing(ex, c, false)
			_exits[c] = ex.to_zone


func _add_thing(n: Node2D, c: Vector2i, blocks: bool) -> void:
	world.add_child(n)
	_thing_nodes.append(n)
	_hidden_things.append([n, c])
	if blocks:
		map.set_occupied(c, true)


func _travel(to_zone: String) -> void:
	_traveling = false
	if to_zone == "" or not FileAccess.file_exists(ZoneData.json_path(to_zone)) and not _zones.has(to_zone):
		hud.toast("This exit leads to a zone that doesn't exist: " + to_zone)
		return
	var from := zone.id
	var tz := zone_data(to_zone)
	var tm := zone_map(to_zone)
	enter_zone(to_zone, _arrival_cell(tz, tm, from))


## Where you arrive: next to the exit in the new zone that leads back where you came from,
## or the zone's start if there's none.
func _arrival_cell(tz: ZoneData, tm: MapData, from_zone: String):
	for t in tz.things:
		if str(t.get("type", "")) == "exit" and str(t.get("to", "")) == from_zone:
			var c := ZoneData.cell_from(t.get("cell", [0, 0]))
			for d in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
				var n: Vector2i = c + d
				if tm.in_bounds(n) and not _is_exit_in(tz, n) and tz.thing_at(n) < 0 \
						and tm.kind_at(n) not in [MapData.KIND_TREE, MapData.KIND_BOULDER, MapData.KIND_WATER]:
					return n
	return null


func _is_exit_in(z: ZoneData, c: Vector2i) -> bool:
	for t in z.things:
		if str(t.get("type", "")) == "exit" and ZoneData.cell_from(t.get("cell", [0, 0])) == c:
			return true
	return false


# ---------------------------------------------------------------- play
func _process(_delta: float) -> void:
	if player == null:
		return
	hud.set_info(zone.title, player.cell, map.level_at(player.cell), map.kind_at(player.cell), cam.zoom.x)
	_interact_target = null
	if not runner.is_open() and not inventory.visible and not editor.active and not hud.is_quest_log_open():
		_interact_target = _nearest_interactable()
	hud.set_prompt("" if _interact_target == null else _interact_target.prompt_text())


## Something you can use: next to you (including diagonally) and on your level.
func _nearest_interactable() -> Node:
	if player.is_jumping():
		return null
	for n in get_tree().get_nodes_in_group("interactable"):
		if n.is_queued_for_deletion():
			continue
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
	if _exits.has(c) and not editor.active and not _traveling:
		_traveling = true
		call_deferred("_travel", _exits[c])


func talk(speaker: String, dialogue_id: String) -> void:
	player.frozen = true
	runner.start(speaker, dialogue_id)
	if not runner.is_open():
		player.frozen = false


func _on_dialogue_finished() -> void:
	player.frozen = false
	_update_tracker()


func _update_tracker() -> void:
	var lines: Array[String] = []
	for q in state.quests.keys():
		if state.is_quest_active(q):
			lines.append("%s: %s" % [state.quest_name(q), state.current_step_text(q)])
	hud.set_tracker(lines)


func _unhandled_input(event: InputEvent) -> void:
	if editor.active or inventory.visible:
		return
	if runner.is_open():
		runner.handle_input(event)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key := (event as InputEventKey).keycode
		if key == KEY_Q:
			hud.toggle_quest_log(state)
			player.frozen = hud.is_quest_log_open()
			get_viewport().set_input_as_handled()
			return
		if hud.is_quest_log_open():
			if key == KEY_ESCAPE:
				hud.toggle_quest_log(state)
				player.frozen = false
			return
		if key == KEY_F1:
			editor.open()
			get_viewport().set_input_as_handled()
			return
	if hud.is_quest_log_open():
		return
	if event.is_action_pressed("interact"):
		if _interact_target != null:
			_interact_target.interact(self)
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
## on the terrain (respecting heights, stairs and blocked cells). Real combat is Phase 2.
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


func _on_chest_looted(found_gold: int, items: Array[String], chest: LootChest) -> void:
	var parts: Array[String] = []
	if found_gold > 0:
		parts.append("%d Gold" % found_gold)
	for id in items:
		parts.append("a " + str(ItemDB.get_item(id).get("name", id)))
	if found_gold > 0:
		_on_give_gold(found_gold)
	for id in items:
		_on_give_item(id)
	player.frozen = true
	var lines: Array = ["You found " + " and ".join(parts) + "." if not parts.is_empty() else "It's empty."]
	if not items.is_empty():
		lines.append("Press I to open your inventory and equip it.")
	runner.say_lines("Chest", lines)
	state.set_flag(chest.chest_id + "_opened")


var _float_delay := 0.0
var _float_reset_frame := -1


func _on_give_gold(amount: int) -> void:
	gold += amount
	hud.set_gold(gold)
	_float_text("+%d Gold" % amount, Color8(240, 200, 90), _next_float_delay())


func _on_give_item(id: String) -> void:
	inventory.bag.append(id)
	_float_text(str(ItemDB.get_item(id).get("name", id)), ItemDB.rarity_color(id), _next_float_delay())


## Several pickups in the same moment rise one after another.
func _next_float_delay() -> float:
	var f := Engine.get_process_frames()
	if f != _float_reset_frame:
		_float_reset_frame = f
		_float_delay = 0.0
	else:
		_float_delay += 0.35
	return _float_delay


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
## every run, if the zone has random decor on. Stumps block; the rest you can walk over.
const TREE_ART := ["res://art/props/pine_variant_a.png", "res://art/props/pine_variant_b.png",
		"res://art/props/pine_variant_a.png", "res://art/props/pine_dead.png", "res://art/props/pine_variant_b.png",
		"res://art/placeholder/nature/oak.png"]
const BOULDER_ART := ["res://art/props/boulder_variant.png", "res://art/props/rock_chunk.png"]
const DECOR_ART := ["res://art/props/rock_small.png", "res://art/props/bush.png", "res://art/props/rock_flat.png",
		"res://art/props/stump.png", "res://art/props/bush.png", "res://art/props/bones.png",
		"res://art/placeholder/nature/flowers.png", "res://art/placeholder/nature/mushrooms.png",
		"res://art/placeholder/nature/tall_grass.png", "res://art/placeholder/nature/log.png"]
const DECOR_EVERY := 19      # about one grass cell in this many gets decor


func _place_terrain_props() -> void:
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
			elif k == MapData.KIND_GRASS and zone.random_decor and h % DECOR_EVERY == 0 and zone.is_decor_free(c):
				path = DECOR_ART[(h / DECOR_EVERY) % DECOR_ART.size()]
				if path.ends_with("stump.png"):
					map.set_occupied(c, true)
			if path != "":
				_place_prop(path, c)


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
	_add_thing(s, c, false)
	return s


func _place_whole(path: String, c: Vector2i, facing: int) -> WholeSprite:
	var w := WholeSprite.new()
	w.art_path = path
	w.facing = facing
	w.position = map.cell_center(c)
	_add_thing(w, c, true)
	w.set_lift(map.level_at(c) * MapData.LEVEL_PX)
	return w


func _update_hidden() -> void:
	for pair in _hidden_things:
		var node: Node2D = pair[0]
		if is_instance_valid(node):
			node.visible = map.is_explored(pair[1])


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
