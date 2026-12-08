class_name EditorCursor
extends Node2D
## Draws the map editor's overlay in the world: the brush or footprint under the mouse,
## the player start flag, and a faint outline on every exit.

const T := MapData.TILE
const L := MapData.LEVEL_PX

var editor: MapEditor


func _draw() -> void:
	if editor == null or not editor.active:
		return
	var main: Node = editor.main
	var m: MapData = main.map
	var z: ZoneData = main.zone
	# player start flag
	_flag(m, z.start)
	var hov: Vector2i = editor._hover
	if not m.in_bounds(hov):
		return
	var cells: Array[Vector2i] = []
	var col := Color(1.0, 1.0, 1.0, 0.9)
	match editor.tool:
		"Ground", "Height":
			cells = editor._brush_cells(hov)
		"Object":
			cells = [hov]
			var sel: PackedInt32Array = editor._object_list.get_selected_items()
			if not sel.is_empty():
				var path: String = editor._object_paths[sel[0]]
				var tex: Texture2D = load(path)
				if tex:
					var w := maxi(1, int(tex.get_width() / 32.0 * 0.8 + 0.5))
					var h := maxi(1, int(tex.get_height() / 32.0 * 0.55 + 0.5))
					cells = ZoneData.footprint({"cell": [hov.x, hov.y], "size": [w, h]})
					var pos := m.cell_center(hov) + Vector2(-tex.get_width() / 2.0, T / 2.0 - tex.get_height() - m.level_at(hov) * L)
					draw_texture(tex, pos, Color(1, 1, 1, 0.55))
		"Erase":
			col = Color(1.0, 0.4, 0.35, 0.95)
			var i := z.thing_at(hov)
			cells = ZoneData.footprint(z.things[i]) if i >= 0 else [hov]
		_:
			cells = [hov]
	for c in cells:
		var lvl := m.level_at(c)
		draw_rect(Rect2(c.x * T, c.y * T - lvl * L, T, T), col, false, 1.5)


func _flag(m: MapData, c: Vector2i) -> void:
	if not m.in_bounds(c):
		return
	var base := m.cell_center(c) + Vector2(0, -m.level_at(c) * L)
	draw_line(base, base + Vector2(0, -26), Color(0.9, 0.85, 0.6), 2.0)
	draw_colored_polygon(PackedVector2Array([base + Vector2(1, -26), base + Vector2(14, -21), base + Vector2(1, -16)]),
			Color(1.0, 0.8, 0.2))
