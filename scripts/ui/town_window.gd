class_name TownWindow
extends CanvasLayer
## Every town screen in one window:
##   council  - gathering focus, build queue, villagers, expeditions (talk to Brom, or press K)
##   build    - pick a building for an empty plot (E on a plot)
##   craft    - Garrick's forge, once it's built
##   report   - what happened while you were away / overnight
##   message  - any text with an OK button (end of act and the like)

signal closed

var main: Node
var mode := ""
var _plot := ""
var _tab := "town"
var _panel: PanelContainer
var _title: Label
var _tabs: HBoxContainer
var _body: VBoxContainer
var _scroll: ScrollContainer


func _ready() -> void:
	layer = 12
	visible = false
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.5)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var vp := get_viewport().get_visible_rect().size
	_panel = PanelContainer.new()
	_panel.position = Vector2(vp.x / 2.0 - 400, 50)
	_panel.custom_minimum_size = Vector2(800, vp.y - 100)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.07, 0.06, 0.08, 0.97)
	st.border_color = Color(0.55, 0.45, 0.28)
	st.set_border_width_all(2)
	st.set_content_margin_all(16)
	_panel.add_theme_stylebox_override("panel", st)
	add_child(_panel)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	_panel.add_child(outer)
	var top := HBoxContainer.new()
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 22)
	_title.add_theme_color_override("font_color", Color(0.93, 0.85, 0.65))
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	var x := _button("Close (Esc)", close)
	top.add_child(x)
	outer.add_child(top)
	_tabs = HBoxContainer.new()
	outer.add_child(_tabs)
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(760, vp.y - 210)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(_scroll)
	_body = VBoxContainer.new()
	_body.custom_minimum_size = Vector2(740, 0)
	_body.add_theme_constant_override("separation", 6)
	_scroll.add_child(_body)


func open(m: String, arg := "") -> void:
	mode = m
	if m == "build":
		_plot = arg
	visible = true
	main.player.frozen = true
	refresh()


func show_text(title: String, lines: Array) -> void:
	mode = "message"
	visible = true
	main.player.frozen = true
	_clear()
	_title.text = title
	for l in lines:
		_body.add_child(_text(str(l), 16))


func close() -> void:
	if not visible:
		return
	visible = false
	main.player.frozen = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).keycode
		if k == KEY_ESCAPE or (k == KEY_K and mode == "council") or ((k == KEY_E or k == KEY_SPACE or k == KEY_ENTER) and (mode == "report" or mode == "message")):
			close()
	get_viewport().set_input_as_handled()


func _clear() -> void:
	for c in _tabs.get_children():
		_tabs.remove_child(c)
		c.queue_free()
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()


func refresh() -> void:
	_clear()
	match mode:
		"council":
			_council()
		"build":
			_build_menu()
		"craft":
			_craft()
		"report":
			_report()


# ---------------------------------------------------------------- council
func _council() -> void:
	var town: Town = main.town
	_title.text = "Council  -  Day %d" % town.day
	for t in [["town", "Town"], ["build", "Build queue"], ["people", "Villagers"], ["away", "Expeditions"]]:
		var b := _button(t[1], func(): _tab = t[0]; refresh())
		b.flat = _tab != t[0]
		_tabs.add_child(b)
	match _tab:
		"town":
			_body.add_child(_text(_stores_line(), 16))
			_body.add_child(_text("Villagers %d / %d housing     Raid defense %d     Morale %d     Next raid around day %d" % [
				town.villagers.size(), town.housing(), town.defense(), int(town.avg_morale()), town.next_raid], 14))
			_body.add_child(_text("\nGathering focus: what the workers gather when they aren't building.", 15))
			var row := HBoxContainer.new()
			for f in Town.FOCUSES:
				var b := _button(f.capitalize(), func(): town.focus = f; refresh())
				b.flat = town.focus != f
				row.add_child(b)
			_body.add_child(row)
			_body.add_child(_text("\nBuildings: " + (", ".join(_built_names()) if not town.buildings.is_empty() else "none yet. Walk to an empty plot (marked with stakes) and press E."), 14))
		"build":
			_body.add_child(_text("Workers build the first item in the queue. Half the workers build, the rest gather. Add buildings by pressing E on an empty plot.", 14))
			if town.queue.is_empty():
				_body.add_child(_text("\nThe queue is empty.", 15))
			var defs := Town.defs("buildings")
			for i in range(town.queue.size()):
				var q: Dictionary = town.queue[i]
				var b: Dictionary = defs.get(q["building"], {})
				var row := HBoxContainer.new()
				var lab := _text("%d. %s on %s   %s   %s" % [i + 1, b.get("name", q["building"]), q["plot"],
					"%d/%d" % [int(q["progress"]), int(b.get("work", 10))] if q["started"] else "not started (needs %s)" % Town.cost_text(b.get("cost", {})),
					""], 15)
				lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				row.add_child(lab)
				if i > 0 and not q["started"]:
					row.add_child(_button("Up", func(): town.queue.remove_at(i); town.queue.insert(i - 1, q); refresh()))
				if not q["started"]:
					row.add_child(_button("Remove", func(): town.queue.remove_at(i); refresh()))
				_body.add_child(row)
		"people":
			var tdefs: Dictionary = Town.data("villagers").get("traits", {})
			for v in town.villagers:
				var status := str(v["status"])
				if status == "party":
					status = "honor guard"
				elif status == "away":
					status = "on expedition"
				if int(v["injured"]) > 0:
					status += ", injured %d days" % int(v["injured"])
				var traits: Array[String] = []
				for t in v["traits"]:
					traits.append("%s (%s)" % [t, tdefs.get(t, {}).get("desc", "")])
				_body.add_child(_text("[b]%s[/b]  -  %s   morale %d   gather %d  build %d  fight %d   level %d\n   %s" % [
					v["name"], status, int(v["morale"]), int(v["skills"].get("gather", 0)), int(v["skills"].get("build", 0)),
					int(v["skills"].get("fight", 0)), int(v.get("level", 1)), ", ".join(traits)], 14, true))
		"away":
			var sites := Town.defs("sites")
			_body.add_child(_text("Send a villager to gather at a site for a few days. They don't work in camp while away, and may come back hurt.", 14))
			for e in town.expeditions:
				_body.add_child(_text("%s is at %s (%d days left)" % [e["name"], sites.get(e["site"], {}).get("name", e["site"]), int(e["days"])], 15))
			var free: Array = []
			for v in town.villagers:
				if v["status"] == "camp" and int(v["injured"]) == 0:
					free.append(v)
			for sid in sites.keys():
				var s: Dictionary = sites[sid]
				var locked: bool = s.has("requires") and not main.state.check(str(s["requires"]))
				_body.add_child(_text("\n[b]%s[/b]  -  %s, %d-%d over %d days, risk %d%%   %s" % [s["name"], s["resource"],
					int(s["amount"][0]), int(s["amount"][1]), int(s["days"]), int(float(s["risk"]) * 100),
					"[color=#888888](locked: a quest opens it)[/color]" if locked else str(s.get("desc", ""))], 14, true))
				if locked:
					continue
				var row := HBoxContainer.new()
				for v in free:
					var vname := str(v["name"])
					row.add_child(_button("Send " + vname, func(): town.send_expedition(vname, sid); main.hud.toast("%s set out for %s" % [vname, s["name"]]); refresh()))
				_body.add_child(row)


func _stores_line() -> String:
	var r: Dictionary = main.town.res
	return "Food %d    Wood %d    Stone %d    Iron %d    Gold %d" % [r["food"], r["wood"], r["stone"], r["iron"], main.gold]


func _built_names() -> Array[String]:
	var out: Array[String] = []
	var defs := Town.defs("buildings")
	for p in main.town.buildings.keys():
		out.append(str(defs.get(main.town.buildings[p], {}).get("name", main.town.buildings[p])))
	return out


# ---------------------------------------------------------------- build on a plot
func _build_menu() -> void:
	var town: Town = main.town
	_title.text = "Build on this plot"
	_body.add_child(_text(_stores_line(), 15))
	_body.add_child(_text("Pick a building. It joins the council's build queue; workers start when the materials are in the stores.", 14))
	var defs := Town.defs("buildings")
	for bid in defs.keys():
		var b: Dictionary = defs[bid]
		var why: String = town.can_queue(bid, main.state)
		var row := HBoxContainer.new()
		var lab := _text("[b]%s[/b]  -  %s\n   cost %s, %d work%s" % [b["name"], b.get("desc", ""), Town.cost_text(b.get("cost", {})),
				int(b.get("work", 10)), "   [color=#aa7766](%s)[/color]" % why if why != "" else ""], 14, true)
		lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lab)
		if why == "":
			row.add_child(_button("Queue", func():
				town.add_to_queue(bid, _plot)
				main.hud.toast("%s added to the build queue" % b["name"])
				main.refresh_plots()
				close()))
		_body.add_child(row)


# ---------------------------------------------------------------- craft
func _craft() -> void:
	var town: Town = main.town
	_title.text = "Garrick's forge"
	_body.add_child(_text(_stores_line(), 15))
	var recipes := Town.defs("recipes")
	for rid in recipes.keys():
		var r: Dictionary = recipes[rid]
		var item := ItemDB.get_item(rid)
		var locked: bool = r.has("requires") and not main.state.check(str(r["requires"]))
		var ok: bool = not locked and town.can_afford(r.get("cost", {}), main.gold)
		var stat := ""
		if item.has("damage"):
			stat = "damage %d" % int(item["damage"])
		elif item.has("armor"):
			stat = "armor %d" % int(item["armor"])
		var row := HBoxContainer.new()
		var lab := _text("[b]%s[/b]  (%s)   cost %s%s" % [item.get("name", rid), stat, Town.cost_text(r.get("cost", {})),
			"   [color=#888888](locked)[/color]" if locked else ""], 15, true)
		lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lab)
		var b := _button("Craft", func():
			town.pay(r.get("cost", {}))
			main.gold -= int(r.get("cost", {}).get("gold", 0))
			main.hud.set_gold(main.gold)
			main.inventory.bag.append(rid)
			main.hud.toast("Crafted " + str(item.get("name", rid)))
			refresh())
		b.disabled = not ok
		row.add_child(b)
		_body.add_child(row)


# ---------------------------------------------------------------- report
func _report() -> void:
	var town: Town = main.town
	_title.text = "While you were away"
	for l in town.report:
		var s := str(l)
		_body.add_child(_text(("\n[b]%s[/b]" % s) if s.begins_with("Day ") else "   " + s, 15, true))
	town.report.clear()
	_body.add_child(_text("\n" + _stores_line(), 15))


# ---------------------------------------------------------------- helpers
func _button(t: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 14)
	b.pressed.connect(cb)
	return b


func _text(t: String, size: int, rich := false) -> Control:
	if rich:
		var r := RichTextLabel.new()
		r.bbcode_enabled = true
		r.fit_content = true
		r.scroll_active = false
		r.text = t
		r.custom_minimum_size = Vector2(560, 0)
		r.add_theme_font_size_override("normal_font_size", size)
		r.add_theme_font_size_override("bold_font_size", size + 1)
		return r
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(720, 0)
	l.add_theme_font_size_override("font_size", size)
	return l
