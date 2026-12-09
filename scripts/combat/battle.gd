class_name Battle
extends Node2D
## Turn-based grid combat where you stand (FFT style, with height).
##
## Everyone acts in speed order each round. On your turn (and your honor guard's):
## click a blue cell to move, click a red-outlined enemy to attack, B to brace behind a
## shield, Space to end the turn. Height matters: attacking from higher ground hits harder,
## bows reach further from up high, and melee can't reach more than one level up or down.

signal finished(result: Dictionary)

const STEP_TIME := 0.12
const AI_PAUSE := 0.35
const BRACE_DEF := 3

var main: Node
var map: MapData
var units: Array[CombatUnit] = []
var current: CombatUnit
var active := false
## Testing only: your side plays itself.
var auto_player := false
var hud: BattleHud
var rng := RandomNumberGenerator.new()
var _queue: Array[CombatUnit] = []
var _moved := false
var _acted := false
var _busy := false
var _reach: Dictionary = {}      # cell -> parent cell, for the current controlled unit
var _hover := Vector2i(-1, -1)
var _result := {}
var _popups: Array = []


func _ready() -> void:
	z_index = 150
	rng.randomize()


# ---------------------------------------------------------------- start / end
func start(fighters: Array[CombatUnit]) -> void:
	map = main.map
	units = fighters
	active = true
	_result = {"result": "", "xp": 0, "gold": 0, "groups": [], "fallen": [], "killed": []}
	for u in units:
		map.set_occupied(u.cell, false)
		_snap(u)
		if u.group != "" and not _result["groups"].has(u.group):
			_result["groups"].append(u.group)
	hud = BattleHud.new()
	hud.battle = self
	main.add_child(hud)
	var center := Vector2.ZERO
	for u in units:
		center += u.node.global_position
	center /= max(1, units.size())
	main.cam.enter_combat(center + Vector2(0, -24))
	_next_round()
	_next_turn()


func _snap(u: CombatUnit) -> void:
	u.node.position = map.cell_center(u.cell)
	if u.node is Player:
		(u.node as Player).cell = u.cell
	elif u.node.has_method("set_lift"):
		u.node.call("set_lift", map.level_at(u.cell) * MapData.LEVEL_PX)


func _end(result: String) -> void:
	active = false
	_result["result"] = result
	main.terrain.range_cells = {}
	main.terrain.redraw_all()
	main.cam.exit_combat()
	for u in units:
		if u.alive() and u.team == "enemy":
			map.set_occupied(u.cell, true)
		if u.alive() and u.node is WholeSprite and not u.controlled:
			map.set_occupied(u.cell, true)
	hud.queue_free()
	queue_redraw()
	finished.emit(_result)


# ---------------------------------------------------------------- turns
func _next_round() -> void:
	_queue.clear()
	for u in units:
		if u.alive():
			_queue.append(u)
	_queue.sort_custom(func(a: CombatUnit, b: CombatUnit):
		if a.speed != b.speed:
			return a.speed > b.speed
		return a.team == "player" and b.team != "player")


func turn_order() -> Array[CombatUnit]:
	var out: Array[CombatUnit] = []
	if current and current.alive():
		out.append(current)
	for u in _queue:
		if u.alive() and u != current:
			out.append(u)
	return out


func _next_turn() -> void:
	if not active:
		return
	if _check_end():
		return
	while not _queue.is_empty() and not _queue[0].alive():
		_queue.pop_front()
	if _queue.is_empty():
		_next_round()
	current = _queue.pop_front()
	current.braced = false
	_moved = false
	_acted = false
	hud.refresh()
	if current.controlled and not auto_player:
		_show_options()
	else:
		_ai_turn()


func _check_end() -> bool:
	var foes := 0
	var player_alive := false
	for u in units:
		if u.alive() and u.team == "enemy":
			foes += 1
		if u.alive() and u.is_player:
			player_alive = true
	if not player_alive:
		_end("lose")
		return true
	if foes == 0:
		_end("win")
		return true
	return false


func end_turn() -> void:
	if not active or _busy or current == null or not current.controlled:
		return
	main.terrain.range_cells = {}
	main.terrain.redraw_all()
	_next_turn()


func brace() -> void:
	if not active or _busy or current == null or not current.controlled or not current.can_brace or _acted:
		return
	current.braced = true
	_popup(current, "Brace", Color(0.6, 0.8, 1.0))
	end_turn()


# ---------------------------------------------------------------- player control
func _show_options() -> void:
	_reach = {} if _moved else _bfs(current)
	var cells := {}
	for c in _reach.keys():
		cells[c] = 0
	main.terrain.range_cells = cells
	main.terrain.redraw_all()
	hud.refresh()
	queue_redraw()


func targets_from(u: CombatUnit, c: Vector2i) -> Array[CombatUnit]:
	var out: Array[CombatUnit] = []
	for o in units:
		if o.alive() and u.foe_of(o) and in_range(u, c, o.cell):
			out.append(o)
	return out


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventMouseMotion:
		_hover = map.cell_at_screen(main.get_global_mouse_position())
		queue_redraw()
		return
	if current == null or not current.controlled or _busy:
		if event is InputEventKey or event is InputEventMouseButton:
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).keycode
		if k == KEY_SPACE or k == KEY_ENTER:
			end_turn()
		elif k == KEY_B:
			brace()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			click_cell(map.cell_at_screen(main.get_global_mouse_position()))
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			main.cam.zoom_in()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			main.cam.zoom_out()


## What a left click on a cell does on your turn (also used by the autotest).
func click_cell(c: Vector2i) -> void:
	if not active or _busy or current == null or not current.controlled:
		return
	var target := unit_at(c)
	if target and current.foe_of(target) and not _acted and in_range(current, current.cell, target.cell):
		await _attack(current, target)
		_acted = true
		if active:
			if _moved:
				end_turn()
			else:
				_show_options()
		return
	if not _moved and _reach.has(c) and c != current.cell:
		await _move_along(current, _path_to(c))
		_moved = true
		if not active:
			return
		if _acted or targets_from(current, current.cell).is_empty():
			end_turn()
		else:
			_show_options()


# ---------------------------------------------------------------- AI
func _ai_turn() -> void:
	_busy = true
	await get_tree().create_timer(AI_PAUSE).timeout
	if not active:
		return
	var reach := _bfs(current)
	var best_cell := current.cell
	var best_target: CombatUnit = null
	var best_score := -INF
	for c in reach.keys():
		for t in targets_from(current, c):
			var dmg := damage(current, c, t)
			var score := dmg * 10.0 + (60.0 if dmg >= t.hp else 0.0) + map.level_at(c) * 3.0
			score -= _manhattan(current.cell, c) * 0.5
			if t.is_player:
				score += 4.0
			if current.reach > 1:
				score += _manhattan(c, t.cell) * 2.0
			if score > best_score:
				best_score = score
				best_cell = c
				best_target = t
	if best_target == null:
		# walk toward the closest foe
		var foe := _closest_foe(current)
		if foe:
			var best_d := _manhattan(current.cell, foe.cell)
			for c in reach.keys():
				var d := _manhattan(c, foe.cell)
				if d < best_d or (d == best_d and map.level_at(c) > map.level_at(best_cell)):
					best_d = d
					best_cell = c
	if best_cell != current.cell:
		_reach = reach
		await _move_along(current, _path_to(best_cell))
	if active and best_target and best_target.alive() and in_range(current, current.cell, best_target.cell):
		await get_tree().create_timer(0.1).timeout
		await _attack(current, best_target)
	_busy = false
	if active:
		_next_turn()


func _closest_foe(u: CombatUnit) -> CombatUnit:
	var best: CombatUnit = null
	var bd := 1 << 20
	for o in units:
		if o.alive() and u.foe_of(o):
			var d := _manhattan(u.cell, o.cell)
			if d < bd:
				bd = d
				best = o
	return best


# ---------------------------------------------------------------- rules
func unit_at(c: Vector2i) -> CombatUnit:
	for u in units:
		if u.alive() and u.cell == c:
			return u
	return null


func _manhattan(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


## Can u, standing on cell `from`, hit whoever is on `to`?
func in_range(u: CombatUnit, from: Vector2i, to: Vector2i) -> bool:
	var dh := map.level_at(from) - map.level_at(to)
	if u.reach <= 1:
		return maxi(absi(from.x - to.x), absi(from.y - to.y)) == 1 and absi(dh) <= 1
	var d := _manhattan(from, to)
	return d >= 1 and d <= u.reach + maxi(0, dh)


func damage(u: CombatUnit, from: Vector2i, t: CombatUnit) -> int:
	var dh := clampi(map.level_at(from) - map.level_at(t.cell), -1, 2)
	var d := u.atk + dh * 2 - t.def - (BRACE_DEF if t.braced else 0)
	return maxi(1, d)


## Cells u can walk to this turn (cell -> previous cell), using the map's height rule.
func _bfs(u: CombatUnit) -> Dictionary:
	var parent := {u.cell: u.cell}
	var dist := {u.cell: 0}
	var frontier: Array[Vector2i] = [u.cell]
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while not frontier.is_empty():
		var c: Vector2i = frontier.pop_front()
		if int(dist[c]) >= u.move:
			continue
		for d in dirs:
			var n: Vector2i = c + d
			if dist.has(n) or not map.can_step(c, n):
				continue
			var other := unit_at(n)
			if other and u.foe_of(other):
				continue
			dist[n] = int(dist[c]) + 1
			parent[n] = c
			frontier.append(n)
	# you can pass through friends but not stop on them
	for c in parent.keys():
		var o := unit_at(c)
		if o and o != u:
			parent.erase(c)
	return parent


func _path_to(c: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	var cur := c
	var guard := 0
	while _reach.has(cur) and _reach[cur] != cur and guard < 64:
		path.push_front(cur)
		cur = _reach[cur]
		guard += 1
	return path


func _move_along(u: CombatUnit, path: Array[Vector2i]) -> void:
	_busy = true
	for c in path:
		u.set_facing_toward(c)
		var tw := create_tween()
		tw.tween_property(u.node, "position", map.cell_center(c), STEP_TIME)
		await tw.finished
		u.cell = c
		if u.node is Player:
			(u.node as Player).cell = c
			main.map.reveal(c, main.REVEAL_RADIUS)
		elif u.node.has_method("set_lift"):
			u.node.call("set_lift", map.level_at(c) * MapData.LEVEL_PX)
	_busy = false
	queue_redraw()
	hud.refresh()


func _attack(u: CombatUnit, t: CombatUnit) -> void:
	_busy = true
	u.set_facing_toward(t.cell)
	var dmg := damage(u, u.cell, t) + rng.randi_range(0, 1)
	var home := u.node.position
	var lunge := (map.cell_center(t.cell) - home).normalized() * (10.0 if u.reach <= 1 else 3.0)
	var tw := create_tween()
	tw.tween_property(u.node, "position", home + lunge, 0.08)
	tw.tween_property(u.node, "position", home, 0.1)
	await tw.finished
	t.hp = maxi(0, t.hp - dmg)
	_popup(t, "-%d" % dmg, Color(1.0, 0.45, 0.35))
	var flash := create_tween()
	flash.tween_property(t.node, "modulate", Color(1.8, 0.6, 0.6), 0.06)
	flash.tween_property(t.node, "modulate", Color.WHITE, 0.15)
	await flash.finished
	if not t.alive():
		await _fall(t)
	_busy = false
	hud.refresh()
	queue_redraw()


func _fall(t: CombatUnit) -> void:
	if t.team == "enemy":
		_result["xp"] += t.xp
		_result["gold"] += t.gold
		_result["killed"].append(t)
	elif t.villager != "":
		_result["fallen"].append(t.villager)
	var tw := create_tween()
	tw.tween_property(t.node, "modulate:a", 0.0 if not t.is_player else 0.4, 0.35)
	await tw.finished
	if not t.is_player:
		t.node.visible = false
	_check_end()


# ---------------------------------------------------------------- drawing
func _popup(u: CombatUnit, text: String, col: Color) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("outline_size", 4)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.z_index = 200
	l.custom_minimum_size = Vector2(60, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = u.node.global_position + Vector2(-30, -84 - map.level_at(u.cell) * MapData.LEVEL_PX)
	main.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", l.position.y - 24, 0.8)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.8).set_delay(0.3)
	tw.tween_callback(l.queue_free)


func _process(_d: float) -> void:
	if active:
		queue_redraw()


func _draw() -> void:
	if not active:
		return
	var T := MapData.TILE
	var L := MapData.LEVEL_PX
	# health bars over everyone
	for u in units:
		if not u.alive() or not is_instance_valid(u.node):
			continue
		var top := u.node.position + Vector2(-14, -70 - map.level_at(u.cell) * L)
		draw_rect(Rect2(top, Vector2(28, 4)), Color(0, 0, 0, 0.8))
		var col := Color(0.4, 0.85, 0.4) if u.team != "enemy" else Color(0.9, 0.3, 0.25)
		draw_rect(Rect2(top + Vector2(1, 1), Vector2(26.0 * u.hp / max(1, u.max_hp), 2)), col)
		if u == current:
			draw_colored_polygon(PackedVector2Array([top + Vector2(10, -8), top + Vector2(18, -8), top + Vector2(14, -3)]),
					Color(1.0, 0.85, 0.3))
	if current == null or not current.controlled or _busy:
		return
	# attack targets from where you stand
	if not _acted:
		for t in targets_from(current, current.cell):
			var lv := map.level_at(t.cell)
			draw_rect(Rect2(t.cell.x * T, t.cell.y * T - lv * L, T, T), Color(1.0, 0.3, 0.25, 0.9), false, 2.0)
	# hover
	if map.in_bounds(_hover):
		var lv := map.level_at(_hover)
		draw_rect(Rect2(_hover.x * T, _hover.y * T - lv * L, T, T), Color(1, 1, 1, 0.7), false, 1.0)
