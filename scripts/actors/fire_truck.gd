class_name FireTruck
extends Node3D
## Fire engine: drives to fires (or the lava!) and hoses them down. Hot enough lava melts it.

enum S { PARKED, DRIVING, SPRAYING, WRECKED }

const SPEED := 10.0
const SPRAY_RANGE := 14.0
const SIGHT := 45.0
const MELT_HEAT := 60.0

var level: LevelController
var home := Vector3.ZERO
var index := 0
var state: S = S.PARKED

var _yaw := 0.0
var _target := Vector3.ZERO
var _target_player := false
var _has_target := false
var _think := 0.0
var _spray_tick := 0.0
var _flash := 0.0
var _bump_cd := 0.0
var _body: MeshInstance3D
var _light_red: MeshInstance3D
var _light_blue: MeshInstance3D
var _nozzle: Node3D
var _spray: CPUParticles3D
var _crew: Array[Node3D] = []
var _fire: CPUParticles3D
var _siren: AudioStreamPlayer3D
var _spray_snd: AudioStreamPlayer3D


func _ready() -> void:
	_yaw = rotation.y
	_build()


func _build() -> void:
	var red := PropFactory._mat("truck_red", Color(0.86, 0.1, 0.08), 0.45)
	var white := PropFactory._mat("trim", Color(0.95, 0.95, 0.92))
	var chrome := PropFactory._mat("chrome", Color(0.75, 0.76, 0.8), 0.3)
	var tire := PropFactory._mat("tire", Color(0.08, 0.08, 0.09), 0.9)
	var dark := PropFactory._mat("chassis", Color(0.2, 0.2, 0.22))
	var glass := PropFactory.glass_material()
	var parts := [
		PropFactory.box(Vector3(2.2, 0.4, 6.0), Vector3(0, 0.75, 0), dark),
		PropFactory.box(Vector3(2.3, 1.6, 4.2), Vector3(0, 1.75, 0.9), red),
		PropFactory.box(Vector3(2.3, 1.7, 1.8), Vector3(0, 1.8, -2.15), red),
		PropFactory.box(Vector3(2.0, 0.8, 0.08), Vector3(0, 2.15, -3.07), glass),
		PropFactory.box(Vector3(0.08, 0.7, 1.0), Vector3(-1.16, 2.15, -2.2), glass),
		PropFactory.box(Vector3(0.08, 0.7, 1.0), Vector3(1.16, 2.15, -2.2), glass),
		PropFactory.box(Vector3(2.34, 0.18, 6.05), Vector3(0, 1.35, -0.1), white),
		PropFactory.box(Vector3(2.4, 0.3, 0.2), Vector3(0, 0.8, -3.15), chrome),
		PropFactory.box(Vector3(0.4, 0.25, 0.06), Vector3(-0.75, 1.2, -3.08), PropFactory.emissive("headlight", Color(1, 0.97, 0.85), 1.5)),
		PropFactory.box(Vector3(0.4, 0.25, 0.06), Vector3(0.75, 1.2, -3.08), PropFactory.emissive("headlight", Color(1, 0.97, 0.85), 1.5)),
		PropFactory.box(Vector3(0.08, 0.08, 4.4), Vector3(-0.45, 2.66, 0.7), chrome),
		PropFactory.box(Vector3(0.08, 0.08, 4.4), Vector3(0.45, 2.66, 0.7), chrome),
	]
	for i in 7:
		parts.append(PropFactory.box(Vector3(0.9, 0.06, 0.06), Vector3(0, 2.66, -1.2 + i * 0.62), chrome))
	var wheel := PropFactory._cone(0.5, 0.35, 0.5, 18)
	var hub := PropFactory._cone(0.22, 0.37, 0.22, 10)
	var wb := Basis(Vector3(0, 0, 1), PI * 0.5)
	for z in [-2.0, 1.0, 2.2]:
		for x in [-1.1, 1.1]:
			parts.append([wheel, Transform3D(wb, Vector3(x, 0.5, z)), tire])
			parts.append([hub, Transform3D(wb, Vector3(x, 0.5, z)), chrome])
	_body = MeshInstance3D.new()
	_body.mesh = PropFactory.merge(parts)
	add_child(_body)

	_light_red = MeshInstance3D.new()
	var lb := BoxMesh.new()
	lb.size = Vector3(0.6, 0.22, 0.35)
	_light_red.mesh = lb
	_light_red.material_override = PropFactory.emissive("siren_red", Color(1.0, 0.1, 0.05), 4.0)
	_light_red.position = Vector3(-0.45, 2.77, -2.2)
	add_child(_light_red)
	_light_blue = MeshInstance3D.new()
	_light_blue.mesh = lb
	_light_blue.material_override = PropFactory.emissive("siren_blue", Color(0.1, 0.35, 1.0), 4.0)
	_light_blue.position = Vector3(0.45, 2.77, -2.2)
	add_child(_light_blue)

	_nozzle = Node3D.new()
	_nozzle.position = Vector3(0, 2.95, -0.9)
	add_child(_nozzle)
	var cannon := MeshInstance3D.new()
	cannon.mesh = PropFactory._cone(0.12, 0.9, 0.08, 10)
	cannon.material_override = chrome
	cannon.rotation.x = -PI * 0.5
	cannon.position.z = -0.4
	_nozzle.add_child(cannon)
	_spray = PropFactory.make_water_spray()
	_spray.position.z = -0.9
	_nozzle.add_child(_spray)
	_siren = Audio.loop_on(self, "siren_loop", -16.0, 9.0)
	_spray_snd = Audio.loop_on(_nozzle, "spray_loop", -8.0, 9.0)

	var crng := RandomNumberGenerator.new()
	crng.seed = get_instance_id()
	for side in [-1.0, 1.0]:
		var c := Node3D.new()
		c.position = Vector3(side * 0.7, 0.55, 3.2)
		c.scale = Vector3.ONE * 0.9
		add_child(c)
		CreatureKit.build_person(c, crng, true, [])
		_crew.append(c)


func _flat_dist(p: Vector3) -> float:
	return Vector2(p.x - position.x, p.z - position.z).length()


func _choose_target() -> void:
	var p := level.player
	if not p.is_rock and _flat_dist(p.position) < SIGHT and level.is_land(p.position.x, p.position.z) and level.may_chase(self):
		_target = p.position
		_target_player = true
		_has_target = true
		return
	_target_player = false
	var f = level.nearest_fire(position, 90.0)
	if f != null:
		_target = f
		_has_target = true
		return
	_has_target = false


func _physics_process(delta: float) -> void:
	if level == null or state == S.WRECKED or level.state in ["intro", "outro"]:
		return
	_think -= delta
	if _think <= 0.0:
		_think = 0.4
		_choose_target()
	if _target_player:
		_target = level.player.position

	var goal := _target if _has_target else home
	var dist := _flat_dist(goal)
	var drive_goal := goal
	if _target_player:
		# Approach from this truck's own side instead of piling onto the others.
		var a := index * 2.3 + 0.6
		drive_goal = goal + Vector3(cos(a), 0, sin(a)) * 9.0
	if _has_target:
		if dist <= SPRAY_RANGE - 2.0 or (state == S.SPRAYING and dist <= SPRAY_RANGE + 2.0):
			state = S.SPRAYING
		else:
			state = S.DRIVING
	else:
		state = S.PARKED if dist < 3.0 else S.DRIVING

	match state:
		S.DRIVING:
			_drive(drive_goal, delta)
		S.SPRAYING:
			_turn_toward(goal, delta, 4.0)
			_do_spray(goal, delta)
	_spray.emitting = state == S.SPRAYING
	var siren_on := state != S.PARKED
	if _siren.playing != siren_on:
		_siren.playing = siren_on
	if _spray_snd.playing != _spray.emitting:
		_spray_snd.playing = _spray.emitting
	position.y = level.terrain.get_height(position.x, position.z)
	_align()

	_flash += delta
	var on := state != S.PARKED
	_light_red.visible = not on or fmod(_flash, 0.5) < 0.25
	_light_blue.visible = not on or fmod(_flash, 0.5) >= 0.25
	_check_contact(delta)


func _turn_toward(goal: Vector3, delta: float, rate: float) -> void:
	var to := goal - position
	_yaw = lerp_angle(_yaw, atan2(-to.x, -to.z), 1.0 - exp(-rate * delta))


func _drive(goal: Vector3, delta: float) -> void:
	var to := goal - position
	var desired := atan2(-to.x, -to.z)
	var probe := position + Vector3(-sin(desired), 0, -cos(desired)) * 5.0
	if not level.is_land(probe.x, probe.z):
		for off in [0.6, -0.6, 1.2, -1.2, 1.8, -1.8, 2.6, -2.6]:
			var alt: float = desired + off
			var pr2 := position + Vector3(-sin(alt), 0, -cos(alt)) * 5.0
			if level.is_land(pr2.x, pr2.z):
				desired = alt
				break
	_yaw = lerp_angle(_yaw, desired, 1.0 - exp(-3.0 * delta))
	var fwd := Vector3(-sin(_yaw), 0, -cos(_yaw))
	# Keep apart from other trucks.
	for o in level.trucks:
		if o == self or o.is_wrecked():
			continue
		var away := position - o.position
		away.y = 0.0
		var dd := away.length()
		if dd < 8.0 and dd > 0.01:
			fwd += away / dd * (8.0 - dd) / 8.0 * 1.5
	fwd = fwd.normalized()
	var nxt := position + fwd * SPEED * delta
	if level.is_land(nxt.x, nxt.z):
		position.x = nxt.x
		position.z = nxt.z


func _align() -> void:
	var n := level.terrain.get_normal(position.x, position.z)
	var fwd := Vector3(-sin(_yaw), 0, -cos(_yaw))
	var f2 := (fwd - n * fwd.dot(n)).normalized()
	transform.basis = Basis.looking_at(f2, n)


func _do_spray(goal: Vector3, delta: float) -> void:
	var d := maxf(_flat_dist(goal), 3.0)
	var aim := goal + Vector3(0, 0.5 + d * 0.32, 0)
	if _nozzle.global_position.distance_to(aim) > 0.5:
		_nozzle.look_at(aim, Vector3.UP)
	var v := sqrt(9.8 * d / 0.58)
	_spray.initial_velocity_min = v * 0.95
	_spray.initial_velocity_max = v * 1.05
	_spray_tick -= delta
	if _spray_tick <= 0.0:
		_spray_tick = 0.25
		level.extinguish(goal, 4.5)
		var p := level.player
		if not p.is_rock and Vector2(p.position.x - goal.x, p.position.z - goal.z).length() < 3.5 + p.radius():
			p.hit_cool(7.0)


func _check_contact(delta: float) -> void:
	_bump_cd -= delta
	var p := level.player
	if p.is_rock:
		return
	if _flat_dist(p.position) < 3.2 + p.radius() * 0.8 and absf(p.position.y - position.y) < 5.0:
		if p.heat.value >= MELT_HEAT:
			_wreck()
			p.on_burned(20.0)
		elif _bump_cd <= 0.0:
			_bump_cd = 1.0
			var away := p.position - position
			away.y = 0.0
			p.push(away.normalized() * 14.0 + Vector3(0, 7, 0))
			p.hit_cool(6.0)
			level.hud.toast("Too cold to melt it! Get hotter than %d°C first." % HeatModel.celsius(MELT_HEAT))


func _wreck() -> void:
	state = S.WRECKED
	_spray.emitting = false
	_siren.stop()
	_spray_snd.stop()
	Audio.sfx_at("truck_melt", position, 3.0)
	_body.material_override = PropFactory.charred_material()
	_light_red.visible = false
	_light_blue.visible = false
	for c in _crew:
		c.queue_free()
	_crew.clear()
	_fire = PropFactory.make_fire(2.4)
	_fire.position.y = 2.0
	add_child(_fire)
	_fire.emitting = true
	get_tree().create_timer(7.0).timeout.connect(_stop_fire)
	level.on_truck_wrecked(self)


func _stop_fire() -> void:
	if is_instance_valid(_fire):
		_fire.emitting = false


## Swallowed by the finale lava flood.
func melt() -> void:
	if state != S.WRECKED:
		_wreck()


func is_wrecked() -> bool:
	return state == S.WRECKED
