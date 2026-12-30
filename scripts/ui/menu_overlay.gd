class_name MenuOverlay
extends Control
## Modal panels over the café menu: Settings and Credits.
## Keyboard/controller: Up/Down move focus, Left/Right change a slider, A/Enter toggles,
## B/Esc closes.

const CC_BY := "https://creativecommons.org/licenses/by/4.0/"

var _first: Control


static func settings() -> MenuOverlay:
	var o := MenuOverlay.new()
	var vb := o._frame("Settings", Vector2(640, 0))
	o._slider(vb, "Music volume", "music", 0.0, 1.5)
	o._slider(vb, "Sound effects volume", "sfx", 0.0, 1.5)
	o._slider(vb, "Mouse sensitivity", "mouse", 0.25, 2.5)
	o._toggle(vb, "Invert camera up/down", "invert_y")
	o._toggle(vb, "Fullscreen", "fullscreen")
	o._close_button(vb)
	return o


static func credits() -> MenuOverlay:
	var o := MenuOverlay.new()
	var vb := o._frame("Credits", Vector2(900, 0))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(840, 430)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.focus_mode = Control.FOCUS_ALL   # stick/arrows scroll it
	vb.add_child(scroll)
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.fit_content = true
	text.custom_minimum_size = Vector2(820, 0)
	text.add_theme_font_size_override("normal_font_size", 20)
	text.add_theme_font_size_override("bold_font_size", 24)
	text.add_theme_color_override("default_color", Color(1.0, 0.95, 0.85))
	text.meta_clicked.connect(func(meta): OS.shell_open(str(meta)))
	text.text = credits_text()
	scroll.add_child(text)
	o._first = scroll
	scroll.gui_input.connect(func(e: InputEvent):
		var step := 0
		if e.is_action_pressed("ui_down", true):
			step = 60
		elif e.is_action_pressed("ui_up", true):
			step = -60
		if step != 0:
			scroll.scroll_vertical += step
			scroll.accept_event())
	o._close_button(vb)
	return o


## Everything that must be credited, plus the engine's licence notices.
static func credits_text() -> String:
	var t := PackedStringArray()
	t.append("[center][b][color=#ff7a1a]Lava[/color][color=#f6ecd6]Java[/color][/b]\nBurn the island. Brew the coffee.[/center]\n")
	t.append("[b]Music[/b]")
	t.append("Original LavaJava arrangements of public-domain melodies:")
	t.append("  • Funiculì, Funiculà - Luigi Denza (1880)")
	t.append("  • Sōran Bushi - Japanese folk song")
	t.append("  • Á Sprengisandi - Sigvaldi Kaldalóns")
	t.append("  • Aloha ʻOe - Queen Liliʻuokalani (1884)")
	t.append("  • Rasa Sayang - folk song of Maluku. Melody transcribed and arranged from the")
	t.append("    \"Rasa Sayang(e) Tune\" sheet by Stefan Adams (IMSLP), licensed under")
	t.append("    [url=%s]Creative Commons Attribution 4.0 (CC BY 4.0)[/url]." % CC_BY)
	t.append("Instruments: GeneralUser GS SoundFont by S. Christian Collins.")
	t.append("Rendered with FluidSynth.\n")
	t.append("[b]Sound effects[/b]")
	t.append("Kenney audio packs (Impact, Interface, RPG and Casino sounds) - [url=https://kenney.nl]kenney.nl[/url], CC0.")
	t.append("Additional sounds synthesised for LavaJava.\n")
	t.append("[b]Engine[/b]")
	t.append("Made with the [url=https://godotengine.org]Godot Engine[/url].\n")
	t.append("[b]Godot Engine licence[/b]")
	t.append("[font_size=15]" + Engine.get_license_text().strip_edges() + "[/font_size]\n")
	t.append("[b]Third-party components in the Godot Engine[/b]")
	var seen := {}
	var lines := PackedStringArray()
	for info in Engine.get_copyright_info():
		var lic := PackedStringArray()
		for part in info["parts"]:
			lic.append(str(part["license"]))
			seen[str(part["license"])] = true
		lines.append("  • %s (%s)" % [info["name"], ", ".join(lic)])
	t.append("[font_size=15]" + "\n".join(lines) + "[/font_size]\n")
	t.append("[b]Licence texts[/b]")
	var lic_info := Engine.get_license_info()
	for name in seen.keys():
		if lic_info.has(name):
			t.append("[font_size=15][b]%s[/b]\n%s[/font_size]\n" % [name, str(lic_info[name]).strip_edges()])
	return "\n".join(t)


# ---------------------------------------------------------------- building blocks

func _frame(title: String, size: Vector2) -> VBoxContainer:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.03, 0.02, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.1, 0.12, 0.97)
	sb.set_corner_radius_all(22)
	sb.border_color = Color(0.86, 0.66, 0.3)
	sb.set_border_width_all(3)
	for side in ["left", "right", "top", "bottom"]:
		sb.set("content_margin_" + side, 32)
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = size
	center.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	panel.add_child(vb)
	var head := Hud._label(40, Color(1.0, 0.75, 0.35))
	head.text = title
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(head)
	return vb


func _row(vb: VBoxContainer, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	vb.add_child(row)
	var l := Hud._label(24, Color(1.0, 0.95, 0.85))
	l.text = text
	l.custom_minimum_size = Vector2(300, 0)
	row.add_child(l)
	return row


func _slider(vb: VBoxContainer, text: String, key: String, lo: float, hi: float) -> void:
	var row := _row(vb, text)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.05
	s.value = float(GameState.settings[key])
	s.custom_minimum_size = Vector2(220, 36)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_focus_style(s)
	row.add_child(s)
	var pct := Hud._label(22, Color(1, 1, 1, 0.8))
	pct.custom_minimum_size = Vector2(70, 0)
	pct.text = "%d%%" % roundi(s.value * 100)
	row.add_child(pct)
	s.value_changed.connect(func(v):
		pct.text = "%d%%" % roundi(v * 100)
		GameState.set_setting(key, v)
		Audio.sfx("ui_move", -10.0, 1.0, 0.05))
	if _first == null:
		_first = s


func _toggle(vb: VBoxContainer, text: String, key: String) -> void:
	var row := _row(vb, text)
	var c := Button.new()
	c.toggle_mode = true
	c.button_pressed = bool(GameState.settings[key])
	c.custom_minimum_size = Vector2(110, 40)
	c.add_theme_font_size_override("font_size", 22)
	var on_sb := StyleBoxFlat.new()
	on_sb.bg_color = Color(0.85, 0.4, 0.08)
	on_sb.set_corner_radius_all(20)
	var off_sb := StyleBoxFlat.new()
	off_sb.bg_color = Color(0.25, 0.22, 0.22)
	off_sb.set_corner_radius_all(20)
	c.add_theme_stylebox_override("normal", off_sb)
	c.add_theme_stylebox_override("hover", off_sb)
	c.add_theme_stylebox_override("pressed", on_sb)
	c.add_theme_stylebox_override("hover_pressed", on_sb)
	_focus_style(c)
	c.text = "On" if c.button_pressed else "Off"
	row.add_child(c)
	c.toggled.connect(func(on):
		c.text = "On" if on else "Off"
		GameState.set_setting(key, on)
		Audio.sfx("ui_click", -6.0, 1.0, 0.0))


func _close_button(vb: VBoxContainer) -> void:
	var b := Button.new()
	b.text = "Back"
	b.custom_minimum_size = Vector2(180, 50)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", 24)
	for st in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(14)
		sb.bg_color = {"normal": Color(0.35, 0.16, 0.06), "hover": Color(0.85, 0.4, 0.08), "pressed": Color(1.0, 0.6, 0.15), "focus": Color(0.85, 0.4, 0.08)}[st]
		b.add_theme_stylebox_override(st, sb)
	b.pressed.connect(close)
	vb.add_child(b)
	if _first == null:
		_first = b


func _focus_style(c: Control) -> void:
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = Color(1.0, 0.6, 0.15)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_expand_margin_all(4)
	c.add_theme_stylebox_override("focus", sb)


func _ready() -> void:
	if _first:
		_first.grab_focus.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("menu"):
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	Audio.sfx("ui_click", -4.0, 1.0, 0.0)
	queue_free()
