class_name WholeSprite
extends Node2D
## A character drawn as one image (NPCs, villagers, enemies). Same 64x64 frame grid
## as the paper doll: 8 columns for facing if the sheet has them, otherwise one image.

const FRAME := 64

@export var art_path := ""
@export var facing := 0
var _sprite: Sprite2D
var _shadow: Shadow


func _ready() -> void:
	_shadow = Shadow.new()
	add_child(_shadow)
	_sprite = Sprite2D.new()
	_sprite.centered = false
	_sprite.offset = Vector2(-FRAME / 2.0, -FRAME + 2)
	add_child(_sprite)
	if art_path != "" and ResourceLoader.exists(art_path):
		var tex: Texture2D = load(art_path)
		_sprite.texture = tex
		_sprite.hframes = maxi(1, tex.get_width() / FRAME)
		_sprite.vframes = maxi(1, tex.get_height() / FRAME)
	set_facing(facing)


func set_facing(dir: int) -> void:
	facing = dir
	if _sprite and _sprite.texture:
		_sprite.frame = facing if _sprite.hframes >= 8 else 0


## Raises the drawing by `px` pixels (standing on a ledge or wall) while the node
## itself stays at ground level, so depth sorting keeps working.
func set_lift(px: float) -> void:
	if _sprite:
		_sprite.position.y = -px
		_shadow.position.y = -px
