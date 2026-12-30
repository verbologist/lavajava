class_name CoffeeMachines
extends RefCounted
## The regional coffee makers. Each one holds a living MINIATURE of the level's island:
## its glowing volcano is the heater, and steam rises from it into the coffee above.
##
## make(kind, terrain, data) returns a Node3D with metadata for the cinematics:
##   "peak"     local point of the miniature volcano (the camera dives into it)
##   "spout"    where coffee drips/pours from
##   "cup"      centre of the vessel that fills
##   "fill"     MeshInstance3D of coffee that rises (its parent pivot scales in y)
##   "diorama"  the miniature island node (charred at the end)

const COFFEE := Color(0.24, 0.12, 0.06)


static func m(key: String, c: Color, rough: float = 0.5) -> StandardMaterial3D:
	return PropFactory._mat(key, c, rough)


static func clear_glass() -> StandardMaterial3D:
	if PropFactory._cache.has("clear_glass"):
		return PropFactory._cache["clear_glass"]
	var g := StandardMaterial3D.new()
	g.albedo_color = Color(0.97, 0.98, 1.0, 0.13)
	g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	g.roughness = 0.03
	g.metallic_specular = 0.9
	g.rim_enabled = true
	g.rim = 0.25
	PropFactory._cache["clear_glass"] = g
	return g


static func coffee_mat() -> StandardMaterial3D:
	if PropFactory._cache.has("coffee_liquid2"):
		return PropFactory._cache["coffee_liquid2"]
	var c := StandardMaterial3D.new()
	c.albedo_color = COFFEE
	c.roughness = 0.5
	c.metallic_specular = 0.15
	c.emission_enabled = true
	c.emission = Color(0.32, 0.14, 0.05)
	c.emission_energy_multiplier = 0.5
	PropFactory._cache["coffee_liquid2"] = c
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


static func _fill(parent: Node3D, bottom: float, height: float, pos: Vector3, top: float = -1.0, mat: Material = null) -> MeshInstance3D:
	# Coffee that rises: anchored at its base (the pivot's scale.y animates 0..1).
	var pivot := Node3D.new()
	pivot.position = pos
	parent.add_child(pivot)
	var mi := MeshInstance3D.new()
	mi.mesh = PropFactory._cone(bottom, height, bottom if top < 0.0 else top, 32)
	mi.material_override = mat if mat else coffee_mat()
	mi.position.y = height * 0.5
	pivot.add_child(mi)
	pivot.scale = Vector3(1, 0.001, 1)
	return mi


static func _label(parent: Node3D, text: String, pos: Vector3, color: Color, size: int = 140) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.012
	l.modulate = color
	l.outline_size = 16
	l.outline_modulate = Color(0, 0, 0, 0.5)
	l.position = pos
	parent.add_child(l)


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


static func _cup(parent: Node3D, pos: Vector3, r: float, glaze: Color = Color(0.93, 0.9, 0.84)) -> void:
	var white := m("cup_%s" % glaze.to_html(), glaze, 0.35)
	var brown := m("cup_glaze_brown", Color(0.42, 0.26, 0.15), 0.35)
	_mesh(parent, [
		[PropFactory._cone(r * 0.85, r * 1.3, r, 24), PropFactory._t(pos + Vector3(0, r * 0.65, 0)), white],
		[PropFactory._cone(r * 0.86, r * 0.45, r * 0.9, 24), PropFactory._t(pos + Vector3(0, r * 0.23, 0)), brown],
	])
	_handle(parent, pos + Vector3(r * 1.05, r * 0.7, 0), r * 0.38, white)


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
	root.set_meta("light", light)
	return root


## The finale: the miniature island is burned black with glowing cracks.
static func char_diorama(d: Node3D) -> void:
	var ground: MeshInstance3D = d.get_meta("ground")
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(0.09, 0.06, 0.05)
	cm.roughness = 0.9
	cm.emission_enabled = true
	cm.emission = Color(1.0, 0.3, 0.04)
	cm.emission_energy_multiplier = 0.45
	ground.material_override = cm
	var light: OmniLight3D = d.get_meta("light")
	light.light_energy = 4.0


static func make(kind: String, terrain: IslandTerrain, data: Dictionary) -> Node3D:
	var root := Node3D.new()
	var slot := Vector3.ZERO
	var radius := 2.6
	match kind:
		"drip":
			slot = _drip(root)
		"iced":
			slot = _iced(root)
			radius = 2.5
		"espresso":
			slot = _espresso(root)
			radius = 2.6
		"siphon":
			slot = _siphon(root)
			radius = 3.0
		_:
			slot = _carafe(root)
			radius = 3.0
	var d := diorama(terrain, data, radius)
	d.position = slot
	root.add_child(d)
	root.set_meta("diorama", d)
	root.set_meta("peak", slot + d.get_meta("peak"))
	return root


# ---------------------------------------------------------------- Hawaii: drip machine over a glass island dome

static func _drip(root: Node3D) -> Vector3:
	var black := m("brewer_black", Color(0.08, 0.08, 0.09), 0.35)
	var steel := m("steel", Color(0.72, 0.73, 0.76), 0.22)
	_mesh(root, [
		[PropFactory._cone(3.5, 0.6, 3.5, 40), PropFactory._t(Vector3(0, 0.3, 0)), black],
		[PropFactory._cone(3.55, 0.5, 3.55, 40), PropFactory._t(Vector3(0, 0.55, 0)), steel],
		[PropFactory._cone(3.3, 0.35, 3.3, 40), PropFactory._t(Vector3(0, 4.05, 0)), black],
		PropFactory.box(Vector3(6.6, 12.5, 2.0), Vector3(0, 6.25, -3.9), black),
		[PropFactory._cone(2.9, 2.6, 2.9, 40), PropFactory._t(Vector3(0, 10.4, -0.6)), steel],
		[PropFactory._cone(3.05, 0.35, 3.05, 40), PropFactory._t(Vector3(0, 11.85, -0.6)), black],
		[PropFactory._cone(0.6, 1.6, 2.4, 32), PropFactory._t(Vector3(0, 8.4, -0.4)), black],
		[PropFactory._cone(2.14, 0.3, 2.14, 36), PropFactory._t(Vector3(0, 4.45, 0)), steel],
		PropFactory.box(Vector3(1.4, 0.4, 0.1), Vector3(2.2, 1.6, -2.85), PropFactory.emissive("power_led", Color(1.0, 0.25, 0.1), 2.0)),
	])
	_glass(root, PropFactory._cone(3.25, 3.3, 3.25, 40), Vector3(0, 2.4, 0))
	_glass(root, PropFactory._cone(2.1, 3.0, 1.7, 36), Vector3(0, 5.7, 0))
	_handle(root, Vector3(2.3, 5.7, 0), 1.0, black)
	root.set_meta("fill", _fill(root, 2.0, 2.4, Vector3(0, 4.3, 0), 1.75))
	_label(root, "KONA", Vector3(0, 10.4, 2.32), Color(0.15, 0.12, 0.1), 150)
	root.set_meta("spout", Vector3(0, 7.5, -0.4))
	root.set_meta("cup", Vector3(0, 5.6, 0))
	return Vector3(0, 0.85, 0)


# ---------------------------------------------------------------- Iceland: iced coffee with the island in the bottom

static func _iced(root: Node3D) -> Vector3:
	_glass(root, PropFactory._cone(2.9, 10.0, 3.5, 40), Vector3(0, 5.2, 0))
	var frozen := StandardMaterial3D.new()
	frozen.albedo_color = Color(0.58, 0.42, 0.3, 0.92)
	frozen.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	frozen.roughness = 0.15
	frozen.rim_enabled = true
	frozen.rim = 0.8
	var fill := _fill(root, 3.0, 4.6, Vector3(0, 4.5, 0), 3.35, frozen)
	fill.get_parent().scale = Vector3.ONE  # full from the start — frozen solid
	root.set_meta("fill", fill)
	var cubes := Node3D.new()
	root.add_child(cubes)
	for i in 7:
		var c := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3.ONE * 1.2
		c.mesh = b
		c.material_override = PropFactory.ice_material()
		c.position = Vector3(cos(i * 1.1) * 1.6, 9.3 + (i % 2) * 0.5, sin(i * 1.1) * 1.6)
		c.rotation = Vector3(i * 0.4, i * 0.7, i * 0.2)
		cubes.add_child(c)
	root.set_meta("ice", cubes)
	_mesh(root, [
		[PropFactory._cone(0.16, 11.0, 0.16, 10), Transform3D(Basis(Vector3(0, 0, 1), 0.22), Vector3(1.4, 8.0, 0.4)), m("straw", Color(0.9, 0.2, 0.25), 0.4)],
		[PropFactory._cone(4.0, 0.25, 4.0, 40), PropFactory._t(Vector3(0, 0.12, 0)), m("coaster", Color(0.3, 0.42, 0.6), 0.8)],
	])
	_label(root, "ICED COFFEE", Vector3(0, 1.4, 3.6), Color(0.85, 0.95, 1.0), 110)
	root.set_meta("spout", Vector3(0, 11.0, 0))
	root.set_meta("cup", Vector3(0, 6.5, 0))
	return Vector3(0, 0.45, 0)


# ---------------------------------------------------------------- Italy: espresso machine, island under the drip tray

static func _espresso(root: Node3D) -> Vector3:
	var steel := m("steel", Color(0.72, 0.73, 0.76), 0.22)
	var dark := m("brewer_black", Color(0.08, 0.08, 0.09), 0.35)
	var face := m("gauge_face", Color(0.96, 0.95, 0.9), 0.3)
	var parts := [
		PropFactory.box(Vector3(8.2, 0.6, 6.2), Vector3(0, 0.3, 0.4), steel),       # plinth
		PropFactory.box(Vector3(8.0, 0.3, 6.0), Vector3(0, 4.15, 0.4), steel),      # drip tray
		PropFactory.box(Vector3(2.6, 9.6, 6.6), Vector3(4.7, 4.8, 0.1), steel),     # right column
		PropFactory.box(Vector3(10.6, 3.6, 6.6), Vector3(1.3, 11.4, 0.1), steel),   # head housing
		PropFactory.box(Vector3(8.0, 6.0, 0.6), Vector3(0, 7.2, -3.0), steel),      # back panel
		[PropFactory._cone(1.25, 1.2, 1.25, 28), PropFactory._t(Vector3(0, 9.0, 0.6)), steel],   # group head
		[PropFactory._cone(1.0, 0.6, 0.9, 28), PropFactory._t(Vector3(0, 8.2, 0.6)), steel],     # portafilter basket
		[PropFactory._cone(0.3, 3.4, 0.38, 16), Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5) * Basis(Vector3(1, 0, 0), 0.25), Vector3(-2.2, 8.1, 1.3)), dark],
		[PropFactory._cone(0.6, 0.35, 0.6, 28), Transform3D(Basis(Vector3(1, 0, 0), PI * 0.5), Vector3(0, 11.4, 3.45)), face],  # gauge
		[PropFactory._cone(0.66, 0.3, 0.66, 28), Transform3D(Basis(Vector3(1, 0, 0), PI * 0.5), Vector3(0, 11.4, 3.38)), steel],
		PropFactory.box(Vector3(0.06, 0.45, 0.04), Vector3(0.08, 11.55, 3.65), dark),
		[PropFactory._cone(0.12, 3.6, 0.12, 10), Transform3D(Basis(Vector3(0, 0, 1), 0.12), Vector3(3.2, 7.6, 2.6)), steel],    # steam wand
		PropFactory.box(Vector3(0.5, 1.0, 0.6), Vector3(3.3, 9.3, 2.7), dark),
	]
	for k in 4:  # knobs / switches
		parts.append([PropFactory._cone(0.22, 0.4, 0.22, 12), Transform3D(Basis(Vector3(1, 0, 0), PI * 0.5), Vector3(-3.4 + k * 1.1 + (2.2 if k > 1 else 0), 11.4, 3.5)), steel])
	parts.append([PropFactory._cone(0.75, 0.6, 0.75, 20), Transform3D(Basis(Vector3(1, 0, 0), PI * 0.5), Vector3(4.9, 11.4, 3.5)), steel])
	for k in 7:  # drip tray grate
		parts.append(PropFactory.box(Vector3(7.6, 0.06, 0.12), Vector3(0, 4.32, -2.0 + k * 0.75), dark))
	_mesh(root, parts)
	_glass(root, BoxMesh.new(), Vector3(0, 2.25, 0.4), Vector3(7.6, 3.5, 5.6))
	for x in [-0.9, 0.9]:
		_cup(root, Vector3(x, 4.3, 0.7), 0.75)
	for k in 4:  # cups warming on top
		_cup(root, Vector3(-2.4 + k * 1.6, 13.2, -0.8 + (k % 2) * 0.6), 0.6)
	root.set_meta("fill", _fill(root, 0.62, 0.8, Vector3(-0.9, 4.6, 0.7), 0.68))
	root.set_meta("fill2", _fill(root, 0.62, 0.8, Vector3(0.9, 4.6, 0.7), 0.68))
	_label(root, "ESPRESSO", Vector3(1.3, 10.3, 3.45), Color(0.15, 0.12, 0.1), 100)
	root.set_meta("spout", Vector3(0, 7.8, 0.6))
	root.set_meta("cup", Vector3(0, 4.9, 0.7))
	return Vector3(0, 0.65, 0.4)


# ---------------------------------------------------------------- Japan: siphon brewer heated by the island

static func _siphon(root: Node3D) -> Vector3:
	var brass := m("brass", Color(0.78, 0.6, 0.28), 0.25)
	var wood := m("siphon_wood", Color(0.38, 0.18, 0.1), 0.45)
	var stone := m("plate_stone", Color(0.85, 0.82, 0.74), 0.8)
	var cloth := m("filter_cloth", Color(0.55, 0.42, 0.28), 0.95)
	var grounds := m("grounds", Color(0.2, 0.11, 0.05), 0.95)
	_mesh(root, [
		[PropFactory._cone(3.6, 0.5, 3.3, 48), PropFactory._t(Vector3(0, 0.25, 0)), stone],
		PropFactory.box(Vector3(5.0, 0.4, 1.0), Vector3(-3.6, 0.2, 1.6), brass),
		[PropFactory._cone(0.5, 0.6, 0.5, 16), PropFactory._t(Vector3(-5.2, 0.6, 0)), brass],
		[PropFactory._cone(0.55, 6.5, 0.45, 16), PropFactory._t(Vector3(-5.2, 4.2, 0)), wood],
		[PropFactory._cone(0.3, 2.0, 0.3, 12), PropFactory._t(Vector3(-5.2, 8.4, 0)), brass],
		[PropFactory._cone(0.25, 4.6, 0.25, 12), Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), Vector3(-2.9, 9.4, 0)), brass],
		[PropFactory._cone(1.15, 1.2, 1.15, 28), PropFactory._t(Vector3(0, 9.4, 0)), brass],
		[PropFactory._cone(0.75, 0.9, 0.75, 24), PropFactory._t(Vector3(0, 10.2, 0)), m("brewer_black", Color(0.08, 0.08, 0.09), 0.35)],
		[PropFactory._sphere(1.9, 24, 12), PropFactory._t(Vector3(0, 14.0, 0), Vector3(1, 0.5, 1)), cloth],
		[PropFactory._cone(2.1, 0.3, 2.1, 32), PropFactory._t(Vector3(0, 12.4, 0)), grounds],
	])
	_glass(root, PropFactory._sphere(3.0, 32, 16), Vector3(0, 6.4, 0))
	_glass(root, PropFactory._cone(0.25, 4.0, 0.25, 12), Vector3(0, 7.6, 0))
	_glass(root, PropFactory._cone(2.2, 5.0, 2.4, 36), Vector3(0, 13.2, 0))
	# water in the lower globe (drains up into the brew chamber as it brews)
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.75, 0.88, 0.95, 0.35)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.roughness = 0.05
	var w := _fill(root, 2.3, 2.4, Vector3(0, 3.7, 0), 2.85, water)
	w.get_parent().scale = Vector3.ONE
	root.set_meta("water", w)
	root.set_meta("fill", _fill(root, 2.15, 3.0, Vector3(0, 10.8, 0), 2.3))
	_label(root, "SIPHON", Vector3(0, 0.75, 3.7), Color(0.2, 0.15, 0.1), 110)
	root.set_meta("spout", Vector3(0, 12.5, 0))
	root.set_meta("cup", Vector3(0, 12.0, 0))
	return Vector3(0, 0.55, 0)


# ---------------------------------------------------------------- Indonesia: glass carafe from Java, island inside

static func _carafe(root: Node3D) -> Vector3:
	var steel := m("steel", Color(0.72, 0.73, 0.76), 0.22)
	var paper := m("filter_paper", Color(0.86, 0.75, 0.55), 0.95)
	var grounds := m("grounds", Color(0.2, 0.11, 0.05), 0.95)
	var lid := m("brewer_black", Color(0.08, 0.08, 0.09), 0.35)
	_glass(root, PropFactory._cone(3.7, 6.4, 1.6, 40), Vector3(0, 3.4, 0))
	_glass(root, PropFactory._cone(1.6, 4.0, 3.6, 40), Vector3(0, 8.8, 0))
	_mesh(root, [
		[PropFactory._cone(1.75, 0.9, 1.75, 36), PropFactory._t(Vector3(0, 6.9, 0)), steel],
		[PropFactory._cone(1.0, 2.8, 3.2, 32), PropFactory._t(Vector3(0, 9.4, 0)), paper],
		[PropFactory._cone(2.6, 0.3, 2.6, 32), PropFactory._t(Vector3(0, 10.2, 0)), grounds],
		[PropFactory._cone(3.75, 0.35, 3.75, 40), PropFactory._t(Vector3(0, 11.0, 0)), lid],
		[PropFactory._cone(4.0, 0.2, 4.0, 40), PropFactory._t(Vector3(0, 0.1, 0)), m("kopi_wood", Color(0.4, 0.25, 0.14), 0.7)],
	])
	_handle(root, Vector3(3.6, 6.0, 0), 1.3, clear_glass(), -0.3)
	var sea_coffee := StandardMaterial3D.new()
	sea_coffee.albedo_color = Color(0.24, 0.12, 0.06, 0.85)
	sea_coffee.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sea_coffee.roughness = 0.3
	root.set_meta("fill", _fill(root, 3.5, 0.5, Vector3(0, 0.5, 0), 3.3, sea_coffee))
	_label(root, "JAVA", Vector3(0, 6.9, 1.8), Color(0.15, 0.1, 0.08), 150)
	root.set_meta("spout", Vector3(0, 6.4, 0))
	root.set_meta("cup", Vector3(0, 3.0, 0))
	return Vector3(0, 0.35, 0)
