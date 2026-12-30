class_name PropFactory
extends RefCounted
## Builds stylized, smooth props and particle effects from primitive meshes.
## Meshes are merged and cached so each prop is a single draw.

static var _cache: Dictionary = {}


static func _mat(key: String, color: Color, rough: float = 0.85) -> StandardMaterial3D:
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	_cache[key] = m
	return m


static func burning_material() -> StandardMaterial3D:
	if _cache.has("burning"):
		return _cache["burning"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.3, 0.08, 0.02)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.38, 0.05)
	m.emission_energy_multiplier = 1.1
	_cache["burning"] = m
	return m


static func charred_material() -> StandardMaterial3D:
	return _mat("charred", Color(0.06, 0.05, 0.045), 1.0)


## parts: Array of [Mesh, Transform3D, Material]. Merges into one mesh, one surface per material.
static func _merge(parts: Array) -> ArrayMesh:
	var am := ArrayMesh.new()
	var by_mat := {}
	var order: Array = []
	for part in parts:
		var m: Material = part[2]
		if not by_mat.has(m):
			by_mat[m] = []
			order.append(m)
		by_mat[m].append(part)
	for m in order:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for part in by_mat[m]:
			st.append_from(part[0], 0, part[1])
		st.set_material(m)
		st.commit(am)
	return am


static func _sphere(r: float, segs: int = 16, rings: int = 8) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = segs
	s.rings = rings
	return s


static func _cone(bottom: float, height: float, top: float = 0.0, segs: int = 8) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.bottom_radius = bottom
	c.top_radius = top
	c.height = height
	c.radial_segments = segs
	c.rings = 1
	return c


# ---------------------------------------------------------------- palms

static func _palm_meshes(variant: int) -> Array:
	var key := "palm%d" % variant
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 100 + variant
	var height := rng.randf_range(4.5, 6.5)
	var lean := rng.randf_range(0.12, 0.35)
	var trunk_mat := _mat("trunk", Color(0.56, 0.41, 0.26))
	var leaf_mat := _mat("leaf", Color(0.18, 0.62, 0.24), 0.7)
	var nut_mat := _mat("nut", Color(0.42, 0.27, 0.12))

	var trunk_parts := []
	var segs := 4
	var seg_h := height / segs
	var pos := Vector3.ZERO
	var basis := Basis()
	for i in segs:
		var cyl := _cone(lerpf(0.3, 0.19, float(i) / segs), seg_h * 1.1, lerpf(0.27, 0.16, float(i + 1) / segs), 10)
		basis = Basis(Vector3(0, 0, 1), -lean * float(i + 1) / segs)
		var center := pos + basis.y * seg_h * 0.5
		trunk_parts.append([cyl, Transform3D(basis, center), trunk_mat])
		pos += basis.y * seg_h

	var parts := trunk_parts.duplicate()
	var frond := _sphere(0.5, 12, 6)
	var fronds := 7
	for j in fronds:
		var ang := j * TAU / fronds + rng.randf_range(-0.2, 0.2)
		var droop := rng.randf_range(0.25, 0.55)
		var fdir := (Vector3(cos(ang), 0.0, sin(ang)) + Vector3(0, -droop, 0)).normalized()
		var fb := Basis.looking_at(fdir, Vector3.UP) * Basis.from_scale(Vector3(0.55, 0.09, 2.8))
		parts.append([frond, Transform3D(fb, pos + fdir * 1.25 + Vector3(0, 0.15, 0)), leaf_mat])
	var nut := _sphere(0.17, 10, 5)
	for j in 3:
		var a := j * TAU / 3.0
		parts.append([nut, Transform3D(Basis(), pos + Vector3(cos(a) * 0.22, -0.2, sin(a) * 0.22)), nut_mat])

	var result := [_merge(parts), _merge(trunk_parts)]
	_cache[key] = result
	return result


# ---------------------------------------------------------------- grass / bushes / huts

static func _grass_mesh(variant: int) -> ArrayMesh:
	var key := "grass%d" % variant
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 200 + variant
	var blade_mat := _mat("blade", Color(0.6, 0.82, 0.3), 0.8)
	var parts := []
	for i in 5:
		var h := rng.randf_range(0.6, 1.1)
		var blade := _cone(0.09, h, 0.0, 5)
		var a := rng.randf() * TAU
		var off := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.05, 0.25)
		var b := Basis(Vector3(-sin(a), 0, cos(a)), rng.randf_range(0.1, 0.45))
		parts.append([blade, Transform3D(b, off + b.y * h * 0.5), blade_mat])
	if variant == 1:
		var petal := _mat("flower_pink", Color(1.0, 0.45, 0.7), 0.6)
		var yellow := _mat("flower_yellow", Color(1.0, 0.85, 0.2), 0.6)
		var f := _sphere(0.12, 10, 5)
		parts.append([f, Transform3D(Basis(), Vector3(0.15, 0.85, 0.05)), petal])
		parts.append([f, Transform3D(Basis(), Vector3(-0.12, 0.7, -0.1)), yellow])
	var m := _merge(parts)
	_cache[key] = m
	return m


static func _bush_mesh(variant: int) -> ArrayMesh:
	var key := "bush%d" % variant
	if _cache.has(key):
		return _cache[key]
	var leaf := _mat("bush", Color(0.15, 0.5, 0.22), 0.75)
	var parts := [
		[_sphere(0.75), Transform3D(Basis.from_scale(Vector3(1, 0.8, 1)), Vector3(0, 0.55, 0)), leaf],
		[_sphere(0.55), Transform3D(Basis(), Vector3(0.6, 0.45, 0.2)), leaf],
		[_sphere(0.5), Transform3D(Basis(), Vector3(-0.5, 0.4, -0.3)), leaf],
	]
	if variant == 1:
		var hibiscus := _mat("hibiscus", Color(0.95, 0.15, 0.2), 0.5)
		var f := _sphere(0.13, 10, 5)
		parts.append([f, Transform3D(Basis(), Vector3(0.3, 1.05, 0.4)), hibiscus])
		parts.append([f, Transform3D(Basis(), Vector3(-0.55, 0.8, 0.1)), hibiscus])
		parts.append([f, Transform3D(Basis(), Vector3(0.85, 0.7, -0.1)), hibiscus])
	var m := _merge(parts)
	_cache[key] = m
	return m


static func _hut_mesh() -> ArrayMesh:
	if _cache.has("hut"):
		return _cache["hut"]
	var wall := _mat("hut_wall", Color(0.82, 0.66, 0.45))
	var roof := _mat("hut_roof", Color(0.88, 0.74, 0.36))
	var door := _mat("hut_door", Color(0.3, 0.18, 0.1))
	var parts := [
		[_cone(1.5, 1.9, 1.5, 14), Transform3D(Basis(), Vector3(0, 0.95, 0)), wall],
		[_cone(2.3, 1.8, 0.05, 14), Transform3D(Basis(), Vector3(0, 2.7, 0)), roof],
	]
	var door_mesh := BoxMesh.new()
	door_mesh.size = Vector3(0.7, 1.2, 0.2)
	parts.append([door_mesh, Transform3D(Basis(), Vector3(0, 0.6, -1.45)), door])
	var m := _merge(parts)
	_cache["hut"] = m
	return m


## Creates a configured Flammable prop of the given kind.
static func make(kind: String, rng: RandomNumberGenerator) -> Flammable:
	var p := Flammable.new()
	p.kind = kind
	var mi := MeshInstance3D.new()
	match kind:
		"palm":
			var pm: Array = _palm_meshes(rng.randi_range(0, 2))
			mi.mesh = pm[0]
			p.charred_mesh = pm[1]
			p.fuel = 7.0
			p.burn_time = 4.0
			p.radius = 0.8
			p.spread_radius = 4.0
			p.ground_burn = 3.5
			p.fire_size = 1.8
			p.fire_height = 4.5
		"bush":
			mi.mesh = _bush_mesh(rng.randi_range(0, 1))
			p.fuel = 4.0
			p.burn_time = 2.5
			p.radius = 1.0
			p.spread_radius = 3.0
			p.ground_burn = 3.0
			p.fire_size = 1.3
			p.fire_height = 0.6
		"hut":
			mi.mesh = _hut_mesh()
			p.fuel = 14.0
			p.burn_time = 5.0
			p.radius = 2.0
			p.spread_radius = 5.0
			p.ground_burn = 5.0
			p.fire_size = 2.6
			p.fire_height = 1.8
		_:
			mi.mesh = _grass_mesh(rng.randi_range(0, 1))
			p.fuel = 2.5
			p.burn_time = 1.6
			p.radius = 0.5
			p.spread_radius = 2.8
			p.ground_burn = 2.5
			p.fire_size = 0.8
			p.fire_height = 0.4
	p.mesh = mi
	p.add_child(mi)
	return p


# ---------------------------------------------------------------- particles

static func _soft_dot() -> Texture2D:
	if _cache.has("soft_dot"):
		return _cache["soft_dot"]
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	_cache["soft_dot"] = t
	return t


static func _particle_quad(key: String, additive: bool, brightness: float) -> QuadMesh:
	if _cache.has(key):
		return _cache[key]
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _soft_dot()
	m.albedo_color = Color(brightness, brightness, brightness, 1.0)
	m.no_depth_test = false
	q.material = m
	_cache[key] = q
	return q


static func _ramp(colors: Array, offsets: Array) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(offsets)
	g.colors = PackedColorArray(colors)
	return g


static func _shrink_curve() -> Curve:
	if _cache.has("shrink_curve"):
		return _cache["shrink_curve"]
	var c := Curve.new()
	c.add_point(Vector2(0.0, 0.5))
	c.add_point(Vector2(0.25, 1.0))
	c.add_point(Vector2(1.0, 0.1))
	_cache["shrink_curve"] = c
	return c


static func make_fire(size: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = int(10 + 14 * size)
	p.lifetime = 0.85
	p.mesh = _particle_quad("fire_quad", true, 0.9)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.5 * size
	p.direction = Vector3.UP
	p.spread = 15.0
	p.gravity = Vector3(0, 3.0, 0)
	p.initial_velocity_min = 1.0 * size
	p.initial_velocity_max = 2.2 * size
	p.scale_amount_min = 0.8 * size
	p.scale_amount_max = 1.5 * size
	p.scale_amount_curve = _shrink_curve()
	p.color_ramp = _ramp(
		[Color(1.0, 0.95, 0.5, 1.0), Color(1.0, 0.5, 0.08, 0.9), Color(0.8, 0.15, 0.03, 0.5), Color(0.2, 0.05, 0.02, 0.0)],
		[0.0, 0.3, 0.65, 1.0])
	return p


static func make_smoke(size: float, amount: int = 24) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = 6.0
	p.mesh = _particle_quad("smoke_quad", false, 1.0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 1.5 * size
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3(0.6, 0.8, 0.2)
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 3.0
	p.scale_amount_min = 3.0 * size
	p.scale_amount_max = 5.0 * size
	p.color_ramp = _ramp(
		[Color(0.45, 0.42, 0.4, 0.0), Color(0.5, 0.47, 0.45, 0.55), Color(0.7, 0.7, 0.7, 0.0)],
		[0.0, 0.2, 1.0])
	return p


static func make_steam() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 30
	p.lifetime = 1.4
	p.emitting = false
	p.mesh = _particle_quad("steam_quad", false, 0.8)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 1.0
	p.direction = Vector3.UP
	p.spread = 25.0
	p.gravity = Vector3(0, 2.0, 0)
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 4.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.2
	p.color_ramp = _ramp(
		[Color(1, 1, 1, 0.0), Color(0.95, 0.97, 1.0, 0.7), Color(1, 1, 1, 0.0)],
		[0.0, 0.15, 1.0])
	return p


static func make_embers() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 40
	p.lifetime = 1.3
	p.mesh = _particle_quad("ember_quad", true, 2.5)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.8
	p.direction = Vector3.UP
	p.spread = 60.0
	p.gravity = Vector3(0, -4.0, 0)
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 4.0
	p.scale_amount_min = 0.12
	p.scale_amount_max = 0.3
	p.color_ramp = _ramp(
		[Color(1.0, 0.9, 0.4, 1.0), Color(1.0, 0.4, 0.05, 0.8), Color(0.5, 0.1, 0.02, 0.0)],
		[0.0, 0.5, 1.0])
	return p
