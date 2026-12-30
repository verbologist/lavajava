class_name CoffeeMachines
extends RefCounted
## LavaJava coffee makers. Each holds a living MINIATURE of the level's island whose
## volcano is the machine's heating element. Every machine also carries a brewing
## TIMELINE that follows the real physics of that brewer:
##   drip      reservoir -> heated riser tube -> showerhead -> grounds -> carafe
##   iced      hot plate melts the frozen coffee from the bottom up
##   espresso  boiler pressure climbs to 9 bar -> water forced through the puck -> cups
##   siphon    vapour pressure pushes water up; heat off -> vacuum draws coffee down
##   percolator  boiling water geysers up a tube, rains over grounds, drips back
##
## make(kind, terrain, data) -> Node3D with metadata:
##   "peak"      local point of the miniature volcano (the intro camera dives into it)
##   "focus"     local point the cinematic camera frames
##   "timeline"  Array of steps (see Kitchen.apply_timeline); t = 0 is the "before" state
##   "length"    seconds the brew takes
##   "diorama"   the miniature island

const COFFEE := Color(0.22, 0.11, 0.05)
const WATER := Color(0.62, 0.8, 0.92, 0.5)


static func m(key: String, c: Color, rough: float = 0.5) -> StandardMaterial3D:
	return PropFactory._mat(key, c, rough)


static func steel() -> StandardMaterial3D:
	if PropFactory._cache.has("lj_steel"):
		return PropFactory._cache["lj_steel"]
	var s := StandardMaterial3D.new()
	s.albedo_color = Color(0.82, 0.82, 0.84)
	s.metallic = 0.92
	s.roughness = 0.24
	PropFactory._cache["lj_steel"] = s
	return s


static func black_plastic() -> StandardMaterial3D:
	if PropFactory._cache.has("lj_black"):
		return PropFactory._cache["lj_black"]
	var s := StandardMaterial3D.new()
	s.albedo_color = Color(0.06, 0.06, 0.07)
	s.roughness = 0.32
	s.metallic_specular = 0.6
	PropFactory._cache["lj_black"] = s
	return s


static func clear_glass() -> StandardMaterial3D:
	if PropFactory._cache.has("lj_glass"):
		return PropFactory._cache["lj_glass"]
	var g := StandardMaterial3D.new()
	g.albedo_color = Color(0.97, 0.98, 1.0, 0.09)
	g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	g.roughness = 0.02
	g.metallic_specular = 1.0
	g.rim_enabled = true
	g.rim = 0.35
	g.rim_tint = 0.0
	g.cull_mode = BaseMaterial3D.CULL_DISABLED
	PropFactory._cache["lj_glass"] = g
	return g


## Each liquid gets its own material so the timeline can change its colour.
static func liquid(c: Color) -> StandardMaterial3D:
	var l := StandardMaterial3D.new()
	l.albedo_color = c
	l.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if c.a < 0.99 else BaseMaterial3D.TRANSPARENCY_DISABLED
	l.roughness = 0.08
	l.metallic_specular = 0.6
	if c.a < 0.99:
		l.refraction_enabled = true
		l.refraction_scale = 0.02
	return l


static func coffee() -> StandardMaterial3D:
	var c := liquid(Color(COFFEE.r, COFFEE.g, COFFEE.b, 1.0))
	c.roughness = 0.25
	c.emission_enabled = true
	c.emission = Color(0.3, 0.13, 0.05)
	c.emission_energy_multiplier = 0.25
	return c


static func _mesh(parent: Node3D, parts: Array) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = PropFactory.merge(parts)
	parent.add_child(mi)
	return mi


static func _glass(parent: Node3D, mesh: Mesh, pos: Vector3, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = clear_glass()
	mi.position = pos
	mi.scale = scl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## A liquid volume that fills from its base: returns the pivot (scale.y = level 0..1).
static func _vol(parent: Node3D, mesh: Mesh, height: float, base: Vector3, mat: Material, level: float = 0.0) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = base
	parent.add_child(pivot)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position.y = height * 0.5
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(mi)
	pivot.scale = Vector3(1, maxf(level, 0.001), 1)
	return pivot


## A volume that shrinks from its BOTTOM (pivot at the top) — melting frozen coffee.
static func _vol_top(parent: Node3D, mesh: Mesh, height: float, top: Vector3, mat: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = top
	parent.add_child(pivot)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position.y = -height * 0.5
	pivot.add_child(mi)
	return pivot


static func _label(parent: Node3D, text: String, pos: Vector3, color: Color, size: int = 90) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.01
	l.modulate = color
	l.outline_size = 10
	l.outline_modulate = Color(0, 0, 0, 0.45)
	l.position = pos
	parent.add_child(l)
	return l


static func _handle(parent: Node3D, pos: Vector3, r: float, mat: Material, tilt: float = 0.0) -> void:
	var h := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = r * 0.72
	t.outer_radius = r
	h.mesh = t
	h.material_override = mat
	h.rotation = Vector3(PI * 0.5, 0, tilt)
	h.position = pos
	parent.add_child(h)


static func _cup(parent: Node3D, pos: Vector3, r: float) -> void:
	var glaze := m("cup_cream", Color(0.93, 0.9, 0.84), 0.3)
	var brown := m("cup_glaze_brown", Color(0.42, 0.26, 0.15), 0.3)
	_mesh(parent, [
		[PropFactory._cone(r * 0.85, r * 1.3, r, 28), PropFactory._t(pos + Vector3(0, r * 0.65, 0)), glaze],
		[PropFactory._cone(r * 0.86, r * 0.45, r * 0.9, 28), PropFactory._t(pos + Vector3(0, r * 0.23, 0)), brown],
	])
	_handle(parent, pos + Vector3(r * 1.05, r * 0.7, 0), r * 0.38, glaze)


# ---------------------------------------------------------------- the LavaJava brand badge

## The LavaJava wordmark (assets/brand/lavajava_logo.png) on a charcoal badge with a brass rim.
static func brand(parent: Node3D, pos: Vector3, s: float = 1.0, rot: Vector3 = Vector3.ZERO, tagline: String = "") -> Node3D:
	var b := Node3D.new()
	b.position = pos
	b.rotation = rot
	b.scale = Vector3.ONE * s
	parent.add_child(b)
	var plate := m("brand_plate2", Color(0.1, 0.1, 0.12), 0.25)
	var brass := m("brass", Color(0.86, 0.66, 0.3), 0.22)
	var face := Basis(Vector3(1, 0, 0), PI * 0.5)
	_mesh(b, [
		PropFactory.box(Vector3(3.9, 1.32, 0.1), Vector3(0, 0, -0.02), brass),
		[PropFactory._cone(0.66, 0.1, 0.66, 24), Transform3D(face, Vector3(-1.95, 0, -0.02)), brass],
		[PropFactory._cone(0.66, 0.1, 0.66, 24), Transform3D(face, Vector3(1.95, 0, -0.02)), brass],
		PropFactory.box(Vector3(3.9, 1.12, 0.14), Vector3(0, 0, 0.02), plate),
		[PropFactory._cone(0.56, 0.14, 0.56, 24), Transform3D(face, Vector3(-1.95, 0, 0.02)), plate],
		[PropFactory._cone(0.56, 0.14, 0.56, 24), Transform3D(face, Vector3(1.95, 0, 0.02)), plate],
	])
	var logo := Sprite3D.new()
	logo.texture = load("res://assets/brand/lavajava_logo.png")
	logo.pixel_size = 4.6 / 780.0
	logo.position = Vector3(0, 0.02, 0.1)
	logo.shaded = false
	logo.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	b.add_child(logo)
	if tagline != "":
		var t := _label(b, tagline, Vector3(0, -0.95, 0.06), Color(0.95, 0.85, 0.65), 44)
		t.outline_size = 6
	return b


# ---------------------------------------------------------------- particle helpers

static func bubbles(parent: Node3D, pos: Vector3, radius: float, rise: float, amount: int = 40) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = clampf(rise / 2.5, 0.3, 3.0)
	var mesh := PropFactory._sphere(0.07, 8, 4)
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(1, 1, 1, 0.55)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.roughness = 0.05
	mesh.material = bm
	p.mesh = mesh
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius
	p.direction = Vector3.UP
	p.spread = 8.0
	p.gravity = Vector3(0, 1.0, 0)
	p.initial_velocity_min = 1.8
	p.initial_velocity_max = 3.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.6
	p.position = pos
	p.emitting = false
	parent.add_child(p)
	return p


static func drips(parent: Node3D, pos: Vector3, fall: float, c: Color, amount: int = 90, spread: float = 1.5) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = clampf(sqrt(2.0 * maxf(fall, 0.3) / 18.0), 0.15, 1.2)
	p.mesh = PropFactory._particle_quad("drop_%s" % c.to_html(), false, 1.0)
	p.direction = Vector3.DOWN
	p.spread = spread
	p.gravity = Vector3(0, -18, 0)
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.6
	p.scale_amount_min = 0.08
	p.scale_amount_max = 0.16
	p.color_ramp = PropFactory._ramp([c, c], [0.0, 1.0])
	p.position = pos
	p.emitting = false
	parent.add_child(p)
	return p


static func steam_at(parent: Node3D, pos: Vector3, size: float = 1.0, amount: int = 24) -> CPUParticles3D:
	var p := PropFactory.make_steam()
	p.amount = amount
	p.emission_sphere_radius = 0.4 * size
	p.scale_amount_min = 0.8 * size
	p.scale_amount_max = 2.0 * size
	p.initial_velocity_min = 1.2
	p.initial_velocity_max = 2.4
	p.position = pos
	p.emitting = false
	parent.add_child(p)
	return p


static func geyser(parent: Node3D, pos: Vector3, height: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 70
	p.lifetime = 0.55
	p.mesh = PropFactory._particle_quad("water_quad", false, 1.0)
	p.direction = Vector3.UP
	p.spread = 3.0
	p.gravity = Vector3(0, -6.0, 0)
	p.initial_velocity_min = height / 0.5
	p.initial_velocity_max = height / 0.45
	p.scale_amount_min = 0.1
	p.scale_amount_max = 0.22
	p.color_ramp = PropFactory._ramp([Color(0.9, 0.96, 1.0, 0.9), Color(0.9, 0.96, 1.0, 0.4)], [0.0, 1.0])
	p.position = pos
	p.emitting = false
	parent.add_child(p)
	return p


# ---------------------------------------------------------------- timeline steps

static func step_level(node: Node3D, t0: float, t1: float, from: float, to: float) -> Dictionary:
	return {"k": "level", "node": node, "t0": t0, "t1": t1, "from": from, "to": to}


static func step_emit(node: CPUParticles3D, t0: float, t1: float) -> Dictionary:
	return {"k": "emit", "node": node, "t0": t0, "t1": t1}


static func step_color(mat: StandardMaterial3D, t0: float, t1: float, from: Color, to: Color) -> Dictionary:
	return {"k": "color", "mat": mat, "t0": t0, "t1": t1, "from": from, "to": to}


static func step_light(node: Light3D, t0: float, t1: float, from: float, to: float) -> Dictionary:
	return {"k": "light", "node": node, "t0": t0, "t1": t1, "from": from, "to": to}


static func step_rot(node: Node3D, t0: float, t1: float, from: float, to: float) -> Dictionary:
	return {"k": "rot", "node": node, "t0": t0, "t1": t1, "from": from, "to": to}


static func step_scale(node: Node3D, t0: float, t1: float, from: float, to: float) -> Dictionary:
	return {"k": "scale", "node": node, "t0": t0, "t1": t1, "from": from, "to": to}


# ======================================================================= the miniature island

## A tiny copy of the island (same height field), with sea, palms, and a glowing volcano.
static func diorama(terrain: IslandTerrain, data: Dictionary, radius: float) -> Node3D:
	var root := Node3D.new()
	var res := 46
	var half := terrain.size * 0.5 * 0.9
	var hs := radius / half * 1.8               # exaggerated relief, like a model
	var pal: Dictionary = data.get("palette", {})
	var sand: Color = pal.get("sand", Color(0.94, 0.85, 0.62))
	var grass: Color = pal.get("grass", Color(0.38, 0.74, 0.3))
	var dark: Color = pal.get("grass_dark", Color(0.2, 0.52, 0.22))
	var rock: Color = pal.get("rock", Color(0.32, 0.25, 0.23))
	var snow: Color = pal.get("snow", Color.WHITE)
	var snow_h: float = pal.get("snow_height", 999.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var idx := {}
	var n := 0
	for iz in res + 1:
		for ix in res + 1:
			var u := ix / float(res) * 2.0 - 1.0
			var v := iz / float(res) * 2.0 - 1.0
			if u * u + v * v > 1.0:
				continue
			var wx := u * half
			var wz := v * half
			var h := terrain.get_height(wx, wz)
			var y := h * hs * (0.5 if h < 0.0 else 1.0)
			var c := sand
			if h > 1.2:
				c = dark.lerp(grass, 0.5 + 0.5 * sin(wx * 0.2) * cos(wz * 0.17))
			if h > 12.0:
				c = c.lerp(rock, clampf((h - 12.0) / 6.0, 0.0, 1.0))
			if h > snow_h:
				c = snow
			if h < 0.0:
				c = sand.darkened(0.25)
			st.set_color(c)
			st.add_vertex(Vector3(u * radius, y, v * radius))
			idx[Vector2i(ix, iz)] = n
			n += 1
	for iz in res:
		for ix in res:
			var a = idx.get(Vector2i(ix, iz))
			var b = idx.get(Vector2i(ix + 1, iz))
			var c2 = idx.get(Vector2i(ix, iz + 1))
			var d = idx.get(Vector2i(ix + 1, iz + 1))
			if a != null and b != null and c2 != null:
				st.add_index(a)
				st.add_index(b)
				st.add_index(c2)
			if b != null and d != null and c2 != null:
				st.add_index(b)
				st.add_index(d)
				st.add_index(c2)
	st.generate_normals()
	var ground := MeshInstance3D.new()
	ground.mesh = st.commit()
	var gm := StandardMaterial3D.new()
	gm.vertex_color_use_as_albedo = true
	gm.roughness = 0.85
	ground.material_override = gm
	root.add_child(ground)
	root.set_meta("ground", ground)
	var sea := MeshInstance3D.new()
	sea.mesh = PropFactory._cone(radius * 1.02, 0.06, radius * 1.02, 48)
	var sm := StandardMaterial3D.new()
	var wc: Array = data.get("water", [Color(0.25, 0.82, 0.85), Color(0.02, 0.32, 0.55)])
	sm.albedo_color = Color(wc[0].r, wc[0].g, wc[0].b, 0.72)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.roughness = 0.05
	sm.emission_enabled = true
	sm.emission = wc[0]
	sm.emission_energy_multiplier = 0.25
	sea.material_override = sm
	sea.position.y = 0.02
	root.add_child(sea)
	root.set_meta("sea_mat", sm)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(data.get("seed", 1)) * 7
	var trunk := m("mini_trunk", Color(0.45, 0.3, 0.18))
	var leaf := m("mini_leaf_%s" % dark.to_html(), dark.lerp(Color(0.1, 0.45, 0.15), 0.5), 0.7)
	var parts := []
	var placed := 0
	for t in 400:
		if placed >= 28:
			break
		var u := rng.randf_range(-1, 1)
		var v := rng.randf_range(-1, 1)
		if u * u + v * v > 0.8:
			continue
		var h := terrain.get_height(u * half, v * half)
		if h < 1.0 or h > 9.0:
			continue
		var base := Vector3(u * radius, h * hs, v * radius)
		var th := radius * rng.randf_range(0.07, 0.11)
		parts.append([PropFactory._cone(radius * 0.008, th, radius * 0.005, 5), PropFactory._t(base + Vector3(0, th * 0.5, 0)), trunk])
		parts.append([PropFactory._sphere(radius * 0.03, 8, 4), PropFactory._t(base + Vector3(0, th, 0), Vector3(1.6, 0.45, 1.6)), leaf])
		placed += 1
	if not parts.is_empty():
		_mesh(root, parts)
	var peak := Vector3(0, terrain.get_height(0, 0) * hs, 0)
	var lava := PropFactory.emissive("mini_lava", Color(1.0, 0.42, 0.06), 4.0)
	var glow := MeshInstance3D.new()
	glow.mesh = PropFactory._cone(radius * 0.06, radius * 0.02, radius * 0.06, 16)
	glow.material_override = lava
	glow.position = peak + Vector3(0, radius * 0.01, 0)
	root.add_child(glow)
	for k in 3:  # lava streaks running down the cone
		var a := k * TAU / 3.0 + 0.4
		var streak := MeshInstance3D.new()
		streak.mesh = PropFactory._sphere(radius * 0.03, 8, 4)
		streak.material_override = lava
		streak.position = peak + Vector3(cos(a) * radius * 0.07, -radius * 0.02, sin(a) * radius * 0.07)
		streak.scale = Vector3(1, 0.4, 2.2)
		streak.rotation.y = -a + PI * 0.5
		root.add_child(streak)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.5, 0.15)
	light.light_energy = 2.0
	light.omni_range = radius * 1.5
	light.position = peak + Vector3(0, radius * 0.15, 0)
	root.add_child(light)
	var steam := PropFactory.make_steam()
	steam.amount = 14
	steam.emission_sphere_radius = radius * 0.05
	steam.scale_amount_min = radius * 0.15
	steam.scale_amount_max = radius * 0.3
	steam.initial_velocity_min = radius * 0.3
	steam.initial_velocity_max = radius * 0.6
	steam.position = peak + Vector3(0, radius * 0.05, 0)
	root.add_child(steam)
	root.set_meta("steam", steam)
	root.set_meta("peak", peak)
	root.set_meta("radius", radius)
	root.set_meta("light", light)
	return root


## The finale: the miniature island is burned black with glowing cracks.
static func char_diorama(d: Node3D) -> void:
	var ground: MeshInstance3D = d.get_meta("ground")
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/charred_mini.gdshader")
	sm.set_shader_parameter("radius", d.get_meta("radius"))
	sm.set_shader_parameter("peak_y", (d.get_meta("peak") as Vector3).y)
	ground.material_override = sm


static func make(kind: String, terrain: IslandTerrain, data: Dictionary) -> Node3D:
	var root := Node3D.new()
	var spec: Array
	match kind:
		"drip":
			spec = _drip(root)
		"iced":
			spec = _iced(root)
		"espresso":
			spec = _espresso(root)
		"siphon":
			spec = _siphon(root)
		_:
			spec = _percolator(root)
	var slot: Vector3 = spec[0]
	var d := diorama(terrain, data, spec[1])
	d.position = slot
	root.add_child(d)
	root.set_meta("diorama", d)
	root.set_meta("peak", slot + d.get_meta("peak"))
	var tl: Array = []
	var heat: OmniLight3D = d.get_meta("light")
	var dsteam: CPUParticles3D = d.get_meta("steam")
	match kind:
		"drip":
			tl = _tl_drip(root, heat)
		"iced":
			tl = _tl_iced(root, heat)
		"espresso":
			tl = _tl_espresso(root, heat)
		"siphon":
			tl = _tl_siphon(root, heat)
		_:
			tl = _tl_percolator(root, heat, d)
	tl.append(step_emit(dsteam, 0.5, 99.0))
	root.set_meta("timeline", tl)
	return root


# ======================================================================= HAWAII — drip machine

static func _drip(root: Node3D) -> Array:
	var black := black_plastic()
	var st := steel()
	_mesh(root, [
		[PropFactory._cone(3.5, 0.6, 3.5, 48), PropFactory._t(Vector3(0, 0.3, 0)), black],
		[PropFactory._cone(3.55, 0.45, 3.55, 48), PropFactory._t(Vector3(0, 0.75, 0)), st],
		[PropFactory._cone(3.3, 0.35, 3.3, 48), PropFactory._t(Vector3(0, 4.15, 0)), black],     # warming plate
		PropFactory.box(Vector3(5.2, 12.8, 2.2), Vector3(0.6, 6.4, -4.0), black),                # column
		[PropFactory._cone(2.9, 2.6, 2.9, 48), PropFactory._t(Vector3(0, 10.6, -0.6)), st],      # brew head
		[PropFactory._cone(3.05, 0.35, 3.05, 48), PropFactory._t(Vector3(0, 12.05, -0.6)), black],
		[PropFactory._cone(2.4, 0.2, 2.4, 40), PropFactory._t(Vector3(0, 9.3, -0.6)), black],
		PropFactory.box(Vector3(1.2, 0.35, 0.1), Vector3(2.4, 1.9, -2.85), PropFactory.emissive("power_led", Color(1.0, 0.25, 0.1), 2.0)),
		PropFactory.box(Vector3(3.2, 0.25, 0.25), Vector3(-2.3, 12.3, -2.6), st),               # water line to head
	])
	# smoked-plastic filter basket so you can see the grounds
	var smoke := StandardMaterial3D.new()
	smoke.albedo_color = Color(0.2, 0.12, 0.08, 0.45)
	smoke.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke.roughness = 0.1
	var basket := MeshInstance3D.new()
	basket.mesh = PropFactory._cone(0.55, 1.7, 2.3, 32)
	basket.material_override = smoke
	basket.position = Vector3(0, 8.35, -0.4)
	root.add_child(basket)
	var grounds := m("drip_grounds", Color(0.55, 0.38, 0.22), 0.95).duplicate()
	var g := MeshInstance3D.new()
	g.mesh = PropFactory._cone(1.1, 0.7, 1.9, 28)
	g.material_override = grounds
	g.position = Vector3(0, 8.3, -0.4)
	root.add_child(g)
	# clear water reservoir at the side, with a riser tube up to the head
	_glass(root, BoxMesh.new(), Vector3(-4.0, 6.2, -2.6), Vector3(2.4, 10.0, 2.4))
	var water := liquid(WATER)
	var tank := _vol(root, PropFactory._cone(1.1, 9.0, 1.1, 4), 9.0, Vector3(-4.0, 1.4, -2.6), water, 1.0)
	tank.get_child(0).rotation.y = PI * 0.25
	tank.get_child(0).scale = Vector3(1.35, 1, 1.35)
	_glass(root, PropFactory._cone(0.22, 11.0, 0.22, 12), Vector3(-2.3, 6.8, -2.6))
	# carafe on the warming plate
	_glass(root, PropFactory._cone(2.1, 3.0, 1.7, 40), Vector3(0, 5.85, 0))
	_handle(root, Vector3(2.3, 5.85, 0), 1.0, black)
	var cof := _vol(root, PropFactory._cone(1.98, 2.6, 1.72, 40), 2.6, Vector3(0, 4.38, 0), coffee())
	brand(root, Vector3(0, 10.6, 2.34), 1.05, Vector3.ZERO, "VOLCANO-BREWED")
	root.set_meta("parts", {"tank": tank, "grounds": grounds, "coffee": cof})
	root.set_meta("focus", Vector3(-1.0, 6.5, 0))
	root.set_meta("length", 10.5)
	return [Vector3(0, 0.95, 0), 2.6]


static func _tl_drip(root: Node3D, heat: OmniLight3D) -> Array:
	var p: Dictionary = root.get_meta("parts")
	var riser := bubbles(root, Vector3(-2.3, 1.8, -2.6), 0.1, 10.0, 60)
	var shower := drips(root, Vector3(0, 9.15, -0.4), 0.6, Color(0.85, 0.93, 1.0, 0.9), 80, 25.0)
	var coffee_drip := drips(root, Vector3(0, 7.45, -0.4), 3.0, Color(0.3, 0.15, 0.06), 70, 1.0)
	var carafe_steam := steam_at(root, Vector3(0, 7.6, 0), 0.8)
	return [
		step_light(heat, 0.0, 1.6, 2.0, 6.0),                                   # volcano heats the plate
		step_emit(riser, 1.0, 8.6),                                              # hot water bubbles up the riser
		step_level(p["tank"], 1.2, 8.6, 1.0, 0.12),                              # reservoir drains
		step_emit(shower, 1.8, 8.8),                                             # showerhead rains on the grounds
		step_color(p["grounds"], 2.0, 4.0, Color(0.55, 0.38, 0.22), Color(0.16, 0.08, 0.04)),  # grounds bloom wet
		step_emit(coffee_drip, 2.6, 9.4),                                        # coffee drips through
		step_level(p["coffee"], 2.9, 9.6, 0.0, 1.0),                             # carafe fills
		step_emit(carafe_steam, 4.0, 99.0),
	]


# ======================================================================= ICELAND — iced coffee on a volcano hot plate

static func _iced(root: Node3D) -> Array:
	_glass(root, PropFactory._cone(2.9, 10.4, 3.5, 48), Vector3(0, 5.4, 0))
	_glass(root, PropFactory._cone(2.92, 0.15, 2.92, 48), Vector3(0, 4.45, 0))        # glass hot plate
	var liquid_coffee := _vol(root, PropFactory._cone(2.95, 4.4, 3.3, 48), 4.4, Vector3(0, 4.55, 0), coffee())
	var frozen := StandardMaterial3D.new()
	frozen.albedo_color = Color(0.62, 0.46, 0.33, 0.95)
	frozen.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	frozen.roughness = 0.35
	frozen.rim_enabled = true
	frozen.rim = 0.9
	var ice_block := _vol_top(root, PropFactory._cone(2.95, 4.6, 3.3, 48), 4.6, Vector3(0, 9.15, 0), frozen)
	var cubes := Node3D.new()
	root.add_child(cubes)
	for i in 7:
		var c := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3.ONE * 1.2
		c.mesh = b
		c.material_override = PropFactory.ice_material()
		c.position = Vector3(cos(i * 1.1) * 1.6, 9.5 + (i % 2) * 0.5, sin(i * 1.1) * 1.6)
		c.rotation = Vector3(i * 0.4, i * 0.7, i * 0.2)
		cubes.add_child(c)
	var kraft := m("kraft", Color(0.72, 0.58, 0.4), 0.9)
	_mesh(root, [
		[PropFactory._cone(0.16, 11.0, 0.16, 10), Transform3D(Basis(Vector3(0, 0, 1), 0.22), Vector3(1.4, 8.4, 0.4)), m("straw", Color(0.9, 0.2, 0.25), 0.4)],
		[PropFactory._cone(4.0, 0.25, 4.0, 40), PropFactory._t(Vector3(0, 0.12, 0)), m("coaster", Color(0.3, 0.42, 0.6), 0.8)],
		[PropFactory._cone(3.28, 2.6, 3.42, 48), PropFactory._t(Vector3(0, 7.4, 0)), kraft],                  # cup sleeve
	])
	brand(root, Vector3(0, 7.4, 3.45), 0.95, Vector3(-0.06, 0, 0), "ICED COFFEE")
	root.set_meta("parts", {"coffee": liquid_coffee, "ice_block": ice_block, "cubes": cubes})
	root.set_meta("focus", Vector3(0, 5.5, 0))
	root.set_meta("length", 10.5)
	return [Vector3(0, 0.45, 0), 2.5]


static func _tl_iced(root: Node3D, heat: OmniLight3D) -> Array:
	var p: Dictionary = root.get_meta("parts")
	var melt_bubbles := bubbles(root, Vector3(0, 4.8, 0), 2.2, 1.5, 40)
	var top_steam := steam_at(root, Vector3(0, 10.6, 0), 1.2, 30)
	var tl := [
		step_light(heat, 0.0, 1.6, 2.0, 6.5),                                    # the volcano heats the plate
		step_level(p["ice_block"], 1.2, 8.0, 1.0, 0.001),                        # frozen coffee melts from the bottom up
		step_level(p["coffee"], 1.2, 8.0, 0.0, 0.94),                            # ...becoming liquid coffee underneath
		step_emit(melt_bubbles, 3.0, 99.0),                                      # now it's boiling hot
		step_emit(top_steam, 6.5, 99.0),
	]
	var k := 0
	for c in (p["cubes"] as Node3D).get_children():
		tl.append(step_scale(c, 4.0 + k * 0.4, 8.5 + k * 0.2, 1.0, 0.01))     # floating ice melts last
		k += 1
	return tl


# ======================================================================= ITALY — espresso machine

static func _espresso(root: Node3D) -> Array:
	var st := steel()
	var dark := black_plastic()
	var face := m("gauge_face", Color(0.97, 0.96, 0.92), 0.3)
	var fwd := Basis(Vector3(1, 0, 0), PI * 0.5)
	var parts := [
		PropFactory.box(Vector3(8.2, 0.6, 6.2), Vector3(0, 0.3, 0.4), st),             # plinth
		PropFactory.box(Vector3(8.0, 0.3, 6.0), Vector3(0, 4.15, 0.4), st),            # drip tray
		PropFactory.box(Vector3(10.6, 3.6, 6.6), Vector3(1.3, 11.4, 0.1), st),         # head housing
		PropFactory.box(Vector3(8.0, 6.0, 0.6), Vector3(0, 7.2, -3.0), st),            # back panel
		PropFactory.box(Vector3(0.3, 9.6, 6.6), Vector3(5.9, 4.8, 0.1), st),           # right side frame
		[PropFactory._cone(1.25, 1.2, 1.25, 32), PropFactory._t(Vector3(0, 9.0, 0.6)), st],          # group head
		[PropFactory._cone(1.0, 0.6, 0.9, 32), PropFactory._t(Vector3(0, 8.2, 0.6)), st],            # portafilter
		[PropFactory._cone(0.3, 3.4, 0.38, 16), Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5) * Basis(Vector3(1, 0, 0), 0.25), Vector3(-2.2, 8.1, 1.3)), dark],
		[PropFactory._cone(0.12, 0.6, 0.1, 10), PropFactory._t(Vector3(-0.8, 7.65, 0.6)), st],       # double spout
		[PropFactory._cone(0.12, 0.6, 0.1, 10), PropFactory._t(Vector3(0.8, 7.65, 0.6)), st],
		PropFactory.box(Vector3(1.8, 0.2, 0.3), Vector3(0, 7.9, 0.6), st),
		[PropFactory._cone(0.66, 0.3, 0.66, 32), Transform3D(fwd, Vector3(0, 11.4, 3.38)), st],     # gauge bezel
		[PropFactory._cone(0.58, 0.32, 0.58, 32), Transform3D(fwd, Vector3(0, 11.4, 3.45)), face],
		[PropFactory._cone(0.12, 3.6, 0.12, 10), Transform3D(Basis(Vector3(0, 0, 1), 0.12), Vector3(3.4, 7.6, 2.6)), st],   # steam wand
		PropFactory.box(Vector3(0.5, 1.0, 0.6), Vector3(3.5, 9.3, 2.7), dark),
	]
	for k in 4:
		parts.append([PropFactory._cone(0.22, 0.4, 0.22, 14), Transform3D(fwd, Vector3(-3.4 + k * 1.1 + (2.2 if k > 1 else 0), 11.4, 3.5)), st])
	parts.append([PropFactory._cone(0.75, 0.6, 0.75, 24), Transform3D(fwd, Vector3(4.9, 11.4, 3.5)), st])
	for k in 7:
		parts.append(PropFactory.box(Vector3(7.6, 0.06, 0.12), Vector3(0, 4.32, -2.0 + k * 0.75), dark))
	_mesh(root, parts)
	# glass island chamber (the boiler's heater) and a clear water tank on the right
	_glass(root, BoxMesh.new(), Vector3(0, 2.25, 0.4), Vector3(7.6, 3.5, 5.6))
	_glass(root, BoxMesh.new(), Vector3(4.6, 6.8, -0.6), Vector3(2.2, 5.4, 4.2))
	var tank := _vol(root, BoxMesh.new(), 1.0, Vector3(4.6, 4.3, -0.6), liquid(WATER), 1.0)
	tank.get_child(0).scale = Vector3(2.0, 4.8, 4.0)
	tank.get_child(0).position.y = 2.4
	# pressure gauge needle
	var needle := Node3D.new()
	needle.position = Vector3(0, 11.4, 3.64)
	root.add_child(needle)
	var nm := MeshInstance3D.new()
	var nb := BoxMesh.new()
	nb.size = Vector3(0.06, 0.48, 0.03)
	nm.mesh = nb
	nm.material_override = m("needle_red", Color(0.85, 0.1, 0.08), 0.3)
	nm.position.y = 0.22
	needle.add_child(nm)
	for x in [-0.8, 0.8]:
		_cup(root, Vector3(x, 4.3, 0.6), 0.72)
	for k in 4:
		_cup(root, Vector3(-2.4 + k * 1.6, 13.2, -0.8 + (k % 2) * 0.6), 0.6)
	var cups := []
	var cremas := []
	for x in [-0.8, 0.8]:
		cups.append(_vol(root, PropFactory._cone(0.62, 0.72, 0.7, 28), 0.72, Vector3(x, 4.62, 0.6), coffee()))
		var cr := _vol(root, PropFactory._cone(0.71, 0.08, 0.71, 28), 0.08, Vector3(x, 5.34, 0.6), m("crema", Color(0.78, 0.55, 0.32), 0.6))
		cremas.append(cr)
	brand(root, Vector3(1.3, 10.25, 3.42), 0.95)
	_label(root, "ESPRESSO", Vector3(-2.4, 12.55, 3.42), Color(0.2, 0.18, 0.16), 60)
	root.set_meta("parts", {"tank": tank, "needle": needle, "cups": cups, "cremas": cremas})
	root.set_meta("focus", Vector3(0.5, 7.0, 0.6))
	root.set_meta("length", 10.0)
	return [Vector3(0, 0.65, 0.4), 2.6]


static func _tl_espresso(root: Node3D, heat: OmniLight3D) -> Array:
	var p: Dictionary = root.get_meta("parts")
	var wand := steam_at(root, Vector3(3.6, 5.8, 2.9), 0.7, 30)
	var boil := bubbles(root, Vector3(4.6, 4.6, -0.6), 0.8, 4.5, 30)
	var tl := [
		step_light(heat, 0.0, 1.8, 2.0, 6.0),                                    # volcano boiler heats
		step_emit(boil, 0.8, 8.0),
		step_rot(p["needle"], 0.5, 2.4, 2.2, -0.6),                              # pressure climbs to 9 bar
		step_level(p["tank"], 2.4, 8.0, 1.0, 0.78),                              # water drawn from the tank
		step_rot(p["needle"], 8.2, 9.0, -0.6, 1.6),                              # shot done: pressure drops
		step_emit(wand, 8.4, 9.6),                                               # steam wand purge
	]
	for i in 2:
		var x := -0.8 + i * 1.6
		var shot := drips(root, Vector3(x, 7.3, 0.6), 2.0, Color(0.32, 0.16, 0.06), 30, 0.3)
		tl.append(step_emit(shot, 2.6, 7.8))                                     # forced through the puck
		tl.append(step_level(p["cups"][i], 2.8, 7.9, 0.0, 1.0))
		tl.append(step_level(p["cremas"][i], 6.4, 8.0, 0.0, 1.0))                # crema settles on top
	return tl


# ======================================================================= JAPAN — siphon

static func _siphon(root: Node3D) -> Array:
	var brass := m("brass", Color(0.86, 0.66, 0.3), 0.22)
	brass.metallic = 0.85
	var wood := m("siphon_wood", Color(0.36, 0.17, 0.09), 0.4)
	var stone := m("plate_stone", Color(0.85, 0.82, 0.74), 0.8)
	var cloth := m("filter_cloth", Color(0.55, 0.42, 0.28), 0.95)
	_mesh(root, [
		[PropFactory._cone(3.6, 0.5, 3.3, 48), PropFactory._t(Vector3(0, 0.25, 0)), stone],
		PropFactory.box(Vector3(5.0, 0.4, 1.0), Vector3(-3.6, 0.2, 1.6), brass),
		[PropFactory._cone(0.5, 0.6, 0.5, 16), PropFactory._t(Vector3(-5.2, 0.6, 0)), brass],
		[PropFactory._cone(0.55, 6.5, 0.45, 20), PropFactory._t(Vector3(-5.2, 4.2, 0)), wood],
		[PropFactory._cone(0.3, 2.0, 0.3, 14), PropFactory._t(Vector3(-5.2, 8.4, 0)), brass],
		[PropFactory._cone(0.25, 4.6, 0.25, 14), Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), Vector3(-2.9, 9.4, 0)), brass],
		[PropFactory._cone(1.15, 1.2, 1.15, 32), PropFactory._t(Vector3(0, 9.4, 0)), brass],
		[PropFactory._cone(0.75, 0.9, 0.75, 28), PropFactory._t(Vector3(0, 10.2, 0)), black_plastic()],
		[PropFactory._cone(1.9, 0.25, 1.9, 32), PropFactory._t(Vector3(0, 10.9, 0)), cloth],              # cloth filter
	])
	_glass(root, PropFactory._sphere(3.0, 40, 20), Vector3(0, 6.4, 0))
	_glass(root, PropFactory._cone(0.25, 4.6, 0.25, 12), Vector3(0, 8.4, 0))
	_glass(root, PropFactory._cone(2.2, 5.2, 2.4, 40), Vector3(0, 13.4, 0))
	var lower_mat := liquid(WATER)
	var lower := _vol(root, PropFactory._sphere(2.85, 32, 16), 5.7, Vector3(0, 3.55, 0), lower_mat, 1.0)
	lower.get_child(0).scale = Vector3(1, 1, 1)
	var upper_mat := liquid(WATER)
	var upper := _vol(root, PropFactory._cone(2.15, 4.0, 2.32, 40), 4.0, Vector3(0, 11.05, 0), upper_mat)
	var grounds := MeshInstance3D.new()
	grounds.mesh = PropFactory._sphere(1.7, 24, 12)
	grounds.material_override = m("grounds", Color(0.2, 0.11, 0.05), 0.95)
	grounds.position = Vector3(0, 11.15, 0)
	grounds.scale = Vector3(1, 0.22, 1)
	root.add_child(grounds)
	brand(root, Vector3(-3.6, 0.75, 2.14), 0.75, Vector3.ZERO, "SIPHON")
	root.set_meta("parts", {"lower": lower, "lower_mat": lower_mat, "upper": upper, "upper_mat": upper_mat})
	root.set_meta("focus", Vector3(0, 8.0, 0))
	root.set_meta("length", 11.0)
	return [Vector3(0, 0.55, 0), 3.0]


static func _tl_siphon(root: Node3D, heat: OmniLight3D) -> Array:
	var p: Dictionary = root.get_meta("parts")
	var boil := bubbles(root, Vector3(0, 4.3, 0), 1.6, 3.5, 60)
	var steep := bubbles(root, Vector3(0, 11.6, 0), 1.4, 2.5, 30)
	var water_c := WATER
	var coffee_c := Color(COFFEE.r, COFFEE.g, COFFEE.b, 0.97)
	return [
		step_light(heat, 0.0, 1.8, 2.0, 7.0),                         # volcano heats the globe
		step_emit(boil, 0.8, 5.2),                                     # water boils
		step_level(p["lower"], 2.0, 5.0, 1.0, 0.08),                   # vapour pressure pushes the water up...
		step_level(p["upper"], 2.0, 5.0, 0.0, 1.0),                    # ...into the upper chamber
		step_color(p["upper_mat"], 3.0, 6.0, water_c, coffee_c),       # steeping through the grounds
		step_emit(steep, 3.5, 6.6),
		step_light(heat, 6.4, 7.2, 7.0, 1.2),                          # heat off -> the globe cools
		step_level(p["upper"], 7.0, 9.8, 1.0, 0.04),                   # vacuum draws the coffee down
		step_color(p["lower_mat"], 6.99, 7.0, water_c, coffee_c),      # (through the cloth filter)
		step_level(p["lower"], 7.0, 9.8, 0.08, 0.86),                  # brewed coffee fills the globe
	]


# ======================================================================= INDONESIA — percolator from Java

static func _percolator(root: Node3D) -> Array:
	var st := steel()
	var paper := m("filter_paper", Color(0.86, 0.75, 0.55), 0.95)
	var lid := black_plastic()
	_glass(root, PropFactory._cone(3.7, 6.4, 1.6, 48), Vector3(0, 3.4, 0))
	_glass(root, PropFactory._cone(1.6, 4.0, 3.6, 48), Vector3(0, 8.8, 0))
	_glass(root, PropFactory._cone(0.22, 9.4, 0.22, 12), Vector3(1.7, 5.2, 0.3))     # percolator tube
	_mesh(root, [
		[PropFactory._cone(1.75, 0.9, 1.75, 40), PropFactory._t(Vector3(0, 6.9, 0)), st],
		[PropFactory._cone(1.0, 2.8, 3.2, 32), PropFactory._t(Vector3(0, 9.4, 0)), paper],
		[PropFactory._cone(3.75, 0.35, 3.75, 48), PropFactory._t(Vector3(0, 11.0, 0)), lid],
		[PropFactory._cone(4.0, 0.2, 4.0, 48), PropFactory._t(Vector3(0, 0.1, 0)), m("kopi_wood", Color(0.4, 0.25, 0.14), 0.7)],
		PropFactory.box(Vector3(1.8, 0.2, 0.3), Vector3(0.9, 10.0, 0.3), st),          # spreader arm
	])
	_handle(root, Vector3(3.6, 6.0, 0), 1.3, clear_glass(), -0.3)
	var grounds := m("perc_grounds", Color(0.55, 0.38, 0.22), 0.95).duplicate()
	var g := MeshInstance3D.new()
	g.mesh = PropFactory._cone(2.3, 0.5, 2.6, 32)
	g.material_override = grounds
	g.position = Vector3(0, 10.0, 0)
	root.add_child(g)
	brand(root, Vector3(0, 6.9, 1.86), 0.8, Vector3.ZERO, "JAVA")
	root.set_meta("parts", {"grounds": grounds})
	root.set_meta("focus", Vector3(0, 5.5, 0))
	root.set_meta("length", 10.5)
	return [Vector3(0, 0.35, 0), 3.0]


static func _tl_percolator(root: Node3D, heat: OmniLight3D, d: Node3D) -> Array:
	var p: Dictionary = root.get_meta("parts")
	var sea: StandardMaterial3D = d.get_meta("sea_mat")
	var sea_from := sea.albedo_color
	var boil := bubbles(root, Vector3(0, 0.6, 0), 2.6, 1.0, 50)
	var jet := geyser(root, Vector3(1.7, 0.9, 0.3), 9.0)
	var spray := drips(root, Vector3(0.6, 10.3, 0.3), 0.4, Color(0.9, 0.96, 1.0, 0.9), 50, 50.0)
	var drip_back := drips(root, Vector3(0, 6.3, 0), 5.6, Color(0.3, 0.15, 0.06), 70, 1.0)
	var top_steam := steam_at(root, Vector3(0, 11.3, 0), 1.0, 26)
	return [
		step_light(heat, 0.0, 1.6, 2.0, 6.0),                         # the volcano boils the sea
		step_emit(boil, 0.8, 99.0),
		step_emit(jet, 1.6, 9.0),                                      # boiling water geysers up the tube
		step_emit(spray, 1.8, 9.2),                                    # sprays over the grounds
		step_color(p["grounds"], 2.0, 4.0, Color(0.55, 0.38, 0.22), Color(0.16, 0.08, 0.04)),
		step_emit(drip_back, 2.6, 9.6),                                # coffee drips back down...
		step_color(sea, 3.0, 9.6, sea_from, Color(0.24, 0.12, 0.06, 0.92)),   # ...and the sea becomes coffee
		step_emit(top_steam, 4.0, 99.0),
	]
