class_name DialogueRunner
extends Node
## Plays a conversation from a dialogue file through the HUD's dialogue box:
## lines one at a time (E or Space), choices with W/S or arrows + E, number keys, or a click.

signal finished

var hud: Hud
var state: GameState
var _dlg: Dialogue
var _speaker := ""
var _section := -1
var _step := 0
var _choices: Array = []        # the choice steps on screen
var _choice_index := 0
var _simple: Array[String] = []  # plain lines (chest messages and the like)
var _open := false


func is_open() -> bool:
	return _open


## Talk to someone using res://dialogue/<dialogue_id>.txt.
func start(speaker: String, dialogue_id: String, text := "") -> void:
	_speaker = speaker
	_dlg = Dialogue.parse_text(dialogue_id, text) if text != "" else Dialogue.load_dialogue(dialogue_id)
	_simple.clear()
	hud.show_line(speaker, "")
	_open = true
	if _dlg.missing:
		_simple.assign(["(No dialogue yet. Create dialogue/%s.txt, or place this villager again in the map editor and save to get a starter file.)" % dialogue_id])
		_show_simple()
		return
	_section = _dlg.entry(state)
	_step = 0
	if _section < 0:
		_simple.assign(["(No [start] section in dialogue/%s.txt matches right now.)" % dialogue_id])
		_show_simple()
		return
	_run()


## Show plain lines with no file (chest messages, quest notes).
func say_lines(speaker: String, lines: Array) -> void:
	_speaker = speaker
	_dlg = null
	_simple.assign(lines)
	_open = true
	_show_simple()


func _show_simple() -> void:
	if _simple.is_empty():
		_close()
		return
	hud.show_line(_speaker, _simple.pop_front())


## Walks forward through the section until something needs the player.
func _run() -> void:
	var guard := 0
	while guard < 500:
		guard += 1
		var steps: Array = _dlg.sections[_section]["steps"]
		if _step >= steps.size():
			_close()
			return
		var s: Dictionary = steps[_step]
		if s.has("do"):
			_step += 1
			state.run(s["do"])
		elif s.has("goto"):
			if not _jump(s["goto"]):
				return
		elif s.has("say"):
			_step += 1
			var who: String = s["who"] if s["who"] != "" else _speaker
			hud.show_line(who, s["say"])
			return
		elif s.has("choice"):
			_choices.clear()
			while _step < steps.size() and steps[_step].has("choice"):
				if state.check(steps[_step].get("cond", "")):
					_choices.append(steps[_step])
				_step += 1
			if _choices.is_empty():
				continue
			_choice_index = 0
			hud.show_choices(_speaker, _choice_texts(), _choice_index)
			return
		else:
			_step += 1
	push_warning("Dialogue looped too long: check the -> jumps in dialogue/%s.txt" % _dlg.id)
	_close()


func _jump(section_name: String) -> bool:
	if section_name == "end" or section_name == "":
		_close()
		return false
	var i := _dlg.find_section(section_name, state)
	if i < 0:
		push_warning("dialogue/%s.txt has no [%s] section" % [_dlg.id, section_name])
		_close()
		return false
	_section = i
	_step = 0
	return true


func _choice_texts() -> Array[String]:
	var out: Array[String] = []
	for c in _choices:
		out.append(str(c["choice"]))
	return out


func _pick(i: int) -> void:
	if i < 0 or i >= _choices.size():
		return
	var to: String = _choices[i]["to"]
	_choices.clear()
	if _jump(to):
		_run()


func _close() -> void:
	if _dlg != null and not _dlg.missing:
		state.set_flag("talked_" + _dlg.id)
	_open = false
	_choices.clear()
	hud.hide_dialogue()
	finished.emit()


## Returns true when the event was used by the conversation.
func handle_input(event: InputEvent) -> bool:
	if not _open:
		return false
	if not _choices.is_empty():
		if event.is_action_pressed("move_up"):
			_choice_index = posmod(_choice_index - 1, _choices.size())
			hud.show_choices(_speaker, _choice_texts(), _choice_index)
			return true
		if event.is_action_pressed("move_down"):
			_choice_index = posmod(_choice_index + 1, _choices.size())
			hud.show_choices(_speaker, _choice_texts(), _choice_index)
			return true
		if event.is_action_pressed("interact") or event.is_action_pressed("jump") \
				or (event is InputEventKey and event.pressed and (event as InputEventKey).keycode == KEY_ENTER):
			_pick(_choice_index)
			return true
		if event is InputEventKey and event.pressed and not event.echo:
			var k := (event as InputEventKey).keycode
			if k >= KEY_1 and k <= KEY_9:
				_pick(k - KEY_1)
				return true
		return true
	if event.is_action_pressed("interact") or event.is_action_pressed("jump") \
			or (event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT):
		if _dlg == null or _dlg.missing or _section < 0:
			_show_simple()
		else:
			_run()
		return true
	return true


## Called by the HUD when a choice is clicked.
func click_choice(i: int) -> void:
	if not _choices.is_empty():
		_pick(i)
