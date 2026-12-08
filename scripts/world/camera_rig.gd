class_name CameraRig
extends Camera2D
## High-angle camera.
## - Follows the player up close while exploring.
## - Mouse wheel or - / = zooms. You can zoom out until everything you have explored
##   fits on screen, and no further: unexplored land stays a mystery.
## - Tab jumps straight to that overview, Tab again comes back.
## - Combat view (C, for now a preview) pulls back to frame the fight.

const ZOOM_STEPS: Array[float] = [3.0, 2.0, 1.5, 1.0, 0.75, 0.5, 0.375, 0.25, 0.1875, 0.125]
const EXPLORE_ZOOM := 2.0
const COMBAT_ZOOM := 1.0
const ZOOM_SPEED := 6.0

var map: MapData
var target: Player
var combat_center := Vector2.ZERO
var in_combat := false
## Map editor: the camera goes where free_target is, ignores fog limits and can zoom all the way out.
var free := false
var free_target := Vector2.ZERO
var _zoom_goal := EXPLORE_ZOOM
var _zoom_now := EXPLORE_ZOOM
var _before_overview := EXPLORE_ZOOM


func _ready() -> void:
	zoom = Vector2(_zoom_now, _zoom_now)
	position_smoothing_enabled = false


## Smallest zoom allowed right now: the one where the explored area just fits.
func min_zoom() -> float:
	if free:
		return ZOOM_STEPS[ZOOM_STEPS.size() - 1]
	var r := map.explored_rect_px()
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return EXPLORE_ZOOM
	var vp := get_viewport_rect().size
	return minf(ZOOM_STEPS[0], minf(vp.x / r.size.x, vp.y / r.size.y))


func zoom_in() -> void:
	var i := ZOOM_STEPS.find(_closest_step(_zoom_goal))
	_zoom_goal = ZOOM_STEPS[maxi(0, i - 1)]


func zoom_out() -> void:
	var i := ZOOM_STEPS.find(_closest_step(_zoom_goal))
	var next := ZOOM_STEPS[mini(ZOOM_STEPS.size() - 1, i + 1)]
	_zoom_goal = maxf(next, min_zoom())


func toggle_overview() -> void:
	var mz := min_zoom()
	if absf(_zoom_goal - mz) < 0.01:
		_zoom_goal = _before_overview
	else:
		_before_overview = _zoom_goal
		_zoom_goal = mz


func enter_combat(center: Vector2) -> void:
	in_combat = true
	combat_center = center
	_before_overview = _zoom_goal
	_zoom_goal = maxf(COMBAT_ZOOM, min_zoom())


func exit_combat() -> void:
	in_combat = false
	_zoom_goal = _before_overview


## Jumps straight to the target (used once at start).
func snap_to_target() -> void:
	global_position = target.global_position + Vector2(0, -24 - target.lift)


func _closest_step(z: float) -> float:
	var best := ZOOM_STEPS[0]
	for s in ZOOM_STEPS:
		if absf(s - z) < absf(best - z):
			best = s
	return best


func _process(delta: float) -> void:
	if map == null or target == null:
		return
	# never show more than the explored area allows
	_zoom_goal = maxf(_zoom_goal, min_zoom())
	_zoom_now = lerpf(_zoom_now, _zoom_goal, 1.0 - exp(-ZOOM_SPEED * delta))
	if absf(_zoom_now - _zoom_goal) < 0.002:
		_zoom_now = _zoom_goal
	zoom = Vector2(_zoom_now, _zoom_now)

	if free:
		global_position = global_position.lerp(free_target, 1.0 - exp(-12.0 * delta))
		return
	var want: Vector2 = combat_center if in_combat else target.global_position + Vector2(0, -24 - target.lift)
	# keep the view inside the explored area; centre on it if the view is bigger
	var r := map.explored_rect_px()
	var half := get_viewport_rect().size / (2.0 * _zoom_now)
	if r.size.x > 0.0:
		if half.x * 2.0 >= r.size.x:
			want.x = r.get_center().x
		else:
			want.x = clampf(want.x, r.position.x + half.x, r.end.x - half.x)
		if half.y * 2.0 >= r.size.y:
			want.y = r.get_center().y
		else:
			want.y = clampf(want.y, r.position.y + half.y, r.end.y - half.y)
	global_position = global_position.lerp(want, 1.0 - exp(-8.0 * delta))
