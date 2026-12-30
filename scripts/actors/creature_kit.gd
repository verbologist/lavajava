class_name CreatureKit
extends RefCounted
## Builds cute, smooth characters (villagers, firefighters, animals) from primitives.
## Returns a Dictionary of animatable parts: legs, arms, head, body, eyes, pupils, mouth.

static var _mats: Dictionary = {}
static var _meshes: Dictionary = {}

const SKIN := [Color(1.0, 0.84, 0.7), Color(0.92, 0.7, 0.52), Color(0.72, 0.5, 0.36), Color(0.5, 0.34, 0.24)]
const HAIR := [Color(0.1, 0.07, 0.05), Color(0.35, 0.2, 0.1), Color(0.85, 0.7, 0.35), Color(0.6, 0.6, 0.6), Color(0.55, 0.15, 0.08)]
const PANTS := [Color(0.25, 0.3, 0.5), Color(0.35, 0.28, 0.2), Color(0.2, 0.2, 0.22), Color(0.85, 0.8, 0.7)]


static func mat(c: Color, rough: float = 0.7) -> StandardMaterial3D:
	var key := c.to_html() + str(rough)
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	_mats[key] = m
	return m


static func sphere(r: float) -> SphereMesh:
	var key := "s%.3f" % r
	if not _meshes.has(key):
		_meshes[key] = PropFactory._sphere(r, 16, 8)
	return _meshes[key]


static func capsule(r: float, h: float) -> CapsuleMesh:
	var key := "c%.3f_%.3f" % [r, h]
	if not _meshes.has(key):
		var c := CapsuleMesh.new()
		c.radius = r
		c.height = maxf(h, r * 2.0)
		c.radial_segments = 12
		c.rings = 4
		_meshes[key] = c
	return _meshes[key]


static func cone(bottom: float, h: float, top: float = 0.0) -> CylinderMesh:
	var key := "k%.3f_%.3f_%.3f" % [bottom, h, top]
	if not _meshes.has(key):
		_meshes[key] = PropFactory._cone(bottom, h, top, 10)
	return _meshes[key]


static func part(parent: Node3D, mesh: Mesh, color: Color, pos: Vector3, scl: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(color)
	mi.position = pos
	mi.scale = scl
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


## Googly eyes facing -Z. Returns [eyes, pupils].
static func eyes(parent: Node3D, center: Vector3, spacing: float, r: float) -> Array:
	var es: Array[Node3D] = []
	var ps: Array[Node3D] = []
	for side in [-1.0, 1.0]:
		var e := part(parent, sphere(r), Color.WHITE, center + Vector3(side * spacing, 0, 0))
		var p := part(e, sphere(r * 0.55), Color(0.03, 0.02, 0.02), Vector3(0, 0, -r * 0.62))
		es.append(e)
		ps.append(p)
	return [es, ps]


# ---------------------------------------------------------------- people

static func build_person(root: Node3D, rng: RandomNumberGenerator, firefighter: bool, shirts: Array, toga: bool = false, lei: bool = false, grass_skirt: bool = false) -> Dictionary:
	var skin: Color = SKIN[rng.randi_range(0, SKIN.size() - 1)]
	var shirt: Color = Color(0.86, 0.16, 0.1) if firefighter else shirts[rng.randi_range(0, shirts.size() - 1)]
	var pants: Color = Color(0.18, 0.18, 0.22) if firefighter else PANTS[rng.randi_range(0, PANTS.size() - 1)]
	var hair: Color = HAIR[rng.randi_range(0, HAIR.size() - 1)]
	if toga:
		shirt = Color(0.97, 0.95, 0.9)
		pants = skin

	var legs: Array[Node3D] = []
	for side in [-1.0, 1.0]:
		var hip := pivot(root, Vector3(side * 0.11, 0.66, 0))
		part(hip, capsule(0.09, 0.68), pants, Vector3(0, -0.32, 0))
		legs.append(hip)
	var body := part(root, capsule(0.23, 0.8), shirt, Vector3(0, 1.0, 0))
	if firefighter:
		part(root, cone(0.245, 0.09, 0.245), Color(1.0, 0.85, 0.15), Vector3(0, 0.92, 0))
		part(root, cone(0.245, 0.09, 0.245), Color(1.0, 0.85, 0.15), Vector3(0, 1.15, 0))
	var arms: Array[Node3D] = []
	for side in [-1.0, 1.0]:
		var sh := pivot(root, Vector3(side * 0.3, 1.25, 0))
		part(sh, capsule(0.075, 0.6), shirt, Vector3(0, -0.25, 0))
		part(sh, sphere(0.085), skin, Vector3(0, -0.56, 0))
		arms.append(sh)
	var head := pivot(root, Vector3(0, 1.64, 0))
	part(head, sphere(0.25), skin, Vector3.ZERO)
	if firefighter:
		part(head, sphere(0.28), Color(1.0, 0.82, 0.1), Vector3(0, 0.1, 0.03), Vector3(1.0, 0.65, 1.05))
		part(head, cone(0.36, 0.04, 0.36), Color(1.0, 0.82, 0.1), Vector3(0, 0.05, 0.05))
	else:
		part(head, sphere(0.26), hair, Vector3(0, 0.12, 0.08), Vector3(1.03, 0.62, 1.0))
	if lei:
		var flower_cols := [Color(1, 0.45, 0.7), Color(1, 0.9, 0.3), Color(1, 1, 1), Color(0.75, 0.4, 0.95), Color(1, 0.55, 0.2)]
		var fc: Color = flower_cols[rng.randi_range(0, flower_cols.size() - 1)]
		for k in 10:
			var a := k * TAU / 10.0
			part(root, sphere(0.06), fc, Vector3(cos(a) * 0.2, 1.37 - absf(sin(a * 0.5)) * 0.08, sin(a) * 0.2 - 0.02))
	if grass_skirt:
		part(root, cone(0.42, 0.55, 0.24), Color(0.72, 0.68, 0.3), Vector3(0, 0.6, 0))
		part(root, cone(0.43, 0.08, 0.43), Color(0.85, 0.35, 0.5), Vector3(0, 0.86, 0))
	if toga:
		# Draped sash across the body and a laurel wreath.
		part(root, capsule(0.07, 1.0), Color(0.75, 0.15, 0.15), Vector3(0, 1.0, -0.12), Vector3.ONE, Vector3(0, 0, 0.7))
		part(root, cone(0.3, 0.35, 0.24), Color(0.97, 0.95, 0.9), Vector3(0, 0.55, 0))
		var wreath := TorusMesh.new()
		wreath.inner_radius = 0.22
		wreath.outer_radius = 0.28
		part(head, wreath, Color(0.3, 0.6, 0.2), Vector3(0, 0.12, 0), Vector3.ONE, Vector3(-0.15, 0, 0))
	var ey := eyes(head, Vector3(0, 0.03, -0.2), 0.09, 0.07)
	var mouth := part(head, sphere(0.05), Color(0.35, 0.08, 0.06), Vector3(0, -0.11, -0.225), Vector3(1.2, 0.5, 0.5))
	return {"legs": legs, "arms": arms, "head": head, "body": body, "eyes": ey[0], "pupils": ey[1], "mouth": mouth, "alert_h": 2.4}


# ---------------------------------------------------------------- animals

static func _quadruped(root: Node3D, body_col: Color, body_size: Vector3, leg_col: Color, leg_len: float, leg_r: float,
		head_col: Color, head_r: float, head_pos: Vector3) -> Dictionary:
	var legs: Array[Node3D] = []
	for lz in [-1.0, 1.0]:
		for lx in [-1.0, 1.0]:
			var hip := pivot(root, Vector3(lx * body_size.x * 0.28, leg_len, lz * body_size.z * 0.3))
			part(hip, capsule(leg_r, leg_len + leg_r), leg_col, Vector3(0, -leg_len * 0.5, 0))
			legs.append(hip)
	var body := part(root, sphere(0.5), body_col, Vector3(0, leg_len + body_size.y * 0.35, 0), body_size)
	var head := pivot(root, head_pos)
	part(head, sphere(head_r), head_col, Vector3.ZERO)
	var ey := eyes(head, Vector3(0, head_r * 0.3, -head_r * 0.72), head_r * 0.42, head_r * 0.34)
	var no_arms: Array[Node3D] = []
	return {"legs": legs, "arms": no_arms, "head": head, "body": body, "eyes": ey[0], "pupils": ey[1], "alert_h": head_pos.y + 1.0}


static func _biped_bird(root: Node3D, body_col: Color, belly_col: Color, head_col: Color, beak_col: Color, leg_col: Color) -> Dictionary:
	var legs: Array[Node3D] = []
	for side in [-1.0, 1.0]:
		var hip := pivot(root, Vector3(side * 0.12, 0.32, 0))
		part(hip, capsule(0.035, 0.34), leg_col, Vector3(0, -0.16, 0))
		legs.append(hip)
	var body := part(root, sphere(0.3), body_col, Vector3(0, 0.55, 0), Vector3(1.0, 1.0, 1.25))
	part(root, sphere(0.24), belly_col, Vector3(0, 0.52, -0.14), Vector3(1.0, 1.1, 0.9))
	var wings: Array[Node3D] = []
	for side in [-1.0, 1.0]:
		var w := pivot(root, Vector3(side * 0.28, 0.62, 0.02))
		part(w, sphere(0.16), body_col, Vector3(side * 0.04, -0.06, 0.05), Vector3(0.4, 1.0, 1.5))
		wings.append(w)
	var head := pivot(root, Vector3(0, 0.92, -0.2))
	part(head, sphere(0.17), head_col, Vector3.ZERO)
	part(head, cone(0.07, 0.18, 0.0), beak_col, Vector3(0, -0.03, -0.2), Vector3.ONE, Vector3(-PI * 0.5, 0, 0))
	var ey := eyes(head, Vector3(0, 0.05, -0.12), 0.08, 0.06)
	return {"legs": legs, "arms": wings, "head": head, "body": body, "eyes": ey[0], "pupils": ey[1], "alert_h": 1.5, "biped": true, "wings": true}


static func build_animal(root: Node3D, kind: String, rng: RandomNumberGenerator) -> Dictionary:
	var d: Dictionary
	match kind:
		"pig":
			var pink := Color(1.0, 0.68, 0.72)
			d = _quadruped(root, pink, Vector3(0.9, 0.75, 1.3), pink, 0.3, 0.09, pink, 0.36, Vector3(0, 0.75, -0.72))
			part(d["head"], cone(0.14, 0.14, 0.14), Color(0.95, 0.52, 0.6), Vector3(0, -0.06, -0.36), Vector3.ONE, Vector3(PI * 0.5, 0, 0))
			for side in [-1.0, 1.0]:
				part(d["head"], cone(0.1, 0.18), pink, Vector3(side * 0.2, 0.3, 0.05), Vector3.ONE, Vector3(0, 0, side * -0.4))
			part(root, sphere(0.08), pink, Vector3(0, 0.7, 0.68))
		"sheep":
			var wool := Color(0.97, 0.96, 0.92)
			var dark := Color(0.2, 0.19, 0.2)
			d = _quadruped(root, wool, Vector3(0.95, 0.8, 1.2), dark, 0.4, 0.07, dark, 0.25, Vector3(0, 0.95, -0.68))
			for i in 6:
				var a := i * TAU / 6.0
				part(root, sphere(0.32), wool, Vector3(cos(a) * 0.32, 0.88 + sin(a * 2.0) * 0.06, sin(a) * 0.45))
			part(d["head"], sphere(0.16), wool, Vector3(0, 0.17, 0.05))
			for side in [-1.0, 1.0]:
				part(d["head"], sphere(0.08), dark, Vector3(side * 0.24, 0.05, 0.02), Vector3(1.6, 0.6, 1.0))
		"goat":
			var fur := Color(0.92, 0.89, 0.83)
			d = _quadruped(root, fur, Vector3(0.65, 0.6, 1.1), fur, 0.55, 0.07, fur, 0.24, Vector3(0, 1.15, -0.62))
			for side in [-1.0, 1.0]:
				part(d["head"], cone(0.06, 0.4), Color(0.5, 0.45, 0.4), Vector3(side * 0.1, 0.28, 0.12), Vector3.ONE, Vector3(0.7, 0, side * 0.15))
			part(d["head"], cone(0.07, 0.2), fur, Vector3(0, -0.25, -0.1), Vector3.ONE, Vector3(PI, 0, 0))
		"deer":
			var brown := Color(0.62, 0.4, 0.22)
			d = _quadruped(root, brown, Vector3(0.6, 0.55, 1.2), brown, 0.75, 0.06, brown, 0.22, Vector3(0, 1.6, -0.72))
			part(root, capsule(0.12, 0.7), brown, Vector3(0, 1.3, -0.55), Vector3.ONE, Vector3(0.6, 0, 0))
			for side in [-1.0, 1.0]:
				part(d["head"], cone(0.03, 0.45, 0.02), Color(0.45, 0.32, 0.2), Vector3(side * 0.1, 0.35, 0.05), Vector3.ONE, Vector3(0, 0, side * -0.35))
				part(d["head"], sphere(0.08), brown, Vector3(side * 0.2, 0.15, 0.05), Vector3(1.6, 0.6, 0.8))
			part(root, sphere(0.09), Color.WHITE, Vector3(0, 1.1, 0.65))
			for i in 4:
				part(root, sphere(0.05), Color(0.95, 0.9, 0.8), Vector3(rng.randf_range(-0.2, 0.2), 1.2, rng.randf_range(-0.3, 0.4)))
		"horse":
			# Small, stocky Icelandic horse with a shaggy mane.
			var coats := [Color(0.55, 0.35, 0.2), Color(0.9, 0.85, 0.75), Color(0.25, 0.2, 0.18), Color(0.7, 0.5, 0.3)]
			var coat: Color = coats[rng.randi_range(0, coats.size() - 1)]
			var mane := coat.darkened(0.5) if coat.get_luminance() > 0.5 else Color(0.92, 0.88, 0.8)
			d = _quadruped(root, coat, Vector3(0.75, 0.75, 1.5), coat, 0.7, 0.09, coat, 0.26, Vector3(0, 1.75, -0.95))
			part(root, capsule(0.16, 0.8), coat, Vector3(0, 1.45, -0.75), Vector3.ONE, Vector3(0.7, 0, 0))
			part(d["head"], sphere(0.18), coat, Vector3(0, -0.12, -0.28), Vector3(0.9, 0.9, 1.4))
			for i in 4:
				part(root, sphere(0.13), mane, Vector3(0, 1.55 + i * 0.12, -0.6 - i * 0.1))
			part(d["head"], sphere(0.14), mane, Vector3(0, 0.22, -0.05), Vector3(1, 0.7, 1.5))
			part(root, capsule(0.1, 0.8), mane, Vector3(0, 1.0, 0.8), Vector3.ONE, Vector3(-0.4, 0, 0))
			d["alert_h"] = 2.6
		"komodo":
			var scales := Color(0.45, 0.45, 0.35)
			var legs: Array[Node3D] = []
			for lz in [-1.0, 1.0]:
				for lx in [-1.0, 1.0]:
					var hip := pivot(root, Vector3(lx * 0.35, 0.25, lz * 0.45))
					part(hip, capsule(0.08, 0.35), scales, Vector3(lx * 0.08, -0.1, 0), Vector3.ONE, Vector3(0, 0, lx * 0.7))
					legs.append(hip)
			var body := part(root, sphere(0.5), scales, Vector3(0, 0.35, 0), Vector3(0.7, 0.45, 1.8))
			part(root, cone(0.22, 1.6, 0.02), scales, Vector3(0, 0.3, 1.5), Vector3.ONE, Vector3(PI * 0.5, 0, 0))
			var head := pivot(root, Vector3(0, 0.4, -1.05))
			part(head, sphere(0.22), scales, Vector3.ZERO, Vector3(0.9, 0.65, 1.5))
			part(head, cone(0.02, 0.35, 0.02), Color(0.9, 0.3, 0.3), Vector3(0, -0.04, -0.45), Vector3.ONE, Vector3(PI * 0.5, 0, 0))
			var ey := eyes(head, Vector3(0, 0.1, -0.12), 0.12, 0.07)
			var no_arms: Array[Node3D] = []
			d = {"legs": legs, "arms": no_arms, "head": head, "body": body, "eyes": ey[0], "pupils": ey[1], "alert_h": 1.3}
		"monkey", "snowmonkey", "orangutan":
			var fur := Color(0.45, 0.3, 0.2)
			var face := Color(0.95, 0.78, 0.65)
			if kind == "snowmonkey":
				fur = Color(0.62, 0.56, 0.5)
				face = Color(0.95, 0.45, 0.45)
			elif kind == "orangutan":
				fur = Color(0.78, 0.35, 0.12)
				face = Color(0.45, 0.32, 0.25)
				root.scale = Vector3.ONE * 1.35
			var legs: Array[Node3D] = []
			for side in [-1.0, 1.0]:
				var hip := pivot(root, Vector3(side * 0.13, 0.38, 0))
				part(hip, capsule(0.08, 0.42), fur, Vector3(0, -0.18, 0))
				legs.append(hip)
			var body := part(root, sphere(0.3), fur, Vector3(0, 0.7, 0), Vector3(1.0, 1.25, 0.9))
			var arms: Array[Node3D] = []
			for side in [-1.0, 1.0]:
				var sh := pivot(root, Vector3(side * 0.28, 0.9, 0))
				part(sh, capsule(0.065, 0.55), fur, Vector3(0, -0.24, 0))
				arms.append(sh)
			var head := pivot(root, Vector3(0, 1.18, -0.04))
			part(head, sphere(0.25), fur, Vector3.ZERO)
			part(head, sphere(0.18), face, Vector3(0, -0.02, -0.12), Vector3(1.1, 1.0, 0.8))
			for side in [-1.0, 1.0]:
				part(head, sphere(0.09), face, Vector3(side * 0.25, 0.02, 0.0), Vector3(0.6, 1.0, 1.0))
			part(root, capsule(0.04, 0.8), fur, Vector3(0, 0.6, 0.45), Vector3.ONE, Vector3(-0.9, 0, 0))
			var ey := eyes(head, Vector3(0, 0.05, -0.2), 0.08, 0.07)
			d = {"legs": legs, "arms": arms, "head": head, "body": body, "eyes": ey[0], "pupils": ey[1], "alert_h": 1.8, "biped": true}
		"puffin":
			d = _biped_bird(root, Color(0.1, 0.1, 0.12), Color(0.97, 0.97, 0.95), Color(0.1, 0.1, 0.12), Color(1.0, 0.45, 0.1), Color(1.0, 0.5, 0.15))
			part(d["head"], sphere(0.12), Color(0.95, 0.95, 0.95), Vector3(0, 0.0, -0.08), Vector3(1.2, 1.0, 0.8))
		_: # chicken
			d = _biped_bird(root, Color(0.98, 0.97, 0.94), Color(0.98, 0.97, 0.94), Color(0.98, 0.97, 0.94), Color(1.0, 0.65, 0.1), Color(1.0, 0.75, 0.2))
			part(d["head"], sphere(0.07), Color(0.9, 0.1, 0.1), Vector3(0, 0.17, 0.0), Vector3(0.6, 1.0, 1.5))
			part(d["head"], sphere(0.05), Color(0.9, 0.1, 0.1), Vector3(0, -0.12, -0.12))
	return d
