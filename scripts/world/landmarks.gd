class_name Landmarks
extends RefCounted
## Culturally themed set pieces for each region ("sights"). Burnable ones are Flammable;
## stone/water ones are plain nodes that the finale lava flood buries or boils away.

# kind: [title, where to place, footprint radius, burn params [fuel, burn_time, fire_size, fire_height] or [] for non-burnable]
const INFO := {
	# Hawaii
	"luau": ["Luau feast", "village", 4.5, [16.0, 6.0, 2.6, 1.2]],
	"pineapple_field": ["Pineapple field", "field", 9.0, []],
	"surf_shack": ["Surf shack", "coast", 3.5, [10.0, 5.0, 2.2, 1.8]],
	"canoes": ["Outrigger canoes", "coast", 4.5, [6.0, 4.0, 1.8, 0.8]],
	"hula_stage": ["Hula show", "village", 4.5, [10.0, 5.0, 2.4, 1.0]],
	"shave_ice": ["Shave ice stand", "village", 2.5, [6.0, 4.0, 1.8, 2.0]],
	"lei_stand": ["Lei stand", "village", 3.0, [8.0, 4.0, 1.8, 1.4]],
	# Iceland
	"turf_houses": ["Turf houses", "any", 6.5, [20.0, 7.0, 3.5, 2.5]],
	"geyser": ["Geyser", "any", 4.0, []],
	"longship": ["Viking longship", "coast", 6.5, [16.0, 7.0, 3.0, 2.0]],
	"fish_racks": ["Fish drying racks", "coast", 3.5, [6.0, 4.0, 1.8, 1.4]],
	"lighthouse": ["Lighthouse", "coast", 3.0, []],
	# Italy
	"pizzeria": ["Pizzeria", "village", 5.0, [20.0, 7.0, 3.2, 2.5]],
	"leaning_tower": ["Leaning tower", "any", 4.0, []],
	"lemon_grove": ["Lemon grove", "field", 12.0, []],
	# Japan
	"castle": ["Castle", "any", 6.5, [30.0, 9.0, 4.2, 6.0]],
	"sushi": ["Giant sushi", "village", 3.0, [14.0, 6.0, 2.4, 1.5]],
	"ramen_stand": ["Ramen stand", "village", 3.0, [9.0, 5.0, 2.0, 1.6]],
	"koi_pond": ["Koi pond", "any", 5.5, []],
	"onsen": ["Hot spring", "any", 4.5, []],
	"zen_garden": ["Zen garden", "any", 5.0, []],
	"vending": ["Vending machines", "village", 2.5, [8.0, 4.0, 1.8, 1.2]],
	# Indonesia
	"rice_terraces": ["Rice terraces", "any", 8.0, [14.0, 6.0, 3.5, 1.5]],
	"gamelan": ["Gamelan pavilion", "village", 4.0, [16.0, 6.0, 2.8, 2.0]],
	"batik": ["Batik drying lines", "village", 4.0, [8.0, 4.0, 2.0, 1.5]],
	"satay": ["Satay grill", "village", 2.5, [8.0, 4.0, 1.8, 1.2]],
	"wayang": ["Shadow puppet stage", "village", 3.5, [8.0, 4.0, 2.0, 1.6]],
	"rafflesia": ["Giant Rafflesia flower", "any", 2.2, [5.0, 3.0, 1.6, 0.6]],
}

# Field landmarks: [subkind, rows, cols, spacing]
const FIELDS := {
	"pineapple_field": ["pineapple", 5, 7, 2.2],
	"lemon_grove": ["lemon", 4, 5, 4.5],
}


static func m(key: String, c: Color, rough: float = 0.8) -> StandardMaterial3D:
	return PropFactory._mat(key, c, rough)


static func glow(key: String, c: Color, e: float = 2.0) -> StandardMaterial3D:
	return PropFactory.emissive(key, c, e)


static func bx(parts: Array, size: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> void:
	var b := BoxMesh.new()
	b.size = size
	parts.append([b, Transform3D(Basis.from_euler(rot), pos), mat])


static func sp(parts: Array, r: float, pos: Vector3, mat: Material, scl: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO) -> void:
	parts.append([PropFactory._sphere(r, 16, 8), Transform3D(Basis.from_euler(rot) * Basis.from_scale(scl), pos), mat])


static func cy(parts: Array, bottom: float, h: float, pos: Vector3, mat: Material, top: float = -1.0, segs: int = 12, rot: Vector3 = Vector3.ZERO) -> void:
	parts.append([PropFactory._cone(bottom, h, bottom if top < 0.0 else top, segs), Transform3D(Basis.from_euler(rot), pos), mat])


static func tor(parts: Array, inner: float, outer: float, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> void:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 20
	t.ring_segments = 8
	parts.append([t, Transform3D(Basis.from_euler(rot) * Basis.from_scale(scl), pos), mat])


static func torch(parts: Array, pos: Vector3) -> void:
	cy(parts, 0.06, 2.4, pos + Vector3(0, 1.2, 0), m("bamboo", Color(0.78, 0.66, 0.36)))
	cy(parts, 0.14, 0.3, pos + Vector3(0, 2.5, 0), m("bamboo", Color(0.78, 0.66, 0.36)), 0.2)
	sp(parts, 0.16, pos + Vector3(0, 2.8, 0), glow("torch_flame", Color(1.0, 0.55, 0.1), 3.0), Vector3(1, 1.8, 1))


static func label(node: Node3D, text: String, pos: Vector3, color: Color = Color(0.2, 0.1, 0.05), size: int = 96, rot_y: float = 0.0) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.008
	l.modulate = color
	l.outline_size = 12
	l.outline_modulate = Color(1, 1, 1, 0.9)
	l.position = pos
	l.rotation.y = rot_y
	node.add_child(l)


## Builds a landmark node. Returns null for unknown kinds.
static func make(kind: String, rng: RandomNumberGenerator, level: LevelController) -> Node3D:
	if not INFO.has(kind):
		return null
	var info: Array = INFO[kind]
	if FIELDS.has(kind):
		var marker := Node3D.new()
		marker.set_meta("field", FIELDS[kind])
		_tag(marker, info)
		return marker
	var parts := []
	var root: Node3D
	var burn: Array = info[3]
	if burn.is_empty():
		root = Node3D.new()
	else:
		var f := Flammable.new()
		f.kind = "landmark"
		f.fuel = burn[0]
		f.burn_time = burn[1]
		f.fire_size = burn[2]
		f.fire_height = burn[3]
		f.radius = info[2]
		f.spread_radius = info[2] + 3.0
		f.ground_burn = info[2] + 1.5
		root = f
	_tag(root, info)
	match kind:
		"luau": _luau(parts)
		"surf_shack": _surf_shack(parts, root)
		"canoes": _canoes(parts)
		"hula_stage":
			_hula_stage(parts)
			root.set_meta("dancers", 4)
		"shave_ice":
			_shave_ice(parts)
			root.set_meta("cold", true)
		"lei_stand": _lei_stand(parts, root)
		"turf_houses": _turf_houses(parts)
		"longship": _longship(parts)
		"fish_racks": _fish_racks(parts)
		"lighthouse": _lighthouse(parts)
		"pizzeria": _pizzeria(parts, root)
		"leaning_tower":
			_leaning_tower(parts)
			root.set_meta("topple", true)
		"castle": _castle(parts)
		"sushi": _sushi(parts)
		"ramen_stand": _ramen(parts, root)
		"zen_garden": _zen(parts)
		"vending": _vending(parts)
		"rice_terraces": _rice_terraces(parts)
		"gamelan": _gamelan(parts)
		"batik": _batik(parts)
		"satay": _satay(parts, root)
		"wayang": _wayang(parts)
		"rafflesia": _rafflesia(parts)
		"geyser", "koi_pond", "onsen":
			return _water(kind, info, rng, level)
	var mi := MeshInstance3D.new()
	mi.mesh = PropFactory.merge(parts)
	root.add_child(mi)
	if root is Flammable:
		(root as Flammable).mesh = mi
	return root


static func _tag(n: Node3D, info: Array) -> void:
	n.set_meta("title", info[0])
	n.set_meta("place", info[1])
	n.set_meta("radius", info[2])


# ---------------------------------------------------------------- Hawaii

static func _luau(p: Array) -> void:
	var wood := m("luau_wood", Color(0.5, 0.33, 0.2))
	bx(p, Vector3(6.0, 0.15, 1.6), Vector3(0, 0.9, 0), wood)
	bx(p, Vector3(6.1, 0.06, 1.7), Vector3(0, 0.99, 0), m("luau_cloth", Color(0.9, 0.3, 0.35)))
	for x in [-2.7, 2.7]:
		for z in [-0.6, 0.6]:
			cy(p, 0.08, 0.9, Vector3(x, 0.45, z), wood)
	for z in [-1.5, 1.5]:
		bx(p, Vector3(5.5, 0.12, 0.5), Vector3(0, 0.5, z), wood)
	sp(p, 0.5, Vector3(0, 1.35, 0), m("roast_pig", Color(0.72, 0.4, 0.22), 0.5), Vector3(1.6, 1.0, 2.6))
	sp(p, 0.34, Vector3(0, 1.45, -1.35), m("roast_pig", Color(0.72, 0.4, 0.22), 0.5))
	sp(p, 0.13, Vector3(0, 1.4, -1.68), m("apple", Color(0.85, 0.1, 0.1), 0.4))
	bx(p, Vector3(2.0, 0.03, 1.2), Vector3(0, 1.03, 0), m("banana_leaf", Color(0.2, 0.55, 0.2)))
	for x in [-2.2, -1.5, 1.6, 2.3]:
		sp(p, 0.25, Vector3(x, 1.3, 0.2), m("pineapple", Color(0.88, 0.62, 0.15)), Vector3(1, 1.5, 1))
		cy(p, 0.18, 0.4, Vector3(x, 1.8, 0.2), m("pine_crown", Color(0.25, 0.55, 0.2)), 0.0, 6)
	for x in [-3.6, 3.6]:
		for z in [-1.8, 1.8]:
			torch(p, Vector3(x, 0, z))


static func _surf_shack(p: Array, root: Node3D) -> void:
	bx(p, Vector3(3.0, 2.4, 2.5), Vector3(0, 1.2, 0), m("shack_wood", Color(0.55, 0.4, 0.25)))
	var roof := PrismMesh.new()
	roof.size = Vector3(3.8, 1.4, 3.2)
	p.append([roof, PropFactory._t(Vector3(0, 3.1, 0)), m("hut_roof", Color(0.88, 0.74, 0.36))])
	bx(p, Vector3(3.2, 0.15, 0.6), Vector3(0, 1.1, -1.5), m("shack_wood", Color(0.55, 0.4, 0.25)))
	var colors := [Color(0.95, 0.25, 0.25), Color(0.2, 0.75, 0.8), Color(1.0, 0.85, 0.2), Color(0.98, 0.98, 0.95), Color(0.95, 0.5, 0.75)]
	for i in 5:
		sp(p, 0.5, Vector3(2.3 + i * 0.05, 1.2, -1.0 + i * 0.55), m("board%d" % i, colors[i], 0.3), Vector3(0.55, 2.4, 0.12), Vector3(0, 0, -0.15))
	label(root, "SURF", Vector3(0, 2.0, -1.27), Color(0.9, 0.95, 1.0), 110, PI)


static func _canoes(p: Array) -> void:
	var hull := m("canoe", Color(0.45, 0.28, 0.15), 0.6)
	for i in 2:
		var x := -1.8 + i * 4.0
		sp(p, 0.5, Vector3(x, 0.35, 0), hull, Vector3(1.1, 0.7, 7.0))
		sp(p, 0.5, Vector3(x + 1.9, 0.25, 0), hull, Vector3(0.4, 0.35, 4.5))
		for z in [-1.2, 1.2]:
			cy(p, 0.06, 2.2, Vector3(x + 1.0, 0.55, z), hull, -1.0, 6, Vector3(0, 0, PI * 0.5))
		bx(p, Vector3(0.12, 0.05, 1.6), Vector3(x - 0.2, 0.75, 0.8), hull, Vector3(0.3, 0, 0))


static func _hula_stage(p: Array) -> void:
	var wood := m("stage_wood", Color(0.55, 0.38, 0.22))
	bx(p, Vector3(6.0, 0.6, 4.0), Vector3(0, 0.3, 0), wood)
	bx(p, Vector3(6.3, 0.45, 4.3), Vector3(0, 0.22, 0), m("hut_roof", Color(0.88, 0.74, 0.36)))
	cy(p, 0.35, 0.9, Vector3(2.4, 1.05, 1.4), m("pahu", Color(0.4, 0.25, 0.15)))
	sp(p, 0.36, Vector3(2.4, 1.5, 1.4), m("drumhead", Color(0.9, 0.85, 0.7)), Vector3(1, 0.1, 1))
	for x in [-3.2, 3.2]:
		for z in [-2.2, 2.2]:
			torch(p, Vector3(x, 0, z))


static func _shave_ice(p: Array) -> void:
	bx(p, Vector3(2.4, 1.1, 1.4), Vector3(0, 0.9, 0), m("cart_teal", Color(0.3, 0.75, 0.75)))
	for x in [-0.9, 0.9]:
		cy(p, 0.35, 0.15, Vector3(x, 0.35, 0.75), m("tire", Color(0.1, 0.1, 0.1)), -1.0, 14, Vector3(PI * 0.5, 0, 0))
	for x in [-1.1, 1.1]:
		for z in [-0.6, 0.6]:
			cy(p, 0.04, 1.4, Vector3(x, 2.1, z), m("chrome", Color(0.75, 0.76, 0.8), 0.3))
	for i in 4:
		bx(p, Vector3(0.65, 0.12, 1.6), Vector3(-0.98 + i * 0.65, 2.85, 0), m("awning%d" % (i % 2), Color(1.0, 0.5, 0.7) if i % 2 == 0 else Color(1, 1, 1)))
	cy(p, 0.12, 0.9, Vector3(0, 3.4, 0), m("paper_cone", Color(0.97, 0.97, 0.95)), 0.55)
	sp(p, 0.45, Vector3(-0.2, 4.0, 0), m("ice_red", Color(1.0, 0.2, 0.3), 0.3))
	sp(p, 0.45, Vector3(0.25, 4.05, 0.1), m("ice_blue", Color(0.2, 0.5, 1.0), 0.3))
	sp(p, 0.42, Vector3(0.0, 4.4, -0.1), m("ice_yellow", Color(1.0, 0.9, 0.2), 0.3))


static func _lei_stand(p: Array, root: Node3D) -> void:
	var wood := m("stand_wood", Color(0.6, 0.42, 0.25))
	bx(p, Vector3(3.0, 0.12, 1.2), Vector3(0, 1.0, 0), wood)
	for x in [-1.4, 1.4]:
		cy(p, 0.06, 2.6, Vector3(x, 1.3, 0.4), wood)
	bx(p, Vector3(3.0, 0.08, 0.08), Vector3(0, 2.5, 0.4), wood)
	var colors := [Color(1, 0.45, 0.7), Color(1, 0.9, 0.3), Color(1, 1, 1), Color(0.7, 0.4, 0.9), Color(1, 0.25, 0.25), Color(1, 0.6, 0.2)]
	for i in 6:
		tor(p, 0.18, 0.26, Vector3(-1.2 + i * 0.48, 2.15, 0.4), m("lei%d" % i, colors[i], 0.6), Vector3(PI * 0.5, 0, 0), Vector3(1, 1, 1.6))
	var roof := PrismMesh.new()
	roof.size = Vector3(3.4, 0.8, 1.8)
	p.append([roof, PropFactory._t(Vector3(0, 3.0, 0.2)), m("hut_roof", Color(0.88, 0.74, 0.36))])
	label(root, "ALOHA", Vector3(0, 1.45, -0.62), Color(0.85, 0.2, 0.4), 120, PI)


# ---------------------------------------------------------------- Iceland

static func _turf_houses(p: Array) -> void:
	var turf := m("turf", Color(0.36, 0.56, 0.26), 0.95)
	var sod := m("sod", Color(0.42, 0.35, 0.25), 0.95)
	var fronts := [Color(0.95, 0.95, 0.92), Color(0.7, 0.15, 0.12), Color(0.15, 0.15, 0.17)]
	for i in 3:
		var x := -3.6 + i * 3.6
		bx(p, Vector3(3.2, 2.0, 5.0), Vector3(x, 1.0, 0.3), sod)
		var roof := PrismMesh.new()
		roof.size = Vector3(3.7, 1.9, 5.4)
		p.append([roof, PropFactory._t(Vector3(x, 2.95, 0.3)), turf])
		bx(p, Vector3(3.0, 2.4, 0.2), Vector3(x, 1.2, -2.25), m("front%d" % i, fronts[i]))
		var gable := PrismMesh.new()
		gable.size = Vector3(3.0, 1.6, 0.2)
		p.append([gable, PropFactory._t(Vector3(x, 3.2, -2.25)), m("front%d" % i, fronts[i])])
		bx(p, Vector3(0.8, 1.5, 0.1), Vector3(x, 0.75, -2.38), m("door", Color(0.32, 0.2, 0.12)))
		bx(p, Vector3(0.5, 0.5, 0.1), Vector3(x, 2.9, -2.38), PropFactory.glass_material())


static func _longship(p: Array) -> void:
	var wood := m("ship_wood", Color(0.45, 0.3, 0.17), 0.7)
	sp(p, 0.5, Vector3(0, 0.6, 0), wood, Vector3(2.6, 1.5, 11.0))
	bx(p, Vector3(2.2, 0.1, 9.0), Vector3(0, 1.2, 0), m("deck", Color(0.6, 0.45, 0.28)))
	var shield := [Color(0.85, 0.15, 0.12), Color(0.95, 0.85, 0.2), Color(0.2, 0.35, 0.75)]
	for i in 7:
		for side in [-1.0, 1.0]:
			cy(p, 0.42, 0.08, Vector3(side * 1.25, 1.15, -3.6 + i * 1.2), m("shield%d" % (i % 3), shield[i % 3]), -1.0, 14, Vector3(0, 0, PI * 0.5))
	cy(p, 0.12, 7.0, Vector3(0, 4.6, 0), wood)
	for i in 6:
		bx(p, Vector3(0.82, 4.0, 0.1), Vector3(-2.05 + i * 0.82, 5.2, 0), m("sail%d" % (i % 2), Color(0.85, 0.15, 0.12) if i % 2 == 0 else Color(0.96, 0.94, 0.88)))
	cy(p, 0.25, 2.2, Vector3(0, 2.0, -5.6), wood, 0.18, 8, Vector3(-0.5, 0, 0))
	sp(p, 0.4, Vector3(0, 3.0, -6.2), wood, Vector3(0.8, 0.8, 1.4))
	cy(p, 0.12, 0.5, Vector3(0, 3.2, -6.9), m("dragon_jaw", Color(0.85, 0.25, 0.15)), 0.0, 8, Vector3(-PI * 0.5, 0, 0))
	cy(p, 0.25, 2.2, Vector3(0, 2.0, 5.6), wood, 0.12, 8, Vector3(0.6, 0, 0))


static func _fish_racks(p: Array) -> void:
	var wood := m("rack_wood", Color(0.55, 0.38, 0.22))
	var fish := m("fish", Color(0.66, 0.68, 0.7), 0.4)
	for rack in 2:
		var z := -1.2 + rack * 2.4
		for x in [-2.0, 2.0]:
			cy(p, 0.07, 2.6, Vector3(x, 1.3, z), wood)
		cy(p, 0.05, 4.2, Vector3(0, 2.5, z), wood, -1.0, 6, Vector3(0, 0, PI * 0.5))
		for i in 12:
			var x := -1.7 + i * 0.31
			sp(p, 0.5, Vector3(x, 2.0, z), fish, Vector3(0.18, 0.75, 0.08))
			cy(p, 0.1, 0.18, Vector3(x, 1.55, z), fish, 0.0, 4, Vector3(PI, 0, 0))


static func _lighthouse(p: Array) -> void:
	cy(p, 2.2, 1.0, Vector3(0, 0.5, 0), m("light_base", Color(0.55, 0.55, 0.55)))
	for i in 5:
		var r0 := lerpf(1.5, 1.05, i / 5.0)
		var r1 := lerpf(1.5, 1.05, (i + 1) / 5.0)
		cy(p, r0, 2.0, Vector3(0, 2.0 + i * 2.0, 0), m("lh%d" % (i % 2), Color(0.85, 0.12, 0.1) if i % 2 == 0 else Color(0.97, 0.97, 0.95)), r1, 18)
	cy(p, 1.5, 0.2, Vector3(0, 11.1, 0), m("lh_dark", Color(0.15, 0.15, 0.17)), -1.0, 18)
	cy(p, 0.85, 1.3, Vector3(0, 11.85, 0), glow("lamp", Color(1.0, 0.92, 0.6), 3.0), -1.0, 18)
	cy(p, 1.1, 1.0, Vector3(0, 13.0, 0), m("lh0", Color(0.85, 0.12, 0.1)), 0.0, 18)


# ---------------------------------------------------------------- Italy

static func _pizzeria(p: Array, root: Node3D) -> void:
	bx(p, Vector3(6.0, 3.2, 5.0), Vector3(0, 1.6, 0), m("pizzeria_wall", Color(0.96, 0.86, 0.66)))
	var roof := PrismMesh.new()
	roof.size = Vector3(6.6, 1.2, 5.6)
	p.append([roof, PropFactory._t(Vector3(0, 3.8, 0)), m("roof_terracotta", Color(0.78, 0.34, 0.2))])
	bx(p, Vector3(1.0, 1.9, 0.12), Vector3(0, 0.95, -2.55), m("door", Color(0.32, 0.2, 0.12)))
	for x in [-1.9, 1.9]:
		bx(p, Vector3(1.1, 1.0, 0.1), Vector3(x, 1.7, -2.55), PropFactory.glass_material())
	var tri := [Color(0.1, 0.55, 0.25), Color(0.97, 0.97, 0.95), Color(0.8, 0.15, 0.15)]
	for i in 6:
		bx(p, Vector3(1.0, 0.12, 1.2), Vector3(-2.5 + i * 1.0, 2.6, -3.0), m("awn%d" % (i % 3), tri[i % 3]), Vector3(-0.35, 0, 0))
	var brick := m("oven_brick", Color(0.7, 0.35, 0.22))
	sp(p, 1.3, Vector3(3.9, 0.6, 0.8), brick, Vector3(1, 0.85, 1))
	sp(p, 0.5, Vector3(3.9, 0.55, -0.4), m("oven_mouth", Color(0.05, 0.03, 0.02)), Vector3(1, 0.9, 0.4))
	sp(p, 0.3, Vector3(3.9, 0.45, -0.35), glow("embers", Color(1.0, 0.35, 0.05), 2.5), Vector3(1.2, 0.6, 0.5))
	cy(p, 0.25, 2.0, Vector3(3.9, 2.4, 1.0), brick)
	# Giant pizza sign on the roof.
	var tilt := Vector3(-1.35, 0, 0)
	cy(p, 1.7, 0.18, Vector3(0, 5.6, -0.6), m("crust", Color(0.9, 0.68, 0.35)), -1.0, 28, tilt)
	cy(p, 1.45, 0.2, Vector3(0, 5.6, -0.68), m("sauce", Color(0.82, 0.12, 0.07), 0.35), -1.0, 28, tilt)
	for i in 6:
		var a := i * TAU / 6.0
		cy(p, 0.22, 0.22, Vector3(cos(a) * 0.85, 5.6 + sin(a) * 0.85 * 0.97, -0.75), m("pepperoni", Color(0.65, 0.12, 0.08)), -1.0, 14, tilt)
	for i in 5:
		sp(p, 0.28, Vector3(-0.8 + i * 0.4, 5.55 + (i % 2) * 0.4 - 0.2, -0.76), m("mozzarella", Color(1.0, 0.95, 0.75), 0.5), Vector3(1, 1, 0.3))
	label(root, "PIZZA", Vector3(0, 3.0, -2.62), Color(0.75, 0.12, 0.1), 130, PI)


static func _leaning_tower(p: Array) -> void:
	var marble := m("marble", Color(0.92, 0.89, 0.82), 0.5)
	var dark := m("tower_shadow", Color(0.7, 0.68, 0.62))
	cy(p, 2.6, 1.0, Vector3(0, 0.5, 0), marble, -1.0, 24)
	for i in 7:
		var y := 1.0 + i * 2.2
		cy(p, 2.1, 2.0, Vector3(0, y + 1.0, 0), marble, -1.0, 24)
		cy(p, 2.45, 0.2, Vector3(0, y + 2.1, 0), marble, -1.0, 24)
		for k in 10:
			var a := k * TAU / 10.0 + i * 0.3
			bx(p, Vector3(0.35, 1.2, 0.1), Vector3(cos(a) * 2.12, y + 1.0, sin(a) * 2.12), dark, Vector3(0, -a + PI * 0.5, 0))
	cy(p, 1.5, 2.0, Vector3(0, 17.4, 0), marble, -1.0, 20)
	cy(p, 1.7, 0.25, Vector3(0, 18.5, 0), marble, -1.0, 20)


# ---------------------------------------------------------------- Japan

static func _castle(p: Array) -> void:
	var stone := m("castle_stone", Color(0.55, 0.53, 0.5), 0.95)
	var white := m("castle_white", Color(0.97, 0.96, 0.92), 0.7)
	var roof := m("castle_roof", Color(0.24, 0.3, 0.34), 0.6)
	var gold := m("gold", Color(1.0, 0.8, 0.2), 0.3)
	var rot45 := Vector3(0, PI * 0.25, 0)
	cy(p, 6.0, 3.0, Vector3(0, 1.5, 0), stone, 4.6, 4, rot45)
	var tiers := [[6.0, 2.4, 5.6], [4.4, 2.0, 4.2], [3.0, 1.8, 3.2]]
	var y := 3.0
	for t in tiers:
		bx(p, Vector3(t[0], t[1], t[0]), Vector3(0, y + t[1] * 0.5, 0), white)
		for k in 3:
			bx(p, Vector3(0.5, 0.6, 0.06), Vector3(-t[0] * 0.3 + k * t[0] * 0.3, y + t[1] * 0.55, -t[0] * 0.5 - 0.03), m("castle_window", Color(0.15, 0.13, 0.12)))
		y += t[1]
		cy(p, t[2] * 1.05, 1.3, Vector3(0, y + 0.55, 0), roof, t[2] * 0.4, 4, rot45)
		y += 1.0
	cy(p, 0.9, 1.4, Vector3(0, y + 0.5, 0), roof, 0.05, 4, rot45)
	for x in [-0.9, 0.9]:
		cy(p, 0.15, 0.6, Vector3(x, y + 0.6, 0), gold, 0.0, 6, Vector3(0, 0, -sign(x) * 0.6))


static func _sushi(p: Array) -> void:
	var wood := m("geta", Color(0.72, 0.55, 0.35), 0.7)
	bx(p, Vector3(4.6, 0.35, 2.4), Vector3(0, 0.55, 0), wood)
	for x in [-1.8, 1.8]:
		bx(p, Vector3(0.3, 0.4, 2.2), Vector3(x, 0.2, 0), wood)
	var rice := m("rice", Color(0.98, 0.98, 0.95), 0.7)
	sp(p, 0.5, Vector3(-0.9, 1.15, 0), rice, Vector3(1.8, 0.9, 1.0))
	sp(p, 0.5, Vector3(-0.9, 1.55, 0), m("salmon", Color(1.0, 0.52, 0.32), 0.4), Vector3(2.2, 0.35, 1.2))
	for k in 3:
		bx(p, Vector3(0.06, 0.05, 1.0), Vector3(-1.5 + k * 0.55, 1.72, 0), m("salmon_fat", Color(1.0, 0.85, 0.75)), Vector3(0, 0.5, 0))
	sp(p, 0.5, Vector3(0.9, 1.15, -0.4), rice, Vector3(1.6, 0.85, 0.9))
	sp(p, 0.5, Vector3(0.9, 1.5, -0.4), m("tuna", Color(0.85, 0.15, 0.22), 0.4), Vector3(1.9, 0.33, 1.05))
	for k in 3:
		var x := 0.4 + k * 0.6
		cy(p, 0.28, 0.5, Vector3(x, 0.97, 0.75), m("nori", Color(0.08, 0.13, 0.08)), -1.0, 16)
		cy(p, 0.22, 0.52, Vector3(x, 0.97, 0.75), rice, -1.0, 16)
		cy(p, 0.08, 0.54, Vector3(x, 0.97, 0.75), m("salmon", Color(1.0, 0.52, 0.32), 0.4), -1.0, 10)
	sp(p, 0.18, Vector3(-2.0, 0.85, 0.8), m("wasabi", Color(0.5, 0.75, 0.25)))
	for z in [-0.9, -0.75]:
		cy(p, 0.04, 3.6, Vector3(0.3, 0.8, z), m("chopstick", Color(0.35, 0.2, 0.12)), 0.02, 6, Vector3(0, 0.2, PI * 0.5))


static func _ramen(p: Array, root: Node3D) -> void:
	var wood := m("yatai", Color(0.6, 0.42, 0.24))
	bx(p, Vector3(3.0, 1.1, 1.6), Vector3(0, 0.95, 0), wood)
	for x in [-1.2, 1.2]:
		cy(p, 0.6, 0.12, Vector3(x, 0.6, 0.85), m("cart_wheel", Color(0.3, 0.2, 0.12)), -1.0, 16, Vector3(PI * 0.5, 0, 0))
	for x in [-1.4, 1.4]:
		for z in [-0.7, 0.7]:
			cy(p, 0.05, 1.6, Vector3(x, 2.3, z), wood)
	var roof := PrismMesh.new()
	roof.size = Vector3(3.6, 0.8, 2.2)
	p.append([roof, PropFactory._t(Vector3(0, 3.4, 0)), wood])
	for i in 4:
		bx(p, Vector3(0.65, 0.65, 0.04), Vector3(-1.05 + i * 0.7, 2.7, -0.82), m("noren", Color(0.15, 0.2, 0.45)))
	for x in [-1.6, 1.6]:
		sp(p, 0.3, Vector3(x, 2.6, -0.9), glow("lantern_red", Color(0.95, 0.2, 0.1), 1.8), Vector3(1, 1.4, 1))
	for i in 3:
		cy(p, 0.22, 0.6, Vector3(-0.9 + i * 0.9, 0.3, -1.4), wood, -1.0, 10)
	sp(p, 0.9, Vector3(0, 4.0, 0), m("bowl_red", Color(0.75, 0.12, 0.1), 0.3), Vector3(1, 0.55, 1))
	cy(p, 0.85, 0.08, Vector3(0, 4.25, 0), m("broth", Color(0.85, 0.65, 0.35)), -1.0, 20)
	for k in 4:
		tor(p, 0.2 + k * 0.1, 0.25 + k * 0.1, Vector3(0.1, 4.3, 0.05), m("pasta", Color(0.98, 0.84, 0.45), 0.6), Vector3(0, 0, 0), Vector3(1, 0.4, 1))
	cy(p, 0.2, 0.06, Vector3(-0.4, 4.33, -0.3), m("naruto", Color(0.98, 0.95, 0.95)), -1.0, 14)
	sp(p, 0.2, Vector3(0.45, 4.33, -0.25), m("egg", Color(1.0, 0.98, 0.92)), Vector3(1, 0.5, 1.3))
	bx(p, Vector3(0.5, 0.6, 0.04), Vector3(-0.3, 4.5, 0.5), m("nori", Color(0.08, 0.13, 0.08)), Vector3(-0.4, 0, 0))
	label(root, "RAMEN", Vector3(0, 3.35, -1.15), Color(0.9, 0.15, 0.1), 100, PI)


static func _zen(p: Array) -> void:
	bx(p, Vector3(10.0, 0.1, 7.0), Vector3(0, 0.05, 0), m("gravel", Color(0.88, 0.86, 0.8), 0.95))
	var rake := m("rake_line", Color(0.8, 0.78, 0.72), 0.95)
	var rocks := [Vector3(-2.5, 0, -1.0), Vector3(2.0, 0, 1.2), Vector3(3.0, 0, -1.8)]
	for r in rocks:
		sp(p, 0.8, r + Vector3(0, 0.4, 0), m("zen_rock", Color(0.35, 0.34, 0.33), 0.95), Vector3(1.3, 0.9, 1.0), Vector3(0, r.x, 0.2))
		for k in 3:
			tor(p, 1.2 + k * 0.5, 1.28 + k * 0.5, r + Vector3(0, 0.1, 0), rake, Vector3.ZERO, Vector3(1, 0.3, 1))
	for i in 6:
		bx(p, Vector3(10.0, 0.04, 0.08), Vector3(0, 0.11, -3.2 + i * 0.25), rake)
	cy(p, 0.12, 1.4, Vector3(-4.0, 0.7, 2.6), m("bark_dark", Color(0.32, 0.2, 0.17)))
	sp(p, 0.8, Vector3(-4.0, 1.8, 2.6), m("maple", Color(0.85, 0.2, 0.1), 0.7), Vector3(1.2, 0.8, 1.2))


static func _vending(p: Array) -> void:
	var cols := [Color(0.85, 0.15, 0.15), Color(0.95, 0.95, 0.98), Color(1.0, 0.55, 0.1)]
	var bottles := [Color(0.2, 0.6, 0.9), Color(0.9, 0.3, 0.3), Color(0.3, 0.8, 0.3), Color(1.0, 0.85, 0.2)]
	for i in 3:
		var x := -1.25 + i * 1.25
		bx(p, Vector3(1.15, 1.95, 0.85), Vector3(x, 0.98, 0), m("vend%d" % i, cols[i], 0.4))
		bx(p, Vector3(0.95, 1.0, 0.04), Vector3(x, 1.25, -0.44), glow("vend_panel", Color(0.85, 0.95, 1.0), 1.2))
		for row in 2:
			for k in 4:
				cy(p, 0.07, 0.3, Vector3(x - 0.33 + k * 0.22, 1.0 + row * 0.45, -0.48), m("bottle%d" % k, bottles[k], 0.3), -1.0, 8)
		bx(p, Vector3(0.7, 0.18, 0.05), Vector3(x, 0.45, -0.44), m("vend_slot", Color(0.1, 0.1, 0.12)))
	for x in [-2.6, 2.6]:
		cy(p, 0.05, 2.2, Vector3(x, 1.1, 0), m("rack_wood", Color(0.55, 0.38, 0.22)))
		sp(p, 0.3, Vector3(x, 2.4, 0), glow("paper_lantern", Color(1.0, 0.92, 0.75), 1.5), Vector3(1, 1.3, 1))


# ---------------------------------------------------------------- Indonesia

static func _rice_terraces(p: Array) -> void:
	var greens := [Color(0.35, 0.65, 0.25), Color(0.42, 0.72, 0.3), Color(0.5, 0.78, 0.32), Color(0.58, 0.82, 0.35)]
	var tuft := m("rice_tuft", Color(0.55, 0.85, 0.3))
	for i in 4:
		var r := 8.0 - i * 1.9
		cy(p, r, 0.8, Vector3(0, 0.4 + i * 0.8, 0), m("terrace%d" % i, greens[i], 0.6), -1.0, 28)
		cy(p, r - 0.3, 0.05, Vector3(0, 0.82 + i * 0.8, 0), m("paddy_water", Color(0.45, 0.65, 0.7), 0.1), -1.0, 28)
		var n := int(TAU * (r - 0.8) / 0.9)
		for k in n:
			var a := k * TAU / n
			cy(p, 0.12, 0.5, Vector3(cos(a) * (r - 0.7), 1.05 + i * 0.8, sin(a) * (r - 0.7)), tuft, 0.0, 5)
	var roof := PrismMesh.new()
	roof.size = Vector3(1.8, 1.0, 1.8)
	for x in [-0.6, 0.6]:
		for z in [-0.6, 0.6]:
			cy(p, 0.06, 1.2, Vector3(x, 3.8, z), m("rack_wood", Color(0.55, 0.38, 0.22)))
	p.append([roof, PropFactory._t(Vector3(0, 4.9, 0)), m("hut_roof", Color(0.88, 0.74, 0.36))])


static func _gamelan(p: Array) -> void:
	var wood := m("pendopo_wood", Color(0.5, 0.3, 0.18))
	bx(p, Vector3(7.0, 0.4, 6.0), Vector3(0, 0.2, 0), m("pendopo_floor", Color(0.6, 0.5, 0.4)))
	for x in [-3.0, 3.0]:
		for z in [-2.5, 2.5]:
			cy(p, 0.15, 3.0, Vector3(x, 1.9, z), wood)
	cy(p, 5.6, 2.4, Vector3(0, 4.6, 0), m("pendopo_roof", Color(0.55, 0.3, 0.2)), 0.5, 4, Vector3(0, PI * 0.25, 0))
	var bronze := m("bronze", Color(0.82, 0.6, 0.25), 0.3)
	for x in [-1.6, 1.6]:
		cy(p, 0.6, 0.1, Vector3(x, 2.0, 1.8), bronze, -1.0, 20, Vector3(PI * 0.5, 0, 0))
		sp(p, 0.15, Vector3(x, 2.0, 1.74), bronze)
	bx(p, Vector3(4.4, 0.1, 0.1), Vector3(0, 2.8, 1.8), wood)
	for x in [-1.6, 1.6]:
		cy(p, 0.06, 2.4, Vector3(x * 1.4, 1.6, 1.8), wood)
	for r in 2:
		var z := -1.2 + r * 1.3
		bx(p, Vector3(2.4, 0.5, 0.7), Vector3(-1.2 + r * 2.4, 0.65, z), m("gamelan_case", Color(0.6, 0.15, 0.1)))
		for k in 7:
			bx(p, Vector3(0.22, 0.05, 0.6), Vector3(-2.2 + r * 2.4 + k * 0.32, 0.95, z), bronze)


static func _batik(p: Array) -> void:
	var wood := m("rack_wood", Color(0.55, 0.38, 0.22))
	for x in [-3.5, 0.0, 3.5]:
		cy(p, 0.07, 2.8, Vector3(x, 1.4, 0), wood)
	for z in [0.0]:
		cy(p, 0.03, 7.0, Vector3(0, 2.7, z), wood, -1.0, 6, Vector3(0, 0, PI * 0.5))
	var base := [Color(0.2, 0.25, 0.55), Color(0.55, 0.32, 0.15), Color(0.92, 0.86, 0.7), Color(0.6, 0.15, 0.15), Color(0.15, 0.4, 0.35), Color(0.35, 0.2, 0.45)]
	var accent := [Color(0.95, 0.85, 0.6), Color(0.95, 0.9, 0.75), Color(0.45, 0.25, 0.1), Color(0.95, 0.75, 0.3), Color(0.9, 0.9, 0.8), Color(0.9, 0.7, 0.3)]
	for i in 6:
		var x := -3.0 + i * 1.2
		bx(p, Vector3(1.05, 1.7, 0.04), Vector3(x, 1.8, 0), m("batik%d" % i, base[i], 0.9))
		for k in 3:
			sp(p, 0.15, Vector3(x + (k - 1) * 0.3, 2.2 - k * 0.45, -0.03), m("batik_acc%d" % i, accent[i]), Vector3(1, 1, 0.15))
			bx(p, Vector3(1.0, 0.05, 0.05), Vector3(x, 1.0 + k * 0.6, -0.03), m("batik_acc%d" % i, accent[i]))


static func _satay(p: Array, root: Node3D) -> void:
	bx(p, Vector3(2.0, 1.0, 1.0), Vector3(0, 0.6, 0), m("satay_cart", Color(0.25, 0.55, 0.35)))
	bx(p, Vector3(1.8, 0.25, 0.5), Vector3(0, 1.22, 0), m("grill", Color(0.15, 0.15, 0.15)))
	bx(p, Vector3(1.6, 0.06, 0.4), Vector3(0, 1.36, 0), glow("coals", Color(1.0, 0.35, 0.05), 2.0))
	for k in 8:
		var x := -0.7 + k * 0.2
		cy(p, 0.015, 0.9, Vector3(x, 1.45, 0), m("skewer", Color(0.85, 0.75, 0.55)), -1.0, 4, Vector3(PI * 0.5, 0, 0))
		for j in 3:
			bx(p, Vector3(0.1, 0.1, 0.12), Vector3(x, 1.47, -0.2 + j * 0.15), m("satay_meat", Color(0.5, 0.25, 0.12)))
	cy(p, 0.04, 2.6, Vector3(0.9, 1.3, 0.4), m("chrome", Color(0.75, 0.76, 0.8), 0.3))
	cy(p, 1.6, 0.6, Vector3(0.9, 2.7, 0.4), m("umbrella", Color(0.95, 0.75, 0.15)), 0.05, 12)
	var smoke := PropFactory.make_smoke(0.25, 10)
	smoke.position = Vector3(0, 1.6, 0)
	smoke.lifetime = 3.0
	root.add_child(smoke)
	smoke.emitting = true


static func _wayang(p: Array) -> void:
	var wood := m("wayang_wood", Color(0.45, 0.25, 0.12))
	for x in [-2.2, 2.2]:
		cy(p, 0.08, 3.2, Vector3(x, 1.6, 0), wood)
	bx(p, Vector3(4.6, 0.15, 0.15), Vector3(0, 3.2, 0), wood)
	bx(p, Vector3(4.2, 2.3, 0.04), Vector3(0, 1.95, 0), glow("screen", Color(1.0, 0.95, 0.8), 0.6))
	cy(p, 0.3, 4.2, Vector3(0, 0.4, -0.3), m("banana_trunk", Color(0.55, 0.7, 0.35)), -1.0, 10, Vector3(0, 0, PI * 0.5))
	var shadow := m("puppet", Color(0.08, 0.06, 0.05))
	for x in [-1.1, 1.2]:
		sp(p, 0.5, Vector3(x, 2.0, -0.05), shadow, Vector3(0.6, 1.6, 0.05))
		sp(p, 0.22, Vector3(x + 0.1, 2.85, -0.05), shadow, Vector3(1.2, 1.0, 0.2))
		cy(p, 0.02, 1.2, Vector3(x, 1.0, -0.08), shadow)
		bx(p, Vector3(0.6, 0.05, 0.03), Vector3(x + 0.35, 2.2, -0.05), shadow, Vector3(0, 0, 0.5))
	sp(p, 0.15, Vector3(0, 3.0, 0.5), glow("oil_lamp", Color(1.0, 0.7, 0.3), 3.0))
	bx(p, Vector3(4.0, 0.05, 1.6), Vector3(0, 0.03, -2.0), m("mat", Color(0.75, 0.6, 0.35)))


static func _rafflesia(p: Array) -> void:
	var petal := m("rafflesia", Color(0.75, 0.2, 0.12), 0.7)
	var spot := m("rafflesia_spot", Color(0.98, 0.9, 0.85))
	for i in 5:
		var a := i * TAU / 5.0
		var c := Vector3(cos(a) * 1.0, 0.25, sin(a) * 1.0)
		sp(p, 0.75, c, petal, Vector3(1.0, 0.25, 1.0))
		for k in 3:
			sp(p, 0.09, c + Vector3(cos(a + k) * 0.35, 0.18, sin(a + k) * 0.35), spot, Vector3(1, 0.3, 1))
	cy(p, 0.7, 0.6, Vector3(0, 0.55, 0), petal, 0.55, 18)
	cy(p, 0.5, 0.05, Vector3(0, 0.86, 0), m("rafflesia_hole", Color(0.2, 0.05, 0.03)), -1.0, 18)


# ---------------------------------------------------------------- water features (Iceland / Japan)

static func _water(kind: String, info: Array, rng: RandomNumberGenerator, level: LevelController) -> Node3D:
	var wf := WaterFeature.new()
	wf.level = level
	_tag(wf, info)
	var parts := []
	var water_r := 2.4
	var water_col := Color(0.35, 0.75, 0.95, 0.8)
	var koi: Array[Node3D] = []
	match kind:
		"geyser":
			cy(parts, 4.2, 0.06, Vector3(0, 0.03, 0), m("sinter", Color(0.82, 0.8, 0.68), 0.9), -1.0, 28)
			tor(parts, 2.3, 3.2, Vector3(0, 0.15, 0), m("geyser_rock", Color(0.5, 0.48, 0.45), 0.9), Vector3.ZERO, Vector3(1, 0.4, 1))
		"koi_pond":
			water_r = 4.2
			water_col = Color(0.25, 0.55, 0.45, 0.85)
			for i in 14:
				var a := i * TAU / 14.0
				sp(parts, 0.5, Vector3(cos(a) * 4.5, 0.15, sin(a) * 4.5), m("pond_stone", Color(0.5, 0.5, 0.48), 0.9), Vector3(1.2, 0.6, 1.0))
			var red := m("bridge_red", Color(0.85, 0.15, 0.1), 0.5)
			for i in 11:
				var t := i / 10.0
				var x := lerpf(-5.5, 5.5, t)
				var y := 0.4 + 1.6 * sin(PI * t)
				var slope := atan(1.6 * PI * cos(PI * t) / 11.0)
				bx(parts, Vector3(1.1, 0.12, 1.8), Vector3(x, y, 0), m("bridge_plank", Color(0.6, 0.4, 0.25)), Vector3(0, 0, slope))
				for z in [-0.9, 0.9]:
					cy(parts, 0.06, 0.9, Vector3(x, y + 0.45, z), red)
			for z in [-0.9, 0.9]:
				for i in 10:
					var t0 := i / 10.0
					var t1 := (i + 1) / 10.0
					var a0 := Vector3(lerpf(-5.5, 5.5, t0), 1.3 + 1.6 * sin(PI * t0), z)
					var a1 := Vector3(lerpf(-5.5, 5.5, t1), 1.3 + 1.6 * sin(PI * t1), z)
					bx(parts, Vector3((a1 - a0).length() + 0.05, 0.1, 0.1), (a0 + a1) * 0.5, red, Vector3(0, 0, atan2(a1.y - a0.y, a1.x - a0.x)))
			var koi_cols := [Color(1.0, 0.5, 0.1), Color(1, 1, 1), Color(1.0, 0.3, 0.1), Color(0.95, 0.85, 0.2), Color(1.0, 0.55, 0.3)]
			for i in 5:
				var fish := MeshInstance3D.new()
				fish.mesh = PropFactory._sphere(0.5, 12, 6)
				fish.scale = Vector3(0.3, 0.15, 0.8)
				fish.material_override = m("koi%d" % i, koi_cols[i], 0.4)
				wf.add_child(fish)
				koi.append(fish)
		"onsen":
			water_r = 3.4
			water_col = Color(0.62, 0.86, 0.86, 0.85)
			for i in 16:
				var a := i * TAU / 16.0
				sp(parts, 0.55, Vector3(cos(a) * 3.7, 0.2, sin(a) * 3.7), m("onsen_rock", Color(0.42, 0.4, 0.38), 0.95), Vector3(1.1, 0.7, 1.0))
			for i in 9:
				cy(parts, 0.1, 2.2, Vector3(-3.2 + i * 0.8, 1.1, 4.4), m("bamboo", Color(0.78, 0.66, 0.36)))
			wf.set_meta("monkeys", 3)
	var basin := MeshInstance3D.new()
	basin.mesh = PropFactory.merge(parts)
	wf.add_child(basin)
	var water := MeshInstance3D.new()
	var disk := CylinderMesh.new()
	disk.top_radius = water_r
	disk.bottom_radius = water_r
	disk.height = 0.12
	disk.radial_segments = 32
	water.mesh = disk
	var wm := StandardMaterial3D.new()
	wm.albedo_color = water_col
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.roughness = 0.05
	wm.metallic_specular = 0.8
	water.material_override = wm
	water.position.y = 0.12
	wf.add_child(water)
	wf.setup(kind, water_r, water, koi)
	return wf


# ---------------------------------------------------------------- field items

static func make_field_item(sub: String, rng: RandomNumberGenerator) -> Flammable:
	var f := Flammable.new()
	f.kind = "bush"
	var parts := []
	match sub:
		"pineapple":
			for k in 6:
				var a := k * TAU / 6.0
				cy(parts, 0.08, 0.9, Vector3(cos(a) * 0.2, 0.4, sin(a) * 0.2), m("pine_leaf", Color(0.3, 0.55, 0.3)), 0.0, 4, Vector3(sin(a) * 0.6, 0, -cos(a) * 0.6))
			sp(parts, 0.22, Vector3(0, 0.55, 0), m("pineapple", Color(0.88, 0.62, 0.15)), Vector3(1, 1.4, 1))
			cy(parts, 0.15, 0.3, Vector3(0, 0.95, 0), m("pine_crown", Color(0.25, 0.55, 0.2)), 0.0, 6)
			f.fuel = 3.0
			f.burn_time = 2.0
			f.radius = 0.6
			f.fire_size = 0.9
			f.fire_height = 0.5
		_: # lemon tree
			f.kind = "olive"
			cy(parts, 0.2, 1.6, Vector3(0, 0.8, 0), m("bark", Color(0.42, 0.3, 0.2)), 0.15)
			sp(parts, 1.2, Vector3(0, 2.3, 0), m("lemon_leaf", Color(0.2, 0.5, 0.2), 0.7))
			for k in 9:
				var a := k * TAU / 9.0 + rng.randf()
				sp(parts, 0.13, Vector3(cos(a) * 1.05, 2.0 + rng.randf_range(-0.3, 0.6), sin(a) * 1.05), m("lemon", Color(1.0, 0.9, 0.15), 0.4), Vector3(1, 1.3, 1))
			f.fuel = 5.0
			f.burn_time = 3.0
			f.radius = 1.2
			f.fire_size = 1.5
			f.fire_height = 2.2
	f.spread_radius = 3.0
	f.ground_burn = 2.5
	var mi := MeshInstance3D.new()
	mi.mesh = PropFactory.merge(parts)
	f.add_child(mi)
	f.mesh = mi
	return f
