class_name GameState
extends RefCounted
## Story memory: flags (named on/off switches) and quests.
##
## Flags are set by dialogue (@set name), by chests ("<chest id>_opened") and by talking to
## someone ("talked_<dialogue id>"). Dialogue, quests and (later) gates and events read them.
## Quests live in res://data/quests.json: each step is done when its flag is set.

signal quest_started(quest_id: String)
signal quest_step_done(quest_id: String, step_text: String)
signal quest_finished(quest_id: String)
signal give_gold(amount: int)
signal give_item(item_id: String)
## Any other @action from dialogue (open council, recruit, ...); main.gd handles these.
signal action(words: PackedStringArray)

const QUESTS_PATH := "res://data/quests.json"

var flags: Dictionary = {}
## quest id -> {"state": "active" or "done", "step": index of the current step}
var quests: Dictionary = {}
var quest_defs: Dictionary = {}
## Extra condition words that need the rest of the game (can_recruit:Name, built:forge, ...).
## Set by main.gd: func(word: String) -> bool, or returns null if it doesn't know the word.
var extra_check: Callable
## Player progress.
var level := 1
var xp := 0
## Villager names in the honor guard (they follow you and fight with you), at most 2.
var party: Array = []


func _init() -> void:
	var f := FileAccess.open(QUESTS_PATH, FileAccess.READ)
	if f:
		var data = JSON.parse_string(f.get_as_text())
		if typeof(data) == TYPE_DICTIONARY:
			quest_defs = data
		else:
			push_error("data/quests.json is not valid JSON")


func has_flag(name: String) -> bool:
	return flags.has(name)


func set_flag(name: String) -> void:
	if name == "" or flags.has(name):
		return
	flags[name] = true
	_update_quests()


func clear_flag(name: String) -> void:
	flags.erase(name)


func quest_name(quest_id: String) -> String:
	return str(quest_defs.get(quest_id, {}).get("name", quest_id))


func is_quest_active(quest_id: String) -> bool:
	return quests.has(quest_id) and quests[quest_id]["state"] == "active"


func is_quest_done(quest_id: String) -> bool:
	return quests.has(quest_id) and quests[quest_id]["state"] == "done"


func start_quest(quest_id: String) -> void:
	if quests.has(quest_id):
		return
	if not quest_defs.has(quest_id):
		push_warning("Unknown quest '%s' (add it to data/quests.json)" % quest_id)
		return
	quests[quest_id] = {"state": "active", "step": 0}
	quest_started.emit(quest_id)
	_update_quests()


## The text of the step you're on, or "" when done.
func current_step_text(quest_id: String) -> String:
	if not is_quest_active(quest_id):
		return ""
	var steps: Array = quest_defs.get(quest_id, {}).get("steps", [])
	var i: int = quests[quest_id]["step"]
	return str(steps[i].get("text", "")) if i < steps.size() else ""


## Steps finish in order as soon as their flag is set (even if it was set before the
## quest started, so finding the chest first still counts).
func _update_quests() -> void:
	for quest_id in quests.keys():
		var q: Dictionary = quests[quest_id]
		if q["state"] != "active":
			continue
		var steps: Array = quest_defs.get(quest_id, {}).get("steps", [])
		while q["step"] < steps.size() and check(str(steps[q["step"]].get("done_when", ""))):
			quest_step_done.emit(quest_id, str(steps[q["step"]].get("text", "")))
			q["step"] += 1
		if q["step"] >= steps.size():
			q["state"] = "done"
			flags["done_" + str(quest_id)] = true
			var reward: Dictionary = quest_defs.get(quest_id, {}).get("reward", {})
			if int(reward.get("gold", 0)) > 0:
				give_gold.emit(int(reward.get("gold", 0)))
			for item in reward.get("items", []):
				give_item.emit(str(item))
			quest_finished.emit(quest_id)


## Conditions, as written in dialogue and quest files:
##   flag          the flag is set
##   !flag         the flag is not set
##   quest:id      the quest is in progress
##   done:id       the quest is finished
##   a & b         both (any number of parts)
## An empty condition is always true.
func check(cond: String) -> bool:
	cond = cond.strip_edges()
	if cond == "":
		return true
	for part in cond.split("&"):
		var p := part.strip_edges()
		var negate := p.begins_with("!")
		if negate:
			p = p.substr(1).strip_edges()
		var ok := false
		var handled := false
		if extra_check.is_valid():
			var r = extra_check.call(p)
			if r != null:
				ok = bool(r)
				handled = true
		if handled:
			pass
		elif p.begins_with("quest:"):
			ok = is_quest_active(p.substr(6))
		elif p.begins_with("done:"):
			ok = is_quest_done(p.substr(5))
		else:
			ok = flags.has(p)
		if ok == negate:
			return false
	return true


## Actions, as written in dialogue files after an @:
##   @set flag   @clear flag   @quest start id   @give item_id   @gold 10
func run(act: String) -> void:
	var words := act.strip_edges().split(" ", false)
	if words.is_empty():
		return
	match words[0]:
		"set":
			if words.size() > 1:
				set_flag(words[1])
		"clear":
			if words.size() > 1:
				clear_flag(words[1])
		"quest":
			if words.size() > 2 and words[1] == "start":
				start_quest(words[2])
		"give":
			if words.size() > 1:
				give_item.emit(words[1])
		"gold":
			if words.size() > 1 and words[1].is_valid_int():
				give_gold.emit(int(words[1]))
		_:
			action.emit(words)


static func xp_for_next(lvl: int) -> int:
	return 30 * lvl


## Adds xp; returns how many levels were gained.
func add_xp(amount: int) -> int:
	xp += amount
	var gained := 0
	while xp >= xp_for_next(level):
		xp -= xp_for_next(level)
		level += 1
		gained += 1
	return gained


func to_dict() -> Dictionary:
	return {"flags": flags.keys(), "quests": quests, "level": level, "xp": xp, "party": party}


func from_dict(d: Dictionary) -> void:
	flags.clear()
	for f in d.get("flags", []):
		flags[str(f)] = true
	quests = d.get("quests", {})
	for q in quests.values():
		q["step"] = int(q.get("step", 0))
	level = int(d.get("level", 1))
	xp = int(d.get("xp", 0))
	party = d.get("party", [])
