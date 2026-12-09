class_name MenuScreen
extends CanvasLayer
## The title menu (New game / Continue / Quit) and the pause menu on Esc
## (Resume / Save / Load / Quit to title).

var main: Node
var mode := ""
var _box: VBoxContainer
var _shade: ColorRect
var _title: Label
var _note: Label


func _ready() -> void:
	layer = 30
	visible = false
	_shade = ColorRect.new()
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_shade)
	var vp := get_viewport().get_visible_rect().size
	var center := VBoxContainer.new()
	center.position = Vector2(vp.x / 2.0 - 180, vp.y / 2.0 - 190)
	center.custom_minimum_size = Vector2(360, 0)
	center.add_theme_constant_override("separation", 10)
	add_child(center)
	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 40)
	_title.add_theme_color_override("font_color", Color(0.93, 0.85, 0.65))
	_title.add_theme_constant_override("outline_size", 8)
	_title.add_theme_color_override("font_outline_color", Color.BLACK)
	center.add_child(_title)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 8)
	center.add_child(_box)
	_note = Label.new()
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.add_theme_font_size_override("font_size", 13)
	_note.add_theme_color_override("font_color", Color(0.7, 0.68, 0.64))
	center.add_child(_note)


func show_title() -> void:
	mode = "title"
	_shade.color = Color(0.03, 0.025, 0.04, 0.93)
	_title.text = "Town RPG"
	_note.text = "Prototype. Placeholder art."
	_fill([["Continue", main.continue_game, SaveGame.exists()], ["New game", main.new_game, true],
		["Quit", func(): get_tree().quit(), true]])
	visible = true


func show_pause() -> void:
	mode = "pause"
	_shade.color = Color(0, 0, 0, 0.6)
	_title.text = "Paused"
	_note.text = "Day %d" % main.town.day
	_fill([["Resume", hide_menu, true], ["Save", func(): main.save_game(); hide_menu(), true],
		["Load last save", func(): hide_menu(); main.continue_game(), SaveGame.exists()],
		["Quit to title", func(): main.save_game(); show_title(), true],
		["Quit game", func(): main.save_game(); get_tree().quit(), true]])
	visible = true
	main.player.frozen = true


func hide_menu() -> void:
	visible = false
	mode = ""
	if main.player:
		main.player.frozen = false


func _fill(items: Array) -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	for it in items:
		var b := Button.new()
		b.text = it[0]
		b.custom_minimum_size = Vector2(360, 44)
		b.add_theme_font_size_override("font_size", 20)
		b.disabled = not it[2]
		b.pressed.connect(it[1])
		_box.add_child(b)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if mode == "pause" and event is InputEventKey and event.pressed and not event.echo \
			and (event as InputEventKey).keycode == KEY_ESCAPE:
		hide_menu()
	get_viewport().set_input_as_handled()
