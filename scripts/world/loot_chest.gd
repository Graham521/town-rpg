class_name LootChest
extends Node2D
## A chest that opens once. Its gold and items go to the player.
## Art: res://art/props/chest.png, two 32x32 frames side by side (closed, open).

signal looted(gold: int, items: Array[String])

var cell := Vector2i.ZERO
## Name used for its flag: "<chest_id>_opened" is set when it's opened.
var chest_id := ""
var gold := 0
var items: Array[String] = []
var opened := false
var _sprite: Sprite2D


func _ready() -> void:
	add_to_group("interactable")
	var shadow := Shadow.new()
	shadow.scale = Vector2(1.1, 0.8)
	add_child(shadow)
	_sprite = Sprite2D.new()
	_sprite.centered = false
	var path := "res://art/props/chest.png"
	if ResourceLoader.exists(path):
		_sprite.texture = load(path)
		_sprite.hframes = 2
	_sprite.offset = Vector2(-16, -30)
	add_child(_sprite)


## Raises the drawing to the level the chest stands on.
func set_lift(px: float) -> void:
	for c in get_children():
		(c as Node2D).position.y = -px


func can_interact() -> bool:
	return not opened


func prompt_text() -> String:
	return "E  Open chest"


func interact(_main: Node) -> void:
	if opened:
		return
	set_opened()
	looted.emit(gold, items)


func set_opened() -> void:
	opened = true
	if _sprite and _sprite.texture:
		_sprite.frame = 1
