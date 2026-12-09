class_name MapEditor
extends CanvasLayer
## The in-game map editor. F1 opens and closes it.
##
## Paint the ground and its height, place buildings, props, characters, villagers you can talk to,
## chests and exits, move the player start, make new zones, then Save (Ctrl+S). Saving writes
## res://zones/<id>/map.txt and zone.json (and a starter dialogue file for each new villager).
## Saving only works when the game is run from the Godot editor (F5), which is how you test it.
##
## Controls: WASD / arrows or middle-drag to pan, mouse wheel to zoom, left click to paint or place,
## right click to lower height or erase, R to turn a character, Ctrl+Z to undo, Ctrl+S to save.

const PANEL_W := 300
const PAN_SPEED := 700.0
const UNDO_LIMIT := 40

const GROUND := [
	["Grass", "g"], ["Dirt path", "d"], ["Rock", "r"], ["Wall / tower stone", "w"],
	["Stairs / ramp", "s"], ["Water", "~"], ["Tree", "t"], ["Boulder", "b"],
]
const OBJECT_DIRS := ["res://art/placeholder/buildings", "res://art/town", "res://art/props",
		"res://art/placeholder/props", "res://art/placeholder/nature"]
const CHARACTER_DIR := "res://art/characters/whole"
const TOOLS := ["Ground", "Height", "Object", "Character", "Villager", "Enemy", "Chest", "Plot", "Exit", "Start", "Erase"]

var main: Node
var active := false
var tool := "Ground"
var _dirty := false
var _undo: Array = []
var _fog: Array = []
var _fog_map: MapData = null
var _hover := Vector2i(-1, -1)
var _painting := false
var _paint_button := MOUSE_BUTTON_LEFT
var _stroke: Dictionary = {}
var _stroke_changed_ground := false
var _panning := false

# UI
var _panel: PanelContainer
var _title: Label
var _zone_pick: OptionButton
var _zone_name: LineEdit
var _decor_check: CheckBox
var _tool_buttons: Dictionary = {}
var _opts: VBoxContainer
var _status: Label
var _hover_label: Label
var _cursor: EditorCursor
var _new_zone_dialog: ConfirmationDialog
var _new_name: LineEdit
var _new_w: SpinBox
var _new_h: SpinBox

# per-tool options
var _ground_list: ItemList
var _brush: OptionButton
var _flat_level: SpinBox
var _object_list: ItemList
var _object_paths: Array[String] = []
var _blocks_check: CheckBox
var _char_list: ItemList
var _char_paths: Array[String] = []
var _villager_name: LineEdit
var _villager_list: ItemList
var _chest_gold: SpinBox
var _chest_items: LineEdit
var _exit_pick: OptionButton
var _enemy_list: ItemList
var _enemy_ids: Array[String] = []
var _enemy_group: LineEdit
var _plot_w: SpinBox
var _plot_h: SpinBox
var _option_pages: Dictionary = {}


func _ready() -> void:
	layer = 20
	_build_ui()
	_panel.visible = false
	_hover_label.visible = false
	_cursor = EditorCursor.new()
	_cursor.editor = self
	_cursor.visible = false
	_cursor.z_index = 200


# ---------------------------------------------------------------- open / close
func open() -> void:
	if active:
		return
	active = true
	main.player.frozen = true
	main.hud.set_play_ui_visible(false)
	main.hud.set_prompt("")
	if main.cam.in_combat:
		main._toggle_combat_preview()
	_panel.visible = true
	_hover_label.visible = true
	if _cursor.get_parent() == null:
		main.add_child(_cursor)
	_cursor.visible = true
	_enter_zone_view()
	_refresh_zone_list()
	_set_status("Editing. Ctrl+S saves.")


func close() -> void:
	if not active:
		return
	active = false
	_panel.visible = false
	_hover_label.visible = false
	_cursor.visible = false
	main.cam.free = false
	var m: MapData = main.map
	if _fog_map == m and not _fog.is_empty():
		m.load_fog(_fog)
	m.reveal(main.player.cell, main.REVEAL_RADIUS)
	main._update_hidden()
	main.hud.set_play_ui_visible(true)
	main.player.frozen = false
	if _dirty:
		main.hud.toast("Map editor: unsaved changes (they stay until you quit; F1 and Ctrl+S to save)")


## Shows the whole zone and points the camera at the player.
func _enter_zone_view() -> void:
	var m: MapData = main.map
	_fog = m.save_fog()
	_fog_map = m
	m.reveal_all()
	main._update_hidden()
	main.cam.free = true
	main.cam.free_target = main.player.global_position
	_zone_name.text = main.zone.title
	_decor_check.set_pressed_no_signal(main.zone.random_decor)
	_refresh_exit_targets()
	_update_title()


# ---------------------------------------------------------------- input
func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	var handled := true
	if event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		if k.keycode == KEY_F1 or k.keycode == KEY_ESCAPE:
			close()
		elif k.keycode == KEY_S and k.ctrl_pressed:
			save()
		elif k.keycode == KEY_Z and k.ctrl_pressed:
			undo()
		elif k.keycode == KEY_R:
			_rotate_at(_hover)
		else:
			handled = false
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			main.cam.zoom_in()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			main.cam.zoom_out()
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_panning = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				_begin_stroke(mb.button_index)
			else:
				_end_stroke()
		else:
			handled = false
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _panning:
			main.cam.free_target -= mm.relative / main.cam.zoom.x
		_update_hover()
		if _painting:
			_apply_paint(_hover)
		handled = false
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not active:
		return
	var focus := get_viewport().gui_get_focus_owner()
	if not (focus is LineEdit or focus is SpinBox):
		var dir := Vector2(
			Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
			Input.get_action_strength("move_down") - Input.get_action_strength("move_up"))
		if dir.length() > 0.1:
			main.cam.free_target += dir.normalized() * PAN_SPEED / main.cam.zoom.x * delta
	_update_hover()
	_cursor.queue_redraw()


func _update_hover() -> void:
	var m: MapData = main.map
	var over_panel := get_viewport().get_mouse_position().x < PANEL_W + 8
	if over_panel:
		_hover = Vector2i(-1, -1)
	else:
		_hover = m.cell_at_screen(main.get_global_mouse_position())
	if not m.in_bounds(_hover):
		_hover_label.text = ""
		return
	var names := {"g": "grass", "d": "dirt path", "r": "rock", "w": "wall stone", "s": "stairs", "t": "tree", "b": "boulder", "~": "water"}
	var txt := "cell %d,%d   height %d   %s" % [_hover.x, _hover.y, m.level_at(_hover), names.get(m.kind_at(_hover), m.kind_at(_hover))]
	var i: int = main.zone.thing_at(_hover)
	if i >= 0:
		txt += "   |   " + _describe(main.zone.things[i])
	if _hover == main.zone.start:
		txt += "   |   player start"
	_hover_label.text = txt


func _describe(t: Dictionary) -> String:
	match str(t.get("type", "")):
		"npc":
			return "villager %s (dialogue/%s.txt)" % [t.get("name", "?"), t.get("dialogue", "?")]
		"figure":
			return "character " + str(t.get("art", "")).get_file().get_basename()
		"chest":
			return "chest %s (%d gold)" % [t.get("id", "?"), int(t.get("gold", 0))]
		"exit":
			return "exit to " + str(t.get("to", "?"))
		"enemy":
			return "enemy %s (group %s)" % [t.get("unit", "?"), t.get("group", "?")]
		"plot":
			return "plot %s" % t.get("id", "?")
		"bed":
			return "bed (sleep)"
	return "object " + str(t.get("art", "")).get_file().get_basename()


# ---------------------------------------------------------------- editing
func _begin_stroke(button: int) -> void:
	if not main.map.in_bounds(_hover):
		return
	_push_undo()
	_painting = true
	_paint_button = button
	_stroke.clear()
	_stroke_changed_ground = false
	if tool == "Ground" or tool == "Height":
		_apply_paint(_hover)
	else:
		_painting = false
		_place(_hover, button == MOUSE_BUTTON_RIGHT)


func _end_stroke() -> void:
	if _painting and _stroke_changed_ground:
		main.build_things()
	_painting = false


func _brush_cells(c: Vector2i) -> Array[Vector2i]:
	var size: int = [1, 2, 3, 5][_brush.selected]
	var out: Array[Vector2i] = []
	var r0: int = -(size - 1) / 2
	for dy in range(size):
		for dx in range(size):
			var n := c + Vector2i(r0 + dx, r0 + dy)
			if main.map.in_bounds(n):
				out.append(n)
	return out


func _apply_paint(c: Vector2i) -> void:
	var m: MapData = main.map
	if not m.in_bounds(c):
		return
	var changed := false
	for n in _brush_cells(c):
		if _stroke.has(n):
			continue
		_stroke[n] = true
		if tool == "Ground":
			var sel := _ground_list.get_selected_items()
			var k: String = GROUND[sel[0] if not sel.is_empty() else 0][1]
			if _paint_button == MOUSE_BUTTON_RIGHT:
				k = MapData.KIND_GRASS
			if m.kind_at(n) != k:
				m.set_kind(n, k)
				changed = true
		elif tool == "Height":
			var lvl := m.level_at(n)
			if Input.is_key_pressed(KEY_SHIFT):
				lvl = int(_flat_level.value)
			elif _paint_button == MOUSE_BUTTON_RIGHT:
				lvl -= 1
			else:
				lvl += 1
			lvl = clampi(lvl, 0, 9)
			if lvl != m.level_at(n):
				m.set_level(n, lvl)
				changed = true
	if changed:
		_stroke_changed_ground = true
		main.terrain.redraw_all()
		_mark_dirty()


## Place (or with right click, remove) a thing for the current tool.
func _place(c: Vector2i, erase: bool) -> void:
	var z: ZoneData = main.zone
	var idx := z.thing_at(c)
	if erase or tool == "Erase":
		if idx >= 0:
			z.things.remove_at(idx)
			_rebuild()
		else:
			_undo.pop_back()
		return
	var t := {}
	match tool:
		"Object":
			var sel := _object_list.get_selected_items()
			if sel.is_empty():
				_set_status("Pick an object from the list first.")
				_undo.pop_back()
				return
			var path: String = _object_paths[sel[0]]
			t = {"type": "prop", "art": path, "cell": [c.x, c.y], "blocks": _blocks_check.button_pressed}
			var tex: Texture2D = load(path)
			var w := maxi(1, int(tex.get_width() / 32.0 * 0.8 + 0.5))
			var h := maxi(1, int(tex.get_height() / 32.0 * 0.55 + 0.5))
			if w > 1 or h > 1:
				t["size"] = [w, h]
		"Character":
			var sel := _char_list.get_selected_items()
			if sel.is_empty():
				_set_status("Pick a character from the list first.")
				_undo.pop_back()
				return
			t = {"type": "figure", "art": _char_paths[sel[0]], "cell": [c.x, c.y], "facing": 0}
		"Villager":
			var sel := _villager_list.get_selected_items()
			var npc_name := _villager_name.text.strip_edges()
			if sel.is_empty() or npc_name == "":
				_set_status("Type a name and pick a look first.")
				_undo.pop_back()
				return
			t = {"type": "npc", "name": npc_name, "art": _char_paths[sel[0]], "cell": [c.x, c.y], "facing": 0,
				"dialogue": _slug(npc_name)}
			_set_status("Placed %s. Save to create dialogue/%s.txt." % [npc_name, _slug(npc_name)])
		"Enemy":
			var sel := _enemy_list.get_selected_items()
			var grp := _enemy_group.text.strip_edges()
			if sel.is_empty() or grp == "":
				_set_status("Pick an enemy and type a group name first.")
				_undo.pop_back()
				return
			t = {"type": "enemy", "unit": _enemy_ids[sel[0]], "cell": [c.x, c.y], "group": _slug(grp), "facing": 0}
		"Plot":
			t = {"type": "plot", "id": "plot_%d_%d" % [c.x, c.y], "cell": [c.x, c.y], "size": [int(_plot_w.value), int(_plot_h.value)]}
		"Chest":
			var items: Array = []
			for it in _chest_items.text.split(",", false):
				if it.strip_edges() != "":
					items.append(it.strip_edges())
			t = {"type": "chest", "id": "chest_%d_%d" % [c.x, c.y], "cell": [c.x, c.y],
				"gold": int(_chest_gold.value), "items": items}
		"Exit":
			if _exit_pick.item_count == 0 or _exit_pick.selected < 0:
				_set_status("Make a second zone first (New zone), then place an exit to it.")
				_undo.pop_back()
				return
			t = {"type": "exit", "cell": [c.x, c.y], "to": _exit_pick.get_item_text(_exit_pick.selected)}
		"Start":
			z.start = c
			_rebuild()
			return
	if t.is_empty():
		_undo.pop_back()
		return
	if idx >= 0 and tool != "Object":
		z.things.remove_at(idx)   # replace what was on that cell
	z.things.append(t)
	_rebuild()


func _rotate_at(c: Vector2i) -> void:
	var z: ZoneData = main.zone
	var idx := z.thing_at(c)
	if idx < 0 or not z.things[idx].has("facing"):
		return
	_push_undo()
	z.things[idx]["facing"] = (int(z.things[idx]["facing"]) + 1) % 8
	_rebuild()


func _rebuild() -> void:
	main.build_things()
	main.map.reveal_all()
	main._update_hidden()
	_mark_dirty()


func _push_undo() -> void:
	_undo.append({"map": main.map.snapshot(), "things": main.zone.things.duplicate(true),
		"start": main.zone.start, "zone": main.zone.id})
	if _undo.size() > UNDO_LIMIT:
		_undo.pop_front()


func undo() -> void:
	while not _undo.is_empty() and _undo.back()["zone"] != main.zone.id:
		_undo.pop_back()
	if _undo.is_empty():
		_set_status("Nothing to undo.")
		return
	var u: Dictionary = _undo.pop_back()
	main.map.restore(u["map"])
	main.zone.things = u["things"]
	main.zone.start = u["start"]
	main.terrain.redraw_all()
	_rebuild()
	_set_status("Undone.")


func _mark_dirty() -> void:
	_dirty = true
	_update_title()


func _update_title() -> void:
	_title.text = "Map editor%s\n%s (zones/%s)" % [" *" if _dirty else "", main.zone.title, main.zone.id]


# ---------------------------------------------------------------- saving and zones
func save() -> void:
	var z: ZoneData = main.zone
	z.title = _zone_name.text.strip_edges() if _zone_name.text.strip_edges() != "" else z.title
	var err := z.save()
	if err == OK:
		err = main.map.save_to_file(ZoneData.map_path(z.id), z.title)
	if err != OK:
		_set_status("Couldn't save (error %d). Run the game from the Godot editor (F5) to save." % err)
		return
	var made: Array[String] = []
	for t in z.things:
		if str(t.get("type", "")) == "npc":
			var did := str(t.get("dialogue", ""))
			if did != "" and not FileAccess.file_exists(Dialogue.path_for(did)):
				DirAccess.make_dir_recursive_absolute(Dialogue.DIR)
				var f := FileAccess.open(Dialogue.path_for(did), FileAccess.WRITE)
				if f:
					f.store_string(Dialogue.placeholder_text(str(t.get("name", did)), did))
					f.close()
					made.append("dialogue/%s.txt" % did)
	_dirty = false
	_update_title()
	var msg := "Saved zones/%s." % z.id
	if not made.is_empty():
		msg += " New: " + ", ".join(made)
	_set_status(msg)


func _refresh_zone_list() -> void:
	_zone_pick.clear()
	var ids := ZoneData.list_ids()
	for zid in main._zones.keys():
		if not ids.has(zid):
			ids.append(zid)
	for i in range(ids.size()):
		_zone_pick.add_item(ids[i])
		if ids[i] == main.zone.id:
			_zone_pick.select(i)
	_refresh_exit_targets()


func _refresh_exit_targets() -> void:
	_exit_pick.clear()
	for i in range(_zone_pick.item_count):
		var zid := _zone_pick.get_item_text(i)
		if zid != main.zone.id:
			_exit_pick.add_item(zid)


func _on_zone_picked(i: int) -> void:
	var zid := _zone_pick.get_item_text(i)
	if zid == main.zone.id:
		return
	if _dirty:
		save()
	_restore_fog_before_leaving()
	main.enter_zone(zid, null)
	_enter_zone_view()
	_set_status("Now editing " + main.zone.title)


func _restore_fog_before_leaving() -> void:
	if _fog_map == main.map and not _fog.is_empty():
		main.map.load_fog(_fog)


func _on_new_zone() -> void:
	_new_name.text = ""
	_new_zone_dialog.popup_centered()
	_new_name.grab_focus()


func _create_zone() -> void:
	var title := _new_name.text.strip_edges()
	if title == "":
		title = "New zone"
	var zid := _slug(title)
	var n := 2
	while FileAccess.file_exists(ZoneData.json_path(zid)) or main._zones.has(zid):
		zid = "%s_%d" % [_slug(title), n]
		n += 1
	if _dirty:
		save()
	var w := int(_new_w.value)
	var h := int(_new_h.value)
	var z := ZoneData.new()
	z.id = zid
	z.title = title
	z.start = Vector2i(w / 2, h / 2)
	var m := MapData.make_blank(w, h)
	main.register_zone(z, m)
	var err := z.save()
	if err == OK:
		err = m.save_to_file(ZoneData.map_path(zid), title)
	_restore_fog_before_leaving()
	main.enter_zone(zid, null)
	_dirty = false
	_enter_zone_view()
	_refresh_zone_list()
	if err != OK:
		_set_status("Made %s, but couldn't save it to disk (run from the Godot editor)." % title)
	else:
		_set_status("Made zones/%s. Add an Exit here back to the other zone, and one there to here." % zid)


static func _slug(s: String) -> String:
	var out := ""
	for ch in s.to_lower():
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			out += ch
		elif out != "" and not out.ends_with("_"):
			out += "_"
	out = out.trim_suffix("_")
	return out if out != "" else "zone"


func _set_status(t: String) -> void:
	_status.text = t


# ---------------------------------------------------------------- UI
func _build_ui() -> void:
	var vp := get_viewport().get_visible_rect().size
	_panel = PanelContainer.new()
	_panel.position = Vector2.ZERO
	_panel.custom_minimum_size = Vector2(PANEL_W, vp.y)
	_panel.size = Vector2(PANEL_W, vp.y)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.07, 0.09, 0.96)
	style.border_color = Color(0.55, 0.45, 0.28)
	style.border_width_right = 2
	style.set_content_margin_all(10)
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(PANEL_W - 20, vp.y - 20)
	_panel.add_child(scroll)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(PANEL_W - 34, 0)
	box.add_theme_constant_override("separation", 6)
	scroll.add_child(box)

	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 16)
	_title.add_theme_color_override("font_color", Color(0.93, 0.85, 0.65))
	box.add_child(_title)

	var zrow := HBoxContainer.new()
	_zone_pick = OptionButton.new()
	_zone_pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_zone_pick.item_selected.connect(_on_zone_picked)
	_zone_pick.focus_mode = Control.FOCUS_NONE
	zrow.add_child(_zone_pick)
	var nz := Button.new()
	nz.text = "New zone"
	nz.focus_mode = Control.FOCUS_NONE
	nz.pressed.connect(_on_new_zone)
	zrow.add_child(nz)
	box.add_child(zrow)

	box.add_child(_small("Zone name"))
	_zone_name = LineEdit.new()
	_zone_name.text_changed.connect(func(_t: String): _mark_dirty())
	box.add_child(_zone_name)
	_decor_check = CheckBox.new()
	_decor_check.text = "Random rocks and flowers on grass"
	_decor_check.focus_mode = Control.FOCUS_NONE
	_decor_check.toggled.connect(func(on: bool):
		main.zone.random_decor = on
		_rebuild())
	box.add_child(_decor_check)

	box.add_child(HSeparator.new())
	var grid := GridContainer.new()
	grid.columns = 3
	var group := ButtonGroup.new()
	for tname in TOOLS:
		var b := Button.new()
		b.text = tname
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(86, 0)
		b.pressed.connect(_set_tool.bind(tname))
		grid.add_child(b)
		_tool_buttons[tname] = b
	box.add_child(grid)

	_opts = VBoxContainer.new()
	box.add_child(_opts)
	_build_option_pages()

	box.add_child(HSeparator.new())
	var save_b := Button.new()
	save_b.text = "Save zone (Ctrl+S)"
	save_b.focus_mode = Control.FOCUS_NONE
	save_b.pressed.connect(save)
	box.add_child(save_b)
	var undo_b := Button.new()
	undo_b.text = "Undo (Ctrl+Z)"
	undo_b.focus_mode = Control.FOCUS_NONE
	undo_b.pressed.connect(undo)
	box.add_child(undo_b)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(PANEL_W - 40, 0)
	_status.add_theme_font_size_override("font_size", 13)
	_status.add_theme_color_override("font_color", Color(0.7, 0.85, 0.7))
	box.add_child(_status)
	var help := _small("WASD or middle-drag: pan   Wheel: zoom\nLeft click: paint / place   Right click: lower / erase\nR: turn character   F1 or Esc: back to playing")
	box.add_child(help)

	_hover_label = Label.new()
	_hover_label.position = Vector2(PANEL_W + 16, vp.y - 34)
	_hover_label.add_theme_font_size_override("font_size", 15)
	_hover_label.add_theme_constant_override("outline_size", 6)
	_hover_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	add_child(_hover_label)

	_new_zone_dialog = ConfirmationDialog.new()
	_new_zone_dialog.title = "New zone"
	var nb := VBoxContainer.new()
	nb.add_child(_small("Name"))
	_new_name = LineEdit.new()
	_new_name.placeholder_text = "e.g. Old Mill"
	nb.add_child(_new_name)
	nb.add_child(_small("Width and height in cells"))
	var sz := HBoxContainer.new()
	_new_w = _spin(10, 120, 40)
	_new_h = _spin(10, 120, 30)
	sz.add_child(_new_w)
	sz.add_child(_new_h)
	nb.add_child(sz)
	_new_zone_dialog.add_child(nb)
	_new_zone_dialog.confirmed.connect(_create_zone)
	add_child(_new_zone_dialog)

	_set_tool("Ground")
	(_tool_buttons["Ground"] as Button).set_pressed_no_signal(true)


func _build_option_pages() -> void:
	# Ground
	var p := _page("Ground")
	p.add_child(_small("Left click paints, right click paints grass."))
	_ground_list = ItemList.new()
	_ground_list.custom_minimum_size = Vector2(0, 190)
	for g in GROUND:
		_ground_list.add_item(g[0])
	_ground_list.select(1)
	p.add_child(_ground_list)
	# Height
	p = _page("Height")
	p.add_child(_small("Left click raises one level, right click lowers.\nShift + click sets cells to this level:"))
	_flat_level = _spin(0, 9, 1)
	p.add_child(_flat_level)
	p.add_child(_small("Tip: a hill needs Stairs (Ground tool) at one edge\nso you can walk up; you can always jump up one level."))
	# Brush size (shared by Ground and Height): lives under the pages
	_brush = OptionButton.new()
	for s in ["Brush 1x1", "Brush 2x2", "Brush 3x3", "Brush 5x5"]:
		_brush.add_item(s)
	_brush.focus_mode = Control.FOCUS_NONE
	_opts.add_child(_brush)
	# Object
	p = _page("Object")
	p.add_child(_small("Buildings, props and nature. Right click removes."))
	_blocks_check = CheckBox.new()
	_blocks_check.text = "Blocks walking"
	_blocks_check.button_pressed = true
	_blocks_check.focus_mode = Control.FOCUS_NONE
	p.add_child(_blocks_check)
	_object_list = _icon_list()
	for d in OBJECT_DIRS:
		for path in _pngs(d):
			_object_paths.append(path)
			_object_list.add_item(path.get_file().get_basename(), _thumb(path, false))
	p.add_child(_object_list)
	# Character
	for path in _pngs(CHARACTER_DIR):
		_char_paths.append(path)
	p = _page("Character")
	p.add_child(_small("Someone who just stands there (guards, enemies\nfor later). R turns them. Right click removes."))
	_char_list = _icon_list()
	for path in _char_paths:
		_char_list.add_item(path.get_file().get_basename(), _thumb(path, true))
	p.add_child(_char_list)
	# Villager
	p = _page("Villager")
	p.add_child(_small("A villager you can talk to. Saving makes their\ndialogue file in dialogue/ for you to fill in."))
	_villager_name = LineEdit.new()
	_villager_name.placeholder_text = "Name, e.g. Tomas"
	p.add_child(_villager_name)
	_villager_list = _icon_list()
	for path in _char_paths:
		_villager_list.add_item(path.get_file().get_basename(), _thumb(path, true))
	p.add_child(_villager_list)
	# Enemy
	p = _page("Enemy")
	p.add_child(_small("Enemies in the same group fight together. Beating a\ngroup sets the flag defeated_<group> (use it in quests)."))
	_enemy_group = LineEdit.new()
	_enemy_group.placeholder_text = "Group name, e.g. bandit_den"
	_enemy_group.text = "group_1"
	p.add_child(_enemy_group)
	_enemy_list = _icon_list()
	var units := Town.defs("units")
	for uid in units.keys():
		_enemy_ids.append(str(uid))
		_enemy_list.add_item(str(units[uid].get("name", uid)), _thumb(str(units[uid].get("art", "")), true))
	p.add_child(_enemy_list)
	# Plot
	p = _page("Plot")
	p.add_child(_small("An empty building plot. In the home camp, workers\ncan build on it (E on the stakes). Size in cells:"))
	var prow := HBoxContainer.new()
	_plot_w = _spin(1, 8, 4)
	_plot_h = _spin(1, 6, 3)
	prow.add_child(_plot_w)
	prow.add_child(_plot_h)
	p.add_child(prow)
	# Chest
	p = _page("Chest")
	p.add_child(_small("Gold inside:"))
	_chest_gold = _spin(0, 9999, 10)
	p.add_child(_chest_gold)
	p.add_child(_small("Items inside (ids from data/items.json, commas):"))
	_chest_items = LineEdit.new()
	_chest_items.placeholder_text = "e.g. leather_cap, wood_shield"
	p.add_child(_chest_items)
	# Exit
	p = _page("Exit")
	p.add_child(_small("Walking onto an exit takes you to this zone.\nYou arrive next to its exit back here, if it has one."))
	_exit_pick = OptionButton.new()
	_exit_pick.focus_mode = Control.FOCUS_NONE
	p.add_child(_exit_pick)
	# Start
	p = _page("Start")
	p.add_child(_small("Click where the player starts in this zone\n(the yellow flag)."))
	# Erase
	p = _page("Erase")
	p.add_child(_small("Click any object, character, villager,\nchest or exit to remove it."))


func _page(tname: String) -> VBoxContainer:
	var v := VBoxContainer.new()
	_opts.add_child(v)
	_option_pages[tname] = v
	return v


func _set_tool(tname: String) -> void:
	tool = tname
	for k in _option_pages.keys():
		(_option_pages[k] as Control).visible = k == tname
	_brush.visible = tname == "Ground" or tname == "Height"
	if tname == "Exit":
		_refresh_exit_targets()


func _small(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", Color(0.72, 0.7, 0.66))
	return l


func _spin(lo: float, hi: float, v: float) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = lo
	s.max_value = hi
	s.value = v
	s.rounded = true
	return s


func _icon_list() -> ItemList:
	var l := ItemList.new()
	l.custom_minimum_size = Vector2(0, 300)
	l.icon_mode = ItemList.ICON_MODE_TOP
	l.max_columns = 0
	l.same_column_width = true
	l.fixed_column_width = 76
	l.fixed_icon_size = Vector2i(48, 48)
	l.add_theme_font_size_override("font_size", 10)
	return l


func _pngs(dir: String) -> Array[String]:
	var out: Array[String] = []
	var seen := {}
	for f in ResourceLoader.list_directory(dir):
		if f.ends_with(".png") and not seen.has(f):
			seen[f] = true
			out.append(dir + "/" + f)
	out.sort()
	return out


## A list icon: the whole picture, or for character sheets the first (south-facing) frame.
func _thumb(path: String, character: bool) -> Texture2D:
	var tex: Texture2D = load(path)
	if not character or tex == null:
		return tex
	var a := AtlasTexture.new()
	a.atlas = tex
	a.region = Rect2(0, 0, mini(64, tex.get_width()), mini(64, tex.get_height()))
	return a
