class_name VolcanoPickup
extends Node3D
## A floating mini-volcano power-up with a beacon of light. Touch it to erupt.

var level: LevelController
var river := PackedVector3Array()

var _t := 0.0
var _icon: Node3D
var _ring: Node3D


func _ready() -> void:
	_icon = Node3D.new()
	add_child(_icon)
	var rock := PropFactory._mat("mini_rock", Color(0.36, 0.22, 0.15), 0.9)
	var glow := PropFactory.emissive("mini_glow", Color(1.0, 0.45, 0.08), 3.0)
	var mi := MeshInstance3D.new()
	mi.mesh = PropFactory.merge([
		[PropFactory._cone(0.95, 1.2, 0.35, 16), PropFactory._t(Vector3(0, 0.6, 0)), rock],
		[PropFactory._sphere(0.32, 14, 7), PropFactory._t(Vector3(0, 1.25, 0)), glow],
		[PropFactory._cone(0.08, 0.5, 0.18, 8), PropFactory._t(Vector3(0.0, 1.45, 0.0)), glow],
	])
	_icon.add_child(mi)
	_ring = Node3D.new()
	_icon.add_child(_ring)
	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 1.25
	tor.outer_radius = 1.38
	ring.mesh = tor
	ring.material_override = glow
	ring.rotation.x = 0.35
	_ring.add_child(ring)

	# Beacon: a soft vertical beam you can spot from across the island.
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.15
	cyl.bottom_radius = 0.45
	cyl.height = 34.0
	beam.mesh = cyl
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bm.albedo_color = Color(1.0, 0.45, 0.1, 0.22)
	beam.material_override = bm
	beam.position.y = 17.0
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.5, 0.15)
	light.light_energy = 2.5
	light.omni_range = 8.0
	light.position.y = 1.8
	add_child(light)
	var embers := PropFactory.make_embers()
	embers.position.y = 1.2
	add_child(embers)
	embers.emitting = true


func _physics_process(delta: float) -> void:
	if level == null:
		return
	_t += delta
	_icon.position.y = 1.4 + sin(_t * 2.5) * 0.3
	_icon.rotation.y += delta * 1.2
	_ring.rotation.y -= delta * 3.0
	var p := level.player
	if p.is_rock or level.state != "playing":
		return
	if Vector2(p.position.x - position.x, p.position.z - position.z).length() < 2.2 + p.radius() * 0.6:
		Audio.sfx("discover", -2.0, 0.8, 0.0)
		level.spawn_mini_volcano(position, river)
		queue_free()
