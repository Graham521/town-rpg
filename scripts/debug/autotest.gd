extends Node
## Scripted checks and screenshots for building the game without a person at the keyboard.
## Only runs when the game is started with user args, for example:
##   godot --rendering-driver opengl3 -- --autotest=talk --shots=/tmp/shots
## Normal play never creates this node.

var main: Node
var scenario := ""
var shots_dir := "/tmp"
var _log: Array[String] = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--autotest="):
			scenario = a.substr(11)
		elif a.begins_with("--shots="):
			shots_dir = a.substr(8)
	DirAccess.make_dir_recursive_absolute(shots_dir)
	_run.call_deferred()


func _run() -> void:
	await _frames(30)
	match scenario:
		"play":
			await _shot("play_start")
			main.menu.show_title()
			await _shot("play_title")
			main.menu.hide_menu()
			main.menu.show_pause()
			await _shot("play_pause")
			main.menu.hide_menu()
		"talk":
			await _talk_test()
		"editor":
			await _editor_test()
		"travel":
			await _travel_test()
		"combat":
			await _combat_test()
		"town":
			await _town_test()
		"act1":
			await _act1_test()
	_check(true, "finished " + scenario)
	var f := FileAccess.open(shots_dir + "/result_%s.txt" % scenario, FileAccess.WRITE)
	f.store_string("\n".join(_log))
	f.close()
	get_tree().quit()


func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(20)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [shots_dir, name])


func _check(ok: bool, what: String) -> void:
	_log.append(("PASS " if ok else "FAIL ") + what)
	print(("PASS " if ok else "FAIL ") + what)


func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	Input.parse_input_event(e)
	await _frames(2)
	var u := e.duplicate()
	u.pressed = false
	Input.parse_input_event(u)
	await _frames(4)


func _teleport(c: Vector2i) -> void:
	var p: Player = main.player
	p.position = main.map.cell_center(c)
	p.cell = c
	p.lift = main.map.level_at(c) * MapData.LEVEL_PX
	main._on_player_cell(c)
	main.cam.snap_to_target()
	await _frames(5)


func _talk_test() -> void:
	await _teleport(Vector2i(22, 10))   # just south of Brom
	await _shot("talk_0_near_brom")
	_check(main._interact_target != null and main._interact_target is Npc, "Brom is in reach")
	await _key(KEY_E)
	_check(main.runner.is_open(), "dialogue opened")
	await _shot("talk_1_first_line")
	await _key(KEY_E)
	await _key(KEY_E)
	await _shot("talk_2_choices")
	await _key(KEY_1)    # What do you need from me?
	await _key(KEY_E)
	await _key(KEY_E)
	await _key(KEY_E)
	_check(main.state.is_quest_active("ridge_chest"), "quest ridge_chest started")
	_check(not main.runner.is_open(), "dialogue closed")
	_check(main.state.has_flag("talked_brom"), "talked_brom flag set")
	await _shot("talk_3_quest_started")
	await _key(KEY_Q)
	await _shot("talk_4_quest_log")
	await _key(KEY_Q)
	# open the chest
	await _teleport(Vector2i(29, 31))
	_check(main._interact_target is LootChest, "chest in reach")
	var gold_before: int = main.gold
	await _key(KEY_E)
	_check(main.state.has_flag("ridge_chest_opened"), "chest flag set")
	_check(main.gold == gold_before + 25, "chest gold added")
	await _shot("talk_5_chest")
	await _key(KEY_E)
	await _key(KEY_E)
	# back to Brom
	await _teleport(Vector2i(22, 10))
	await _key(KEY_E)
	await _key(KEY_E)
	await _key(KEY_E)
	await _shot("talk_6_brom_after")
	await _key(KEY_4)    # Goodbye
	_check(main.state.is_quest_done("ridge_chest"), "quest ridge_chest done")
	_check(main.gold == gold_before + 35, "quest reward paid")
	# Mara's quest through Garrick
	await _teleport(Vector2i(19, 13))
	await _key(KEY_E)
	await _key(KEY_E)
	await _key(KEY_E)
	await _key(KEY_1)    # Can I help?
	await _key(KEY_E)
	await _key(KEY_1)    # Sure.
	await _key(KEY_E)
	_check(main.state.is_quest_active("mara_stores"), "quest mara_stores started")
	await _teleport(Vector2i(28, 13))
	await _key(KEY_E)
	await _key(KEY_E)
	await _key(KEY_E)
	_check(main.state.has_flag("asked_garrick_iron"), "asked Garrick")
	await _teleport(Vector2i(19, 13))
	await _key(KEY_E)
	await _key(KEY_E)
	await _key(KEY_E)
	_check(main.state.is_quest_done("mara_stores"), "quest mara_stores done")
	await _shot("talk_7_end")


func _editor_test() -> void:
	var ed: MapEditor = main.editor
	await _key(KEY_F1)
	_check(ed.active, "editor open")
	main.cam.free_target = main.map.cell_center(Vector2i(24, 12))
	await _shot("editor_0_open")
	# paint a dirt patch and raise a hill
	ed._set_tool("Ground")
	ed._ground_list.select(1)
	ed._brush.select(2)
	ed._hover = Vector2i(16, 4)
	ed._begin_stroke(MOUSE_BUTTON_LEFT)
	ed._end_stroke()
	_check(main.map.kind_at(Vector2i(16, 4)) == "d", "painted dirt")
	ed._set_tool("Height")
	ed._hover = Vector2i(31, 4)
	ed._begin_stroke(MOUSE_BUTTON_LEFT)
	ed._end_stroke()
	_check(main.map.level_at(Vector2i(31, 4)) == 1, "raised height")
	ed._set_tool("Villager")
	ed._villager_name.text = "Tomas"
	ed._villager_list.select(ed._char_paths.find("res://art/characters/whole/farmer.png"))
	ed._hover = Vector2i(28, 9)
	ed._begin_stroke(MOUSE_BUTTON_LEFT)
	ed._end_stroke()
	_check(main.zone.thing_at(Vector2i(28, 9)) >= 0, "placed villager")
	ed._set_tool("Object")
	ed._object_list.select(ed._object_paths.find("res://art/placeholder/buildings/small_house.png"))
	ed._hover = Vector2i(17, 17)
	await _frames(3)
	await _shot("editor_1_edits")
	ed.undo()
	_check(main.zone.thing_at(Vector2i(28, 9)) < 0, "undo removed villager")
	ed.undo()
	ed.undo()
	_check(main.map.kind_at(Vector2i(16, 4)) != "d", "undo restored ground")
	await _key(KEY_F1)
	_check(not ed.active, "editor closed")


func _travel_test() -> void:
	var ed: MapEditor = main.editor
	await _key(KEY_F1)
	ed._new_name.text = "Autotest Field"
	ed._new_w.value = 20
	ed._new_h.value = 16
	ed._create_zone()
	_check(main.zone.id == "autotest_field", "new zone made")
	ed._refresh_exit_targets()
	ed._set_tool("Exit")
	for i in range(ed._exit_pick.item_count):
		if ed._exit_pick.get_item_text(i) == "home_camp":
			ed._exit_pick.select(i)
	ed._hover = Vector2i(10, 1)
	ed._begin_stroke(MOUSE_BUTTON_LEFT)
	ed.save()
	await _shot("travel_0_new_zone")
	ed._on_zone_picked(_index_of(ed._zone_pick, "home_camp"))
	_check(main.zone.id == "home_camp", "back in home camp")
	ed._refresh_exit_targets()
	ed._set_tool("Exit")
	ed._exit_pick.select(_index_of(ed._exit_pick, "autotest_field"))
	ed._hover = Vector2i(24, 2)
	ed._begin_stroke(MOUSE_BUTTON_LEFT)
	await _key(KEY_F1)
	await _teleport(Vector2i(24, 3))
	await _teleport(Vector2i(24, 2))
	await _frames(10)
	_check(main.zone.id == "autotest_field", "walked through exit to new zone")
	_check(main.player.cell == Vector2i(10, 2), "arrived next to the exit back (got %s)" % str(main.player.cell))
	await _teleport(Vector2i(10, 4))
	await _shot("travel_1_arrived")
	await _teleport(Vector2i(10, 1))
	await _frames(10)
	_check(main.zone.id == "home_camp", "walked back to home camp")
	_check(main.zone.thing_at(main.player.cell) < 0 and absi(main.player.cell.y - 2) <= 1, "arrived next to camp exit (got %s)" % str(main.player.cell))
	await _shot("travel_2_back")


func _index_of(ob: OptionButton, text: String) -> int:
	for i in range(ob.item_count):
		if ob.get_item_text(i) == text:
			return i
	return -1


func _wait_battle(max_s: float) -> bool:
	var t := 0.0
	while main.in_battle() and t < max_s:
		await get_tree().create_timer(0.5).timeout
		t += 0.5
	await _frames(10)
	return not main.in_battle()


func _close_windows() -> void:
	for i in range(3):
		if main.town_window.visible:
			main.town_window.close()
			await _frames(5)
		if main.runner.is_open():
			await _key(KEY_E)


func _combat_test() -> void:
	main.player.doll.equip("main_hand", "arming_sword")
	main.player.doll.equip("chest", "mail_shirt")
	main.state.run("recruit Mara")
	main._on_dialogue_finished()
	_check(main.followers.size() == 1, "Mara follows you")
	await _teleport(Vector2i(24, 40))
	await _shot("combat_0_follower")
	main.auto_battles = false
	await _teleport(Vector2i(16, 44))
	await _frames(10)
	_check(main.in_battle(), "walking near the brigands starts a battle")
	await _shot("combat_1_start")
	# play the first of your turns by hand if it's yours
	var b: Battle = main.battle
	if b.current != null and b.current.controlled:
		var targets := b.targets_from(b.current, b.current.cell)
		_check(true, "your turn: %d targets in reach, %d cells to move" % [targets.size(), b._reach.size()])
		await _shot("combat_2_your_turn")
		b.auto_player = true
		b.end_turn()
	else:
		b.auto_player = true
	main.auto_battles = true
	var done := await _wait_battle(120.0)
	_check(done, "battle ended")
	_check(main.state.has_flag("defeated_brigand_camp"), "brigand camp defeated (xp %d, level %d)" % [main.state.xp, main.state.level])
	await _close_windows()
	await _shot("combat_3_after")


func _town_test() -> void:
	main.auto_battles = true
	var town: Town = main.town
	town.res = {"food": 40, "wood": 60, "stone": 40, "iron": 10}
	town.add_to_queue("farm", "plot_west_1")
	town.add_to_queue("forge", "plot_east_1")
	main.refresh_plots()
	await _teleport(Vector2i(10, 11))
	await _shot("town_0_plots")
	main.town_window.open("build", "plot_west_2")
	await _shot("town_1_build_menu")
	main.town_window.close()
	main.town_window._tab = "town"
	main.town_window.open("council")
	await _shot("town_2_council")
	main.town_window._tab = "people"
	main.town_window.refresh()
	await _shot("town_3_villagers")
	main.town_window.close()
	town.send_expedition("Mara", "birch_woods")
	town.next_raid = 99
	for i in range(6):
		main.sleep()
		await _frames(5)
		if i == 0:
			await _shot("town_4_report")
		await _close_windows()
	_check(town.has_building("farm"), "farm built")
	_check(town.has_building("forge"), "forge built")
	_check(main.state.has_flag("built_forge"), "built_forge flag")
	_check(town.villager("Mara")["status"] == "camp", "Mara back from expedition")
	await _teleport(Vector2i(10, 12))
	await _shot("town_5_built")
	main.town_window.open("craft")
	await _shot("town_6_forge")
	var bag_before: int = main.inventory.bag.size()
	var b: Button = null
	for row in main.town_window._body.get_children():
		if row is HBoxContainer:
			for c in row.get_children():
				if c is Button and not c.disabled:
					b = c
					break
		if b:
			break
	if b:
		b.pressed.emit()
	_check(main.inventory.bag.size() == bag_before + 1, "crafted an item")
	main.town_window.close()
	# a raid
	town.next_raid = town.day + 1
	main.sleep()
	await _frames(5)
	await _close_windows()
	await _frames(10)
	_check(main.in_battle(), "raid battle started")
	await _shot("town_7_raid")
	var done := await _wait_battle(150.0)
	_check(done, "raid over")
	await _close_windows()
	# save and load
	main.gold = 123
	main.save_game()
	main.gold = 5
	main.continue_game()
	await _frames(10)
	_check(main.gold == 123, "save and load keep gold")
	_check(main.town.has_building("forge"), "save and load keep buildings")


func _act1_test() -> void:
	main.auto_battles = true
	main.state.level = 4
	main.player_hp = main.max_hp()
	main.player.doll.equip("main_hand", "arming_sword")
	main.player.doll.equip("chest", "mail_shirt")
	main.player.doll.equip("off_hand", "round_shield")
	main.state.run("quest start darkwood")
	main.enter_zone("darkwood_deep", null)
	await _frames(10)
	_check(main.state.has_flag("visited_darkwood_deep"), "entered the Darkwood")
	await _shot("act1_0_darkwood")
	main.cam.toggle_overview()
	main.map.reveal_all()
	main._update_hidden()
	await _frames(30)
	await _shot("act1_1_darkwood_map")
	main.cam.toggle_overview()
	main.enter_zone("old_crypt", null)
	await _frames(10)
	await _shot("act1_2_crypt")
	main.map.reveal_all()
	main._update_hidden()
	main.cam.toggle_overview()
	await _frames(30)
	await _shot("act1_3_crypt_map")
	main.cam.toggle_overview()
	main.player_hp = main.max_hp()
	await _teleport(Vector2i(14, 7))
	main.start_battle("crypt_guardian")
	await _frames(5)
	await _shot("act1_4_guardian")
	var done := await _wait_battle(300.0)
	_check(done, "guardian battle over")
	_check(main.state.has_flag("defeated_crypt_guardian"), "crypt guardian defeated")
	await _close_windows()
	# the Black Banner
	main.enter_zone("home_camp", null)
	main.player_hp = main.max_hp()
	main.state.run("quest start black_banner")
	main.sleep()
	await _frames(5)
	await _close_windows()
	await _frames(10)
	_check(main.in_battle(), "Black Banner raid started")
	await _shot("act1_5_black_banner")
	done = await _wait_battle(300.0)
	_check(done, "Black Banner battle over")
	await _frames(20)
	await _shot("act1_6_end")
	_check(main.state.has_flag("act1_complete"), "act 1 complete")
