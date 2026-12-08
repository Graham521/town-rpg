class_name Terrain
extends Node2D
## Draws the map. Each row of cells is its own node, sorted by Y together with
## characters and props, so a raised ledge in front of you hides you correctly
## and you can stand on top of walls and hills.
##
## Art comes from res://art/tiles/ (see art/README.md). Missing files fall back to flat colours.

const T := MapData.TILE
const L := MapData.LEVEL_PX

var map: MapData
## Cells to outline as a movement range (combat preview). Empty = nothing shown.
var range_cells: Dictionary = {}
var _rows: Array[Node2D] = []
var _tex: Dictionary = {}

var FALLBACK := {
	"grass": Color8(52, 60, 34), "water": Color8(22, 48, 52), "dirt": Color8(74, 60, 46), "rock": Color8(78, 76, 72),
	"wall_top": Color8(88, 84, 80), "stairs": Color8(92, 88, 82),
	"cliff_face": Color8(70, 60, 50), "wall_face": Color8(70, 66, 64),
}


func setup(m: MapData, sort_parent: Node2D) -> void:
	map = m
	for nm in FALLBACK.keys():
		var path := "res://art/tiles/%s.png" % nm
		if ResourceLoader.exists(path):
			_tex[nm] = load(path)
	for y in range(map.height):
		var row := TerrainRow.new()
		row.terrain = self
		row.row = y
		row.position = Vector2(0, y * T)
		sort_parent.add_child(row)
		_rows.append(row)
	map.explored_changed.connect(_on_explored_changed)


func redraw_rows(from_row: int, to_row: int) -> void:
	for y in range(maxi(0, from_row), mini(_rows.size() - 1, to_row) + 1):
		_rows[y].queue_redraw()


func redraw_all() -> void:
	redraw_rows(0, _rows.size() - 1)


func _on_explored_changed(from_row: int, to_row: int) -> void:
	redraw_rows(from_row, to_row)


func tile_name(kind: String, _level: int) -> String:
	match kind:
		MapData.KIND_DIRT:
			return "dirt"
		MapData.KIND_ROCK:
			return "rock"
		MapData.KIND_WALL:
			return "wall_top"
		MapData.KIND_STAIRS:
			return "stairs"
		MapData.KIND_WATER:
			return "water"
	return "grass"


## Draws one tile image (picking a variant from a horizontal strip) into rect.
func draw_tile(ci: CanvasItem, tile: String, rect: Rect2, vseed: int, tint: Color) -> void:
	if _tex.has(tile):
		var tex: Texture2D = _tex[tile]
		var unit_w := float(T)
		var variants := maxi(1, int(tex.get_width() / unit_w))
		var v := posmod(vseed, variants)
		var src_h := float(tex.get_height())
		# faces are drawn one level (16 px) at a time
		if rect.size.y > src_h and tile.ends_with("_face"):
			var y := rect.position.y
			while y < rect.end.y - 0.5:
				var hgt := minf(src_h, rect.end.y - y)
				ci.draw_texture_rect_region(tex, Rect2(rect.position.x, y, rect.size.x, hgt),
						Rect2(v * unit_w, 0, unit_w, hgt), tint)
				y += src_h
		else:
			ci.draw_texture_rect_region(tex, rect, Rect2(v * unit_w, 0, unit_w, minf(src_h, rect.size.y)), tint)
	else:
		ci.draw_rect(rect, FALLBACK.get(tile, Color.MAGENTA) * tint)
