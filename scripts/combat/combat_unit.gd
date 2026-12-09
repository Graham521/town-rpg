class_name CombatUnit
extends RefCounted
## One fighter in a battle: the player, an honor guard villager, an allied guard or an enemy.

var name := ""
var team := "enemy"            # "player" side (you, honor guard, allied guards) or "enemy"
var controlled := false        # true = you pick its moves (you and your honor guard)
var node: Node2D
var cell := Vector2i.ZERO
var hp := 10
var max_hp := 10
var atk := 3
var def := 0
var move := 4
var speed := 5
var reach := 1                 # attack range: 1 = melee
var braced := false
var can_brace := false
var art := ""
var xp := 0
var gold := 0
var unit_type := ""
var villager := ""             # villager name for honor guard members
var group := ""
var is_player := false


func alive() -> bool:
	return hp > 0


func foe_of(other: CombatUnit) -> bool:
	return team != other.team


func set_facing_toward(target_cell: Vector2i) -> void:
	var v := Vector2(target_cell - cell)
	if v.length() < 0.1:
		return
	var f := Npc.facing_for(v)
	if node is Player:
		(node as Player).doll.set_facing(f)
	elif node.has_method("set_facing"):
		node.call("set_facing", f)


func lift_px() -> float:
	if node is Player:
		return (node as Player).lift
	return 0.0
