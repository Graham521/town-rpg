class_name ItemDB
extends RefCounted
## Reads every gear piece from res://data/items.json (editable without touching code).

const PATH := "res://data/items.json"
static var RARITY_COLORS := {
	"common": Color8(220, 220, 220), "uncommon": Color8(110, 220, 110),
	"rare": Color8(100, 160, 255), "epic": Color8(190, 120, 255),
}

static var _items: Dictionary = {}


static func items() -> Dictionary:
	if _items.is_empty():
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f == null:
			push_error("Missing " + PATH)
			return _items
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		if parsed is Dictionary and (parsed as Dictionary).has("items"):
			_items = parsed["items"]
		else:
			push_error("Could not read " + PATH)
	return _items


static func get_item(id: String) -> Dictionary:
	return items().get(id, {})


## All item ids for one slot, in file order.
static func ids_for_slot(slot: String) -> Array[String]:
	var out: Array[String] = []
	for id in items().keys():
		if str(items()[id].get("slot", "")) == slot:
			out.append(str(id))
	return out


static func rarity_color(id: String) -> Color:
	return RARITY_COLORS.get(str(get_item(id).get("rarity", "common")), Color.WHITE)
