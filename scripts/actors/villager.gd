class_name Villager
extends Critter
## A villager (or firefighter) who strolls around town and flees the lava, arms waving.

var firefighter := false
var shirts: Array = [Color(0.9, 0.4, 0.4)]
var toga := false
var lei := false
var dancer := false  # hula dancer: sways on stage until the lava shows up


func _build(root: Node3D) -> void:
	parts = CreatureKit.build_person(root, rng, firefighter, shirts, toga and not firefighter, (lei or dancer) and not firefighter, dancer)
	if dancer:
		wander_radius = 0.4
		walk_speed = 0.6
	walk_speed = rng.randf_range(1.2, 1.8)
	run_speed = 6.8 if firefighter else rng.randf_range(5.2, 6.4)
	panic_range = 13.0
	wander_radius = 12.0


func _panic_sound() -> void:
	var pitch := 1.0 if firefighter else rng.randf_range(0.85, 1.4)
	Audio.sfx_at("scream" if rng.randf() < 0.6 else "eek", global_position + Vector3(0, 1.5, 0), -3.0, pitch, 0.05, 0.12)


func _animate(_delta: float, moving: float, panicking: bool) -> void:
	var legs: Array = parts["legs"]
	var arms: Array = parts["arms"]
	var amp := clampf(moving / 6.0, 0.0, 1.0) * 0.9 + (0.25 if moving > 0.0 else 0.0)
	var swing := sin(_t * (4.0 + moving * 1.6)) * amp
	legs[0].rotation.x = swing
	legs[1].rotation.x = -swing
	if panicking:
		for i in 2:
			arms[i].rotation.x = -2.7 + sin(_t * 14.0 + i * 2.0) * 0.45
			arms[i].rotation.z = (0.35 if i == 1 else -0.35)
		parts["mouth"].scale = Vector3(1.0, 1.7, 0.6)
		for e in parts["eyes"]:
			e.scale = Vector3.ONE * 1.3
	elif dancer:
		# Hula: swaying hips and flowing arms.
		var s := sin(_t * 3.0)
		_visual.rotation.z = s * 0.12
		arms[0].rotation.z = -1.3 + sin(_t * 3.0 + 0.5) * 0.4
		arms[1].rotation.z = 1.3 + sin(_t * 3.0 + 0.5) * 0.4
		arms[0].rotation.x = -0.3
		arms[1].rotation.x = -0.3
		legs[0].rotation.x = s * 0.15
		legs[1].rotation.x = -s * 0.15
		parts["mouth"].scale = Vector3(1.3, 0.5, 0.5)
	else:
		_visual.rotation.z = 0.0
		arms[0].rotation.x = -swing * 0.8
		arms[1].rotation.x = swing * 0.8
		arms[0].rotation.z = 0.0
		arms[1].rotation.z = 0.0
		parts["mouth"].scale = Vector3(1.2, 0.5, 0.5)
		for e in parts["eyes"]:
			e.scale = Vector3.ONE
