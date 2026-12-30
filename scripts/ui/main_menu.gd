extends Control
## Title screen with region select.


func _ready() -> void:
	InputSetup.ensure()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--level="):
			GameState.start.call_deferred(a.substr(8).to_int() - 1)
			return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Audio.play_music("music_menu")
	Audio.stop_ambient()
	_build()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--autoshot="):
			await get_tree().create_timer(1.0).timeout
			get_viewport().get_texture().get_image().save_png(a.substr(11))
			get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_F5:
		GameState.unlock_all()
		get_tree().reload_current_scene()


func _build() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var g := Gradient.new()
	g.set_color(0, Color(0.16, 0.03, 0.06))
	g.set_color(1, Color(0.85, 0.32, 0.05))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0.5, 0.0)
	gt.fill_to = Vector2(0.5, 1.0)
	var bg := TextureRect.new()
	bg.texture = gt
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	center.add_child(vb)

	var title := Hud._label(120, Color(1.0, 0.82, 0.3))
	title.text = "LAVAJAVA"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)
	var sub := Hud._label(28, Color(1.0, 0.95, 0.85))
	sub.text = "You are lava. Ooze across the Ring of Fire and burn the whole world."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 20)
	vb.add_child(spacer)

	var first: Button = null
	for i in Levels.count():
		var d := Levels.get_level(i)
		var locked := i >= GameState.unlocked
		var b := _button("%d.   %s" % [i + 1, d["name"]] + ("     (locked)" if locked else ""))
		b.disabled = locked
		if locked:
			b.focus_mode = Control.FOCUS_NONE # controller navigation skips locked regions
		b.tooltip_text = d["blurb"]
		b.pressed.connect(GameState.start.bind(i))
		vb.add_child(b)
		if first == null and not locked:
			first = b

	var quit := _button("Quit")
	quit.pressed.connect(get_tree().quit)
	vb.add_child(quit)

	var hint := Hud._label(18, Color(1, 1, 1, 0.8))
	hint.text = "Burn %d%% of a region to set off the finale eruption and unlock the next." % int(GameRules.WIN_PERCENT) + "\nController: D-pad / stick to choose, A to start.  In game: Back = menu.\n   In game: M = menu, R = restart.   (F5 here unlocks every region)"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(hint)
	if first:
		first.grab_focus.call_deferred()


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(620, 58)
	b.focus_entered.connect(Audio.sfx.bind("ui_move", -10.0, 1.0, 0.0))
	b.pressed.connect(Audio.sfx.bind("ui_click", -4.0, 1.0, 0.0))
	b.add_theme_font_size_override("font_size", 28)
	b.add_theme_color_override("font_color", Color(1, 0.95, 0.85))
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.35))
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(16)
		sb.content_margin_left = 24
		match st:
			"normal":
				sb.bg_color = Color(0.25, 0.05, 0.03, 0.75)
			"hover", "focus":
				sb.bg_color = Color(0.9, 0.35, 0.05, 0.9)
				sb.border_color = Color(1, 0.9, 0.5)
				sb.set_border_width_all(3)
			"pressed":
				sb.bg_color = Color(1.0, 0.55, 0.1)
			"disabled":
				sb.bg_color = Color(0.1, 0.05, 0.05, 0.5)
		b.add_theme_stylebox_override(st, sb)
	return b
