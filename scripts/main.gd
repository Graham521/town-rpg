extends Node2D
## The whole game loop (experiment build): explore zones, talk, quests, turn-based grid combat
## with height, a town that runs on days (workers, plots, council, events, raids, expeditions),
## an honor guard, crafting, levels, saving, and Act 1 of the story.
##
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
var town: Town
var battle: Battle
var town_window: TownWindow
var menu: MenuScreen
var followers: Array[Follower] = []
var player_hp := 20
var rng := RandomNumberGenerator.new()
## Enemies standing in this zone: [{"node", "thing"}]
var _enemies: Array = []
## Friendly guards in this zone who help in fights: [{"node", "thing"}]
var _allies: Array = []
var _pending_open := ""
var _regen_t := 0.0
var _raid_after_report := ""
var _autotest := false
## Testing only (autotest): battles play themselves.
var auto_battles := false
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

	rng.randomize()
	state = GameState.new()
	state.action.connect(_on_action)
	state.extra_check = _extra_check
	town = Town.new()
	town.setup_new()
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

	town_window = TownWindow.new()
	town_window.main = self
	add_child(town_window)
	town_window.closed.connect(_on_town_window_closed)
	menu = MenuScreen.new()
	menu.main = self
	add_child(menu)

	enter_zone(START_ZONE, null)
	player_hp = max_hp()
	_update_tracker()

	# Scripted test runs only (see scripts/debug/autotest.gd); never in normal play.
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--autotest="):
			_autotest = true
			var t: Node = load("res://scripts/debug/autotest.gd").new()
			t.set("main", self)
			add_child(t)
	if not _autotest:
		menu.show_title()
		player.frozen = true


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
	_rebuild_followers()
	state.set_flag("visited_" + zone_id)
	if zone_id == START_ZONE and not town.report.is_empty() and not _autotest:
		_show_report.call_deferred()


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
	_enemies.clear()
	_allies.clear()
	map.clear_occupied()
	_place_terrain_props()
	for t in zone.things:
		_spawn_thing(t)
	if zone.id == START_ZONE:
		_spawn_town_villagers()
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
			var w := _place_whole(str(t.get("art", "")), c, int(t.get("facing", 0)))
			if bool(t.get("ally", false)):
				_allies.append({"node": w, "thing": t})
		"enemy":
			var group := str(t.get("group", "enemy_%d_%d" % [c.x, c.y]))
			if state.has_flag("defeated_" + group):
				return
			var u: Dictionary = Town.defs("units").get(str(t.get("unit", "brigand")), {})
			var e := _place_whole(str(t.get("art", u.get("art", ""))), c, int(t.get("facing", 0)))
			_enemies.append({"node": e, "thing": t, "group": group})
		"plot":
			_spawn_plot(t, c)
		"bed":
			var sp := Spot.new()
			sp.cell = c
			sp.map = map
			sp.prompt = "E  Sleep until morning"
			sp.on_use = sleep
			sp.position = map.cell_center(c)
			_add_thing(sp, c, false)
		"npc":
			var vt := town.villager(str(t.get("name", "")))
			if not vt.is_empty() and vt["status"] != "camp":
				return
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
func _process(delta: float) -> void:
	if player == null:
		return
	hud.set_info(zone.title, player.cell, map.level_at(player.cell), map.kind_at(player.cell), cam.zoom.x)
	hud.set_stats(_stats_text())
	_interact_target = null
	if in_battle():
		hud.set_prompt("")
		return
	var exploring := not runner.is_open() and not inventory.visible and not editor.active \
			and not hud.is_quest_log_open() and not town_window.visible and not menu.visible
	if exploring:
		_interact_target = _nearest_interactable()
		_tick_day(delta)
		_regen(delta)
		_check_aggro()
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


func _update_tracker() -> void:
	var lines: Array[String] = []
	for q in state.quests.keys():
		if state.is_quest_active(q):
			lines.append("%s: %s" % [state.quest_name(q), state.current_step_text(q)])
	hud.set_tracker(lines)


func _unhandled_input(event: InputEvent) -> void:
	if editor.active or inventory.visible or in_battle() or town_window.visible or menu.visible:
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
		if key == KEY_ESCAPE:
			menu.show_pause()
			get_viewport().set_input_as_handled()
			return
		if key == KEY_K:
			if zone.id == START_ZONE:
				town_window.open("council")
			else:
				hud.toast("The council meets in camp.")
			get_viewport().set_input_as_handled()
			return
		if key == KEY_F5:
			save_game()
			hud.toast("Game saved")
			return
		if key == KEY_F9:
			continue_game()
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
		if not is_instance_valid(pair[0]):
			continue
		var node: Node2D = pair[0]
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



# ================================================================ game flow
func new_game() -> void:
	menu.hide_menu()
	state.from_dict({})
	town = Town.new()
	town.setup_new()
	gold = 0
	hud.set_gold(gold)
	inventory.bag.clear()
	for slot in START_GEAR.keys():
		player.doll.equip(slot, START_GEAR[slot])
	player_hp = max_hp()
	_zones.clear()
	_maps.clear()
	enter_zone(START_ZONE, null)
	_update_tracker()
	hud.toast("Day 1. Talk to Brom by the town hall.")


func save_game() -> void:
	if in_battle():
		return
	var data := {
		"version": 1, "state": state.to_dict(), "town": town.to_dict(), "gold": gold,
		"bag": inventory.bag, "equipped": player.doll.equipped, "zone": zone.id,
		"cell": [player.cell.x, player.cell.y], "hp": player_hp,
	}
	SaveGame.write(data)


func continue_game() -> void:
	var d := SaveGame.read()
	menu.hide_menu()
	if d.is_empty():
		new_game()
		return
	state.from_dict(d.get("state", {}))
	town = Town.new()
	town.from_dict(d.get("town", {}))
	gold = int(d.get("gold", 0))
	hud.set_gold(gold)
	inventory.bag.clear()
	for it in d.get("bag", []):
		inventory.bag.append(str(it))
	var eq: Dictionary = d.get("equipped", {})
	for slot in START_GEAR.keys():
		player.doll.equip(slot, str(eq.get(slot, "")))
	player_hp = int(d.get("hp", max_hp()))
	_zones.clear()
	_maps.clear()
	enter_zone(str(d.get("zone", START_ZONE)), ZoneData.cell_from(d.get("cell", [0, 0])))
	_update_tracker()
	hud.toast("Loaded: Day %d" % town.day)


func in_battle() -> bool:
	return battle != null and battle.active


# ---------------------------------------------------------------- player stats
func max_hp() -> int:
	return 30 + 5 * (state.level - 1)


func player_atk() -> int:
	var dmg := int(ItemDB.get_item(str(player.doll.equipped.get("main_hand", ""))).get("damage", 1))
	return 1 + state.level + dmg


func player_def() -> int:
	var d := 0
	for slot in player.doll.equipped.keys():
		d += int(ItemDB.get_item(str(player.doll.equipped[slot])).get("armor", 0))
	return d


func _stats_text() -> String:
	var t := "HP %d/%d   Level %d (%d/%d xp)   Day %d %s" % [player_hp, max_hp(), state.level, state.xp,
		GameState.xp_for_next(state.level), town.day, _time_word()]
	t += "\nFood %d  Wood %d  Stone %d  Iron %d" % [town.res["food"], town.res["wood"], town.res["stone"], town.res["iron"]]
	return t


func _time_word() -> String:
	var f := town.time / Town.DAY_LENGTH
	if f < 0.25:
		return "morning"
	if f < 0.6:
		return "afternoon"
	if f < 0.85:
		return "evening"
	return "night"


func _regen(delta: float) -> void:
	_regen_t += delta
	if _regen_t >= 2.0:
		_regen_t = 0.0
		player_hp = mini(max_hp(), player_hp + 1)


# ---------------------------------------------------------------- days
func _tick_day(delta: float) -> void:
	town.time += delta
	if town.time >= Town.DAY_LENGTH:
		_end_day(false)


## Sleep in a tent: the day ends, everyone heals, and you get the night's report.
func sleep() -> void:
	player_hp = max_hp()
	_end_day(true)


func _end_day(slept: bool) -> void:
	var in_camp := zone.id == START_ZONE
	var story_raid := in_camp and state.is_quest_active("black_banner")
	var r := town.advance_day(state, rng, in_camp and not story_raid)
	if not r["built"].is_empty() and in_camp:
		build_things()
	_update_tracker()
	if story_raid:
		town.report.append("The Black Banner has come for the camp!")
	var raid := "story" if story_raid else ("raid" if r["raid"] else "")
	if in_camp:
		_raid_after_report = raid
		if slept or raid != "":
			_show_report()
		else:
			hud.toast("Day %d begins" % town.day)
			town.report.clear()
	else:
		hud.toast("Day %d begins (news waits in camp)" % town.day)
	if slept:
		save_game()


func _show_report() -> void:
	if town.report.is_empty():
		_on_town_window_closed()
		return
	town_window.open("report")


func _on_town_window_closed() -> void:
	if _raid_after_report != "":
		var kind := _raid_after_report
		_raid_after_report = ""
		_start_raid(kind == "story")


func refresh_plots() -> void:
	if zone.id == START_ZONE:
		build_things()


func _spawn_plot(t: Dictionary, c: Vector2i) -> void:
	var pid := str(t.get("id", "plot_%d_%d" % [c.x, c.y]))
	var bdefs := Town.defs("buildings")
	if town.buildings.has(pid):
		var b: Dictionary = bdefs.get(town.buildings[pid], {})
		var s := _place_prop(str(b.get("art", "")), c)
		if s:
			s.scale = Vector2(1.6, 1.6) if s.texture.get_width() < 120 else Vector2.ONE
			s.offset = Vector2(-s.texture.get_width() / 2.0, -s.texture.get_height() + 4)
		for fc in ZoneData.footprint(t):
			map.set_occupied(fc, true)
		return
	var sp := Spot.new()
	sp.cell = c
	sp.map = map
	sp.stakes = ZoneData.footprint(t)
	sp.position = map.cell_center(c)
	var label := "Empty plot"
	for q in town.queue:
		if q["plot"] == pid:
			label = "Planned: " + str(bdefs.get(q["building"], {}).get("name", q["building"]))
	sp.label = label
	sp.prompt = "E  " + ("Build here" if label == "Empty plot" else label)
	sp.on_use = func():
		if town.plot_busy(pid):
			hud.toast(label + " (see the council's build queue, K)")
		else:
			town_window.open("build", pid)
	_add_thing(sp, c, false)


# ---------------------------------------------------------------- villagers
const VILLAGER_SPOTS := [Vector2i(18, 9), Vector2i(30, 9), Vector2i(18, 14), Vector2i(31, 14), Vector2i(21, 15),
	Vector2i(27, 15), Vector2i(16, 10), Vector2i(32, 10), Vector2i(17, 16), Vector2i(31, 16), Vector2i(23, 16),
	Vector2i(15, 13), Vector2i(33, 13)]


## Villagers who arrived during the game (not placed in the zone file) stand around the plaza.
func _spawn_town_villagers() -> void:
	var placed := {}
	for t in zone.things:
		if str(t.get("type", "")) == "npc":
			placed[str(t.get("name", ""))] = true
	var i := 0
	for v in town.villagers:
		if placed.has(v["name"]) or v["status"] != "camp":
			continue
		while i < VILLAGER_SPOTS.size() and (map.is_blocked(VILLAGER_SPOTS[i]) or zone.thing_at(VILLAGER_SPOTS[i]) >= 0):
			i += 1
		if i >= VILLAGER_SPOTS.size():
			return
		var c: Vector2i = VILLAGER_SPOTS[i]
		var npc := Npc.new()
		npc.npc_name = v["name"]
		npc.dialogue_id = ""
		npc.cell = c
		npc.art_path = v["art"]
		npc.facing = 0
		npc.position = map.cell_center(c)
		_add_thing(npc, c, true)
		npc.set_lift(map.level_at(c) * MapData.LEVEL_PX)
		i += 1


func talk(speaker: String, dialogue_id: String) -> void:
	player.frozen = true
	if dialogue_id == "":
		runner.start(speaker, "villager_" + speaker.to_lower(), _villager_dialogue(speaker))
	else:
		runner.start(speaker, dialogue_id)
	if not runner.is_open():
		player.frozen = false


## Talk for villagers who have no dialogue file: made from their traits and mood.
func _villager_dialogue(vname: String) -> String:
	var v := town.villager(vname)
	var trait_lines := {"wise": "I've seen hard winters. We'll see this one through.", "hardy": "A scratch won't keep me down.",
		"thrifty": "I can make a sack of oats last a week.", "hardworking": "Point me at work and I'll do it.",
		"brave": "If there's fighting to be done, I'm not one to hide.", "cheerful": "Could be worse! We've a fire and friends.",
		"lazy": "Is it time for a rest yet?", "timid": "Those raiders... I don't sleep well."}
	var t: String = trait_lines.get(str(v.get("traits", [""])[0]) if not v.get("traits", []).is_empty() else "", "Glad to be here.")
	var m := int(v.get("morale", 50))
	var mood := "Things are good. I'm glad I came." if m >= 70 else ("We're getting by." if m >= 40 else "I'm not sure how much longer I can do this.")
	return """[start ? in_party:%s]
Ready when you are.
> Go back to camp. -> dismiss
> Let's go. -> end
[start]
I'm %s. %s
> How are you holding up? -> mood
> Join my honor guard. {can_recruit:%s} -> recruit
> Goodbye. -> end
[mood]
%s
-> start
[recruit]
@recruit %s
Lead the way.
[dismiss]
@dismiss %s
I'll head back to camp.
""" % [vname, vname, t, vname, mood, vname, vname]


func _extra_check(word: String):
	if word.begins_with("can_recruit:"):
		var v := town.villager(word.substr(12))
		if v.is_empty() or not bool(v.get("recruitable", true)) or v["status"] != "camp" or int(v["injured"]) > 0:
			return false
		if state.party.size() >= 2:
			return false
		if town.has_trait(v, "timid") and int(v["morale"]) < 80:
			return false
		return true
	if word.begins_with("in_party:"):
		return state.party.has(word.substr(9))
	if word.begins_with("built:"):
		return town.has_building(word.substr(6))
	return null


func _on_action(words: PackedStringArray) -> void:
	match words[0]:
		"recruit":
			if words.size() > 1:
				var v := town.villager(words[1])
				if not v.is_empty() and state.party.size() < 2:
					v["status"] = "party"
					state.party.append(words[1])
					hud.toast("%s joined your honor guard" % words[1])
					_pending_open = "rebuild"
		"dismiss":
			if words.size() > 1:
				var v := town.villager(words[1])
				state.party.erase(words[1])
				if not v.is_empty():
					v["status"] = "camp"
				hud.toast("%s went back to camp" % words[1])
				_pending_open = "rebuild"
		"open":
			if words.size() > 1:
				_pending_open = words[1]
		"end_act":
			_pending_open = "end_act"
		_:
			push_warning("Unknown dialogue action: @" + " ".join(words))


func _on_dialogue_finished() -> void:
	player.frozen = false
	_update_tracker()
	var p := _pending_open
	_pending_open = ""
	match p:
		"council", "craft":
			town_window.open(p)
		"rebuild":
			build_things()
			_rebuild_followers()
		"end_act":
			_show_end_of_act()


func _rebuild_followers() -> void:
	for f in followers:
		if is_instance_valid(f):
			f.queue_free()
	followers.clear()
	for i in range(state.party.size()):
		var v := town.villager(str(state.party[i]))
		if v.is_empty():
			continue
		var f := Follower.new()
		f.villager_name = v["name"]
		f.art_path = v["art"]
		f.leader = player
		f.map = map
		f.index = i
		f.position = player.position + Vector2(-20 * (i + 1), 10)
		world.add_child(f)
		followers.append(f)


# ---------------------------------------------------------------- combat
func _check_aggro() -> void:
	for e in _enemies:
		var n: Node2D = e["node"]
		if not is_instance_valid(n) or not n.visible:
			continue
		var c := map.cell_of(n.position)
		if maxi(absi(c.x - player.cell.x), absi(c.y - player.cell.y)) <= 3:
			start_battle(str(e["group"]))
			return


func _unit_from_def(type_id: String, node: Node2D, c: Vector2i, team: String) -> CombatUnit:
	var d: Dictionary = Town.defs("units").get(type_id, {})
	var u := CombatUnit.new()
	u.unit_type = type_id
	u.name = str(d.get("name", type_id))
	u.team = team
	u.node = node
	u.cell = c
	u.max_hp = int(d.get("hp", 10))
	u.hp = u.max_hp
	u.atk = int(d.get("atk", 3))
	u.def = int(d.get("def", 0))
	u.move = int(d.get("move", 4))
	u.speed = int(d.get("speed", 5))
	u.reach = int(d.get("range", 1))
	u.xp = int(d.get("xp", 0))
	u.gold = int(d.get("gold", 0))
	u.art = str(d.get("art", ""))
	return u


func start_battle(group: String) -> void:
	if in_battle():
		return
	var fighters: Array[CombatUnit] = []
	# you
	player.position = map.cell_center(player.cell)
	var me := CombatUnit.new()
	me.name = "You"
	me.is_player = true
	me.team = "player"
	me.controlled = true
	me.node = player
	me.cell = player.cell
	me.max_hp = max_hp()
	me.hp = player_hp
	me.atk = player_atk()
	me.def = player_def()
	me.move = 4
	me.speed = 6
	me.can_brace = str(ItemDB.get_item(str(player.doll.equipped.get("off_hand", ""))).get("action", "")) == "Brace"
	me.art = "res://art/characters/whole/villager.png"
	fighters.append(me)
	var taken := {player.cell: true}
	# enemies in the group
	for e in _enemies:
		if str(e["group"]) != group or not is_instance_valid(e["node"]):
			continue
		var n: Node2D = e["node"]
		var c := map.cell_of(n.position)
		var u := _unit_from_def(str(e["thing"].get("unit", "brigand")), n, c, "enemy")
		u.group = group
		fighters.append(u)
		taken[c] = true
	# your honor guard
	for f in followers:
		var v := town.villager(f.villager_name)
		if v.is_empty():
			continue
		f.following = false
		var c := _free_cell_near(player.cell, taken)
		taken[c] = true
		var u := CombatUnit.new()
		u.name = f.villager_name
		u.villager = f.villager_name
		u.team = "player"
		u.controlled = true
		u.node = f
		u.cell = c
		var fight := town.skill(v, "fight")
		var lvl := int(v.get("level", 1))
		u.max_hp = 12 + fight * 3 + (lvl - 1) * 3
		u.hp = u.max_hp
		u.atk = 2 + fight + (lvl - 1) + (2 if town.has_trait(v, "brave") else 0)
		u.def = 1
		u.move = 4
		u.speed = 5
		u.reach = 4 if bool(v.get("ranged", false)) else 1
		u.art = v["art"]
		fighters.append(u)
	# guards nearby
	for a in _allies:
		var n: Node2D = a["node"]
		var c := map.cell_of(n.position)
		if maxi(absi(c.x - player.cell.x), absi(c.y - player.cell.y)) > 12:
			continue
		var art := str(a["thing"].get("art", ""))
		var u := _unit_from_def("guard_archer" if art.ends_with("archer.png") else "town_guard", n, c, "player")
		u.art = art
		fighters.append(u)
		taken[c] = true
	_launch(fighters)


func _launch(fighters: Array[CombatUnit]) -> void:
	player.frozen = true
	for u in fighters:
		map.reveal(u.cell, 4)
	_update_hidden()
	for u in fighters:
		u.node.visible = true
	hud.set_help_visible(false)
	battle = Battle.new()
	battle.main = self
	add_child(battle)
	battle.finished.connect(_on_battle_finished)
	battle.auto_player = auto_battles
	battle.start(fighters)


func _free_cell_near(c: Vector2i, taken: Dictionary) -> Vector2i:
	for r in range(1, 5):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var n := c + Vector2i(dx, dy)
				if taken.has(n) or map.is_blocked(n) or absi(map.level_at(n) - map.level_at(c)) > 1:
					continue
				return n
	return c


func _on_battle_finished(r: Dictionary) -> void:
	hud.set_help_visible(true)
	var units: Array[CombatUnit] = battle.units
	battle.queue_free()
	for u in units:
		if u.is_player:
			player_hp = maxi(1, u.hp)
			player.modulate = Color.WHITE
	for vname in r["fallen"]:
		var v := town.villager(vname)
		if not v.is_empty():
			v["injured"] = 4
			v["status"] = "camp"
		state.party.erase(vname)
	if r["result"] == "win":
		for g in r["groups"]:
			state.set_flag("defeated_" + str(g))
		for u in r["killed"]:
			_enemies = _enemies.filter(func(e): return e["node"] != u.node)
			map.set_occupied(u.cell, false)
			u.node.queue_free()
		gold += int(r["gold"])
		hud.set_gold(gold)
		var lv := state.add_xp(int(r["xp"]))
		var msg := "Victory!  +%d xp" % int(r["xp"])
		if int(r["gold"]) > 0:
			msg += "  +%d gold" % int(r["gold"])
		if lv > 0:
			msg += "   Level up! You are level %d." % state.level
			player_hp = max_hp()
		for vname in state.party:
			var v := town.villager(str(vname))
			if v.is_empty():
				continue
			v["xp"] = int(v.get("xp", 0)) + int(r["xp"]) / 2
			while int(v["xp"]) >= 40 * int(v.get("level", 1)):
				v["xp"] = int(v["xp"]) - 40 * int(v.get("level", 1))
				v["level"] = int(v.get("level", 1)) + 1
				v["skills"]["fight"] = int(v["skills"].get("fight", 0)) + 1
				msg += "   %s reached level %d." % [vname, v["level"]]
		hud.toast(msg)
		for u in units:
			if u.alive() and not u.is_player and u.team == "player" and u.villager == "":
				pass
		if r["groups"].has("black_banner"):
			_show_end_of_act.call_deferred()
	else:
		# beaten: wake up in camp, poorer
		var lost := gold / 5
		gold -= lost
		hud.set_gold(gold)
		player_hp = max_hp() / 2
		for u in units:
			if u.team == "enemy" and u.group.begins_with("raid"):
				u.node.queue_free()
		if zone.id == START_ZONE and str(r["groups"][0] if not r["groups"].is_empty() else "").begins_with("raid"):
			for k in Town.RESOURCES:
				town.res[k] = int(int(town.res[k]) * 0.7)
		player.frozen = false
		for f in followers:
			f.following = true
		_rebuild_followers()
		enter_zone(START_ZONE, null)
		town_window.show_text("Beaten", ["You were knocked out and carried back to camp.", "You lost %d gold." % lost])
		return
	player.frozen = false
	_rebuild_followers()
	_update_tracker()


func _start_raid(story: bool) -> void:
	var group := "black_banner" if story else "raid_%d" % town.day
	var types: Array[String] = []
	if story:
		types.assign(["dark_knight_captain", "brigand_alt", "brigand_alt", "brigand_archer", "brigand_alt", "bandit_torch", "brigand_archer"])
	else:
		var n := mini(2 + town.day / 4, 6)
		for i in range(n):
			types.append("brigand_archer" if i % 3 == 2 else "brigand_alt")
	var spots := [Vector2i(23, 17), Vector2i(25, 17), Vector2i(22, 18), Vector2i(24, 18), Vector2i(26, 18),
		Vector2i(23, 19), Vector2i(25, 19), Vector2i(21, 17), Vector2i(27, 17)]
	var k := 0
	for tp in types:
		while k < spots.size() and map.is_blocked(spots[k]):
			k += 1
		if k >= spots.size():
			break
		var c: Vector2i = spots[k]
		k += 1
		var d: Dictionary = Town.defs("units").get(tp, {})
		var w := _place_whole(str(d.get("art", "")), c, 4)
		map.set_occupied(c, true)
		w.visible = true
		_enemies.append({"node": w, "thing": {"unit": tp}, "group": group})
	# you face them from the plaza
	if player.cell.y > 15 or player.cell.y < 6:
		var c := Vector2i(24, 12)
		player.position = map.cell_center(c)
		player.cell = c
	map.reveal(Vector2i(24, 16), 9)
	start_battle(group)


func _show_end_of_act() -> void:
	state.set_flag("act1_complete")
	town_window.show_text("End of Act 1", [
		"The Black Banner's captain falls, and his raiders scatter into the Darkwood.",
		"The camp holds. Word spreads that Brom's people can stand their ground,",
		"and more will come looking for shelter behind your walls.",
		"",
		"Act 2 isn't built yet: the warring faction's storyline, more zones and the final battle are next on the roadmap.",
		"You can keep playing: the town keeps growing, raids keep coming, and every zone stays open.",
	])
