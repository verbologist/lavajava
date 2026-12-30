class_name Flammable
extends Node3D
## Something that can catch fire: trees, grass, bushes, houses, the fire station.

enum State { FRESH, BURNING, CHARRED }

const WET_SECONDS := 6.0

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
var charred_mesh: Mesh   # optional: swapped in when burned out (e.g. bare trunk)
var wet := 0.0           # > 0: recently doused, can't ignite

var _t := 0.0
var _fire: CPUParticles3D
var _base_scale := Vector3.ONE


func _ready() -> void:
	set_process(false)


## Returns true if it caught fire.
func ignite() -> bool:
	if state != State.FRESH or wet > 0.0:
		return false
	state = State.BURNING
	_t = 0.0
	_base_scale = scale
	if mesh:
		mesh.material_override = PropFactory.burning_material()
	_fire = PropFactory.make_fire(fire_size)
	_fire.position.y = fire_height
	add_child(_fire)
	_fire.emitting = true
	set_process(true)
	return true


## Puts the fire out (fire trucks, ice). It becomes fresh again but soaked for a while.
func extinguish() -> void:
	if state != State.BURNING:
		return
	state = State.FRESH
	wet = WET_SECONDS
	scale = _base_scale
	if mesh:
		mesh.material_override = null
	_stop_fire()


func _process(delta: float) -> void:
	if state == State.FRESH:
		wet -= delta
		if wet <= 0.0:
			wet = 0.0
			set_process(false)
		return
	if state != State.BURNING:
		return
	_t += delta
	var k := clampf(_t / burn_time, 0.0, 1.0)
	match kind:
		"grass", "bush", "vine":
			scale = _base_scale * lerpf(1.0, 0.4, k)
		"hut", "house", "station", "landmark":
			scale = _base_scale * Vector3(1.0, lerpf(1.0, 0.6, k), 1.0)
	if _t >= burn_time:
		_burn_out()


func _burn_out() -> void:
	state = State.CHARRED
	set_process(false)
	if mesh:
		if charred_mesh:
			mesh.mesh = charred_mesh
		mesh.material_override = PropFactory.charred_material()
	_stop_fire()


func _stop_fire() -> void:
	if _fire:
		_fire.emitting = false
		var f := _fire
		get_tree().create_timer(1.5).timeout.connect(f.queue_free)
		_fire = null
