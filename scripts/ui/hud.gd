class_name Hud
extends CanvasLayer
## On-screen text for the Foundation test build: controls, where you are, and the
## gear you are wearing (rarity coloured).

var _info: Label
var _gear: RichTextLabel
var _help: Label
var _gold: Label
var _prompt: Label
var _dialogue: PanelContainer
var _dlg_name: Label
var _dlg_text: Label


func _ready() -> void:
	_info = _label(Vector2(16, 12), 18)
	var vp := get_viewport().get_visible_rect().size
	_help = _label(Vector2(16, vp.y - 120), 14)
	_help.text = "WASD / arrows  move     Shift  run     Space  jump (up one level onto ledges)\n" \
		+ "I  inventory: click items to equip or take off\n" \
		+ "Mouse wheel or - / =  zoom (out as far as you've explored)     Tab  overview\n" \
		+ "Q  quests    K  council (in camp)    Esc  menu    F5 save / F9 load    F1  map editor"
	_gold = _label(Vector2(16, 40), 20)
	_gold.add_theme_color_override("font_color", Color8(240, 200, 90))
	_prompt = _label(Vector2(0, vp.y - 190), 20)
	_prompt.size = Vector2(vp.x, 30)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_build_dialogue(vp)
	_build_quests(vp)
	_gear = RichTextLabel.new()
	_gear.bbcode_enabled = true
	_gear.fit_content = true
	_gear.scroll_active = false
	_gear.position = Vector2(vp.x - 300, 12)
	_gear.size = Vector2(284, 200)
	_gear.add_theme_font_size_override("normal_font_size", 16)
	_gear.add_theme_constant_override("outline_size", 6)
	_gear.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	add_child(_gear)


func _label(pos: Vector2, size: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	add_child(l)
	return l


func set_info(zone_name: String, cell: Vector2i, level: int, kind: String, zoom: float) -> void:
	var where := {"g": "grass", "d": "path", "r": "rock", "w": "wall top", "s": "stairs"}
	_info.text = zone_name + "   cell %d,%d   height %d (%s)   zoom %.2fx" % [cell.x, cell.y, level, where.get(kind, kind), zoom]


func set_gear(equipped: Dictionary) -> void:
	var lines := "[b]Equipped[/b]\n"
	var labels := {"head": "Head", "chest": "Chest", "legs": "Legs", "main_hand": "Weapon", "off_hand": "Off-hand", "cape": "Cape"}
	for slot in labels.keys():
		var id := str(equipped.get(slot, ""))
		if id == "":
			lines += "%s: [color=#777777]none[/color]\n" % labels[slot]
		else:
			var item := ItemDB.get_item(id)
			lines += "%s: [color=#%s]%s[/color]\n" % [labels[slot], ItemDB.rarity_color(id).to_html(false), item.get("name", id)]
	_gear.text = lines


var _stats: Label


func set_stats(text: String) -> void:
	if _stats == null:
		_stats = _label(Vector2(16, 64), 14)
		_stats.add_theme_color_override("font_color", Color(0.85, 0.85, 0.8))
		_tracker.position = Vector2(16, 106)
	_stats.text = text


func set_gold(amount: int) -> void:
	_gold.text = "Gold  %d" % amount


func set_prompt(text: String) -> void:
	_prompt.text = text


# ---------------------------------------------------------------- dialogue
## Set by main: called with the index of a clicked choice.
var on_choice_clicked: Callable
var _choice_box: VBoxContainer
var _more: Label


func _build_dialogue(vp: Vector2) -> void:
	_dialogue = PanelContainer.new()
	_dialogue.position = Vector2(vp.x / 2.0 - 360, vp.y - 230)
	_dialogue.custom_minimum_size = Vector2(720, 130)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.06, 0.08, 0.94)
	style.border_color = Color(0.55, 0.45, 0.28)
	style.set_border_width_all(2)
	style.set_content_margin_all(14)
	_dialogue.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	_dlg_name = Label.new()
	_dlg_name.add_theme_font_size_override("font_size", 18)
	_dlg_name.add_theme_color_override("font_color", Color(0.93, 0.85, 0.65))
	_dlg_text = Label.new()
	_dlg_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dlg_text.custom_minimum_size = Vector2(690, 40)
	_dlg_text.add_theme_font_size_override("font_size", 17)
	_choice_box = VBoxContainer.new()
	_more = Label.new()
	_more.text = "E or Space to continue"
	_more.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_more.add_theme_font_size_override("font_size", 13)
	_more.add_theme_color_override("font_color", Color(0.6, 0.58, 0.54))
	box.add_child(_dlg_name)
	box.add_child(_dlg_text)
	box.add_child(_choice_box)
	box.add_child(_more)
	_dialogue.add_child(box)
	_dialogue.visible = false
	add_child(_dialogue)


func show_line(speaker: String, text: String) -> void:
	_clear_choices()
	_dlg_name.text = speaker
	_dlg_text.text = text
	_dlg_text.visible = true
	_more.text = "E or Space to continue"
	_dialogue.visible = true


func show_choices(speaker: String, options: Array[String], selected: int) -> void:
	_clear_choices()
	_dlg_name.text = speaker
	_dlg_text.visible = _dlg_text.text != ""
	for i in range(options.size()):
		var b := Button.new()
		b.text = "%d.  %s" % [i + 1, options[i]]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.flat = i != selected
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 17)
		b.add_theme_color_override("font_color", Color(1.0, 0.92, 0.7) if i == selected else Color(0.8, 0.78, 0.74))
		var idx := i
		b.pressed.connect(func():
			if on_choice_clicked.is_valid():
				on_choice_clicked.call(idx))
		_choice_box.add_child(b)
	_more.text = "W / S to pick, E to choose (or click, or press a number)"
	_dialogue.visible = true


func _clear_choices() -> void:
	for c in _choice_box.get_children():
		_choice_box.remove_child(c)
		c.queue_free()


func hide_dialogue() -> void:
	_clear_choices()
	_dialogue.visible = false


func is_dialogue_open() -> bool:
	return _dialogue.visible


# ---------------------------------------------------------------- quests
var _tracker: Label
var _quest_log: PanelContainer
var _quest_text: RichTextLabel
var _toast: Label


func _build_quests(vp: Vector2) -> void:
	_tracker = _label(Vector2(16, 72), 15)
	_tracker.add_theme_color_override("font_color", Color(0.85, 0.9, 1.0))
	_quest_log = PanelContainer.new()
	_quest_log.position = Vector2(vp.x / 2.0 - 300, 80)
	_quest_log.custom_minimum_size = Vector2(600, 360)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.06, 0.08, 0.95)
	style.border_color = Color(0.55, 0.45, 0.28)
	style.set_border_width_all(2)
	style.set_content_margin_all(16)
	_quest_log.add_theme_stylebox_override("panel", style)
	_quest_text = RichTextLabel.new()
	_quest_text.bbcode_enabled = true
	_quest_text.custom_minimum_size = Vector2(560, 320)
	_quest_text.add_theme_font_size_override("normal_font_size", 16)
	_quest_text.add_theme_font_size_override("bold_font_size", 18)
	_quest_log.add_child(_quest_text)
	_quest_log.visible = false
	add_child(_quest_log)
	_toast = _label(Vector2(0, 110), 20)
	_toast.size = Vector2(vp.x, 30)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_color_override("font_color", Color(1.0, 0.86, 0.5))
	_toast.modulate.a = 0.0


## Top-left: the step you're on for each quest in progress.
func set_tracker(lines: Array[String]) -> void:
	_tracker.text = "\n".join(lines)


func toggle_quest_log(state: GameState) -> void:
	_quest_log.visible = not _quest_log.visible
	if not _quest_log.visible:
		return
	var t := "[b]Quests[/b]   [color=#888888](Q to close)[/color]\n\n"
	if state.quests.is_empty():
		t += "[color=#888888]No quests yet. Talk to people around the camp.[/color]"
	for quest_id in state.quests.keys():
		var def: Dictionary = state.quest_defs.get(quest_id, {})
		if state.is_quest_done(quest_id):
			t += "[color=#7a8a6a][b]%s[/b]  (done)[/color]\n\n" % state.quest_name(quest_id)
			continue
		t += "[b]%s[/b]\n[color=#bbbbbb]%s[/color]\n" % [state.quest_name(quest_id), str(def.get("description", ""))]
		var steps: Array = def.get("steps", [])
		var cur: int = state.quests[quest_id]["step"]
		for i in range(steps.size()):
			if i < cur:
				t += "  [color=#7a8a6a]x  %s[/color]\n" % str(steps[i].get("text", ""))
			elif i == cur:
				t += "  >  %s\n" % str(steps[i].get("text", ""))
		t += "\n"
	_quest_text.text = t


func is_quest_log_open() -> bool:
	return _quest_log.visible


## A short message in the middle of the screen that fades away.
func toast(text: String) -> void:
	_toast.text = text
	_toast.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(2.2)
	tw.tween_property(_toast, "modulate:a", 0.0, 0.6)


func set_play_ui_visible(on: bool) -> void:
	for n in [_info, _gear, _help, _gold, _prompt, _tracker, _stats]:
		if n == null:
			continue
		n.visible = on


func set_help_visible(on: bool) -> void:
	_help.visible = on
