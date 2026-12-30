class_name Animal
extends Critter
## Farm and wild animals. Calm grazers — until lava shows up, then they go completely bonkers.

const SHOUTS := ["!", "!!", "?!", "!!!", "!?!"]

var kind := "pig"
var _pupil_base: Array[Vector3] = []
var _shout_t := 0.0


func _build(root: Node3D) -> void:
	parts = CreatureKit.build_animal(root, kind, rng)
	for p in parts["pupils"]:
		_pupil_base.append(p.position)
	crazy = true
	wander_radius = 14.0
	panic_range = 16.0
	match kind:
		"chicken", "puffin":
			walk_speed = 1.0
			run_speed = 6.0
		"deer":
			walk_speed = 1.4
			run_speed = 9.0
		_:
			walk_speed = 1.1
			run_speed = 7.5


const VOICES := {
	"pig": ["oink", 1.0], "chicken": ["cluck", 1.0], "puffin": ["growl", 1.2], "sheep": ["baa", 1.0],
	"goat": ["baa", 1.35], "deer": ["squeak", 1.0], "monkey": ["hoot", 1.1], "snowmonkey": ["hoot", 1.0],
	"orangutan": ["hoot", 0.75], "horse": ["whinny", 1.0], "komodo": ["hiss", 0.8],
}


func _panic_sound() -> void:
	var v: Array = VOICES.get(kind, ["squeak", 1.0])
	Audio.sfx_at(v[0], global_position + Vector3(0, 1.0, 0), -2.0, v[1], 0.15, 0.1)


func _animate(delta: float, moving: float, panicking: bool) -> void:
	var legs: Array = parts["legs"]
	var freq := 16.0 if panicking else 6.0
	var amp := 0.0 if moving <= 0.0 else (0.9 if panicking else 0.45)
	var biped: bool = parts.get("biped", false)
	for i in legs.size():
		var phase := 0.0
		if biped:
			phase = 0.0 if i == 0 else PI
		else:
			phase = 0.0 if (i == 0 or i == 3) else PI
		legs[i].rotation.x = sin(_t * freq + phase) * amp

	var arms: Array = parts["arms"]
	var wings: bool = parts.get("wings", false)
	for i in arms.size():
		var side := -1.0 if i == 0 else 1.0
		if wings:
			arms[i].rotation.z = side * ((0.4 + sin(_t * 30.0) * 0.8) if panicking else 0.0)
		elif panicking:
			arms[i].rotation.x = -2.6 + sin(_t * 18.0 + i) * 0.5
		else:
			arms[i].rotation.x = sin(_t * freq + i * PI) * amp

	# Crazy face: huge eyes, pupils darting around, head bobbing.
	var head: Node3D = parts["head"]
	var eyes: Array = parts["eyes"]
	var pupils: Array = parts["pupils"]
	if panicking:
		head.rotation.z = sin(_t * 11.0) * 0.35
		for e in eyes:
			e.scale = Vector3.ONE * 1.5
		for i in pupils.size():
			pupils[i].position = _pupil_base[i] + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), 0) * 0.04
		_shout_t -= delta
		if _shout_t <= 0.0:
			_shout_t = rng.randf_range(0.3, 0.8)
			_alert.text = SHOUTS[rng.randi_range(0, SHOUTS.size() - 1)]
	else:
		head.rotation.z = 0.0
		for e in eyes:
			e.scale = Vector3.ONE
		for i in pupils.size():
			pupils[i].position = _pupil_base[i]
