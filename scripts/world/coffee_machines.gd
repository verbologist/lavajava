class_name CoffeeMachines
extends RefCounted
## The giant regional coffee makers that each island lives inside.
## make() returns a Node3D with metadata used by the intro/outro cinematics:
##   "entry"  local point the camera dives into
##   "spout"  where coffee pours from
##   "cup"    centre of the cup that fills
##   "fill"   the MeshInstance3D of coffee that rises in the cup
##   "label"  the coffee's name

const COFFEE := Color(0.24, 0.12, 0.06)


static func m(key: String, c: Color, rough: float = 0.5) -> StandardMaterial3D:
	return PropFactory._mat(key, c, rough)


static func clear_glass() -> StandardMaterial3D:
	if PropFactory._cache.has("clear_glass"):
		return PropFactory._cache["clear_glass"]
	var g := StandardMaterial3D.new()
	g.albedo_color = Color(0.97, 0.98, 1.0, 0.14)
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


static func _fill(parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material = null) -> MeshInstance3D:
	# Coffee that rises: a cylinder anchored at its base (scale.y animates 0..1).
	var pivot := Node3D.new()
	pivot.position = pos
	parent.add_child(pivot)
	var mi := MeshInstance3D.new()
	mi.mesh = PropFactory._cone(radius, height, radius, 28)
	mi.material_override = mat if mat else coffee_mat()
	mi.position.y = height * 0.5
	pivot.add_child(mi)
	pivot.scale = Vector3(1, 0.001, 1)
	return mi


static func _label(parent: Node3D, text: String, pos: Vector3, color: Color, size: int = 160) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.012
	l.modulate = color
	l.outline_size = 18
	l.outline_modulate = Color(0, 0, 0, 0.6)
	l.position = pos
	parent.add_child(l)


static func make(kind: String) -> Node3D:
	var root := Node3D.new()
	match kind:
		"drip":
			_drip(root)
		"iced":
			_iced(root)
		"moka":
			_moka(root)
		"vending":
			_vending(root)
		_:
			_kopi(root)
	# The opening glows orange: there's a volcano island inside!
	var e: Vector3 = root.get_meta("entry")
	var glow := MeshInstance3D.new()
	glow.mesh = PropFactory._cone(0.9 if kind != "vending" else 0.3, 0.06, 0.9 if kind != "vending" else 0.3, 24)
	glow.material_override = PropFactory.emissive("inner_glow", Color(1.0, 0.45, 0.08), 3.5)
	glow.position = e + Vector3(0, 0.02, 0)
	if kind == "vending":
		glow.rotation.x = PI * 0.5
		glow.position = e + Vector3(0, 0, 0.05)
	root.add_child(glow)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.5, 0.15)
	light.light_energy = 1.5
	light.omni_range = 4.0
	light.position = e + Vector3(0, 0.6, 0.3)
	root.add_child(light)
	return root


# ---------------------------------------------------------------- Hawaii: Kona drip brewer

static func _drip(root: Node3D) -> void:
	var black := m("brewer_black", Color(0.08, 0.08, 0.09), 0.35)
	var red := m("brewer_red", Color(0.78, 0.12, 0.1), 0.3)
	var chrome := m("chrome", Color(0.75, 0.76, 0.8), 0.3)
	var p := []
	p.append(PropFactory.box(Vector3(6, 0.7, 5), Vector3(0, 0.35, 0.3), black))
	p.append(PropFactory.box(Vector3(6, 7.0, 1.8), Vector3(0, 3.9, -1.7), red))
	p.append(PropFactory.box(Vector3(6, 1.0, 4.6), Vector3(0, 7.6, 0.0), black))
	p.append([PropFactory._cone(0.6, 1.4, 1.6, 24), PropFactory._t(Vector3(0, 6.4, 0.8)), black])
	p.append([PropFactory._cone(1.75, 0.12, 1.75, 32), PropFactory._t(Vector3(0, 0.76, 0.8)), chrome])
	p.append(PropFactory.box(Vector3(1.2, 0.5, 0.1), Vector3(1.8, 1.6, -0.78), PropFactory.emissive("power_led", Color(1.0, 0.25, 0.1), 2.0)))
	_mesh(root, p)
	var carafe := MeshInstance3D.new()
	carafe.mesh = PropFactory._cone(1.55, 3.2, 1.35, 32)
	carafe.material_override = clear_glass()
	carafe.position = Vector3(0, 2.45, 0.8)
	root.add_child(carafe)
	var handle := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.5
	tor.outer_radius = 0.75
	handle.mesh = tor
	handle.material_override = black
	handle.rotation = Vector3(PI * 0.5, 0, 0)
	handle.position = Vector3(1.75, 2.6, 0.8)
	root.add_child(handle)
	root.set_meta("fill", _fill(root, 1.38, 2.8, Vector3(0, 0.9, 0.8)))
	_label(root, "KONA", Vector3(0, 4.6, -0.78), Color(1.0, 0.9, 0.6))
	root.set_meta("entry", Vector3(0, 8.2, 0.0))
	root.set_meta("spout", Vector3(0, 5.7, 0.8))
	root.set_meta("cup", Vector3(0, 2.4, 0.8))


# ---------------------------------------------------------------- Iceland: iced coffee (frozen solid)

static func _iced(root: Node3D) -> void:
	var glass := MeshInstance3D.new()
	glass.mesh = PropFactory._cone(1.7, 6.5, 2.1, 32)
	glass.material_override = clear_glass()
	glass.position = Vector3(0, 3.25, 0)
	root.add_child(glass)
	var frozen := StandardMaterial3D.new()
	frozen.albedo_color = Color(0.55, 0.38, 0.26)
	frozen.roughness = 0.2
	frozen.rim_enabled = true
	frozen.rim = 0.8
	var fill := _fill(root, 1.6, 5.4, Vector3(0, 0.15, 0), frozen)
	fill.get_parent().scale = Vector3.ONE  # starts full — but frozen
	root.set_meta("fill", fill)
	var cubes := Node3D.new()
	root.add_child(cubes)
	for i in 5:
		var c := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3.ONE * 1.0
		c.mesh = b
		c.material_override = PropFactory.ice_material()
		c.position = Vector3(cos(i * 1.3) * 0.8, 5.4 + (i % 2) * 0.5, sin(i * 1.3) * 0.8)
		c.rotation = Vector3(i * 0.4, i * 0.7, i * 0.2)
		cubes.add_child(c)
	root.set_meta("ice", cubes)
	_mesh(root, [
		[PropFactory._cone(0.14, 8.0, 0.14, 10), Transform3D(Basis(Vector3(0, 0, 1), 0.25), Vector3(0.9, 6.2, 0.2)), m("straw", Color(0.9, 0.2, 0.25), 0.4)],
		[PropFactory._cone(2.6, 0.2, 2.6, 32), PropFactory._t(Vector3(0, 0.1, 0)), m("coaster", Color(0.25, 0.4, 0.65), 0.8)],
	])
	_label(root, "ICED COFFEE", Vector3(0, 1.0, 2.35), Color(0.8, 0.95, 1.0), 110)
	root.set_meta("entry", Vector3(0, 6.6, 0))
	root.set_meta("spout", Vector3(0, 9.0, 0))
	root.set_meta("cup", Vector3(0, 3.0, 0))


# ---------------------------------------------------------------- Italy: moka pot on a gas ring

static func _moka(root: Node3D) -> void:
	var alu := m("moka_alu", Color(0.72, 0.73, 0.76), 0.25)
	var black := m("brewer_black", Color(0.08, 0.08, 0.09), 0.35)
	var rot := Vector3(0, PI / 8.0, 0)
	var p := [
		PropFactory.box(Vector3(6, 0.5, 6), Vector3(0, 0.25, 0), black),
		[PropFactory._cone(1.9, 2.4, 1.4, 8), Transform3D(Basis.from_euler(rot), Vector3(0, 1.9, 0)), alu],
		[PropFactory._cone(1.15, 0.4, 1.15, 8), Transform3D(Basis.from_euler(rot), Vector3(0, 3.3, 0)), alu],
		[PropFactory._cone(1.35, 2.6, 1.75, 8), Transform3D(Basis.from_euler(rot), Vector3(0, 4.8, 0)), alu],
		[PropFactory._cone(1.8, 0.7, 0.35, 8), Transform3D(Basis.from_euler(rot), Vector3(0, 6.45, 0)), alu],
		[PropFactory._sphere(0.35, 12, 6), PropFactory._t(Vector3(0, 6.95, 0)), black],
		PropFactory.box(Vector3(0.5, 0.5, 2.0), Vector3(0, 5.4, -2.4), black),
		PropFactory.box(Vector3(0.5, 2.4, 0.5), Vector3(0, 4.4, -3.2), black),
	]
	var spout := PrismMesh.new()
	spout.size = Vector3(1.0, 0.9, 0.8)
	p.append([spout, Transform3D(Basis(Vector3(1, 0, 0), -0.4), Vector3(0, 6.0, 1.75)), alu])
	_mesh(root, p)
	var flames := Node3D.new()
	root.add_child(flames)
	for i in 12:
		var f := MeshInstance3D.new()
		f.mesh = PropFactory._cone(0.12, 0.45, 0.0, 6)
		f.material_override = PropFactory.emissive("gas_flame", Color(0.25, 0.45, 1.0), 3.0)
		var a := i * TAU / 12.0
		f.position = Vector3(cos(a) * 1.5, 0.7, sin(a) * 1.5)
		flames.add_child(f)
	# espresso cup on a saucer, in front
	var cup := Node3D.new()
	cup.position = Vector3(3.8, 0, 2.2)
	root.add_child(cup)
	var white := m("porcelain", Color(0.97, 0.97, 0.95), 0.2)
	_mesh(cup, [
		[PropFactory._cone(1.5, 0.15, 1.5, 32), PropFactory._t(Vector3(0, 0.08, 0)), white],
		[PropFactory._cone(0.75, 1.3, 1.0, 32), PropFactory._t(Vector3(0, 0.8, 0)), white],
	])
	root.set_meta("fill", _fill(root, 0.85, 1.0, Vector3(3.8, 0.3, 2.2)))
	_label(root, "ESPRESSO", Vector3(0, 1.0, 3.1), Color(1.0, 0.92, 0.7), 120)
	root.set_meta("entry", Vector3(0, 7.2, 0))
	root.set_meta("spout", Vector3(0.6, 6.0, 2.3))
	root.set_meta("cup", Vector3(3.8, 1.2, 2.2))


# ---------------------------------------------------------------- Japan: hot canned-coffee vending machine

static func _vending(root: Node3D) -> void:
	var body := m("vend_white", Color(0.94, 0.95, 0.97), 0.3)
	var red := m("vend_red", Color(0.85, 0.1, 0.12), 0.3)
	var dark := m("vend_dark", Color(0.1, 0.1, 0.12), 0.4)
	var p := [
		PropFactory.box(Vector3(6, 10, 3.6), Vector3(0, 5, 0), body),
		PropFactory.box(Vector3(6.05, 1.2, 3.65), Vector3(0, 9.5, 0), red),
		PropFactory.box(Vector3(5.0, 4.8, 0.1), Vector3(0, 6.2, 1.82), PropFactory.emissive("vend_panel", Color(0.85, 0.95, 1.0), 0.9)),
		PropFactory.box(Vector3(3.0, 1.0, 0.2), Vector3(0, 1.2, 1.8), dark),
		PropFactory.box(Vector3(0.5, 0.9, 0.12), Vector3(2.2, 3.4, 1.82), dark),
	]
	var can_cols := [Color(0.55, 0.3, 0.15), Color(0.2, 0.25, 0.55), Color(0.85, 0.2, 0.15), Color(0.95, 0.75, 0.2)]
	for row in 3:
		for k in 5:
			var col: Color = can_cols[(row + k) % 4]
			p.append([PropFactory._cone(0.32, 1.1, 0.32, 12), PropFactory._t(Vector3(-1.9 + k * 0.95, 4.5 + row * 1.5, 1.95)),
				m("can%d" % ((row + k) % 4), col, 0.3)])
			p.append(PropFactory.box(Vector3(0.6, 0.25, 0.05), Vector3(-1.9 + k * 0.95, 3.75 + row * 1.5, 1.9), red))
	_mesh(root, p)
	_label(root, "HOT", Vector3(-1.6, 9.5, 1.86), Color(1, 1, 1), 150)
	_label(root, "COFFEE", Vector3(1.0, 9.5, 1.86), Color(1, 0.95, 0.8), 110)
	# the can that drops out at the end
	var can := Node3D.new()
	can.position = Vector3(0, 1.2, 2.6)
	root.add_child(can)
	var cm := MeshInstance3D.new()
	cm.mesh = PropFactory._cone(0.55, 1.6, 0.55, 20)
	cm.material_override = m("can0", can_cols[0], 0.3)
	can.add_child(cm)
	can.visible = false
	root.set_meta("can", can)
	root.set_meta("fill", _fill(root, 0.01, 0.01, Vector3(0, -5, 0)))
	root.set_meta("entry", Vector3(2.2, 3.4, 1.9))
	root.set_meta("spout", Vector3(0, 1.4, 1.9))
	root.set_meta("cup", Vector3(0, 1.4, 2.6))


# ---------------------------------------------------------------- Indonesia: kopi tubruk from Java

static func _kopi(root: Node3D) -> void:
	var copper := m("copper", Color(0.78, 0.42, 0.22), 0.25)
	var clay := m("clay", Color(0.62, 0.32, 0.2), 0.9)
	var wood := m("kopi_wood", Color(0.4, 0.25, 0.14), 0.7)
	_mesh(root, [
		[PropFactory._cone(2.0, 1.8, 2.4, 24), PropFactory._t(Vector3(-1.5, 0.9, 0)), clay],
		[PropFactory._sphere(2.0, 24, 12), PropFactory._t(Vector3(-1.5, 3.6, 0), Vector3(1, 0.85, 1)), copper],
		[PropFactory._cone(1.4, 1.4, 0.9, 24), PropFactory._t(Vector3(-1.5, 5.4, 0)), copper],
		[PropFactory._cone(0.25, 2.6, 0.12, 10), Transform3D(Basis(Vector3(0, 0, 1), -0.9), Vector3(0.4, 4.6, 0)), copper],
		[PropFactory._cone(0.18, 3.0, 0.18, 8), Transform3D(Basis(Vector3(0, 0, 1), 1.2), Vector3(-3.8, 4.4, 0)), wood],
	])
	var coals := MeshInstance3D.new()
	coals.mesh = PropFactory._cone(1.8, 0.3, 1.8, 20)
	coals.material_override = PropFactory.emissive("coals", Color(1.0, 0.35, 0.05), 2.0)
	coals.position = Vector3(-1.5, 1.85, 0)
	root.add_child(coals)
	var glass := MeshInstance3D.new()
	glass.mesh = PropFactory._cone(0.9, 2.2, 1.1, 28)
	glass.material_override = clear_glass()
	glass.position = Vector3(2.6, 1.2, 0.6)
	root.add_child(glass)
	_mesh(root, [[PropFactory._cone(1.6, 0.14, 1.6, 28), PropFactory._t(Vector3(2.6, 0.07, 0.6)), m("porcelain", Color(0.97, 0.97, 0.95), 0.2)],
		[PropFactory._sphere(1.2, 12, 6), PropFactory._t(Vector3(2.0, 0.05, -1.6), Vector3(2.2, 0.05, 1.0)), m("banana_leaf", Color(0.2, 0.55, 0.2))]])
	root.set_meta("fill", _fill(root, 0.85, 1.9, Vector3(2.6, 0.2, 0.6)))
	_label(root, "JAVA", Vector3(-1.5, 3.6, 2.0), Color(1.0, 0.9, 0.6), 170)
	root.set_meta("entry", Vector3(-1.5, 6.2, 0))
	root.set_meta("spout", Vector3(1.7, 3.7, 0.3))
	root.set_meta("cup", Vector3(2.6, 1.2, 0.6))
