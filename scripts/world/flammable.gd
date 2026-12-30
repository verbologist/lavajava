class_name Flammable
extends Node3D
## Something that can catch fire: palms, grass, bushes, huts.

enum State { FRESH, BURNING, CHARRED }

var kind := "grass"
var fuel := 2.0          # heat given to the lava that ignites it
var burn_time := 2.0     # seconds it burns
var radius := 0.5        # footprint
var spread_radius := 3.0 # how far its fire can jump
var ground_burn := 2.5   # scorch radius on the ground
var fire_size := 1.0
var fire_height := 0.5
var state: State = State.FRESH
var mesh: MeshInstance3D
var charred_mesh: Mesh   # optional: swapped in when burned out (e.g. bare palm trunk)

var _t := 0.0
var _fire: CPUParticles3D
var _base_scale := Vector3.ONE


func _ready() -> void:
	set_process(false)


func ignite() -> void:
	if state != State.FRESH:
		return
	state = State.BURNING
	_base_scale = scale
	if mesh:
		mesh.material_override = PropFactory.burning_material()
	_fire = PropFactory.make_fire(fire_size)
	_fire.position.y = fire_height
	add_child(_fire)
	_fire.emitting = true
	set_process(true)


func _process(delta: float) -> void:
	_t += delta
	var k := clampf(_t / burn_time, 0.0, 1.0)
	match kind:
		"grass", "bush":
			scale = _base_scale * lerpf(1.0, 0.4, k)
		"hut":
			scale = _base_scale * Vector3(1.0, lerpf(1.0, 0.55, k), 1.0)
	if _t >= burn_time:
		_burn_out()


func _burn_out() -> void:
	state = State.CHARRED
	set_process(false)
	if mesh:
		if charred_mesh:
			mesh.mesh = charred_mesh
		mesh.material_override = PropFactory.charred_material()
	if _fire:
		_fire.emitting = false
		var f := _fire
		get_tree().create_timer(1.5).timeout.connect(f.queue_free)
		_fire = null
