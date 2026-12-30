class_name Hud
extends CanvasLayer
## On-screen heat meter, island-burned meter, lives and big messages.

var _heat_bar: ProgressBar
var _heat_fill: StyleBoxFlat
var _heat_label: Label
var _burn_bar: ProgressBar
var _burn_label: Label
var _lives_label: Label
var _message: Label
var _msg_time := 0.0
var _toast: Label
var _toast_time := 0.0
var _sights: Label


func setup(level_name: String, index: int = 0, total: int = 1) -> void:
	var title := _label(30, Color(1.0, 0.88, 0.55))
	title.text = "LAVAJAVA  ·  %s   (%d/%d)" % [level_name, index + 1, total]
	title.position = Vector2(24, 12)
	add_child(title)

	_heat_label = _label(20, Color.WHITE)
	_heat_label.text = "HEAT"
	_heat_label.position = Vector2(24, 60)
	add_child(_heat_label)
	var hb := _bar(Color(1.0, 0.5, 0.1))
	_heat_bar = hb[0]
	_heat_fill = hb[1]
	_heat_bar.position = Vector2(24, 88)
	_heat_bar.size = Vector2(330, 26)
	add_child(_heat_bar)

	_lives_label = _label(22, Color(1.0, 0.75, 0.5))
	_lives_label.position = Vector2(24, 122)
	add_child(_lives_label)

	_burn_label = _label(26, Color(1.0, 0.6, 0.3))
	_burn_label.anchor_left = 1.0
	_burn_label.anchor_right = 1.0
	_burn_label.offset_left = -420
	_burn_label.offset_right = -24
	_burn_label.offset_top = 14
	_burn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_burn_label)
	var bb := _bar(Color(0.95, 0.25, 0.05))
	_burn_bar = bb[0]
	_burn_bar.anchor_left = 1.0
	_burn_bar.anchor_right = 1.0
	_burn_bar.offset_left = -354
	_burn_bar.offset_right = -24
	_burn_bar.offset_top = 56
	_burn_bar.offset_bottom = 82
	add_child(_burn_bar)

	_message = _label(56, Color(1.0, 0.92, 0.6))
	_message.anchor_right = 1.0
	_message.anchor_bottom = 1.0
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.offset_left = 120
	_message.offset_right = -120
	_message.visible = false
	add_child(_message)

	_toast = _label(28, Color(1.0, 0.95, 0.8))
	_toast.anchor_right = 1.0
	_toast.offset_top = 150
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.visible = false
	add_child(_toast)

	var hint := _label(16, Color(1, 1, 1, 0.85))
	hint.text = "Left thumb: ooze    Right thumb: look    HOP: hop    ☰: menu    Tap: continue" if TouchControls.active else "WASD / left stick: ooze    Mouse / right stick: camera    Space / A: hop    Click: capture mouse    Esc: release    R: restart    M / Back: menu"
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_left = 24
	hint.offset_top = -40
	add_child(hint)


func set_sights(found: int, total: int) -> void:
	if _sights == null:
		_sights = _label(22, Color(0.75, 0.95, 1.0))
		_sights.position = Vector2(24, 152)
		add_child(_sights)
	_sights.visible = total > 0
	_sights.text = "SIGHTS  %d / %d" % [found, total]


## Small notification under the HUD (trucks, helicopters, etc.).
func toast(text: String, duration: float = 3.0) -> void:
	if _toast.visible and _toast.text == text:
		_toast_time = duration
		return
	Audio.sfx("ping", -12.0, 1.0, 0.0, 0.3)
	_toast.text = text
	_toast.visible = true
	_toast_time = duration


func _process(delta: float) -> void:
	if _toast_time > 0.0:
		_toast_time -= delta
		if _toast_time <= 0.0:
			_toast.visible = false
	if _msg_time > 0.0:
		_msg_time -= delta
		if _msg_time <= 0.0:
			_message.visible = false


func set_heat(ratio: float, cooling: bool) -> void:
	_heat_bar.value = ratio * 100.0
	var c: Color
	if ratio < 0.5:
		c = Color(0.35, 0.65, 1.0).lerp(Color(1.0, 0.45, 0.05), ratio * 2.0)
	else:
		c = Color(1.0, 0.45, 0.05).lerp(Color(1.0, 0.95, 0.55), (ratio - 0.5) * 2.0)
	_heat_fill.bg_color = c
	_heat_label.text = "LAVA  %s°C" % _thousands(HeatModel.celsius(ratio * HeatModel.MAX_HEAT)) + ("   — SIZZLING! YOU'RE COOLING!" if cooling else "")


static func _thousands(n: int) -> String:
	var s := str(n)
	return s.substr(0, s.length() - 3) + "," + s.substr(s.length() - 3) if s.length() > 3 else s


func set_burned(percent: float) -> void:
	_burn_bar.value = percent
	_burn_label.text = "BURNED  %d%%  /  %d%%" % [int(percent), int(GameRules.WIN_PERCENT)]


func set_lives(n: int) -> void:
	_lives_label.text = "LIVES  " + "● ".repeat(maxi(n, 0))


## Shows a big centered message. duration <= 0 keeps it until hidden.
func show_message(text: String, duration: float = 0.0) -> void:
	_message.text = text
	_message.visible = true
	_msg_time = duration


func hide_message() -> void:
	_message.visible = false
	_msg_time = 0.0


## A five-point star polygon (the default font has no star glyph).
static func make_star(radius: float, color: Color) -> Polygon2D:
	var pts := PackedVector2Array()
	for k in 10:
		var r := radius if k % 2 == 0 else radius * 0.45
		var a := -PI * 0.5 + k * PI / 5.0
		pts.append(Vector2(cos(a), sin(a)) * r)
	var p := Polygon2D.new()
	p.polygon = pts
	p.color = color
	return p


## The brew rating card: title, 1-3 stars, and what earned them.
func show_rating(title: String, stars: int, checks: Array, footer: String) -> void:
	hide_message()
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.2, 0.11, 0.06, 0.92)
	sb.set_corner_radius_all(28)
	sb.border_color = Color(1.0, 0.75, 0.35)
	sb.set_border_width_all(4)
	sb.content_margin_left = 48
	sb.content_margin_right = 48
	sb.content_margin_top = 30
	sb.content_margin_bottom = 30
	panel.add_theme_stylebox_override("panel", sb)
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)
	var t := _label(52, Color(1.0, 0.88, 0.55))
	t.text = title
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	var star_row := Control.new()
	star_row.custom_minimum_size = Vector2(360, 110)
	vb.add_child(star_row)
	for i in 3:
		var st := make_star(46.0, Color(1.0, 0.8, 0.2) if i < stars else Color(1, 1, 1, 0.18))
		st.position = Vector2(60 + i * 120, 55)
		star_row.add_child(st)
		if i < stars:
			st.scale = Vector2.ZERO
			var tw := create_tween()
			tw.tween_interval(0.35 + i * 0.35)
			tw.tween_property(st, "scale", Vector2.ONE * 1.25, 0.18).set_trans(Tween.TRANS_BACK)
			tw.tween_property(st, "scale", Vector2.ONE, 0.12)
			tw.tween_callback(Audio.sfx.bind("ui_click", -2.0, 1.0 + i * 0.15, 0.0))
	for c in checks:
		var l := _label(26, Color(0.75, 1.0, 0.6) if c[1] else Color(1, 1, 1, 0.45))
		l.text = ("+  " if c[1] else "-  ") + str(c[0])
		vb.add_child(l)
	var f := _label(24, Color(1.0, 0.95, 0.85))
	f.text = footer
	f.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(f)


func set_hud_visible(v: bool) -> void:
	for c in get_children():
		if c is CanvasItem:
			c.visible = v and c != _message and c != _toast or (c == _message and v and _msg_time > 0.0)


static func _label(font_size: int, color: Color) -> Label:
	var l := Label.new()
	var s := LabelSettings.new()
	s.font_size = font_size
	s.font_color = color
	s.outline_size = maxi(4, int(font_size / 5.0))
	s.outline_color = Color(0.12, 0.03, 0.0, 0.95)
	s.shadow_size = 4
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_offset = Vector2(2, 3)
	l.label_settings = s
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func _bar(fill: Color) -> Array:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.min_value = 0
	b.max_value = 100
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.45)
	bg.set_corner_radius_all(12)
	bg.border_color = Color(1, 1, 1, 0.6)
	bg.set_border_width_all(2)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill
	fg.set_corner_radius_all(12)
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fg)
	return [b, fg]
