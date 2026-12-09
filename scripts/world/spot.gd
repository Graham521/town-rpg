class_name Spot
extends Node2D
## Something you use with E that isn't a person or chest: a building plot or a bed.
## A plot draws wooden stakes around its footprint while it's empty.

var cell := Vector2i.ZERO
var prompt := "E  Use"
var on_use: Callable
var stakes: Array[Vector2i] = []   # footprint cells to fence (plots only)
var map: MapData
var label := ""


func _ready() -> void:
	add_to_group("interactable")


func can_interact() -> bool:
	return true


func prompt_text() -> String:
	return prompt


func interact(_main: Node) -> void:
	if on_use.is_valid():
		on_use.call()


func _draw() -> void:
	if stakes.is_empty() or map == null:
		return
	var T := MapData.TILE
	var minc := stakes[0]
	var maxc := stakes[0]
	for c in stakes:
		minc = Vector2i(mini(minc.x, c.x), mini(minc.y, c.y))
		maxc = Vector2i(maxi(maxc.x, c.x), maxi(maxc.y, c.y))
	# local coordinates: this node sits at the centre of `cell`
	var origin := map.cell_center(cell)
	var r := Rect2(Vector2(minc.x * T, minc.y * T) - origin + Vector2(4, 4),
			Vector2((maxc.x - minc.x + 1) * T - 8, (maxc.y - minc.y + 1) * T - 8))
	draw_rect(r, Color(0.35, 0.28, 0.18, 0.25))
	var rope := Color(0.75, 0.62, 0.4, 0.9)
	draw_rect(r, rope, false, 1.0)
	for p in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		draw_rect(Rect2(p + Vector2(-2, -8), Vector2(4, 10)), Color(0.45, 0.32, 0.18))
	if label != "":
		draw_string(ThemeDB.fallback_font, r.position + Vector2(4, 14), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.9, 0.85, 0.7))
