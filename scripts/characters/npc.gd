class_name Npc
extends WholeSprite
## A villager you can talk to: stand next to them on the same level and press E.
## What they say lives in res://dialogue/<dialogue_id>.txt (see docs/editing-guide.md).
## Interactables share three functions (see main.gd): can_interact, prompt_text, interact.

var npc_name := "Villager"
var cell := Vector2i.ZERO
var dialogue_id := ""


func _ready() -> void:
	super._ready()
	add_to_group("interactable")


func can_interact() -> bool:
	return true


func prompt_text() -> String:
	return "E  Talk to %s" % npc_name


func interact(main: Node) -> void:
	var to_player: Vector2 = main.player.global_position - global_position
	if to_player.length() > 0.1:
		set_facing(Npc.facing_for(to_player))
	main.talk(npc_name, dialogue_id)


## Facing column (S, SW, W, NW, N, NE, E, SE) for a direction.
static func facing_for(v: Vector2) -> int:
	var octant := int(roundf(atan2(v.y, v.x) / (PI / 4.0))) % 8
	if octant < 0:
		octant += 8
	var table: Array[int] = [6, 7, 0, 1, 2, 3, 4, 5]
	return table[octant]
