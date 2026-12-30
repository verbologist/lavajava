extends Node3D
## Title screen: a cafÃ© counter with all five regional coffee makers.
## Left/right (keys, D-pad, stick) to choose, Enter / A to brew, mouse works too.

const SPACING := 11.0

var _sel := 0
var _machines: Array[Node3D] = []
var _cam: Camera3D
var _spot: SpotLight3D
var _name: Label
var _coffee: Label
var _status: Label
var _stars: Array[Polygon2D] = []
var _t := 0.0
var _ui: CanvasLayer
var _overlay: Control


func _ready() -> void:
	InputSetup.ensure()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--level="):
			GameState.start.call_deferred(a.substr(8).to_int() - 1)
			return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Audio.play_music("music_menu")
	Audio.stop_ambient()
	_build_world()
	_build_ui()
	_sel = clampi(GameState.unlocked - 1, 0, Levels.count() - 1)
	_select(_sel, true)
	for a in OS.get_cmdline_user_args():
		if a == "--overlay=settings":
			_open_overlay(MenuOverlay.settings)
		elif a == "--overlay=credits":
			_open_overlay(MenuOverlay.credits)
		if a.begins_with("--autoshot="):
			await get_tree().create_timer(1.5).timeout
			get_viewport().get_texture().get_image().save_png(a.substr(11))
			get_tree().quit()


func _build_world() -> void:
	var we := WorldEnvironment.new()
	we.environment = Kitchen.kitchen_environment()
	add_child(we)
	Kitchen.build_room(self, Levels.count() * SPACING + 14.0)
	for i in Levels.count():
		var d := Levels.get_level(i)
		var mini := IslandTerrain.for_level(d, 64)
		var mc := CoffeeMachines.make(d.get("machine", "drip"), mini, d)
		mini.free()
		Kitchen.apply_timeline(mc.get_meta("timeline"), 0.0)
		mc.position = Vector3((i - (Levels.count() - 1) * 0.5) * SPACING, 0, 0)
		mc.scale = Vector3.ONE * 0.85
		add_child(mc)
		_machines.append(mc)
		var tag := Label3D.new()
		tag.text = "%d" % (i + 1)
		tag.font_size = 220
		tag.pixel_size = 0.01
		tag.modulate = Color(1.0, 0.85, 0.5)
		tag.outline_size = 24
		tag.position = mc.position + Vector3(0, 0.8, 5.4)
		add_child(tag)
	_spot = SpotLight3D.new()
	_spot.light_color = Color(1.0, 0.85, 0.6)
	_spot.light_energy = 6.0
	_spot.spot_range = 30.0
	_spot.spot_angle = 22.0
	_spot.shadow_enabled = true
	add_child(_spot)
	_cam = Camera3D.new()
	_cam.fov = 50.0
	_cam.attributes = Kitchen.photo_attributes()
	add_child(_cam)
	_cam.current = true


func _build_ui() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	# the LavaJava wordmark on a charcoal sign, like the logo artwork
	var sign := PanelContainer.new()
	var sign_sb := StyleBoxFlat.new()
	sign_sb.bg_color = Color(0.1, 0.1, 0.12, 0.92)
	sign_sb.set_corner_radius_all(18)
	sign_sb.border_color = Color(0.86, 0.66, 0.3)
	sign_sb.set_border_width_all(3)
	sign_sb.content_margin_left = 28
	sign_sb.content_margin_right = 28
	sign_sb.content_margin_top = 10
	sign_sb.content_margin_bottom = 10
	sign.add_theme_stylebox_override("panel", sign_sb)
	sign.anchor_left = 0.5
	sign.anchor_right = 0.5
	sign.offset_left = -230
	sign.offset_right = 230
	sign.offset_top = 14
	var title := TextureRect.new()
	title.texture = load("res://assets/brand/lavajava_logo.png")
	title.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	title.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	title.custom_minimum_size = Vector2(404, 111)
	sign.add_child(title)
	ui.add_child(sign)
	var sub := Hud._label(26, Color(1.0, 0.95, 0.85))
	sub.text = "Every island is inside a coffee maker. Erupt the volcano to brew the coffee!"
	sub.anchor_right = 1.0
	sub.offset_top = 150
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.add_child(sub)

	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.18, 0.09, 0.05, 0.85)
	sb.set_corner_radius_all(24)
	sb.border_color = Color(1.0, 0.75, 0.35, 0.8)
	sb.set_border_width_all(3)
	sb.content_margin_left = 40
	sb.content_margin_right = 40
	sb.content_margin_top = 18
	sb.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", sb)
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_bottom = -34
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN   # grows upward to fit, above the hint line
	ui.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(row)
	row.add_child(_arrow_button("<", -1))
	_name = Hud._label(40, Color(1.0, 0.9, 0.6))
	_name.custom_minimum_size = Vector2(560, 0)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(_name)
	row.add_child(_arrow_button(">", 1))
	_coffee = Hud._label(28, Color(1.0, 0.95, 0.85))
	_coffee.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_coffee)
	var stars := Control.new()
	stars.custom_minimum_size = Vector2(0, 50)
	vb.add_child(stars)
	for i in 3:
		var st := Hud.make_star(20.0, Color(1, 1, 1, 0.2))
		stars.add_child(st)
		_stars.append(st)
	stars.resized.connect(func():
		for i in 3:
			_stars[i].position = Vector2(stars.size.x * 0.5 + (i - 1) * 52, 25))
	_status = Hud._label(22, Color(1, 1, 1, 0.85))
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_status)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 16)
	vb.add_child(buttons)
	var brew := _button("Brew!")
	brew.pressed.connect(_play)
	buttons.add_child(brew)
	for spec in [["Settings", MenuOverlay.settings], ["Credits", MenuOverlay.credits]]:
		var ob := _button(spec[0])
		ob.custom_minimum_size.x = 150
		var maker: Callable = spec[1]
		ob.pressed.connect(func(): _open_overlay(maker))
		buttons.add_child(ob)
	_ui = ui
	var quit := _button("Quit")
	quit.pressed.connect(get_tree().quit)
	buttons.add_child(quit)
	var hint := Hud._label(16, Color(1, 1, 1, 0.7))
	hint.text = "Tap  <  >  to choose a coffee, then Brew!" if TouchControls.active else "Left / Right or D-pad to choose  -  Enter or A to brew  -  S settings  -  C credits  -  F5 unlocks every coffee"
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.anchor_right = 1.0
	hint.offset_top = -26
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.add_child(hint)


func _arrow_button(text: String, dir: int) -> Button:
	var b := _button(text)
	b.custom_minimum_size = Vector2(70, 60)
	b.pressed.connect(func(): _select(_sel + dir))
	return b


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE  # keyboard/controller handled below
	b.custom_minimum_size = Vector2(180, 52)
	b.add_theme_font_size_override("font_size", 26)
	for st in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(14)
		sb.bg_color = {"normal": Color(0.35, 0.16, 0.06), "hover": Color(0.85, 0.4, 0.08), "pressed": Color(1.0, 0.6, 0.15)}[st]
		b.add_theme_stylebox_override(st, sb)
	b.pressed.connect(Audio.sfx.bind("ui_click", -4.0, 1.0, 0.0))
	return b


func _select(i: int, instant: bool = false) -> void:
	var prev := _sel
	_sel = wrapi(i, 0, Levels.count())
	if _sel != prev or instant:
		if not instant:
			Audio.sfx("ui_move", -6.0, 1.0, 0.0)
	var d := Levels.get_level(_sel)
	var locked := _sel >= GameState.unlocked
	_name.text = "%d.  %s" % [_sel + 1, d["name"]]
	_coffee.text = d.get("coffee", "") + ("" if not locked else "   (locked)")
	var best := int(GameState.best_stars.get(_sel, 0))
	for k in 3:
		_stars[k].color = Color(1.0, 0.8, 0.2) if k < best else Color(1, 1, 1, 0.18)
	_status.text = "Burn the island to brew it!" if not locked else "Brew the previous coffee to unlock this one."
	for k in _machines.size():
		_machines[k].visible = true
		for mi in _machines[k].find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).transparency = 0.0 if k < GameState.unlocked else 0.55


func _play() -> void:
	if _sel < GameState.unlocked:
		GameState.start(_sel)
	else:
		Audio.sfx("bonk", -6.0, 1.0, 0.0)


func _process(delta: float) -> void:
	_t += delta
	var m := _machines[_sel]
	var target := m.position + Vector3(0, 6.5, 27.0)
	_cam.position = _cam.position.lerp(target, 1.0 - exp(-4.0 * delta)) if _cam.position != Vector3.ZERO else target
	_cam.look_at(m.position + Vector3(0, 3.6, 0), Vector3.UP)
	_spot.position = m.position + Vector3(0, 16, 6)
	_spot.look_at(m.position + Vector3(0, 3, 0), Vector3.UP)
	for k in _machines.size():
		var lift := 0.35 + sin(_t * 2.5) * 0.25 if k == _sel else 0.0
		_machines[k].position.y = lerpf(_machines[k].position.y, lift, 1.0 - exp(-8.0 * delta))


func _open_overlay(maker: Callable) -> void:
	if is_instance_valid(_overlay):
		return
	_overlay = maker.call()
	_ui.add_child(_overlay)


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_overlay):
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_S, KEY_C]:
		_open_overlay(MenuOverlay.settings if event.keycode == KEY_S else MenuOverlay.credits)
		return
	if event.is_action_pressed("ui_left") or event.is_action_pressed("move_left"):
		_select(_sel - 1)
	elif event.is_action_pressed("ui_right") or event.is_action_pressed("move_right"):
		_select(_sel + 1)
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("confirm"):
		Audio.sfx("ui_click", -4.0, 1.0, 0.0)
		_play()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_F5:
		GameState.unlock_all()
		_select(_sel, true)
