class_name Dialogue
extends RefCounted
## A conversation file from res://dialogue/<id>.txt, parsed into sections.
## The format is explained at the top of every dialogue file and in docs/editing-guide.md.
##
## Each section is {"name", "cond", "steps"}; each step is one of
##   {"say": text, "who": speaker or ""}       a line of speech
##   {"choice": text, "to": section, "cond"}   a choice (choices next to each other form one menu)
##   {"goto": section}                          jump
##   {"do": action}                             an @action (see GameState.run)

const DIR := "res://dialogue"

var id := ""
var sections: Array = []
var missing := false


static func path_for(dialogue_id: String) -> String:
	return "%s/%s.txt" % [DIR, dialogue_id]


static func load_dialogue(dialogue_id: String) -> Dialogue:
	var f := FileAccess.open(path_for(dialogue_id), FileAccess.READ)
	if f == null:
		var d := Dialogue.new()
		d.id = dialogue_id
		d.missing = true
		return d
	return parse_text(dialogue_id, f.get_as_text())


## Parses dialogue written in the file format (also used for villagers made up by the game).
static func parse_text(dialogue_id: String, text: String) -> Dialogue:
	var d := Dialogue.new()
	d.id = dialogue_id
	var text_lines := text.split("\n")
	var current: Dictionary = {}
	for raw in text_lines:
		var line := raw.strip_edges()
		if line == "" or line.begins_with("#"):
			continue
		if line.begins_with("[") and line.ends_with("]"):
			var head := line.substr(1, line.length() - 2)
			var cond := ""
			var q := head.find("?")
			if q >= 0:
				cond = head.substr(q + 1).strip_edges()
				head = head.substr(0, q)
			current = {"name": head.strip_edges(), "cond": cond, "steps": []}
			d.sections.append(current)
			continue
		if current.is_empty():
			current = {"name": "start", "cond": "", "steps": []}
			d.sections.append(current)
		var steps: Array = current["steps"]
		if line.begins_with(">"):
			var body := line.substr(1).strip_edges()
			var to := "end"
			var arrow := body.rfind("->")
			if arrow >= 0:
				to = body.substr(arrow + 2).strip_edges()
				body = body.substr(0, arrow).strip_edges()
			var ccond := ""
			# optional condition in braces at the end of the choice text: > Ask about iron {quest:mara_stores}
			var br := body.rfind("{")
			if br >= 0 and body.ends_with("}"):
				ccond = body.substr(br + 1, body.length() - br - 2)
				body = body.substr(0, br).strip_edges()
			steps.append({"choice": body, "to": to, "cond": ccond})
		elif line.begins_with("->"):
			steps.append({"goto": line.substr(2).strip_edges()})
		elif line.begins_with("@"):
			steps.append({"do": line.substr(1).strip_edges()})
		else:
			var who := ""
			var colon := line.find(":")
			# "Name: text" (one or two words before the colon) sets the speaker
			if colon > 0 and colon <= 24:
				var prefix := line.substr(0, colon).strip_edges()
				if prefix.split(" ", false).size() <= 2 and not prefix.contains(".") and not prefix.contains(","):
					who = prefix
					line = line.substr(colon + 1).strip_edges()
			steps.append({"say": line, "who": who})
	return d


## Index of the section the conversation starts at: the first "start" section whose
## condition holds, top to bottom. -1 if none.
func entry(state: GameState) -> int:
	for i in range(sections.size()):
		if sections[i]["name"] == "start" and state.check(sections[i]["cond"]):
			return i
	return -1


func find_section(section_name: String, state: GameState) -> int:
	for i in range(sections.size()):
		if sections[i]["name"] == section_name and state.check(sections[i]["cond"]):
			return i
	for i in range(sections.size()):
		if sections[i]["name"] == section_name:
			return i
	return -1


## A starter file for a new villager, written by the map editor.
static func placeholder_text(npc_name: String, dialogue_id: String) -> String:
	return """# %s's dialogue. Edit freely, then run the game again (no code needed).
#
# How it works:
#   [start]                 where a conversation begins
#   [start ? some_flag]     a start used only when the condition is true. The game picks the
#                           FIRST [start] whose condition is true, top to bottom, so put special cases first.
#   [other_name]            any other part of the conversation, reached by a choice or ->
#   Name: text              a line said by Name. A line with no "Name:" is said by %s.
#   > Choice text -> part   a choice for the player, and the part it leads to (-> end closes the talk)
#   > Choice {condition} -> part   a choice that only shows when the condition is true
#   -> part                 jump straight to another part
#   @set flag  @clear flag  @quest start quest_id  @give item_id  @gold 10
#
# Conditions: flag, !flag (not set), a & b (both), quest:id (in progress), done:id (finished).
# Automatic flags: talked_<file name> after you first talk to someone, <chest id>_opened for chests.

[start ? talked_%s]
(Placeholder) Back again?
> Goodbye. -> end

[start]
(Placeholder) Hello there. I'm %s. Write what I say in dialogue/%s.txt.
> Who are you? -> who
> Goodbye. -> end

[who]
(Placeholder) Tell the player who %s is here.
-> start
""" % [npc_name, npc_name, dialogue_id, npc_name, dialogue_id, npc_name]
