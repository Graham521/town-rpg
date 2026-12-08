class_name PaperDoll
extends Node2D
## A character built from stacked gear layers. Each slot is its own sprite on the
## same 64x64 frame grid, so any gear piece can be swapped without touching the rest.
##
## Sheet layout for every layer: 8 columns = facing (S, SW, W, NW, N, NE, E, SE),
## rows = animation frames (row 0 idle, row 1 step). Feet sit at the bottom-centre.

signal equipment_changed

const FRAME := 64
const SLOTS: Array[String] = ["body", "legs", "chest", "head", "main_hand", "off_hand", "cape"]
## Draw order (bottom to top) when facing the camera, and when facing away.
const ORDER_FRONT: Array[String] = ["cape", "body", "legs", "chest", "head", "off_hand", "main_hand"]
const ORDER_BACK: Array[String] = ["off_hand", "main_hand", "body", "legs", "chest", "head", "cape"]

## slot -> item id ("" = nothing in that slot)
var equipped: Dictionary = {}
var facing := 0        # 0..7, see layout above
var anim_frame := 0
## Placeholder: a whole-sprite sheet (8 facings) drawn instead of the layers, until real
## gear layers exist. "" = draw the layers normally. Set with set_outfit().
var outfit_path := ""
var _layers: Dictionary = {}


func _ready() -> void:
	for slot in SLOTS:
		var s := Sprite2D.new()
		s.name = slot
		s.centered = false
		s.offset = Vector2(-FRAME / 2.0, -FRAME + 2)
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(s)
		_layers[slot] = s
	_apply_order()
	for slot in equipped.keys():
		_load_layer(slot)


func equip(slot: String, item_id: String) -> void:
	equipped[slot] = item_id
	if is_inside_tree():
		_load_layer(slot)
	equipment_changed.emit()


func set_outfit(path: String) -> void:
	outfit_path = path
	if is_inside_tree():
		for slot in SLOTS:
			_load_layer(slot)


func set_facing(dir: int) -> void:
	if dir == facing:
		return
	var was_back := _is_back(facing)
	facing = dir
	if _is_back(facing) != was_back:
		_apply_order()
	_update_frames()


func set_anim_frame(f: int) -> void:
	anim_frame = f
	_update_frames()


func _is_back(dir: int) -> bool:
	return dir == 3 or dir == 4 or dir == 5


func _apply_order() -> void:
	var order := ORDER_BACK if _is_back(facing) else ORDER_FRONT
	for i in range(order.size()):
		var s: Sprite2D = _layers.get(order[i])
		if s:
			move_child(s, i)


func _load_layer(slot: String) -> void:
	var s: Sprite2D = _layers.get(slot)
	if s == null:
		return
	var id: String = str(equipped.get(slot, ""))
	var tex: Texture2D = null
	if outfit_path != "":
		if slot == "body" and ResourceLoader.exists(outfit_path):
			tex = load(outfit_path)
	elif id != "":
		var path := str(ItemDB.get_item(id).get("art", ""))
		if path != "" and ResourceLoader.exists(path):
			tex = load(path)
		elif path != "":
			push_warning("Art missing for %s: %s" % [id, path])
	s.texture = tex
	if tex:
		s.hframes = maxi(1, tex.get_width() / FRAME)
		s.vframes = maxi(1, tex.get_height() / FRAME)
	_update_frames()


func _update_frames() -> void:
	for slot in _layers.keys():
		var s: Sprite2D = _layers[slot]
		if s.texture == null:
			continue
		var col := facing if s.hframes >= 8 else 0
		var row := anim_frame % s.vframes
		s.frame = row * s.hframes + col
