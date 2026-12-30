class_name Villager
extends Critter
## A villager (or firefighter) who strolls around town and flees the lava, arms waving.

var firefighter := false
var shirts: Array = [Color(0.9, 0.4, 0.4)]
var toga := false


func _build(root: Node3D) -> void:
	parts = CreatureKit.build_person(root, rng, firefighter, shirts, toga and not firefighter)
	walk_speed = rng.randf_range(1.2, 1.8)
	run_speed = 6.8 if firefighter else rng.randf_range(5.2, 6.4)
	panic_range = 13.0
	wander_radius = 12.0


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
	else:
		arms[0].rotation.x = -swing * 0.8
		arms[1].rotation.x = swing * 0.8
		arms[0].rotation.z = 0.0
		arms[1].rotation.z = 0.0
		parts["mouth"].scale = Vector3(1.2, 0.5, 0.5)
		for e in parts["eyes"]:
			e.scale = Vector3.ONE
