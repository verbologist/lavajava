class_name Critter
extends Node3D
## Base for anything that walks around and panics when lava comes: villagers, animals.

var level: LevelController
var home := Vector3.ZERO
var wander_radius := 10.0
var walk_speed := 1.6
var run_speed := 6.0
var panic_range := 14.0
var crazy := false
var parts: Dictionary = {}
var rng := RandomNumberGenerator.new()
var ground_offset := 0.0  # standing on a stage (+) or sitting in a hot spring (-)
var _was_panicking := false

var _target := Vector3.ZERO
var _waiting := 0.0
var _panic := 0.0
var _flee := Vector3.FORWARD
var _move := Vector3.FORWARD
var _speed := 0.0
var _t := 0.0
var _vy := 0.0
var _hop_y := 0.0
var _spin := 0.0
var _check := 0.0
var _yaw := 0.0
var _alert: Label3D
var _visual: Node3D


func _ready() -> void:
	_visual = Node3D.new()
	add_child(_visual)
	_build(_visual)
	_alert = Label3D.new()
	_alert.text = "!"
	_alert.font_size = 120
	_alert.pixel_size = 0.006
	_alert.outline_size = 28
	_alert.modulate = Color(1.0, 0.25, 0.1)
	_alert.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_alert.position.y = parts.get("alert_h", 2.0)
	_alert.visible = false
	add_child(_alert)
	_target = home
	_t = rng.randf() * 10.0
	_yaw = rng.randf() * TAU


## Subclasses build their look into root and fill `parts`.
func _build(_root: Node3D) -> void:
	pass


## Subclasses yell when they start to panic.
func _panic_sound() -> void:
	pass


## Subclasses animate limbs/face.
func _animate(_delta: float, _moving: float, _panicking: bool) -> void:
	pass


## Standing on lava: keep hopping like the ground is a frying pan.
func hot_foot(away: Vector3) -> void:
	panic_now(away, 4.0)
	if _hop_y <= 0.01:
		_vy = 7.0 + rng.randf() * 3.0
		if rng.randf() < 0.3:
			_spin = TAU


func panic_now(dir: Vector3, seconds: float = 5.0) -> void:
	_panic = seconds
	if dir.length() > 0.01:
		_flee = Vector3(dir.x, 0, dir.z).normalized()


func _physics_process(delta: float) -> void:
	if level == null or level.player == null:
		return
	_t += delta
	var player := level.player
	var to_p := player.position - position
	to_p.y = 0.0
	var d := to_p.length()
	var pr := player.radius()

	_check -= delta
	if not player.is_rock and d < panic_range + pr * 2.0:
		_panic = maxf(_panic, 3.5)
		if d > 0.01:
			_flee = -to_p / d
	elif _check <= 0.0:
		_check = 0.4
		var f = level.nearest_fire(position, 7.0)
		if f != null:
			var away: Vector3 = position - f
			away.y = 0.0
			if away.length() > 0.01:
				_flee = away.normalized()
			_panic = maxf(_panic, 2.5)

	# Lava touch: a comic hot-foot leap (nobody gets hurt).
	if not player.is_rock and d < pr + 0.7 and _hop_y <= 0.01:
		_vy = 11.0
		_spin = TAU * 2.0
		panic_now(-to_p if d > 0.01 else Vector3.FORWARD, 6.0)
		level.puff(position + Vector3(0, 0.6, 0), "smoke")

	var panicking := _panic > 0.0
	if panicking and not _was_panicking:
		_panic_sound()
		if ground_offset != 0.0:
			ground_offset = 0.0 # leap off the stage / out of the hot spring
			_vy = 6.0
	_was_panicking = panicking
	if panicking:
		_panic -= delta
		if crazy:
			# Zig-zag, random hops and spins: total chaos.
			_move = _flee.rotated(Vector3.UP, sin(_t * 7.0) * 0.9)
			if _hop_y <= 0.01 and rng.randf() < delta * 3.0:
				_vy = 5.5
			if _spin <= 0.0 and rng.randf() < delta * 0.6:
				_spin = TAU
		else:
			_move = _flee.rotated(Vector3.UP, sin(_t * 2.3) * 0.3)
		_speed = run_speed
	elif _waiting > 0.0:
		_waiting -= delta
		_speed = 0.0
	else:
		var to_t := _target - position
		to_t.y = 0.0
		if to_t.length() < 0.6:
			_waiting = rng.randf_range(1.0, 4.0)
			var a := rng.randf() * TAU
			_target = home + Vector3(cos(a), 0, sin(a)) * rng.randf_range(1.0, wander_radius)
			_speed = 0.0
		else:
			_move = to_t.normalized()
			_speed = walk_speed

	if _speed > 0.0:
		var nxt := position + _move * _speed * delta
		if not level.is_land(nxt.x, nxt.z):
			var turned := false
			for ang in [PI * 0.5, -PI * 0.5, PI]:
				var alt := _move.rotated(Vector3.UP, ang)
				var n2 := position + alt * _speed * delta
				if level.is_land(n2.x, n2.z):
					_move = alt
					_flee = alt
					nxt = n2
					turned = true
					break
			if not turned:
				nxt = position
				_target = home
		position.x = nxt.x
		position.z = nxt.z
		_yaw = lerp_angle(_yaw, atan2(-_move.x, -_move.z), 1.0 - exp(-10.0 * delta))
	rotation.y = _yaw

	if _vy != 0.0 or _hop_y > 0.0:
		_vy -= 28.0 * delta
		_hop_y += _vy * delta
		if _hop_y <= 0.0:
			_hop_y = 0.0
			_vy = 0.0
	position.y = level.terrain.get_height(position.x, position.z) + _hop_y + ground_offset

	if _spin > 0.0:
		var s := minf(_spin, delta * 16.0)
		_spin -= s
		_visual.rotation.y += s
		if _spin <= 0.0:
			_visual.rotation.y = 0.0

	_alert.visible = panicking
	if panicking:
		_alert.position.y = parts.get("alert_h", 2.0) + absf(sin(_t * 10.0)) * 0.25
	_animate(delta, _speed, panicking)
