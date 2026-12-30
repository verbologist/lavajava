class_name Helicopter
extends Node3D
## Rescue helicopter: hunts the lava from above and drops loads of ice cubes on it.

enum S { WAITING, APPROACH, BOMBING, LEAVING }

const ALT := 22.0
const SPEED := 15.0

var level: LevelController
var delay := 30.0
var rng := RandomNumberGenerator.new()
var state: S = S.WAITING

var _timer := 0.0
var _drops := 0
var _drop_t := 0.0
var _vel := Vector3.ZERO
var _exit := Vector3.ZERO
var _body: Node3D
var _rotor: Node3D
var _tail_rotor: Node3D
var _announced := false
var _rotor_snd: AudioStreamPlayer3D


func _ready() -> void:
	_build()
	visible = false
	_timer = delay


func _build() -> void:
	_body = Node3D.new()
	add_child(_body)
	var red := PropFactory._mat("heli_red", Color(0.9, 0.18, 0.12), 0.4)
	var white := PropFactory._mat("trim", Color(0.95, 0.95, 0.92))
	var dark := PropFactory._mat("heli_dark", Color(0.18, 0.18, 0.2), 0.5)
	var ice_blue := PropFactory._mat("bucket", Color(0.45, 0.75, 1.0), 0.4)
	var glass := PropFactory.glass_material()
	var along_z := Basis(Vector3(1, 0, 0), PI * 0.5)
	var parts := [
		[PropFactory._sphere(1.0, 24, 12), PropFactory._t(Vector3.ZERO, Vector3(1.3, 1.15, 2.1)), red],
		[PropFactory._sphere(0.85, 20, 10), PropFactory._t(Vector3(0, 0.25, -1.15), Vector3(1.05, 0.85, 1.0)), glass],
		[PropFactory._cone(0.42, 4.2, 0.18, 12), Transform3D(along_z, Vector3(0, 0.3, 3.0)), red],
		PropFactory.box(Vector3(0.12, 1.2, 0.8), Vector3(0, 0.9, 4.9), white),
		PropFactory.box(Vector3(2.64, 0.2, 1.5), Vector3(0, -0.1, 0.2), white),
		[PropFactory._cone(0.07, 3.4, 0.07, 8), Transform3D(along_z, Vector3(-0.9, -1.4, 0)), dark],
		[PropFactory._cone(0.07, 3.4, 0.07, 8), Transform3D(along_z, Vector3(0.9, -1.4, 0)), dark],
		[PropFactory._cone(0.03, 2.2, 0.03, 6), PropFactory._t(Vector3(0, -2.2, 0)), dark],
		[PropFactory._cone(0.5, 0.8, 0.65, 16), PropFactory._t(Vector3(0, -3.6, 0)), ice_blue],
	]
	for sx in [-0.8, 0.8]:
		for sz in [-0.8, 0.8]:
			parts.append([PropFactory._cone(0.05, 0.7, 0.05, 6), PropFactory._t(Vector3(sx, -1.1, sz)), dark])
	var hull := MeshInstance3D.new()
	hull.mesh = PropFactory.merge(parts)
	_body.add_child(hull)

	_rotor = Node3D.new()
	_rotor.position = Vector3(0, 1.35, 0)
	_body.add_child(_rotor)
	var blades := MeshInstance3D.new()
	blades.mesh = PropFactory.merge([
		PropFactory.box(Vector3(9.0, 0.06, 0.35), Vector3.ZERO, dark),
		PropFactory.box(Vector3(0.35, 0.06, 9.0), Vector3.ZERO, dark),
		[PropFactory._cone(0.2, 0.4, 0.2, 10), PropFactory._t(Vector3(0, -0.15, 0)), dark],
	])
	_rotor.add_child(blades)
	_tail_rotor = Node3D.new()
	_tail_rotor.position = Vector3(0.2, 0.9, 4.9)
	_body.add_child(_tail_rotor)
	var tb := MeshInstance3D.new()
	tb.mesh = PropFactory.merge([
		PropFactory.box(Vector3(0.05, 1.6, 0.18), Vector3.ZERO, dark),
		PropFactory.box(Vector3(0.05, 0.18, 1.6), Vector3.ZERO, dark),
	])
	_tail_rotor.add_child(tb)
	_rotor_snd = Audio.loop_on(self, "heli_loop", 4.0, 20.0)


func _physics_process(delta: float) -> void:
	if level == null:
		return
	_rotor.rotate_y(delta * 28.0)
	_tail_rotor.rotate_x(delta * 40.0)
	match state:
		S.WAITING:
			_timer -= delta
			if _timer <= 0.0 and level.state == "playing":
				var a := rng.randf() * TAU
				position = Vector3(cos(a), 0, sin(a)) * level.world_size * 0.6 + Vector3(0, 40, 0)
				_vel = Vector3.ZERO
				state = S.APPROACH
				visible = true
				_rotor_snd.play()
				if not _announced:
					_announced = true
					level.hud.toast("Rescue helicopter incoming! It drops ICE!")
		S.APPROACH:
			var goal := _player_goal()
			_fly(goal, SPEED, delta)
			if _flat(goal) < 5.0:
				state = S.BOMBING
				_drops = 0
				_drop_t = 0.6
		S.BOMBING:
			_fly(_player_goal(), 9.0, delta)
			_drop_t -= delta
			if _drop_t <= 0.0:
				_drop_batch()
				_drops += 1
				_drop_t = 2.4
				if _drops >= 3:
					_leave()
			if level.player.is_rock:
				_leave()
		S.LEAVING:
			_fly(_exit, SPEED * 1.2, delta)
			if _flat(_exit) < 8.0:
				state = S.WAITING
				_timer = rng.randf_range(12.0, 20.0)
				visible = false
				_rotor_snd.stop()


## Fly away for good (the volcano is erupting).
func flee() -> void:
	if state == S.WAITING:
		delay = 1e9
		_timer = 1e9
		return
	_leave()
	_timer = 1e9


func _leave() -> void:
	state = S.LEAVING
	var a := rng.randf() * TAU
	_exit = Vector3(cos(a), 0, sin(a)) * level.world_size * 0.7


func _flat(p: Vector3) -> float:
	return Vector2(p.x - position.x, p.z - position.z).length()


func _player_goal() -> Vector3:
	var p := level.player
	return p.position + Vector3(p.velocity.x, 0, p.velocity.z) * 0.9


func _fly(goal: Vector3, speed: float, delta: float) -> void:
	var to := goal - position
	to.y = 0.0
	var want := Vector3.ZERO
	if to.length() > 0.5:
		want = to.normalized() * minf(speed, to.length() * 1.5)
	_vel = _vel.lerp(want, 1.0 - exp(-1.8 * delta))
	position += _vel * delta
	var ground := maxf(level.terrain.get_height(position.x, position.z), 0.0)
	position.y = lerpf(position.y, ground + ALT, 1.0 - exp(-1.5 * delta))
	if _vel.length() > 0.5:
		rotation.y = lerp_angle(rotation.y, atan2(-_vel.x, -_vel.z), 1.0 - exp(-3.0 * delta))
	_body.rotation.x = lerpf(_body.rotation.x, -_vel.length() * 0.015, 1.0 - exp(-3.0 * delta))


func _drop_batch() -> void:
	for i in 4:
		var c := IceCube.new()
		c.level = level
		c.size = rng.randf_range(1.0, 1.6)
		c.position = position + Vector3(rng.randf_range(-1.5, 1.5), -3.8, rng.randf_range(-1.5, 1.5))
		c.velocity = _vel * 0.6 + Vector3(rng.randf_range(-2.5, 2.5), -2.0, rng.randf_range(-2.5, 2.5))
		level.add_actor(c)
