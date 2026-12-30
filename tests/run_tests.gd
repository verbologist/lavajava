extends Node
## Headless logic tests. Run: godot --headless --path . res://tests/test_runner.tscn

var failures := 0


func _ready() -> void:
	_test_heat()
	_test_rules()
	_test_burn_mask()
	_test_controller()
	_test_ponds()
	await _test_music_restart()
	print("---- %d failure(s)" % failures)
	get_tree().quit(1 if failures > 0 else 0)


func check(cond: bool, test_name: String) -> void:
	if cond:
		print("PASS  ", test_name)
	else:
		print("FAIL  ", test_name)
		failures += 1


func _test_heat() -> void:
	var h := HeatModel.new()
	check(is_equal_approx(h.value, HeatModel.START_HEAT), "heat starts at START_HEAT")
	h.add_fuel(500.0)
	check(is_equal_approx(h.value, HeatModel.MAX_HEAT), "heat is capped at MAX_HEAT")
	var big := h.size_scale()
	var fast := h.move_speed()
	h.reset()
	check(h.size_scale() < big and h.move_speed() < fast, "hotter lava is bigger and faster")
	var dry := HeatModel.new()
	var wet := HeatModel.new()
	dry.tick(1.0, false)
	wet.tick(1.0, true)
	check(wet.value < dry.value, "water cools faster than air")
	var cold := HeatModel.new()
	var rocked := false
	for i in 10:
		rocked = cold.tick(1.0, true)
	check(rocked and cold.value == 0.0, "cooling to zero turns the lava to rock")
	check(HeatModel.can_melt_ice(75.0) and not HeatModel.can_melt_ice(60.0), "ice melts only when hot enough")
	var icy := HeatModel.new()
	icy.value = 80.0
	icy.tick(1.0, false, true)
	check(is_equal_approx(icy.value, 80.0 - HeatModel.IDLE_DRAIN), "hot lava is not cooled by ice")


func _test_rules() -> void:
	check(is_equal_approx(GameRules.burned_percent(0, 100, 0, 100), 0.0), "nothing burned = 0%")
	check(is_equal_approx(GameRules.burned_percent(100, 100, 100, 100), 100.0), "everything burned = 100%")
	check(is_equal_approx(GameRules.burned_percent(50, 100, 50, 100), 50.0), "half burned = 50%")
	check(GameRules.is_win(80.0) and not GameRules.is_win(79.9), "finale eruption threshold at 80%")
	_test_levels()


func _test_levels() -> void:
	check(Levels.count() == 5, "there are 5 regions")
	var keys := ["name", "size", "seed", "palette", "props", "villages", "houses", "house_styles",
		"villagers", "shirts", "animals", "animal_count", "trucks", "helis", "heli_delay", "ice_blocks", "vineyards", "win"]
	for i in Levels.count():
		var d := Levels.get_level(i)
		var missing := []
		for k in keys:
			if not d.has(k):
				missing.append(k)
		check(missing.is_empty(), "region %d (%s) has all settings %s" % [i + 1, d.get("name", "?"), str(missing)])
	for i in Levels.count():
		var d := Levels.get_level(i)
		var lms: Array = d.get("landmarks", [])
		var unknown := lms.filter(func(k): return not Landmarks.INFO.has(k))
		check(unknown.is_empty(), "region %d landmarks all exist %s" % [i + 1, str(unknown)])
		var sights := lms.size() + (d.get("ruins", []) as Array).size()
		check(sights >= 6, "region %d has at least 6 cultural sights (%d)" % [i + 1, sights])
		var region: String = d.get("region", "")
		check(ResourceLoader.exists("res://audio/music_%s.wav" % region), "region %d has local music" % (i + 1))
		check(ResourceLoader.exists("res://audio/amb_%s.wav" % region), "region %d has ambient sounds" % (i + 1))
	var first := Levels.get_level(0)
	check(first["helis"] <= Levels.get_level(4)["helis"], "difficulty ramps up (more helicopters later)")


func _joy(button: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	return e


func _test_controller() -> void:
	InputSetup.ensure()
	InputSetup.ensure() # calling twice must not duplicate events
	check(InputMap.action_has_event("ui_accept", _joy(JOY_BUTTON_A)), "A button selects menu options")
	check(InputMap.action_has_event("ui_down", _joy(JOY_BUTTON_DPAD_DOWN)), "D-pad navigates menus")
	check(InputMap.action_has_event("hop", _joy(JOY_BUTTON_A)), "A button hops in game")
	check(InputMap.action_has_event("confirm", _joy(JOY_BUTTON_A)), "A button continues after win/lose")
	check(InputMap.action_has_event("menu", _joy(JOY_BUTTON_BACK)), "Back button opens the menu")
	var accept_a := 0
	for e in InputMap.action_get_events("ui_accept"):
		if e is InputEventJoypadButton and e.button_index == JOY_BUTTON_A:
			accept_a += 1
	check(accept_a == 1, "controller events are not duplicated")


func _test_ponds() -> void:
	var t := IslandTerrain.new()
	t.size = 180.0
	t.resolution = 180
	t.noise_seed = 7
	t.lake_count = 2
	add_child(t)
	t.generate(ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RG8)))
	var lake: Vector3 = t._lakes[0]
	check(t.is_inland_water(lake.x, lake.y), "a lake counts as a deadly pond")
	check(not t.is_inland_water(t.size * 0.49, t.size * 0.49), "the open sea is not a pond")
	check(not t.is_inland_water(0.0, 20.0), "dry land is not a pond")
	t.queue_free()


func _test_burn_mask() -> void:
	var m := BurnMask.new(64, 64.0)
	m.set_all_land()
	var first := m.paint(0.0, 0.0, 5.0)
	check(first > 0 and m.burned_cells == first, "painting burns land cells")
	var again := m.paint(0.0, 0.0, 5.0)
	check(again == 0, "re-painting the same spot burns nothing new")
	var edge := m.paint(1000.0, 1000.0, 5.0)
	check(edge == 0, "painting outside the map is ignored")


## Retrying a level right after losing/winning: the old fade-out must not silence the new track.
func _test_music_restart() -> void:
	Audio.play_music("music_menu", 0.1)
	await get_tree().create_timer(0.3).timeout
	Audio.stop_music(1.0)
	Audio.play_music("music_hawaii")
	await get_tree().create_timer(2.0).timeout
	var playing := false
	for p in Audio._music:
		if p.playing and p.volume_db > -20.0:
			playing = true
	check(playing, "music survives a quick restart after stop_music")
	Audio.stop_music(0.1)
