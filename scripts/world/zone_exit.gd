class_name ZoneExit
extends Node2D
## A way out of the zone: walk onto this cell to travel to another zone.
## Drawn as a soft glowing ring with an arrow, so it's easy to spot.

var cell := Vector2i.ZERO
var to_zone := ""
var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var a := 0.45 + 0.25 * sin(_t * 3.0)
	var col := Color(0.55, 0.8, 1.0, a)
	draw_arc(Vector2.ZERO, 13.0, 0.0, TAU, 32, col, 2.0)
	draw_circle(Vector2.ZERO, 9.0, Color(0.55, 0.8, 1.0, a * 0.25))
	var pts := PackedVector2Array([Vector2(-5, -2), Vector2(5, -2), Vector2(0, 5)])
	draw_colored_polygon(pts, col)
