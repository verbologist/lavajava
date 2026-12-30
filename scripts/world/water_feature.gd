class_name WaterFeature
extends Node3D
## Ponds, hot springs and geysers: water that cools and slows the lava.
## Geysers erupt every few seconds and blast anything standing on them.

var level: LevelController
var kind := "pond"      # pond, onsen, geyser
var radius := 4.0

var _t := 0.0
var _jet: CPUParticles3D
var _steam: CPUParticles3D
var _water: MeshInstance3D
var _gone := false
var _koi: Array[Node3D] = []


func setup(p_kind: String, p_radius: float, water: MeshInstance3D, koi: Array[Node3D] = []) -> void:
	kind = p_kind
	radius = p_radius
	_water = water
	_koi = koi
	if kind != "pond":
		_steam = PropFactory.make_steam()
		_steam.emission_sphere_radius = radius * 0.6
		_steam.amount = 20
		_steam.position.y = 0.4
		add_child(_steam)
	if kind == "geyser":
		_jet = CPUParticles3D.new()
		_jet.amount = 120
		_jet.lifetime = 2.2
		_jet.mesh = PropFactory._particle_quad("water_quad", false, 1.0)
		_jet.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		_jet.emission_sphere_radius = 0.6
		_jet.direction = Vector3.UP
		_jet.spread = 7.0
		_jet.gravity = Vector3(0, -12.0, 0)
		_jet.initial_velocity_min = 16.0
		_jet.initial_velocity_max = 22.0
		_jet.scale_amount_min = 0.8
		_jet.scale_amount_max = 1.8
		_jet.color_ramp = PropFactory._ramp([Color(0.9, 0.97, 1.0, 0.95), Color(1, 1, 1, 0.0)], [0.0, 1.0])
		_jet.emitting = false
		add_child(_jet)


func _ready() -> void:
	if _steam:
		_steam.emitting = true


func _physics_process(delta: float) -> void:
	if level == null or _gone:
		return
	_t += delta
	for i in _koi.size():
		var a := _t * 0.6 + i * TAU / maxf(_koi.size(), 1)
		var r := radius * (0.45 + 0.15 * sin(_t * 0.3 + i))
		_koi[i].position = Vector3(cos(a) * r, 0.05, sin(a) * r)
		_koi[i].rotation.y = -a

	var erupting := false
	if kind == "geyser":
		var cycle := fmod(_t, 9.0)
		erupting = cycle > 6.5
		if _jet.emitting != erupting:
			_jet.emitting = erupting
			if erupting:
				Audio.sfx_at("splash", global_position, 2.0, 0.7)

	var p := level.player
	if p.is_rock:
		return
	var d := Vector2(p.position.x - global_position.x, p.position.z - global_position.z).length()
	if d < radius + p.radius() * 0.4:
		p.touching_ice = true # water chills and slows lava just like ice
		if randf() < delta * 4.0:
			level.puff(p.position + Vector3(0, 0.5, 0), "steam")
		if erupting:
			p.hit_cool(30.0 * delta)
			if p.grounded:
				p.push(Vector3(0, 13.0, 0) + (p.position - global_position).normalized() * 6.0)
				level.hud.toast("WHOOSH! The geyser blasts you!")


## The finale flood boils the water away.
func boil_away() -> void:
	if _gone:
		return
	_gone = true
	level.puff(global_position + Vector3(0, 1.0, 0), "steam")
	if _water:
		_water.visible = false
	for k in _koi:
		k.visible = false
	if _jet:
		_jet.emitting = false
