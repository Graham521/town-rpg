class_name ZoneData
extends RefCounted
## One zone (an area of the world) = a folder in res://zones/<id>/ with two files:
##   map.txt    the ground: height and kind grids (see MapData)
##   zone.json  everything standing on it: props, characters, villagers, chests, exits,
##              plus the zone's name and where the player starts.
## The map editor (F1 in game) writes both files. They are plain text, so you can also edit them by hand.
##
## A "thing" in zone.json is a dictionary with a "type" and a "cell" [x, y]:
##   prop      "art", optional "size" [w, h] in cells (footprint that blocks), "blocks" (default true),
##             "wall_mount" (true for torches hung on a wall face)
##   figure    "art", "facing" 0-7 (S, SW, W, NW, N, NE, E, SE): a character who just stands there
##   npc       "name", "art", "facing", "dialogue" (file id in res://dialogue/): a villager you can talk to
##   chest     "id", "gold", "items" [item ids]: opens once; sets the flag "<id>_opened"
##   exit      "to" (zone id): walk onto it to travel there

const ZONES_DIR := "res://zones"

var id := ""
var title := "New zone"
var start := Vector2i(1, 1)
## Scatter small rocks, bushes and flowers on grass at random (same pattern every run).
var random_decor := true
## Rectangles [x, y, w, h] kept clear of random decor.
var no_decor: Array = []
var things: Array = []


static func dir_for(zone_id: String) -> String:
	return "%s/%s" % [ZONES_DIR, zone_id]


static func map_path(zone_id: String) -> String:
	return dir_for(zone_id) + "/map.txt"


static func json_path(zone_id: String) -> String:
	return dir_for(zone_id) + "/zone.json"


static func list_ids() -> Array[String]:
	var out: Array[String] = []
	var d := DirAccess.open(ZONES_DIR)
	if d == null:
		return out
	for sub in d.get_directories():
		if FileAccess.file_exists(json_path(sub)):
			out.append(sub)
	out.sort()
	return out


static func load_zone(zone_id: String) -> ZoneData:
	var z := ZoneData.new()
	z.id = zone_id
	var f := FileAccess.open(json_path(zone_id), FileAccess.READ)
	if f == null:
		push_error("Zone not found: " + json_path(zone_id))
		return z
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		push_error("zone.json is not valid JSON: " + json_path(zone_id))
		return z
	z.title = str(data.get("name", zone_id))
	z.start = cell_from(data.get("start", [1, 1]))
	z.random_decor = bool(data.get("random_decor", true))
	z.no_decor = data.get("no_decor", [])
	z.things = data.get("things", [])
	return z


func save() -> Error:
	DirAccess.make_dir_recursive_absolute(dir_for(id))
	var data := {
		"name": title,
		"start": [start.x, start.y],
		"random_decor": random_decor,
		"no_decor": no_decor,
		"things": things,
	}
	var f := FileAccess.open(json_path(id), FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(data, "  ", false))
	f.close()
	return OK


static func cell_from(v) -> Vector2i:
	if v is Array and v.size() >= 2:
		return Vector2i(int(v[0]), int(v[1]))
	return Vector2i.ZERO


## Cells a thing covers. Props can be bigger than one cell: the footprint is centred
## on the cell left-to-right and runs back (north) from it.
static func footprint(t: Dictionary) -> Array[Vector2i]:
	var c := cell_from(t.get("cell", [0, 0]))
	var out: Array[Vector2i] = []
	var size := cell_from(t.get("size", [1, 1]))
	var w := maxi(1, size.x)
	var h := maxi(1, size.y)
	var x0 := c.x - (w - 1) / 2
	for y in range(c.y - h + 1, c.y + 1):
		for x in range(x0, x0 + w):
			out.append(Vector2i(x, y))
	return out


## Index of the thing covering cell c (top-most / last placed first), or -1.
func thing_at(c: Vector2i) -> int:
	for i in range(things.size() - 1, -1, -1):
		if footprint(things[i]).has(c):
			return i
	return -1


func is_decor_free(c: Vector2i) -> bool:
	for r in no_decor:
		if r is Array and r.size() >= 4:
			if c.x >= int(r[0]) and c.y >= int(r[1]) and c.x < int(r[0]) + int(r[2]) and c.y < int(r[1]) + int(r[3]):
				return false
	if absi(c.x - start.x) <= 2 and absi(c.y - start.y) <= 2:
		return false
	for t in things:
		var tc := cell_from(t.get("cell", [0, 0]))
		if absi(c.x - tc.x) <= 2 and absi(c.y - tc.y) <= 2:
			return false
	return true
