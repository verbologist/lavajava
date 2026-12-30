class_name LavaBlob
extends Node3D
## The hero: a gooey, glowing blob of lava with a cartoon face.

signal turned_to_rock

const GRAVITY := 32.0
const HOP_SPEED := 12.0
const SINK := 0.78        # how deep the blob settles into the ground (oozy look)
const DOWNHILL_PULL := 5.0

var terrain: IslandTerrain
var heat := HeatModel.new()
var velocity := Vector3.ZERO
var camera_yaw := 0.0
var grounded := true
var in_water := false
var is_rock := false
var auto_drive := false
var bot_dir := Vector3.ZERO   # test-only: steering from the par-timing bot
var facing := 0.0
var touching_ice := false  # set each frame by ice blocks we're touching
var rock_reason := ""      # why we last turned to stone (for the HUD)
var invulnerable := false  # during the finale eruption nothing can cool the lava

var _body: Node3D
var _mat: ShaderMaterial
var _eyes: Array[Node3D] = []
var _pupils: Array[Node3D] = []
var _mouth: MeshInstance3D
var _steam: CPUParticles3D
var _embers: CPUParticles3D
var _light: OmniLight3D
var _blink := 2.5
var _excite := 0.0
var _land_squash := 0.0
var _t := 0.0
var _vis_radius := 1.0
var _rock_amt := 0.0
var _scare := 0.0
var _ice_t := 0.0
var _sizzle: AudioStreamPlayer


func _ready() -> void:
	_build()


func radius() -> float:
	return heat.size_scale()


func _build() -> void:
	_body = Node3D.new()
	_body.rotation.y = facing
	add_child(_body)

	var blob := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 48
	sm.rings = 24
	blob.mesh = sm
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/lava.gdshader")
	blob.material_override = _mat
	_body.add_child(blob)

	var white := StandardMaterial3D.new()
	white.albedo_color = Color(1, 1, 1)
	white.roughness = 0.25
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.03, 0.02, 0.02)
	black.roughness = 0.15
	var glint_mat := StandardMaterial3D.new()
	glint_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glint_mat.albedo_color = Color(1, 1, 1)

	for side in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		eye.mesh = PropFactory._sphere(0.25, 24, 12)
		eye.material_override = white
		eye.position = Vector3(side * 0.34, 0.4, -0.8)
		_body.add_child(eye)
		_eyes.append(eye)
		var pupil := MeshInstance3D.new()
		pupil.mesh = PropFactory._sphere(0.13, 16, 8)
		pupil.material_override = black
		pupil.position = Vector3(side * 0.02, -0.01, -0.16)
		eye.add_child(pupil)
		_pupils.append(pupil)
		var glint := MeshInstance3D.new()
		glint.mesh = PropFactory._sphere(0.04, 8, 4)
		glint.material_override = glint_mat
		glint.position = Vector3(0.05, 0.06, -0.11)
		pupil.add_child(glint)

	_mouth = MeshInstance3D.new()
	_mouth.mesh = PropFactory._sphere(0.2, 20, 10)
	var mouth_mat := StandardMaterial3D.new()
	mouth_mat.albedo_color = Color(0.28, 0.03, 0.02)
	mouth_mat.roughness = 0.6
	_mouth.material_override = mouth_mat
	_mouth.position = Vector3(0, -0.02, -0.93)
	_mouth.scale = Vector3(1.4, 0.45, 0.6)
	_body.add_child(_mouth)

	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.5, 0.15)
	_light.omni_range = 9.0
	_light.light_energy = 2.0
	_light.position.y = 1.0
	add_child(_light)

	_steam = PropFactory.make_steam()
	_steam.position.y = 0.6
	add_child(_steam)
	_embers = PropFactory.make_embers()
	add_child(_embers)
	_sizzle = Audio.loop_2d(self, "sizzle_loop")


func _physics_process(delta: float) -> void:
	if terrain == null:
		return
	_t += delta
	if is_rock:
		velocity = Vector3.ZERO
		return

	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, camera_yaw)
	if bot_dir != Vector3.ZERO:
		dir = bot_dir
	if auto_drive:
		# Test mode: circle the island at ~32 m from the volcano.
		var to_c := Vector3(-position.x, 0.0, -position.z)
		var tangent := Vector3(-to_c.z, 0.0, to_c.x).normalized()
		dir = (tangent + to_c.normalized() * clampf((to_c.length() - 32.0) / 8.0, -1.0, 1.0)).normalized()

	# Lava oozes: momentum, plus a constant pull downhill.
	var n := terrain.get_normal(position.x, position.z)
	var speed := heat.move_speed() * (0.55 if touching_ice else 1.0)
	var target := dir * speed + Vector3(n.x, 0.0, n.z) * DOWNHILL_PULL
	var accel := 9.0 if dir.length() > 0.1 else 3.0
	var k := 1.0 - exp(-accel * delta)
	velocity.x = lerpf(velocity.x, target.x, k)
	velocity.z = lerpf(velocity.z, target.z, k)

	if grounded and Input.is_action_just_pressed("hop"):
		velocity.y = HOP_SPEED
		grounded = false
		Audio.sfx("hop", -6.0)
	if not grounded:
		velocity.y -= GRAVITY * delta

	position += velocity * delta
	var half := terrain.size * 0.5 - 3.0
	position.x = clampf(position.x, -half, half)
	position.z = clampf(position.z, -half, half)

	var ground := terrain.get_height(position.x, position.z)
	in_water = ground < IslandTerrain.WATER_LEVEL - 0.15
	var floor_y := maxf(ground, IslandTerrain.WATER_LEVEL - 0.3) + radius() * SINK
	if grounded:
		if position.y - floor_y > 1.5:
			grounded = false # oozed off a ledge
		else:
			position.y = lerpf(position.y, floor_y, 1.0 - exp(-25.0 * delta))
	if not grounded and position.y <= floor_y:
		position.y = floor_y
		if velocity.y < -6.0:
			_land_squash = 1.0
			Audio.sfx("splat", -8.0, 1.0, 0.1, 0.15)
		velocity.y = 0.0
		grounded = true

	# Ponds, lakes and paddies are deadly: still water snuffs lava out instantly.
	if in_water and position.y <= floor_y + 0.4 and terrain.is_inland_water(position.x, position.z):
		quench("pond")
		return
	if touching_ice:
		_ice_t = 0.3
	_ice_t -= delta
	if heat.tick(delta, in_water, touching_ice):
		_become_rock()
	touching_ice = false


func _process(delta: float) -> void:
	var r := radius()
	_vis_radius = lerpf(_vis_radius, r, 1.0 - exp(-4.0 * delta))
	var spd := Vector2(velocity.x, velocity.z).length()

	# Squash & stretch.
	var stretch := clampf(spd / 16.0, 0.0, 0.35)
	var bob := sin(_t * 7.0) * 0.04 * (1.0 if spd > 1.0 else 0.4)
	_land_squash = move_toward(_land_squash, 0.0, delta * 4.0)
	var sy := 0.86 - stretch * 0.4 + bob - _land_squash * 0.3
	if not grounded:
		sy = 1.0 + clampf(absf(velocity.y) / 30.0, 0.0, 0.3)
	if is_rock:
		sy = 0.75
	var sxz := 1.0 / sqrt(maxf(sy, 0.3))
	_body.scale = Vector3(sxz, sy, sxz + stretch * 0.5) * _vis_radius
	_body.position.y = (sy - 1.0) * _vis_radius

	if spd > 0.6 and not is_rock:
		var yaw := atan2(-velocity.x, -velocity.z)
		_body.rotation.y = lerp_angle(_body.rotation.y, yaw, 1.0 - exp(-10.0 * delta))

	# Face.
	_excite = move_toward(_excite, 0.0, delta * 1.5)
	_scare = move_toward(_scare, 0.0, delta)
	var scared := in_water or heat.ratio() < 0.2 or _scare > 0.0 or _ice_t > 0.0
	_blink -= delta
	var eye_open := 1.0
	if _blink < 0.0:
		eye_open = 0.1
		if _blink < -0.12:
			_blink = randf_range(2.0, 4.5)
	if is_rock:
		eye_open = 0.12
	var eye_scale := 1.0 + _excite * 0.2 + (0.25 if scared else 0.0)
	for e in _eyes:
		e.scale = Vector3(eye_scale, eye_scale * eye_open, eye_scale)
	for p in _pupils:
		p.scale = Vector3.ONE * (0.7 if scared else 1.0)
	var mouth_target := Vector3(1.4, 0.45, 0.6)
	if is_rock:
		mouth_target = Vector3(1.2, 0.15, 0.5)
	elif scared:
		mouth_target = Vector3(0.8, 1.1, 0.6)
	elif _excite > 0.1:
		mouth_target = Vector3(1.6, 0.9 + _excite * 0.5, 0.6)
	_mouth.scale = _mouth.scale.lerp(mouth_target, 1.0 - exp(-12.0 * delta))

	# Material, light & particles.
	_rock_amt = move_toward(_rock_amt, 1.0 if is_rock else 0.0, delta * 2.0)
	_mat.set_shader_parameter("heat", heat.ratio())
	_mat.set_shader_parameter("rock", _rock_amt)
	_light.light_energy = (0.6 + heat.ratio() * 2.6) * (1.0 - _rock_amt)
	_light.omni_range = 6.0 + r * 4.0
	_steam.emitting = (in_water or _ice_t > 0.0) and not is_rock
	Audio.drive_loop(_sizzle, 1.0 if _steam.emitting else 0.0, -8.0, delta)
	_embers.emitting = grounded and spd > 1.0 and not is_rock


func on_burned(fuel: float) -> void:
	heat.add_fuel(fuel)
	_excite = 1.0
	Audio.sfx("ignite", -12.0, 1.0, 0.25, 0.07)


## Sudden cooling (ice cube hit, fire hose).
func hit_cool(amount: float) -> void:
	if is_rock or invulnerable:
		return
	heat.value = maxf(0.0, heat.value - amount)
	_scare = 0.8
	Audio.sfx("steam", -10.0, 1.0, 0.15, 0.3)
	if heat.value <= 0.0:
		_become_rock()


## Knock the lava around (bounced off a fire truck).
func push(v: Vector3) -> void:
	velocity = v
	grounded = false


## Instantly cooled solid (oozed into a pond or pool).
func quench(reason: String = "pond") -> void:
	if is_rock or invulnerable:
		return
	rock_reason = reason
	heat.value = 0.0
	velocity = Vector3.ZERO
	Audio.sfx("steam", 4.0, 0.7, 0.05)
	Audio.sfx("splash", 0.0, 0.9, 0.05)
	_steam.restart()
	_steam.emitting = true
	_become_rock()


func touching_ice_recent() -> bool:
	return _ice_t > 0.0 or _scare > 0.0


func _become_rock() -> void:
	if is_rock:
		return
	if invulnerable:
		heat.value = HeatModel.MAX_HEAT
		return
	is_rock = true
	Audio.sfx("stone", -2.0, 0.8, 0.0)
	turned_to_rock.emit()


func respawn(pos: Vector3) -> void:
	heat.reset()
	is_rock = false
	position = pos
	velocity = Vector3.ZERO
	grounded = true
