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
var _dlg_lines: Array[String] = []
var _dlg_index := 0


func _ready() -> void:
	_info = _label(Vector2(16, 12), 18)
	var vp := get_viewport().get_visible_rect().size
	_help = _label(Vector2(16, vp.y - 120), 14)
	_help.text = "WASD / arrows  move     Shift  run     Space  jump (up one level onto ledges)\n" \
		+ "I  inventory: click items to equip or take off\n" \
		+ "Mouse wheel or - / =  zoom (out as far as you've explored)     Tab  overview\n" \
		+ "C  combat preview: camera pulls back, movement range shows"
	_gold = _label(Vector2(16, 40), 20)
	_gold.add_theme_color_override("font_color", Color8(240, 200, 90))
	_prompt = _label(Vector2(0, vp.y - 190), 20)
	_prompt.size = Vector2(vp.x, 30)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_build_dialogue(vp)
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


func set_info(cell: Vector2i, level: int, kind: String, zoom: float) -> void:
	var where := {"g": "grass", "d": "path", "r": "rock", "w": "wall top", "s": "stairs"}
	_info.text = "Darkwood Edge   cell %d,%d   height %d (%s)   zoom %.2fx" % [cell.x, cell.y, level, where.get(kind, kind), zoom]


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


func set_gold(amount: int) -> void:
	_gold.text = "Gold  %d" % amount


func set_prompt(text: String) -> void:
	_prompt.text = text


# ---------------------------------------------------------------- dialogue
func _build_dialogue(vp: Vector2) -> void:
	_dialogue = PanelContainer.new()
	_dialogue.position = Vector2(vp.x / 2.0 - 360, vp.y - 200)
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
	_dlg_text.custom_minimum_size = Vector2(690, 60)
	_dlg_text.add_theme_font_size_override("font_size", 17)
	var more := Label.new()
	more.text = "E or Space to continue"
	more.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	more.add_theme_font_size_override("font_size", 13)
	more.add_theme_color_override("font_color", Color(0.6, 0.58, 0.54))
	box.add_child(_dlg_name)
	box.add_child(_dlg_text)
	box.add_child(more)
	_dialogue.add_child(box)
	_dialogue.visible = false
	add_child(_dialogue)


func show_dialogue(speaker: String, lines: Array[String]) -> void:
	if lines.is_empty():
		return
	_dlg_lines = lines
	_dlg_index = 0
	_dlg_name.text = speaker
	_dlg_text.text = lines[0]
	_dialogue.visible = true


func is_dialogue_open() -> bool:
	return _dialogue.visible


func advance_dialogue() -> void:
	_dlg_index += 1
	if _dlg_index >= _dlg_lines.size():
		_dialogue.visible = false
	else:
		_dlg_text.text = _dlg_lines[_dlg_index]
