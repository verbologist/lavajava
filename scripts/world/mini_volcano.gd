class_name MiniVolcano
extends Node3D
## Power-up eruption: a volcano cone pushes up out of the ground, blows, flings lava
## bombs, and sends a lava river carving downhill all the way to the ocean.

const R := 10.0          # cone radius
const H := 7.5           # cone height
const CRATER := 1.8
const RISE := 1.8        # seconds for the cone to grow
const FLOW_SPEED := 9.0  # m/s
const RINGS := 18
const SEGS := 40

var level: LevelController
var path := PackedVector3Array()   # river centre-line (set by the level before adding)

var _t := 0.0
var _erupted := false
var _base := PackedFloat32Array()
var _cone: MeshInstance3D
var _fountain: CPUParticles3D
var _smoke: CPUParticles3D
var _light: OmniLight3D
var _river_mat: ShaderMaterial
var _dists := PackedFloat32Array()
var _widths := PackedFloat32Array()
var _reveal := 0.0
var _front_i := 0
var _reached_sea := false
var _flow_done_t := -1.0
var _cool := 0.0
var _rumble: AudioStreamPlayer3D
var _crackle: AudioStreamPlayer3D
var _front_node: Node3D
var _bombs: Array = []   # [node, velocity]
var _boom_t := 0.0
var _bathed := false


## Height the cone adds at distance `rad` from its centre.
static func bulge(rad: float) -> float:
	if rad >= R:
		return 0.0
	if rad > CRATER:
		return H * pow(1.0 - (rad - CRATER) / (R - CRATER), 1.5)
	return H - 1.6 * (1.0 - (rad / CRATER) * (rad / CRATER))


## River route from a cone at `start`: downhill, biased away from the island centre, to the sea.
static func compute_path(terrain: IslandTerrain, start: Vector3, wobble_seed: float) -> PackedVector3Array:
	var pts := PackedVector3Array()
	var p := Vector2(start.x, start.z)
	var out := p.normalized() if p.length() > 0.1 else Vector2(1, 0)
	p += out * (CRATER + 0.5)
	var dir := out
	var extra := -1
	for i in 450:
		var e := 0.8
		var gx := terrain.get_height(p.x + e, p.y) - terrain.get_height(p.x - e, p.y)
		var gz := terrain.get_height(p.x, p.y + e) - terrain.get_height(p.x, p.y - e)
		var down := -Vector2(gx, gz)
		if down.length() > 0.001:
			down = down.normalized()
		var wob := Vector2(-dir.y, dir.x) * sin(i * 0.21 + wobble_seed) * 0.25
		dir = (dir * 0.55 + down * 0.45 + out * 0.22 + wob).normalized()
		p += dir * 1.2
		var h := terrain.get_height(p.x, p.y)
		pts.append(Vector3(p.x, h, p.y))
		if extra < 0 and h < -0.4:
			extra = 4
		if extra > 0:
			extra -= 1
			if extra == 0:
				break
		var half := terrain.size * 0.5 - 4.0
		if absf(p.x) > half or absf(p.y) > half:
			break
	return pts


func _ready() -> void:
	var terrain := level.terrain
	_base.resize((RINGS + 1) * SEGS)
	for r in RINGS + 1:
		for s in SEGS:
			var g := _grid(r, s)
			_base[r * SEGS + s] = terrain.get_height(global_position.x + g.x, global_position.z + g.y)
	_cone = MeshInstance3D.new()
	_cone.material_override = terrain.material
	add_child(_cone)
	_rebuild_cone(0.0)
	_rumble = Audio.loop_on(self, "rumble_loop", 8.0, 30.0)
	_rumble.bus = "Eruption"
	_rumble.play()
	level.burn.paint(global_position.x, global_position.z, 4.0)
	level.hud.toast("MINI VOLCANO! The ground is rising!")
	level.scare_near(global_position, 25.0)


func debug_info() -> String:
	var total := _dists[_dists.size() - 1] if _dists.size() > 0 else 0.0
	var river_verts := 0
	for c in get_children():
		if c is MeshInstance3D and c.material_override == _river_mat and c.mesh:
			river_verts = c.mesh.surface_get_array_len(0)
	return "path %d pts, length %.1f m, reveal %.1f, river verts %d, start y %.2f, end y %.2f, cone at %s" % [
		path.size(), total, _reveal, river_verts, path[0].y if path.size() else 0.0,
		path[path.size() - 1].y if path.size() else 0.0, str(global_position)]


func _grid(r: int, s: int) -> Vector2:
	var rad := R * r / RINGS
	var a := s * TAU / SEGS
	return Vector2(cos(a) * rad, sin(a) * rad)


func _rebuild_cone(k: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in RINGS + 1:
		for s in SEGS:
			var g := _grid(r, s)
			var rad := g.length()
			var lump := sin(s * 1.7 + r * 0.9) * 0.18 * (1.0 - rad / R)
			var y := _base[r * SEGS + s] + (bulge(rad) + lump) * k
			st.add_vertex(Vector3(g.x, y, g.y))
	for r in RINGS:
		for s in SEGS:
			var a := r * SEGS + s
			var b := r * SEGS + (s + 1) % SEGS
			var c := (r + 1) * SEGS + s
			var d := (r + 1) * SEGS + (s + 1) % SEGS
			st.add_index(a)
			st.add_index(c)
			st.add_index(b)
			st.add_index(b)
			st.add_index(c)
			st.add_index(d)
	st.generate_normals()
	_cone.mesh = st.commit()


func _physics_process(delta: float) -> void:
	_t += delta
	if not _erupted:
		var k := clampf(_t / RISE, 0.0, 1.0)
		k = 1.0 - pow(1.0 - k, 3.0)
		_rebuild_cone(k)
		level.cam.shake = maxf(level.cam.shake, 0.55)
		if fmod(_t, 0.25) < delta:
			var a := randf() * TAU
			level.puff(global_position + Vector3(cos(a) * R * 0.8, _base[0] + 0.5, sin(a) * R * 0.8), "smoke")
		_launch_player_if_on_top(k)
		if _t >= RISE:
			_erupt()
		return
	_update_flow(delta)
	_update_bombs(delta)
	_update_cooling(delta)


func _launch_player_if_on_top(_k: float) -> void:
	var p := level.player
	var d := Vector2(p.position.x - global_position.x, p.position.z - global_position.z)
	if d.length() < R * 0.8 and p.grounded:
		var out := Vector3(d.x, 0, d.y).normalized() if d.length() > 0.1 else Vector3.FORWARD
		p.push(Vector3(0, 15.0, 0) + out * 7.0)


func _erupt() -> void:
	_erupted = true
	var terrain := level.terrain
	terrain.add_bulge(global_position.x, global_position.z, R)
	var top := terrain.get_height(global_position.x, global_position.z)
	Audio.sfx_at("eruption", global_position + Vector3(0, top, 0), 14.0, 1.15, 0.05, 0.0, "Eruption", 40.0)
	level.cam.shake = 1.0
	level.burn.paint(global_position.x, global_position.z, R + 1.5)

	var pool := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = CRATER * 0.95
	cyl.bottom_radius = CRATER * 0.7
	cyl.height = 0.6
	pool.mesh = cyl
	var lava := ShaderMaterial.new()
	lava.shader = load("res://shaders/lava.gdshader")
	lava.set_shader_parameter("heat", 1.0)
	lava.set_shader_parameter("wobble", 0.0)
	lava.set_shader_parameter("noise_scale", 0.9)
	pool.material_override = lava
	pool.position = Vector3(0, top + 0.6, 0)
	add_child(pool)

	_fountain = PropFactory.make_eruption()
	_fountain.amount = 140
	_fountain.emission_sphere_radius = 0.9
	_fountain.initial_velocity_min = 12.0
	_fountain.initial_velocity_max = 20.0
	_fountain.scale_amount_min = 0.8
	_fountain.scale_amount_max = 1.8
	_fountain.position = Vector3(0, top + 0.8, 0)
	add_child(_fountain)
	_fountain.emitting = true
	_smoke = PropFactory.make_smoke(0.8, 18)
	_smoke.position = Vector3(0, top + 3.0, 0)
	add_child(_smoke)
	_smoke.emitting = true
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.45, 0.1)
	_light.light_energy = 5.0
	_light.omni_range = 28.0
	_light.position = Vector3(0, top + 3.0, 0)
	add_child(_light)

	for i in 8:
		var bomb := MeshInstance3D.new()
		bomb.mesh = PropFactory._sphere(0.45, 12, 6)
		bomb.material_override = lava
		var trail := PropFactory.make_fire(0.6)
		bomb.add_child(trail)
		add_child(bomb)
		trail.emitting = true
		bomb.position = Vector3(0, top + 1.0, 0)
		var a := randf() * TAU
		var sp := randf_range(6.0, 13.0)
		_bombs.append([bomb, Vector3(cos(a) * sp, randf_range(14.0, 20.0), sin(a) * sp)])

	_build_river()
	_front_node = Node3D.new()
	add_child(_front_node)
	_crackle = Audio.loop_on(_front_node, "fire_loop", 8.0, 18.0)
	_crackle.play()
	level.hud.toast("KABOOM! A river of lava heads for the sea!")


func _build_river() -> void:
	if path.size() < 2:
		return
	var terrain := level.terrain
	_dists.resize(path.size())
	_widths.resize(path.size())
	var d := 0.0
	for i in path.size():
		if i > 0:
			d += Vector2(path[i].x - path[i - 1].x, path[i].z - path[i - 1].z).length()
		_dists[i] = d
		_widths[i] = 1.6 + minf(d * 0.04, 2.0) + 0.4 * sin(i * 0.37)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := 5
	for i in path.size():
		var a := path[maxi(i - 1, 0)]
		var b := path[mini(i + 1, path.size() - 1)]
		var tan := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
		var side := Vector3(-tan.z, 0, tan.x)
		for c in cols:
			var across := -1.0 + 2.0 * c / (cols - 1)
			var p := path[i] - global_position + side * across * _widths[i]
			var wx := p.x + global_position.x
			var wz := p.z + global_position.z
			var y := maxf(terrain.get_height(wx, wz), IslandTerrain.WATER_LEVEL - 0.2) + 0.18
			st.set_uv(Vector2(_dists[i], (across + 1.0) * 0.5))
			st.add_vertex(Vector3(p.x, y, p.z))
	for i in path.size() - 1:
		for c in cols - 1:
			var v0 := i * cols + c
			var v1 := v0 + 1
			var v2 := v0 + cols
			var v3 := v2 + 1
			st.add_index(v0)
			st.add_index(v1)
			st.add_index(v2)
			st.add_index(v1)
			st.add_index(v3)
			st.add_index(v2)
	st.generate_normals()
	var river := MeshInstance3D.new()
	river.mesh = st.commit()
	_river_mat = ShaderMaterial.new()
	_river_mat.shader = load("res://shaders/lava_river.gdshader")
	river.material_override = _river_mat
	river.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(river)


func _update_flow(delta: float) -> void:
	if path.size() < 2 or _river_mat == null:
		return
	var total := _dists[_dists.size() - 1]
	if _reveal < total:
		_reveal = minf(total, _reveal + FLOW_SPEED * delta * clampf(0.4 + (_t - RISE), 0.4, 1.0))
		_river_mat.set_shader_parameter("reveal", _reveal)
		while _front_i < path.size() - 1 and _dists[_front_i] < _reveal:
			var p := path[_front_i]
			if _front_i % 2 == 0:
				level.burn.paint(p.x, p.z, _widths[_front_i] * 1.3)
				level.ignite_radius(p, _widths[_front_i] + 2.5)
			_front_i += 1
		var front := path[_front_i]
		_front_node.global_position = front + Vector3(0, 1.0, 0)
		level.scare_near(front, 14.0)
		level.melt_near(front, _widths[_front_i] + 2.0)
		if not _reached_sea and front.y < -0.3:
			_reached_sea = true
			for k in 6:
				level.puff(front + Vector3(randf_range(-3, 3), 0.6, randf_range(-3, 3)), "steam")
			Audio.sfx_at("steam", front, 12.0, 0.7, 0.05, 0.0, "Eruption", 30.0)
			Audio.sfx_at("splash", front, 10.0, 0.6, 0.05, 0.0, "Eruption", 30.0)
			var hiss := PropFactory.make_steam()
			hiss.amount = 60
			hiss.emission_sphere_radius = 3.0
			hiss.scale_amount_max = 4.0
			add_child(hiss)
			hiss.global_position = front + Vector3(0, 0.5, 0)
			hiss.emitting = true
			get_tree().create_timer(10.0).timeout.connect(func(): hiss.emitting = false)
			level.hud.toast("SSSSSS! The lava hits the sea!")
		_boom_t -= delta
		if _boom_t <= 0.0:
			_boom_t = randf_range(1.2, 2.6)
			Audio.sfx_at("boom", front, 6.0, randf_range(1.1, 1.4), 0.05, 0.0, "Eruption", 25.0)
	elif _flow_done_t < 0.0:
		_flow_done_t = _t
	# A molten river is a hot bath for the lava blob.
	if _cool < 0.5:
		var pl := level.player
		var i0 := maxi(0, _front_i - 400)
		for i in range(i0, _front_i, 3):
			if Vector2(pl.position.x - path[i].x, pl.position.z - path[i].z).length() < _widths[i] + 0.5:
				pl.heat.add_fuel(30.0 * delta)
				if not _bathed:
					_bathed = true
					level.hud.toast("Lava bath! Soaking up the heat!")
				break


func _update_bombs(delta: float) -> void:
	var still := []
	for b in _bombs:
		var node: MeshInstance3D = b[0]
		var vel: Vector3 = b[1]
		vel.y -= 25.0 * delta
		node.position += vel * delta
		b[1] = vel
		var gp := node.global_position
		if gp.y <= level.terrain.get_height(gp.x, gp.z) + 0.3:
			level.ignite_radius(gp, 3.5)
			level.burn.paint(gp.x, gp.z, 3.0)
			level.puff(gp + Vector3(0, 0.5, 0), "smoke")
			Audio.sfx_at("boom", gp, 4.0, 1.5, 0.1, 0.0, "Eruption", 18.0)
			node.queue_free()
		else:
			still.append(b)
	_bombs = still


func _update_cooling(delta: float) -> void:
	if _flow_done_t < 0.0:
		return
	var since := _t - _flow_done_t
	if since > 3.0 and _fountain and _fountain.emitting:
		_fountain.emitting = false
	if since > 6.0:
		_cool = minf(1.0, _cool + delta / 14.0)
		_river_mat.set_shader_parameter("cool", _cool)
		_light.light_energy = 5.0 * (1.0 - _cool) + 0.4
		_rumble.volume_db = lerpf(_rumble.volume_db, -60.0, delta * 0.5)
		_crackle.volume_db = lerpf(_crackle.volume_db, -60.0, delta * 0.5)
		if _cool >= 1.0:
			_rumble.stop()
			_crackle.stop()
			if _smoke:
				_smoke.amount = 8
			set_physics_process(false)
