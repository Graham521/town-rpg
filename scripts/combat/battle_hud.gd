class_name BattleHud
extends CanvasLayer
## Combat screen: turn order portraits across the top, and the action bar at the bottom.

var battle: Battle
var _order: HBoxContainer
var _bar: PanelContainer
var _who: Label
var _hint: Label
var _brace_b: Button
var _end_b: Button


func _ready() -> void:
	layer = 15
	var vp := get_viewport().get_visible_rect().size
	_order = HBoxContainer.new()
	_order.position = Vector2(vp.x / 2.0 - 300, 8)
	_order.custom_minimum_size = Vector2(600, 64)
	_order.alignment = BoxContainer.ALIGNMENT_CENTER
	_order.add_theme_constant_override("separation", 4)
	add_child(_order)

	_bar = PanelContainer.new()
	_bar.position = Vector2(vp.x / 2.0 - 330, vp.y - 78)
	_bar.custom_minimum_size = Vector2(660, 64)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.07, 0.06, 0.08, 0.92)
	st.border_color = Color(0.55, 0.45, 0.28)
	st.set_border_width_all(2)
	st.set_content_margin_all(8)
	_bar.add_theme_stylebox_override("panel", st)
	add_child(_bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_bar.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_who = Label.new()
	_who.add_theme_font_size_override("font_size", 17)
	_who.add_theme_color_override("font_color", Color(0.93, 0.85, 0.65))
	_hint = Label.new()
	_hint.add_theme_font_size_override("font_size", 13)
	_hint.add_theme_color_override("font_color", Color(0.72, 0.7, 0.66))
	col.add_child(_who)
	col.add_child(_hint)
	row.add_child(col)
	_brace_b = Button.new()
	_brace_b.text = "Brace (B)"
	_brace_b.focus_mode = Control.FOCUS_NONE
	_brace_b.pressed.connect(func(): battle.brace())
	row.add_child(_brace_b)
	_end_b = Button.new()
	_end_b.text = "End turn (Space)"
	_end_b.focus_mode = Control.FOCUS_NONE
	_end_b.pressed.connect(func(): battle.end_turn())
	row.add_child(_end_b)


func refresh() -> void:
	if battle == null or battle.current == null:
		return
	for c in _order.get_children():
		_order.remove_child(c)
		c.queue_free()
	var order := battle.turn_order()
	for i in range(mini(order.size(), 10)):
		_order.add_child(_portrait(order[i], i == 0))
	var u := battle.current
	_who.text = "%s   HP %d/%d   ATK %d   DEF %d   Move %d%s" % [u.name, u.hp, u.max_hp, u.atk, u.def, u.move,
			"   Range %d" % u.reach if u.reach > 1 else ""]
	if u.controlled:
		_hint.text = "Click a blue cell to move, a red-outlined enemy to attack. Higher ground hits harder."
	else:
		_hint.text = "%s's turn..." % u.name
	_brace_b.visible = u.controlled and u.can_brace
	_end_b.visible = u.controlled


func _portrait(u: CombatUnit, now: bool) -> Control:
	var box := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.1, 0.09, 0.11, 0.9)
	st.border_color = Color(1.0, 0.85, 0.3) if now else (Color(0.35, 0.6, 0.35) if u.team != "enemy" else Color(0.6, 0.25, 0.22))
	st.set_border_width_all(3 if now else 2)
	box.add_theme_stylebox_override("panel", st)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	var tr := TextureRect.new()
	tr.custom_minimum_size = Vector2(44, 44)
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if u.art != "" and ResourceLoader.exists(u.art):
		var tex: Texture2D = load(u.art)
		var a := AtlasTexture.new()
		a.atlas = tex
		a.region = Rect2(16, 4, 32, 32) if tex.get_width() >= 64 else Rect2(0, 0, tex.get_width(), tex.get_height())
		tr.texture = a
	v.add_child(tr)
	var hp := ProgressBar.new()
	hp.custom_minimum_size = Vector2(44, 5)
	hp.show_percentage = false
	hp.max_value = u.max_hp
	hp.value = u.hp
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.4, 0.85, 0.4) if u.team != "enemy" else Color(0.9, 0.3, 0.25)
	hp.add_theme_stylebox_override("fill", fill)
	v.add_child(hp)
	box.add_child(v)
	box.tooltip_text = u.name
	return box
