class_name IceCube
extends Node3D
## Ice dropped by helicopters (or natural glacier blocks). Chills lava that touches it,
## unless the lava is hot enough to melt it on contact.

var level: LevelController
var velocity := Vector3.ZERO
var size := 1.3
var permanent := false
var landed := false

var _life := 28.0
var _spin := Vector3.ZERO
var _mi: MeshInstance3D


func _ready() -> void:
	_mi = MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3.ONE * size
	_mi.mesh = b
	_mi.material_override = PropFactory.ice_material()
	add_child(_mi)
	_spin = Vector3(randf_range(-4, 4), randf_range(-4, 4), randf_range(-4, 4))
	if permanent:
		_settle()


func _settle() -> void:
	landed = true
	position.y = level.terrain.get_height(position.x, position.z) + size * 0.38
	rotation = Vector3(randf_range(-0.15, 0.15), randf() * TAU, randf_range(-0.15, 0.15))


func _physics_process(delta: float) -> void:
	if level == null:
		return
	var p := level.player
	if not landed:
		velocity.y -= 25.0 * delta
		position += velocity * delta
		rotation += _spin * delta
		if not p.is_rock and position.distance_to(p.position) < size * 0.6 + p.radius():
			p.hit_cool(10.0)
			Audio.sfx("bonk", -2.0)
			level.puff(position, "steam")
			level.hud.toast("BONK! Ice cube! -%d°C" % HeatModel.delta_c(10.0))
			queue_free()
			return
		var g := level.terrain.get_height(position.x, position.z)
		if position.y - size * 0.5 <= maxf(g, IslandTerrain.WATER_LEVEL):
			if g < IslandTerrain.WATER_LEVEL:
				Audio.sfx_at("splash", position, -6.0, 1.0, 0.2, 0.1)
				level.puff(position, "steam")
				queue_free()
				return
			_settle()
			Audio.sfx_at("ice_land", position, -3.0, 1.0, 0.25, 0.05)
			level.extinguish(position, 3.0)
		return

	if not permanent:
		_life -= delta
		if _life < 2.0:
			_mi.scale = Vector3.ONE * maxf(_life / 2.0, 0.01)
		if _life <= 0.0:
			queue_free()
			return
	if p.is_rock:
		return
	var to := p.position - position
	if Vector2(to.x, to.z).length() < size * 0.7 + p.radius() * 0.85 and absf(to.y) < 3.0 + size:
		if HeatModel.can_melt_ice(p.heat.value):
			level.puff(position, "steam")
			Audio.sfx_at("steam", position, -4.0, 1.2, 0.1, 0.1)
			p.hit_cool(2.0)
			queue_free()
		else:
			p.touching_ice = true
