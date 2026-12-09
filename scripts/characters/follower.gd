class_name Follower
extends WholeSprite
## An honor guard villager walking behind you. They fight beside you in every battle.

var villager_name := ""
var leader: Player
var map: MapData
var index := 0
var following := true
var _trail: Array[Vector2] = []

const GAP := 14        # trail points between followers
const SPEED := 240.0


func _process(delta: float) -> void:
	if not following or leader == null or map == null:
		return
	if _trail.is_empty() or _trail.back().distance_to(leader.position) > 4.0:
		_trail.append(leader.position)
		if _trail.size() > 80:
			_trail.pop_front()
	var k := _trail.size() - 1 - GAP * (index + 1)
	if k < 0:
		return
	var goal: Vector2 = _trail[k]
	var v := goal - position
	if v.length() > 1.0:
		position = position.move_toward(goal, SPEED * delta)
		set_facing(Npc.facing_for(v))
	set_lift(map.level_at(map.cell_of(position)) * MapData.LEVEL_PX)


func reset_trail() -> void:
	_trail.clear()
