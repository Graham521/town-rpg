class_name TerrainRow
extends Node2D
## One row of map cells: their raised tops, the cliff or wall faces below them,
## fog over unexplored cells, and the movement-range outline when shown.
## The node sits at the row's top edge, so characters standing in this row sort after it.

const T := MapData.TILE
const L := MapData.LEVEL_PX
const FOG := Color(0.03, 0.025, 0.04, 1.0)
const RANGE_FILL := Color(0.45, 0.65, 1.0, 0.10)
const RANGE_EDGE := Color(0.70, 0.85, 1.0, 0.85)
const GRID_LINE := Color(1.0, 1.0, 1.0, 0.06)

var terrain: Terrain
var row := 0


func _draw() -> void:
	var map := terrain.map
	var y := row
	for x in range(map.width):
		var c := Vector2i(x, y)
		var lvl := map.level_at(c)
		var kind := map.kind_at(c)
		var vseed := x * 7 + y * 13
		# light: higher ground is slightly brighter
		var b := minf(1.06, 0.9 + 0.06 * lvl)
		var tint := Color(b, b, b)
		var top := Rect2(x * T, -lvl * L, T, T)   # local coords: row top is y = 0
		# face below this cell, down to the neighbour in front (south)
		var front := map.level_at(Vector2i(x, y + 1)) if y + 1 < map.height else 0
		if lvl > front:
			var face := Rect2(x * T, T - lvl * L, T, (lvl - front) * L)
			var face_name := "wall_face" if kind == MapData.KIND_WALL else "cliff_face"
			terrain.draw_tile(self, face_name, face, vseed, Color(0.82, 0.82, 0.86))
			draw_line(Vector2(face.position.x, face.end.y), Vector2(face.end.x, face.end.y), Color8(18, 14, 18), 1.0)
		var ground_kind := kind
		if kind == MapData.KIND_TREE or kind == MapData.KIND_BOULDER:
			ground_kind = MapData.KIND_GRASS
		terrain.draw_tile(self, terrain.tile_name(ground_kind, lvl), top, vseed, tint)
		# dark edge where a raised cell meets lower cells (reads as a lip)
		_draw_lips(c, lvl, top)
		if not terrain.range_cells.is_empty() and terrain.range_cells.has(c):
			_draw_range(c, top)
		if not map.is_explored(c):
			var fog_rect := top
			if lvl > front:
				fog_rect = fog_rect.merge(Rect2(x * T, T - lvl * L, T, (lvl - front) * L))
			draw_rect(fog_rect, FOG)


func _draw_lips(c: Vector2i, lvl: int, top: Rect2) -> void:
	var map := terrain.map
	var lip := Color8(18, 14, 18)
	if lvl == 0:
		return
	if map.level_at(c + Vector2i(0, -1)) < lvl:
		draw_line(top.position, Vector2(top.end.x, top.position.y), lip, 1.0)
	if map.level_at(c + Vector2i(-1, 0)) < lvl:
		draw_line(top.position, Vector2(top.position.x, top.end.y), lip, 1.0)
	if map.level_at(c + Vector2i(1, 0)) < lvl:
		draw_line(Vector2(top.end.x - 1, top.position.y), Vector2(top.end.x - 1, top.end.y), lip, 1.0)


## Combat preview: faint grid inside the range, a bright outline around its edge.
func _draw_range(c: Vector2i, top: Rect2) -> void:
	var cells := terrain.range_cells
	draw_rect(top, RANGE_FILL)
	draw_rect(top, GRID_LINE, false, 1.0)
	var e := RANGE_EDGE
	if not cells.has(c + Vector2i(0, -1)):
		draw_line(top.position, Vector2(top.end.x, top.position.y), e, 2.0)
	if not cells.has(c + Vector2i(0, 1)):
		draw_line(Vector2(top.position.x, top.end.y), top.end, e, 2.0)
	if not cells.has(c + Vector2i(-1, 0)):
		draw_line(top.position, Vector2(top.position.x, top.end.y), e, 2.0)
	if not cells.has(c + Vector2i(1, 0)):
		draw_line(Vector2(top.end.x, top.position.y), top.end, e, 2.0)
