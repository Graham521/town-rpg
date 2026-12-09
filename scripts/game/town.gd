class_name Town
extends RefCounted
## The town: days, resources, villagers, buildings on plots, the build queue, the council's
## gathering focus, expeditions and raids. Everything here is plain data (saved as JSON).
## The numbers come from res://data/*.json so they can be tuned without code.

const DAY_LENGTH := 300.0          # seconds of play per day (sleeping skips to morning)
const BASE_HOUSING := 4            # the four tents
const RAID_GAP := 6                # days between raids (plus 0-2)
const RESOURCES := ["food", "wood", "stone", "iron"]
const FOCUSES := ["balanced", "food", "wood", "stone"]

var day := 1
var time := 0.0
var res := {"food": 12, "wood": 10, "stone": 4, "iron": 0}
## plot id -> building id, for finished buildings
var buildings: Dictionary = {}
## [{"building", "plot", "progress", "started"}]
var queue: Array = []
var focus := "balanced"
var villagers: Array = []
var pool: Array = []
## [{"name", "site", "days"}]
var expeditions: Array = []
var next_raid := 5
## Lines for the "while you were away" report, cleared when it's shown.
var report: Array = []

static var _data_cache: Dictionary = {}


static func data(file: String) -> Dictionary:
	if not _data_cache.has(file):
		var f := FileAccess.open("res://data/%s.json" % file, FileAccess.READ)
		var d = JSON.parse_string(f.get_as_text()) if f else null
		_data_cache[file] = d if typeof(d) == TYPE_DICTIONARY else {}
		if f == null or typeof(d) != TYPE_DICTIONARY:
			push_error("Could not read data/%s.json" % file)
	return _data_cache[file]


static func defs(file: String) -> Dictionary:
	var out := {}
	var d := data(file)
	for k in d.keys():
		if not str(k).begins_with("_"):
			out[k] = d[k]
	return out


func setup_new() -> void:
	var v := data("villagers")
	villagers.clear()
	for p in v.get("start", []):
		var sv := _make_villager(p)
		sv["arrived_day"] = 0   # the founders never leave
		villagers.append(sv)
	pool = v.get("pool", []).duplicate(true)


func _make_villager(p: Dictionary) -> Dictionary:
	return {
		"name": str(p.get("name", "Villager")), "art": str(p.get("art", "")),
		"traits": p.get("traits", []).duplicate(), "skills": p.get("skills", {}).duplicate(),
		"morale": 60, "injured": 0, "status": "camp", "level": 1, "xp": 0,
		"recruitable": bool(p.get("recruitable", true)), "ranged": bool(p.get("ranged", false)),
		"arrived_day": day,
	}


func villager(vname: String) -> Dictionary:
	for v in villagers:
		if v["name"] == vname:
			return v
	return {}


func has_trait(v: Dictionary, t: String) -> bool:
	return t in v.get("traits", [])


func skill(v: Dictionary, s: String) -> int:
	var n := int(v.get("skills", {}).get(s, 0))
	if s != "fight":
		if has_trait(v, "hardworking"):
			n += 1
		if has_trait(v, "lazy"):
			n -= 1
	return maxi(0, n)


func housing() -> int:
	var h := BASE_HOUSING
	for b in buildings.values():
		h += int(defs("buildings").get(b, {}).get("housing", 0))
	return h


func defense() -> int:
	var d := 2
	for b in buildings.values():
		d += int(defs("buildings").get(b, {}).get("defense", 0))
	for v in villagers:
		if v["status"] == "camp" and int(v["injured"]) == 0:
			d += skill(v, "fight")
	return d


func has_building(id: String) -> bool:
	return id in buildings.values()


func count_building(id: String) -> int:
	var n := 0
	for b in buildings.values():
		if b == id:
			n += 1
	return n


func can_afford(cost: Dictionary, gold: int) -> bool:
	for k in cost.keys():
		if k == "gold":
			if gold < int(cost[k]):
				return false
		elif int(res.get(k, 0)) < int(cost[k]):
			return false
	return true


func pay(cost: Dictionary) -> void:
	for k in cost.keys():
		if k != "gold":
			res[k] = int(res.get(k, 0)) - int(cost[k])


static func cost_text(cost: Dictionary) -> String:
	var parts: Array[String] = []
	for k in cost.keys():
		parts.append("%d %s" % [int(cost[k]), k])
	return ", ".join(parts) if not parts.is_empty() else "free"


## Can this building go on the queue (requirements, one-of-a-kind)?
func can_queue(bid: String, state: GameState) -> String:
	var b: Dictionary = defs("buildings").get(bid, {})
	if b.is_empty():
		return "unknown building"
	if b.has("requires") and not state.check(str(b["requires"])):
		return "locked"
	if bool(b.get("unique", false)):
		if has_building(bid):
			return "already built"
		for q in queue:
			if q["building"] == bid:
				return "already queued"
	return ""


func plot_busy(plot: String) -> bool:
	if buildings.has(plot):
		return true
	for q in queue:
		if q["plot"] == plot:
			return true
	return false


func add_to_queue(bid: String, plot: String) -> void:
	queue.append({"building": bid, "plot": plot, "progress": 0, "started": false})


func workers() -> Array:
	var out: Array = []
	for v in villagers:
		if v["status"] == "camp" and int(v["injured"]) == 0:
			out.append(v)
	return out


func avg_morale() -> float:
	if villagers.is_empty():
		return 50.0
	var t := 0.0
	for v in villagers:
		t += float(v["morale"])
	return t / villagers.size()


## Ends the day. Returns {"lines": [...], "raid": true if raiders attack the camp now,
## "built": [building ids finished]}. player_in_camp decides whether a raid is fought or resolved.
func advance_day(state: GameState, rng: RandomNumberGenerator, player_in_camp: bool) -> Dictionary:
	var lines: Array[String] = []
	var built: Array[String] = []
	var bdefs := defs("buildings")
	day += 1
	time = 0.0
	lines.append("Day %d" % day)

	# 1. Building
	var crew := workers()
	if not queue.is_empty():
		var q: Dictionary = queue[0]
		var b: Dictionary = bdefs.get(q["building"], {})
		if not q["started"]:
			if can_afford(b.get("cost", {}), 0):
				pay(b.get("cost", {}))
				q["started"] = true
				lines.append("Work began on the %s." % b.get("name", q["building"]))
			else:
				lines.append("Not enough materials to start the %s (needs %s)." % [b.get("name", q["building"]), cost_text(b.get("cost", {}))])
		if q["started"] and not crew.is_empty():
			crew.sort_custom(func(a, c): return skill(a, "build") > skill(c, "build"))
			var n_builders := int(ceil(crew.size() / 2.0))
			var pts := 0
			for i in range(n_builders):
				pts += 2 + skill(crew[i], "build")
			crew = crew.slice(n_builders)
			q["progress"] = int(q["progress"]) + pts
			if int(q["progress"]) >= int(b.get("work", 10)):
				buildings[q["plot"]] = q["building"]
				queue.pop_front()
				built.append(q["building"])
				state.set_flag("built_" + str(q["building"]))
				lines.append("The %s is finished!" % b.get("name", q["building"]))
			else:
				lines.append("The %s is %d%% built." % [b.get("name", q["building"]), int(100.0 * int(q["progress"]) / float(b.get("work", 10)))])

	# 2. Gathering by everyone not building
	var gathered := {"food": 0, "wood": 0, "stone": 0, "iron": 0}
	var cycle := ["food", "wood", "stone"]
	for i in range(crew.size()):
		var r: String = focus if focus != "balanced" else cycle[i % cycle.size()]
		gathered[r] += 2 + skill(crew[i], "gather")
	for bid in buildings.values():
		var daily: Dictionary = bdefs.get(bid, {}).get("daily", {})
		for r in daily.keys():
			gathered[r] += int(daily[r])
	var gparts: Array[String] = []
	for r in RESOURCES:
		if gathered[r] > 0:
			res[r] = int(res[r]) + gathered[r]
			gparts.append("+%d %s" % [gathered[r], r])
	if not gparts.is_empty():
		lines.append("Gathered " + ", ".join(gparts) + ".")

	# 3. Food
	var eat := 1.0   # you
	for v in villagers:
		if v["status"] != "away":
			eat += 0.5 if has_trait(v, "thrifty") else 1.0
	var need := int(ceil(eat))
	var short := int(res["food"]) < need
	res["food"] = maxi(0, int(res["food"]) - need)
	if short:
		lines.append("Not enough food! Everyone went hungry.")

	# 4. Morale and injuries
	var morale_bonus := 0
	for bid in buildings.values():
		morale_bonus += int(bdefs.get(bid, {}).get("morale", 0))
	for v in villagers:
		if v["status"] == "camp" and has_trait(v, "wise"):
			morale_bonus += 5
			break
	var leaving: Array = []
	for v in villagers:
		var m := float(v["morale"])
		m += 2.0 if m < 60 else -1.0
		m += morale_bonus
		if short:
			m -= 15
		if int(v["injured"]) > 0:
			var heal := 2 if has_trait(v, "hardy") else 1
			if has_building("chapel"):
				heal *= 2
			v["injured"] = maxi(0, int(v["injured"]) - heal)
			if int(v["injured"]) == 0:
				lines.append("%s has recovered." % v["name"])
		var floor_m := 40.0 if has_trait(v, "cheerful") else 0.0
		v["morale"] = int(clampf(m, floor_m, 100.0))
		if int(v["morale"]) < 20 and int(v.get("arrived_day", 0)) > 0 and v["status"] == "camp" and rng.randf() < 0.3:
			leaving.append(v)
	for v in leaving:
		villagers.erase(v)
		lines.append("%s lost heart and left the camp." % v["name"])

	# 5. Expeditions
	var sites := defs("sites")
	for e in expeditions.duplicate():
		e["days"] = int(e["days"]) - 1
		if int(e["days"]) > 0:
			continue
		expeditions.erase(e)
		var v := villager(e["name"])
		var s: Dictionary = sites.get(e["site"], {})
		var amt := rng.randi_range(int(s.get("amount", [3, 6])[0]), int(s.get("amount", [3, 6])[1]))
		var r := str(s.get("resource", "wood"))
		res[r] = int(res.get(r, 0)) + amt
		var hurt := rng.randf() < float(s.get("risk", 0.1))
		if not v.is_empty():
			v["status"] = "camp"
			if hurt:
				v["injured"] = 3
		lines.append("%s came back from %s with %d %s%s." % [e["name"], s.get("name", e["site"]), amt, r, ", but hurt" if hurt else ""])

	# 6. One random event
	var evs := defs("events")
	var keys := evs.keys()
	keys.shuffle()
	for k in keys:
		var ev: Dictionary = evs[k]
		if ev.has("requires") and not state.check(str(ev["requires"])):
			continue
		if rng.randf() >= float(ev.get("chance", 0.0)):
			continue
		lines.append(str(ev.get("text", k)))
		_apply_effects(ev.get("effects", {}), rng, lines)
		break

	# 7. Newcomers when there's room and spirits are good
	if villagers.size() < housing() and avg_morale() >= 50 and not pool.is_empty() and rng.randf() < 0.35:
		_arrive(rng, lines)

	# 8. Raids
	var raid := false
	if day >= next_raid:
		next_raid = day + RAID_GAP + rng.randi_range(0, 2)
		if player_in_camp:
			raid = true
			lines.append("Raiders are attacking the camp!")
		else:
			var power := 4 + day
			if defense() >= power:
				lines.append("Raiders attacked the camp and were driven off (defense %d vs %d)." % [defense(), power])
			else:
				for r in RESOURCES:
					res[r] = int(int(res[r]) * 0.7)
				_apply_effects({"injure": 3, "morale": -10}, rng, lines)
				lines.append("Raiders broke into the camp and stole supplies (defense %d vs %d). Build watchtowers!" % [defense(), power])
	report.append_array(lines)
	return {"lines": lines, "raid": raid, "built": built}


func _apply_effects(fx: Dictionary, rng: RandomNumberGenerator, lines: Array[String]) -> void:
	for k in fx.keys():
		match k:
			"food", "wood", "stone", "iron":
				res[k] = maxi(0, int(res[k]) + int(fx[k]))
			"morale":
				for v in villagers:
					var floor_m := 40 if has_trait(v, "cheerful") else 0
					v["morale"] = clampi(int(v["morale"]) + int(fx[k]), floor_m, 100)
			"injure":
				var camp: Array = []
				for v in villagers:
					if v["status"] == "camp" and int(v["injured"]) == 0:
						camp.append(v)
				if not camp.is_empty():
					var v: Dictionary = camp[rng.randi() % camp.size()]
					v["injured"] = int(fx[k])
					lines.append("%s is injured for %d days." % [v["name"], int(fx[k])])
			"arrive":
				_arrive(rng, lines)


func _arrive(rng: RandomNumberGenerator, lines: Array[String]) -> void:
	if pool.is_empty():
		return
	var p: Dictionary = pool.pop_at(rng.randi() % pool.size())
	var v := _make_villager(p)
	villagers.append(v)
	lines.append("%s arrived and joined the camp." % v["name"])


func send_expedition(vname: String, site: String) -> void:
	var v := villager(vname)
	var s: Dictionary = defs("sites").get(site, {})
	if v.is_empty() or s.is_empty():
		return
	v["status"] = "away"
	expeditions.append({"name": vname, "site": site, "days": int(s.get("days", 2))})


func to_dict() -> Dictionary:
	return {"day": day, "time": time, "res": res, "buildings": buildings, "queue": queue, "focus": focus,
		"villagers": villagers, "pool": pool, "expeditions": expeditions, "next_raid": next_raid, "report": report}


func from_dict(d: Dictionary) -> void:
	day = int(d.get("day", 1))
	time = float(d.get("time", 0.0))
	res = d.get("res", res)
	for r in RESOURCES:
		res[r] = int(res.get(r, 0))
	buildings = d.get("buildings", {})
	queue = d.get("queue", [])
	focus = str(d.get("focus", "balanced"))
	villagers = d.get("villagers", [])
	pool = d.get("pool", [])
	expeditions = d.get("expeditions", [])
	next_raid = int(d.get("next_raid", 5))
	report = d.get("report", [])
