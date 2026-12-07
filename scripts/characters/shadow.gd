class_name Shadow
extends Node2D
## Soft oval shadow under a character's feet.


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 13.0, Color(0.03, 0.02, 0.04, 0.45))
	draw_circle(Vector2.ZERO, 9.0, Color(0.03, 0.02, 0.04, 0.25))
