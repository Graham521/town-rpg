class_name Player
extends Node2D
## The player: 8-direction movement on the ground plane, following the map's height rules.
## Hold Shift to run, press Space to jump. A jump can climb one level onto a ledge or
## hill (not walls, those need stairs) and you can drop down off ledges.
## The node stays at ground level (for depth sorting); the drawing is lifted by the
## height of the cell underneath plus the jump arc.

signal cell_changed(cell: Vector2i)

const WALK_SPEED := 110.0      # pixels per second
const RUN_SPEED := 200.0
const FOOT_RADIUS := 7.0       # how close to a blocked edge the feet may get
const WALK_STEP_TIME := 0.16   # seconds per walk frame
const RUN_STEP_TIME := 0.09
const JUMP_TIME := 0.42        # seconds in the air
const JUMP_HEIGHT := 22.0      # pixels at the top of the arc
const CLIMB_SPEED := 140.0     # how fast the drawing rises to a higher level
const FALL_SPEED := 220.0      # and drops to a lower one

var map: MapData
var doll: PaperDoll
var cell := Vector2i.ZERO
var lift := 0.0                # drawn ground height in pixels (eased)
var frozen := false            # true while a menu is open
var running := false
var _shadow: Shadow
var _body: Node2D
var _step_t := 0.0
var _jump_t := -1.0            # < 0 means on the ground


func _ready() -> void:
	_body = Node2D.new()
	add_child(_body)
	_shadow = Shadow.new()
	add_child(_shadow)
	doll = PaperDoll.new()
	_body.add_child(doll)
	cell = map.cell_of(position)
	lift = map.level_at(cell) * MapData.LEVEL_PX
	_apply_draw_offsets(0.0)


func is_jumping() -> bool:
	return _jump_t >= 0.0


func _unhandled_input(event: InputEvent) -> void:
	if frozen:
		return
	if event.is_action_pressed("jump") and not is_jumping():
		_jump_t = 0.0
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	var input := Vector2.ZERO
	if not frozen:
		input = Vector2(
			Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
			Input.get_action_strength("move_down") - Input.get_action_strength("move_up"))
	running = not frozen and Input.is_action_pressed("run")
	if input.length() > 0.1:
		input = input.normalized()
		doll.set_facing(_dir_index(input))
		_try_move(input * (RUN_SPEED if running else WALK_SPEED) * delta)
		if not is_jumping():
			_step_t += delta
			if _step_t >= (RUN_STEP_TIME if running else WALK_STEP_TIME):
				_step_t = 0.0
				doll.set_anim_frame(1 - doll.anim_frame)
	elif doll.anim_frame != 0 and not is_jumping():
		doll.set_anim_frame(0)

	# jump arc
	var arc := 0.0
	if is_jumping():
		_jump_t += delta
		var t := _jump_t / JUMP_TIME
		if t >= 1.0:
			_jump_t = -1.0
			doll.set_anim_frame(0)
		else:
			arc = 4.0 * JUMP_HEIGHT * t * (1.0 - t)
			doll.set_anim_frame(1)

	# ease the drawn ground height toward the cell's level
	var target := map.level_at(cell) * MapData.LEVEL_PX
	lift = move_toward(lift, target, (CLIMB_SPEED if target > lift else FALL_SPEED) * delta)
	_apply_draw_offsets(arc)


func _apply_draw_offsets(arc: float) -> void:
	_body.position.y = -roundf(lift + arc)
	_shadow.position.y = -roundf(lift)
	# shadow shrinks a little while in the air
	var s := 1.0 - clampf(arc / (JUMP_HEIGHT * 2.5), 0.0, 0.4)
	_shadow.scale = Vector2(s, s)


## Moves one axis at a time so you slide along walls and cliff edges.
func _try_move(motion: Vector2) -> void:
	for axis in [Vector2(motion.x, 0), Vector2(0, motion.y)]:
		if axis == Vector2.ZERO:
			continue
		var next: Vector2 = position + axis
		if _can_stand(next):
			position = next
	var c := map.cell_of(position)
	if c != cell:
		cell = c
		cell_changed.emit(cell)


## Feet (a small box) must only touch cells you can move to from the current one.
func _can_stand(p: Vector2) -> bool:
	var here := map.cell_of(position)
	var offsets: Array[Vector2] = [Vector2(-FOOT_RADIUS, 0), Vector2(FOOT_RADIUS, 0),
		Vector2(0, -FOOT_RADIUS * 0.6), Vector2(0, FOOT_RADIUS * 0.4), Vector2.ZERO]
	for off in offsets:
		var c := map.cell_of(p + off)
		if c == here:
			continue
		if not map.can_move(here, c, is_jumping()):
			return false
	return true


## Maps a movement direction to a facing column: S, SW, W, NW, N, NE, E, SE.
func _dir_index(v: Vector2) -> int:
	var angle := atan2(v.y, v.x)             # 0 = east, +pi/2 = south
	var octant := int(roundf(angle / (PI / 4.0))) % 8
	if octant < 0:
		octant += 8
	# octant: 0 E, 1 SE, 2 S, 3 SW, 4 W, 5 NW, 6 N, 7 NE
	var table: Array[int] = [6, 7, 0, 1, 2, 3, 4, 5]
	return table[octant]
