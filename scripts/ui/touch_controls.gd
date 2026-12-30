class_name TouchControls
extends CanvasLayer
## On-screen controls for phones and tablets.
##   left half of the screen: a floating joystick appears under your thumb (ooze)
##   right half: drag to look around
##   buttons: hop (bottom right) and menu (top right)
##   a quick tap anywhere else = confirm (skip the intro, continue after a win/loss)

static var active := false   # true on touchscreens (or with --touch for testing)

const STICK_RADIUS := 110.0
const LOOK_SENS := 0.006
const TAP_TIME := 0.25
const TAP_MOVE := 24.0

var camera: OrbitCamera

var _stick_id := -1
var _stick_origin := Vector2.ZERO
var _look_id := -1
var _look_last := Vector2.ZERO
var _taps := {}   # touch index -> [start time, start position]
var _base: Control
var _knob: Control
var _hop: Control
var _menu: Control


static func wanted() -> bool:
	return DisplayServer.is_touchscreen_available() or "--touch" in OS.get_cmdline_user_args()


func _ready() -> void:
	layer = 50
	_base = _circle(STICK_RADIUS, Color(1, 1, 1, 0.14), Color(1, 1, 1, 0.35))
	_knob = _circle(48.0, Color(1.0, 0.55, 0.15, 0.6), Color(1, 0.85, 0.6, 0.8))
	_base.visible = false
	_knob.visible = false
	_hop = _button("HOP", 78.0)
	_menu = _button("☰", 40.0)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _layout() -> void:
	var s := get_viewport().get_visible_rect().size
	_hop.position = Vector2(s.x - 210, s.y - 230)
	_menu.position = Vector2(s.x - 110, 130)


func _circle(r: float, fill: Color, edge: Color) -> Control:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = edge
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(int(r))
	p.add_theme_stylebox_override("panel", sb)
	p.size = Vector2(r, r) * 2.0
	p.pivot_offset = Vector2(r, r)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(p)
	return p


func _button(text: String, r: float) -> Control:
	var p := _circle(r, Color(0.15, 0.08, 0.05, 0.45), Color(1.0, 0.7, 0.3, 0.8))
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", int(r * 0.55))
	l.add_theme_color_override("font_color", Color(1, 0.92, 0.8))
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


func _over(c: Control, pos: Vector2) -> bool:
	var r := c.size.x * 0.5
	return pos.distance_to(c.position + Vector2(r, r)) <= r * 1.15


func _action(action: String, pressed: bool) -> void:
	# Real input events, so _unhandled_input handlers (menu, confirm) see them too.
	var e := InputEventAction.new()
	e.action = action
	e.pressed = pressed
	e.strength = 1.0 if pressed else 0.0
	Input.parse_input_event(e)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var pos: Vector2 = event.position
		if event.pressed:
			if _over(_hop, pos):
				_action("hop", true)
				_hop.modulate = Color(1.4, 1.2, 1.0)
				_taps.erase(event.index)
				get_viewport().set_input_as_handled()
				return
			if _over(_menu, pos):
				_action("menu", true)
				_action("menu", false)
				get_viewport().set_input_as_handled()
				return
			_taps[event.index] = [Time.get_ticks_msec() / 1000.0, pos]
			var half := get_viewport().get_visible_rect().size.x * 0.5
			if pos.x < half and _stick_id == -1:
				_stick_id = event.index
				_stick_origin = pos
				_base.position = pos - _base.size * 0.5
				_knob.position = pos - _knob.size * 0.5
				_base.visible = true
				_knob.visible = true
			elif pos.x >= half and _look_id == -1:
				_look_id = event.index
				_look_last = pos
		else:
			if event.index == _stick_id:
				_stick_id = -1
				_base.visible = false
				_knob.visible = false
				_set_stick(Vector2.ZERO)
			if event.index == _look_id:
				_look_id = -1
			if _hop.modulate != Color.WHITE:
				_hop.modulate = Color.WHITE
				_action("hop", false)
			if _taps.has(event.index):
				var t: Array = _taps[event.index]
				_taps.erase(event.index)
				if Time.get_ticks_msec() / 1000.0 - t[0] < TAP_TIME and pos.distance_to(t[1]) < TAP_MOVE:
					_action("confirm", true)
					_action("confirm", false)
	elif event is InputEventScreenDrag:
		var pos: Vector2 = event.position
		if _taps.has(event.index) and pos.distance_to(_taps[event.index][1]) >= TAP_MOVE:
			_taps.erase(event.index)
		if event.index == _stick_id:
			var v := (pos - _stick_origin).limit_length(STICK_RADIUS)
			_knob.position = _stick_origin + v - _knob.size * 0.5
			_set_stick(v / STICK_RADIUS)
		elif event.index == _look_id and camera:
			var d := pos - _look_last
			_look_last = pos
			var inv := -1.0 if GameState.settings["invert_y"] else 1.0
			var sens := LOOK_SENS * float(GameState.settings["mouse"])
			camera.yaw -= d.x * sens
			camera.pitch = clampf(camera.pitch - d.y * sens * inv, OrbitCamera.MIN_PITCH, OrbitCamera.MAX_PITCH)


func _set_stick(v: Vector2) -> void:
	# A small dead zone, then analog strength into the same actions the keyboard uses.
	if v.length() < 0.12:
		v = Vector2.ZERO
	for pair in [["move_left", -v.x], ["move_right", v.x], ["move_forward", -v.y], ["move_back", v.y]]:
		if pair[1] > 0.0:
			Input.action_press(pair[0], clampf(pair[1], 0.0, 1.0))
		else:
			Input.action_release(pair[0])
