class_name MapData
extends RefCounted
## The map as data: every cell has a height level and a kind.
## Movement, drawing, the camera and (later) combat all read heights from here,
## so height is part of the map from the start, not an add-on.
##
## Map files live in res://zones/<id>/map.txt as two text grids, [height] and [kind].

signal explored_changed(rows_from: int, rows_to: int)

const TILE := 32          # cell size in pixels (ground plane)
const LEVEL_PX := 16      # how many pixels one height level lifts a cell on screen

const KIND_GRASS := "g"
const KIND_DIRT := "d"
const KIND_ROCK := "r"
const KIND_WALL := "w"
const KIND_STAIRS := "s"
const KIND_TREE := "t"
const KIND_BOULDER := "b"
const KIND_WATER := "~"

var width := 0
var height := 0
var max_level := 0
var _heights: PackedInt32Array = PackedInt32Array()
var _kinds: PackedStringArray = PackedStringArray()
var _explored: PackedByteArray = PackedByteArray()
## Cells taken by someone or something standing there (NPCs, chests).
var _occupied: Dictionary = {}
## Bounds of everything explored so far, in cells (inclusive). Empty until something is revealed.
var explored_min := Vector2i(1 << 20, 1 << 20)
var explored_max := Vector2i(-1, -1)


## A flat grass map, for new zones.
static func make_blank(w: int, h: int) -> MapData:
	var m := MapData.new()
	m.width = w
	m.height = h
	m._heights.resize(w * h)
	m._kinds.resize(w * h)
	m._explored.resize(w * h)
	for i in range(w * h):
		m._heights[i] = 0
		m._kinds[i] = KIND_GRASS
		m._explored[i] = 0
	return m


## Writes the map back out in the same two-grid text format it was loaded from.
func save_to_file(path: String, title: String) -> Error:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_line("# %s. Saved by the map editor (F1 in game). You can also edit it by hand." % title)
	f.store_line("# Two grids of the same size. [height] digits 0-9 = height level of each cell.")
	f.store_line("# [kind]: g grass, d dirt, r rock, w wall/tower stone, s stairs or ramp (lets you step up or down one level),")
	f.store_line("#         t tree (blocks), b boulder (blocks), ~ water (blocks).")
	f.store_line("[height]")
	for y in range(height):
		var row := ""
		for x in range(width):
			row += str(_heights[y * width + x])
		f.store_line(row)
	f.store_line("[kind]")
	for y in range(height):
		var row := ""
		for x in range(width):
			row += _kinds[y * width + x]
		f.store_line(row)
	f.close()
	return OK


func set_level(c: Vector2i, lvl: int) -> void:
	if in_bounds(c):
		_heights[c.y * width + c.x] = clampi(lvl, 0, 9)
		max_level = maxi(max_level, clampi(lvl, 0, 9))


func set_kind(c: Vector2i, k: String) -> void:
	if in_bounds(c):
		_kinds[c.y * width + c.x] = k


func clear_occupied() -> void:
	_occupied.clear()


## Everything visible at once (used by the map editor).
func reveal_all() -> void:
	for i in range(_explored.size()):
		_explored[i] = 1
	explored_min = Vector2i.ZERO
	explored_max = Vector2i(width - 1, height - 1)
	explored_changed.emit(0, height - 1)


## Fog of war, saved while the editor shows everything and put back afterwards.
func save_fog() -> Array:
	return [_explored.duplicate(), explored_min, explored_max]


func load_fog(fog: Array) -> void:
	_explored = fog[0].duplicate()
	explored_min = fog[1]
	explored_max = fog[2]
	explored_changed.emit(0, height - 1)


## Snapshot for undo: heights and kinds.
func snapshot() -> Array:
	return [_heights.duplicate(), _kinds.duplicate()]


func restore(snap: Array) -> void:
	_heights = snap[0].duplicate()
	_kinds = snap[1].duplicate()
	max_level = 0
	for v in _heights:
		max_level = maxi(max_level, v)


## The cell drawn under a screen point, taking raised cells into account
## (a raised cell is drawn higher up, so it is checked first).
func cell_at_screen(p: Vector2) -> Vector2i:
	for lvl in range(max_level, -1, -1):
		var c := cell_of(p + Vector2(0, lvl * LEVEL_PX))
		if in_bounds(c) and level_at(c) == lvl:
			return c
	return cell_of(p)


static func load_from_file(path: String) -> MapData:
	var m := MapData.new()
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Map not found: " + path)
		return m
	var section := ""
	var hrows: Array[String] = []
	var krows: Array[String] = []
	while not f.eof_reached():
		var line := f.get_line().strip_edges()
		if line == "" or line.begins_with("#"):
			continue
		if line == "[height]" or line == "[kind]":
			section = line
			continue
		if section == "[height]":
			hrows.append(line)
		elif section == "[kind]":
			krows.append(line)
	m.height = hrows.size()
	m.width = hrows[0].length() if m.height > 0 else 0
	m._heights.resize(m.width * m.height)
	m._kinds.resize(m.width * m.height)
	m._explored.resize(m.width * m.height)
	for y in range(m.height):
		for x in range(m.width):
			var i := y * m.width + x
			var hc := hrows[y].substr(x, 1)
			m._heights[i] = int(hc) if hc.is_valid_int() else 0
			m.max_level = maxi(m.max_level, m._heights[i])
			var kc := KIND_GRASS
			if y < krows.size() and x < krows[y].length():
				kc = krows[y].substr(x, 1)
			m._kinds[i] = kc
			m._explored[i] = 0
	return m


func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < width and c.y < height


func level_at(c: Vector2i) -> int:
	if not in_bounds(c):
		return 0
	return _heights[c.y * width + c.x]


func kind_at(c: Vector2i) -> String:
	if not in_bounds(c):
		return KIND_ROCK
	return _kinds[c.y * width + c.x]


func set_occupied(c: Vector2i, taken: bool) -> void:
	if taken:
		_occupied[c] = true
	else:
		_occupied.erase(c)


func is_blocked(c: Vector2i) -> bool:
	if not in_bounds(c):
		return true
	if _occupied.has(c):
		return true
	var k := kind_at(c)
	return k == KIND_TREE or k == KIND_BOULDER or k == KIND_WATER


## The one height rule everything shares: you can step to a neighbouring cell
## on the same level, or one level up or down if either cell is stairs or a ramp.
func can_step(from: Vector2i, to: Vector2i) -> bool:
	if is_blocked(to):
		return false
	var dh := absi(level_at(to) - level_at(from))
	if dh == 0:
		return true
	if dh == 1:
		return kind_at(from) == KIND_STAIRS or kind_at(to) == KIND_STAIRS
	return false


## Exploring movement (a bit freer than combat): everything can_step allows, plus
## stepping down one level off any ledge, and while jumping, hopping up one level
## onto ground or rock (not walls or towers) or dropping down up to two levels.
func can_move(from: Vector2i, to: Vector2i, jumping: bool) -> bool:
	if can_step(from, to):
		return true
	if is_blocked(to):
		return false
	var dh := level_at(to) - level_at(from)
	if dh < 0:
		return -dh <= (2 if jumping else 1)
	if dh == 1 and jumping:
		return kind_at(to) != KIND_WALL
	return false


func cell_of(ground_pos: Vector2) -> Vector2i:
	return Vector2i(floori(ground_pos.x / TILE), floori(ground_pos.y / TILE))


## Centre of a cell on the ground plane (where a character's feet go).
func cell_center(c: Vector2i) -> Vector2:
	return Vector2(c.x * TILE + TILE / 2.0, c.y * TILE + TILE / 2.0)


func is_explored(c: Vector2i) -> bool:
	if not in_bounds(c):
		return false
	return _explored[c.y * width + c.x] == 1


## Marks cells within `radius` cells of `center` as explored.
func reveal(center: Vector2i, radius: int) -> void:
	var changed := false
	var r2 := radius * radius
	for y in range(center.y - radius, center.y + radius + 1):
		for x in range(center.x - radius, center.x + radius + 1):
			var c := Vector2i(x, y)
			if not in_bounds(c):
				continue
			if (x - center.x) * (x - center.x) + (y - center.y) * (y - center.y) > r2:
				continue
			var i := y * width + x
			if _explored[i] == 0:
				_explored[i] = 1
				changed = true
				explored_min = Vector2i(mini(explored_min.x, x), mini(explored_min.y, y))
				explored_max = Vector2i(maxi(explored_max.x, x), maxi(explored_max.y, y))
	if changed:
		explored_changed.emit(maxi(0, center.y - radius - max_level), mini(height - 1, center.y + radius + max_level))


## The explored area as a screen-space rectangle (includes raised cells drawn higher up).
func explored_rect_px() -> Rect2:
	if explored_max.x < 0:
		return Rect2()
	var top := explored_min.y * TILE - max_level * LEVEL_PX
	var bottom := (explored_max.y + 1) * TILE
	return Rect2(explored_min.x * TILE, top, (explored_max.x - explored_min.x + 1) * TILE, bottom - top)


## Every cell a unit can reach in `steps` moves, following the height rule.
func reachable(start: Vector2i, steps: int) -> Dictionary:
	var dist := {start: 0}
	var frontier: Array[Vector2i] = [start]
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while not frontier.is_empty():
		var c: Vector2i = frontier.pop_front()
		var dc: int = dist[c]
		if dc >= steps:
			continue
		for d in dirs:
			var n: Vector2i = c + d
			if dist.has(n) or not can_step(c, n):
				continue
			dist[n] = dc + 1
			frontier.append(n)
	return dist
