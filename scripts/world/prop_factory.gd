class_name PropFactory
extends RefCounted
## Builds stylized, smooth props and particle effects from primitive meshes.
## Meshes are merged and cached so each prop is a single draw.

static var _cache: Dictionary = {}

# kind: [fuel, burn_time, radius, spread_radius, ground_burn, fire_size, fire_height]
const PARAMS := {
	"grass": [2.5, 1.6, 0.5, 2.8, 2.5, 0.8, 0.4],
	"bush": [4.0, 2.5, 1.0, 3.0, 3.0, 1.3, 0.6],
	"vine": [2.0, 1.6, 0.5, 2.5, 2.2, 0.8, 0.8],
	"palm": [7.0, 4.0, 0.8, 4.0, 3.5, 1.8, 4.5],
	"pine": [6.0, 3.5, 1.2, 4.0, 3.5, 1.8, 3.5],
	"cypress": [5.0, 3.0, 0.8, 3.5, 3.0, 1.5, 4.0],
	"olive": [5.0, 3.0, 1.3, 3.5, 3.5, 1.6, 2.4],
	"cherry": [5.0, 3.0, 1.3, 3.5, 3.5, 1.6, 3.0],
	"jungle": [8.0, 4.0, 1.8, 4.5, 4.0, 2.2, 7.0],
	"hut": [14.0, 5.0, 2.0, 5.0, 5.0, 2.6, 1.8],
	"house": [16.0, 6.0, 2.6, 6.0, 6.0, 3.0, 2.5],
	"station": [30.0, 8.0, 3.8, 7.0, 8.0, 4.0, 3.0],
	"pasta_rack": [6.0, 3.0, 1.2, 3.5, 3.0, 1.4, 1.2],
	"spaghetti": [25.0, 7.0, 2.6, 5.0, 6.0, 3.0, 3.0],
}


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
	m.albedo_color = Color(0.09, 0.06, 0.05)
	m.roughness = 0.95
	m.emission_enabled = true
	m.emission = Color(1.0, 0.3, 0.04)
	m.emission_energy_multiplier = 0.12
	_cache["burning"] = m
	return m


static func charred_material() -> StandardMaterial3D:
	return _mat("charred", Color(0.06, 0.05, 0.045), 1.0)


static func glass_material() -> StandardMaterial3D:
	if _cache.has("glass"):
		return _cache["glass"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.55, 0.8, 0.95)
	m.roughness = 0.08
	m.metallic = 0.3
	m.emission_enabled = true
	m.emission = Color(0.15, 0.22, 0.3)
	_cache["glass"] = m
	return m


static func ice_material() -> StandardMaterial3D:
	if _cache.has("ice"):
		return _cache["ice"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.72, 0.9, 1.0, 0.78)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.04
	m.metallic_specular = 0.9
	m.rim_enabled = true
	m.rim = 0.8
	m.rim_tint = 0.2
	m.emission_enabled = true
	m.emission = Color(0.12, 0.25, 0.38)
	_cache["ice"] = m
	return m


static func emissive(key: String, color: Color, energy: float) -> StandardMaterial3D:
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	_cache[key] = m
	return m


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


static func merge(parts: Array) -> ArrayMesh:
	return _merge(parts)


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


static func _t(pos: Vector3, scl: Vector3 = Vector3.ONE) -> Transform3D:
	return Transform3D(Basis.from_scale(scl), pos)


static func box(size: Vector3, pos: Vector3, mat: Material) -> Array:
	var b := BoxMesh.new()
	b.size = size
	return [b, _t(pos), mat]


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
	for i in segs:
		var cyl := _cone(lerpf(0.3, 0.19, float(i) / segs), seg_h * 1.1, lerpf(0.27, 0.16, float(i + 1) / segs), 10)
		var basis := Basis(Vector3(0, 0, 1), -lean * float(i + 1) / segs)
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
		parts.append([nut, _t(pos + Vector3(cos(a) * 0.22, -0.2, sin(a) * 0.22)), nut_mat])

	var result := [_merge(parts), _merge(trunk_parts)]
	_cache[key] = result
	return result


# ---------------------------------------------------------------- other trees

static func _tree_meshes(kind: String, variant: int) -> Array:
	var key := "tree_%s_%d" % [kind, variant]
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var bark := _mat("bark", Color(0.42, 0.3, 0.2))
	var trunk_parts := []
	var crown := []
	match kind:
		"pine":
			var h := rng.randf_range(5.0, 7.5)
			var green := _mat("pine", Color(0.12, 0.38, 0.22), 0.8)
			trunk_parts.append([_cone(0.3, h * 0.5, 0.18, 8), _t(Vector3(0, h * 0.25, 0)), bark])
			for i in 3:
				var r := lerpf(2.0, 0.95, i / 2.0)
				var ch := h * 0.42
				crown.append([_cone(r, ch, 0.0, 14), _t(Vector3(0, h * (0.22 + i * 0.2) + ch * 0.5, 0)), green])
		"cypress":
			var h := rng.randf_range(6.0, 8.5)
			var green := _mat("cypress", Color(0.13, 0.33, 0.17), 0.8)
			trunk_parts.append([_cone(0.2, 1.4, 0.16, 8), _t(Vector3(0, 0.7, 0)), bark])
			crown.append([_sphere(0.5, 14, 10), _t(Vector3(0, 1.0 + (h - 1.0) * 0.5, 0), Vector3(1.6, h - 1.0, 1.6)), green])
		"olive":
			var silver := _mat("olive", Color(0.47, 0.56, 0.36), 0.85)
			trunk_parts.append([_cone(0.32, 2.0, 0.22, 8), Transform3D(Basis(Vector3(0, 0, 1), 0.15), Vector3(-0.15, 1.0, 0)), bark])
			crown.append([_sphere(1.25), _t(Vector3(-0.2, 2.6, 0)), silver])
			crown.append([_sphere(1.0), _t(Vector3(0.8, 2.3, 0.3)), silver])
			crown.append([_sphere(0.9), _t(Vector3(-0.8, 2.4, -0.5)), silver])
		"cherry":
			var pink := _mat("blossom_a", Color(1.0, 0.72, 0.83), 0.7)
			var pink2 := _mat("blossom_b", Color(0.97, 0.58, 0.74), 0.7)
			var dark := _mat("bark_dark", Color(0.32, 0.2, 0.17))
			trunk_parts.append([_cone(0.28, 2.6, 0.2, 8), _t(Vector3(0, 1.3, 0)), dark])
			crown.append([_sphere(1.3), _t(Vector3(0, 3.4, 0)), pink])
			crown.append([_sphere(1.0), _t(Vector3(1.1, 3.0, 0.4)), pink2])
			crown.append([_sphere(1.0), _t(Vector3(-1.0, 3.1, -0.3)), pink2])
			crown.append([_sphere(0.9), _t(Vector3(0.2, 3.2, -1.1)), pink])
		"jungle":
			var h := rng.randf_range(7.5, 10.0)
			var dark := _mat("jungle", Color(0.1, 0.4, 0.15), 0.8)
			var light := _mat("jungle_light", Color(0.2, 0.55, 0.2), 0.8)
			trunk_parts.append([_cone(0.45, h, 0.3, 10), _t(Vector3(0, h * 0.5, 0)), bark])
			crown.append([_sphere(1.9), _t(Vector3(0, h + 0.3, 0), Vector3(1, 0.6, 1)), dark])
			crown.append([_sphere(1.6), _t(Vector3(1.5, h - 0.3, 0.4), Vector3(1, 0.6, 1)), light])
			crown.append([_sphere(1.6), _t(Vector3(-1.4, h - 0.2, -0.6), Vector3(1, 0.6, 1)), dark])
			crown.append([_sphere(1.4), _t(Vector3(0.3, h - 0.4, -1.5), Vector3(1, 0.6, 1)), light])
			for i in 3:
				var a := i * TAU / 3.0 + 0.4
				crown.append([_cone(0.05, 2.6, 0.05, 4), _t(Vector3(cos(a) * 1.3, h - 1.6, sin(a) * 1.3)), light])
		_: # "vine": grapevine for vineyard rows
			var leaf := _mat("vine_leaf", Color(0.45, 0.7, 0.28), 0.8)
			var grape := _mat("grape", Color(0.42, 0.14, 0.48), 0.4)
			trunk_parts.append([_cone(0.05, 1.5, 0.05, 6), _t(Vector3(0, 0.75, 0)), bark])
			crown.append([_sphere(0.5), _t(Vector3(0, 1.0, 0), Vector3(1.5, 1.0, 0.7)), leaf])
			for i in 3:
				crown.append([_sphere(0.12, 8, 4), _t(Vector3(-0.35 + i * 0.35, 0.7, -0.3)), grape])
	var result := [_merge(trunk_parts + crown), _merge(trunk_parts)]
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
		parts.append([f, _t(Vector3(0.15, 0.85, 0.05)), petal])
		parts.append([f, _t(Vector3(-0.12, 0.7, -0.1)), yellow])
	var m := _merge(parts)
	_cache[key] = m
	return m


static func _bush_mesh(variant: int) -> ArrayMesh:
	var key := "bush%d" % variant
	if _cache.has(key):
		return _cache[key]
	var leaf := _mat("bush", Color(0.15, 0.5, 0.22), 0.75)
	var parts := [
		[_sphere(0.75), _t(Vector3(0, 0.55, 0), Vector3(1, 0.8, 1)), leaf],
		[_sphere(0.55), _t(Vector3(0.6, 0.45, 0.2)), leaf],
		[_sphere(0.5), _t(Vector3(-0.5, 0.4, -0.3)), leaf],
	]
	if variant == 1:
		var hibiscus := _mat("hibiscus", Color(0.95, 0.15, 0.2), 0.5)
		var f := _sphere(0.13, 10, 5)
		parts.append([f, _t(Vector3(0.3, 1.05, 0.4)), hibiscus])
		parts.append([f, _t(Vector3(-0.55, 0.8, 0.1)), hibiscus])
		parts.append([f, _t(Vector3(0.85, 0.7, -0.1)), hibiscus])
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
		[_cone(1.5, 1.9, 1.5, 14), _t(Vector3(0, 0.95, 0)), wall],
		[_cone(2.3, 1.8, 0.05, 14), _t(Vector3(0, 2.7, 0)), roof],
		box(Vector3(0.7, 1.2, 0.2), Vector3(0, 0.6, -1.45), door),
	]
	var m := _merge(parts)
	_cache["hut"] = m
	return m


# ---------------------------------------------------------------- village buildings

static func _house_mesh(style: String, variant: int) -> ArrayMesh:
	var key := "house_%s_%d" % [style, variant]
	if _cache.has(key):
		return _cache[key]
	var door := _mat("door", Color(0.32, 0.2, 0.12))
	var glass := glass_material()
	var parts := []
	var w := 4.0
	var h := 2.6
	var d := 3.6
	var roof_h := 1.6
	var base := 0.0
	var floors := 1
	var wall_c := Color.WHITE
	var roof_c := Color.GRAY
	match style:
		"nordic":
			wall_c = [Color(0.75, 0.14, 0.12), Color(0.96, 0.76, 0.25), Color(0.24, 0.45, 0.72), Color(0.93, 0.93, 0.9)][variant]
			roof_c = Color(0.2, 0.22, 0.26)
			w = 3.6; h = 3.0; d = 4.6; roof_h = 2.5
		"italian":
			wall_c = [Color(0.96, 0.89, 0.72), Color(0.92, 0.66, 0.36), Color(0.96, 0.72, 0.66), Color(0.95, 0.8, 0.55)][variant]
			roof_c = Color(0.78, 0.34, 0.2)
			w = 5.0; h = 2.8; d = 4.4; roof_h = 1.1
			if variant % 2 == 1:
				floors = 2
		"japanese":
			wall_c = Color(0.93, 0.9, 0.83)
			roof_c = [Color(0.22, 0.24, 0.3), Color(0.3, 0.2, 0.18), Color(0.22, 0.24, 0.3), Color(0.25, 0.3, 0.28)][variant]
			w = 4.6; h = 2.4; d = 4.0; roof_h = 1.3
		"stilt":
			wall_c = [Color(0.62, 0.44, 0.26), Color(0.55, 0.38, 0.22), Color(0.68, 0.5, 0.3), Color(0.6, 0.42, 0.28)][variant]
			roof_c = Color(0.72, 0.56, 0.3)
			base = 1.5; w = 4.0; h = 2.3; d = 3.6; roof_h = 2.3
		_: # cottage
			wall_c = [Color(0.3, 0.72, 0.7), Color(0.96, 0.55, 0.45), Color(0.98, 0.82, 0.4), Color(0.6, 0.8, 0.45)][variant]
			roof_c = Color(0.86, 0.72, 0.38)
			roof_h = 1.9
	var wall := _mat("wall_" + wall_c.to_html(), wall_c)
	var roof := _mat("roof_" + roof_c.to_html(), roof_c)
	var total_h := h * floors

	if base > 0.0:
		var post := _cone(0.15, base + 0.2, 0.15, 8)
		var wood := _mat("stilt_wood", wall_c.darkened(0.3))
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				parts.append([post, _t(Vector3(sx * (w * 0.5 - 0.3), base * 0.5, sz * (d * 0.5 - 0.3))), wood])
		parts.append(box(Vector3(w + 0.8, 0.2, d + 0.8), Vector3(0, base, 0), wood))

	parts.append(box(Vector3(w, total_h, d), Vector3(0, base + total_h * 0.5, 0), wall))
	var prism := PrismMesh.new()
	prism.size = Vector3(w + 0.7, roof_h, d + 0.7)
	parts.append([prism, _t(Vector3(0, base + total_h + roof_h * 0.5, 0)), roof])

	if style == "japanese":
		parts.append(box(Vector3(w + 1.4, 0.18, d + 1.4), Vector3(0, base + h + 0.05, 0), roof))
		if variant % 2 == 1:
			var top_y := base + h + roof_h * 0.6
			parts.append(box(Vector3(w * 0.55, 1.1, d * 0.55), Vector3(0, top_y + 0.55, 0), wall))
			var p2 := PrismMesh.new()
			p2.size = Vector3(w * 0.55 + 1.0, 1.0, d * 0.55 + 1.0)
			parts.append([p2, _t(Vector3(0, top_y + 1.6, 0)), roof])

	parts.append(box(Vector3(0.9, 1.7, 0.12), Vector3(0, base + 0.85, -d * 0.5 - 0.04), door))
	for f in floors:
		var wy := base + f * h + h * 0.6
		for side in [-1.0, 1.0]:
			parts.append(box(Vector3(0.75, 0.75, 0.1), Vector3(side * w * 0.3, wy, -d * 0.5 - 0.04), glass))
			parts.append(box(Vector3(0.1, 0.75, 0.75), Vector3(side * (w * 0.5 + 0.04), wy, 0), glass))
	if style == "nordic" or (style == "italian" and variant == 0):
		parts.append(box(Vector3(0.5, 1.4, 0.5), Vector3(w * 0.25, base + total_h + roof_h * 0.6, d * 0.2), _mat("chimney", Color(0.45, 0.4, 0.38))))
	var m := _merge(parts)
	_cache[key] = m
	return m


static func _station_mesh() -> ArrayMesh:
	if _cache.has("station"):
		return _cache["station"]
	var red := _mat("station_red", Color(0.82, 0.12, 0.1), 0.6)
	var white := _mat("trim", Color(0.95, 0.95, 0.92))
	var door := _mat("garage", Color(0.85, 0.85, 0.88), 0.4)
	var slab := _mat("slab", Color(0.35, 0.35, 0.38))
	var parts := [
		box(Vector3(7.5, 4.2, 6.5), Vector3(0, 2.1, 0), red),
		box(Vector3(7.9, 0.35, 6.9), Vector3(0, 4.35, 0), slab),
		box(Vector3(7.55, 0.35, 6.55), Vector3(0, 3.4, 0), white),
		box(Vector3(2.6, 3.0, 0.12), Vector3(-1.7, 1.5, -3.3), door),
		box(Vector3(2.6, 3.0, 0.12), Vector3(1.7, 1.5, -3.3), door),
		box(Vector3(3.0, 0.6, 0.1), Vector3(0, 3.85, -3.32), white),
		box(Vector3(1.4, 2.4, 1.4), Vector3(2.8, 5.6, 2.2), red),
	]
	var p := PrismMesh.new()
	p.size = Vector3(1.8, 1.0, 1.8)
	parts.append([p, _t(Vector3(2.8, 7.3, 2.2)), slab])
	var m := _merge(parts)
	_cache["station"] = m
	return m


# ---------------------------------------------------------------- Italy: pasta!

static func _pasta_rack_mesh() -> ArrayMesh:
	if _cache.has("pasta_rack"):
		return _cache["pasta_rack"]
	var wood := _mat("rack_wood", Color(0.55, 0.38, 0.22))
	var pasta := _mat("pasta", Color(0.98, 0.84, 0.45), 0.6)
	var along_x := Basis(Vector3(0, 0, 1), PI * 0.5)
	var parts := []
	for sx in [-1.3, 1.3]:
		parts.append([_cone(0.06, 1.9, 0.06, 6), _t(Vector3(sx, 0.95, 0)), wood])
	var strand := _cone(0.018, 0.75, 0.018, 4)
	for row in 2:
		var y := 1.75 - row * 0.85
		parts.append([_cone(0.04, 2.7, 0.04, 6), Transform3D(along_x, Vector3(0, y, 0)), wood])
		for i in 22:
			var x := -1.15 + i * 0.11
			parts.append([strand, _t(Vector3(x, y - 0.38, (i % 3 - 1) * 0.03)), pasta])
	var m := _merge(parts)
	_cache["pasta_rack"] = m
	return m


## A giant spaghetti-and-meatballs monument for the village plaza.
static func _spaghetti_mesh() -> ArrayMesh:
	if _cache.has("spaghetti"):
		return _cache["spaghetti"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var marble := _mat("marble", Color(0.92, 0.89, 0.82), 0.5)
	var plate := _mat("plate", Color(0.98, 0.98, 0.96), 0.2)
	var pasta := _mat("pasta", Color(0.98, 0.84, 0.45), 0.6)
	var meat := _mat("meatball", Color(0.5, 0.22, 0.13), 0.8)
	var sauce := _mat("sauce", Color(0.82, 0.12, 0.07), 0.35)
	var basil := _mat("basil", Color(0.2, 0.6, 0.2), 0.6)
	var fork := _mat("chrome", Color(0.75, 0.76, 0.8), 0.3)
	var parts := [
		box(Vector3(2.6, 1.0, 2.6), Vector3(0, 0.5, 0), marble),
		[_cone(2.3, 0.15, 2.3, 32), _t(Vector3(0, 1.08, 0)), plate],
	]
	for i in 9:
		var t := TorusMesh.new()
		t.inner_radius = rng.randf_range(0.35, 0.8)
		t.outer_radius = t.inner_radius + 0.12
		t.rings = 24
		t.ring_segments = 8
		var b := Basis(Vector3(rng.randf(), rng.randf(), rng.randf()).normalized(), rng.randf_range(0.2, 1.2))
		parts.append([t, Transform3D(b, Vector3(rng.randf_range(-0.5, 0.5), 1.4 + i * 0.12, rng.randf_range(-0.5, 0.5))), pasta])
	parts.append([_sphere(0.7, 20, 10), _t(Vector3(0, 2.4, 0), Vector3(1.2, 0.45, 1.2)), sauce])
	for i in 3:
		var a := i * TAU / 3.0
		parts.append([_sphere(0.42, 16, 8), _t(Vector3(cos(a) * 0.55, 2.45, sin(a) * 0.55)), meat])
	parts.append([_sphere(0.15, 8, 4), _t(Vector3(0.1, 2.85, 0.1), Vector3(1.5, 0.4, 1)), basil])
	var tilt := Basis(Vector3(1, 0, 0.3).normalized(), 0.45)
	parts.append([_cone(0.07, 3.2, 0.07, 8), Transform3D(tilt, Vector3(0.3, 3.6, -0.5)), fork])
	for i in 3:
		parts.append([_cone(0.04, 0.8, 0.02, 6), Transform3D(tilt, Vector3(0.3 + (i - 1) * 0.12, 2.0, 0.2) + tilt.y * -0.3), fork])
	var m := _merge(parts)
	_cache["spaghetti"] = m
	return m


# ---------------------------------------------------------------- Pompeii-style Roman ruins (stone, don't burn)

static func _column(parts: Array, pos: Vector3, h: float, mat: Material) -> void:
	parts.append(box(Vector3(1.0, 0.25, 1.0), pos + Vector3(0, 0.12, 0), mat))
	parts.append([_cone(0.4, h, 0.36, 14), _t(pos + Vector3(0, 0.25 + h * 0.5, 0)), mat])
	if h > 3.5:
		parts.append(box(Vector3(1.0, 0.3, 1.0), pos + Vector3(0, 0.25 + h + 0.15, 0), mat))


static func make_ruin(kind: String, rng: RandomNumberGenerator) -> Node3D:
	var marble := _mat("marble", Color(0.92, 0.89, 0.82), 0.5)
	var stone := _mat("ruin_stone", Color(0.8, 0.74, 0.64), 0.85)
	var brick := _mat("ruin_brick", Color(0.72, 0.45, 0.32), 0.9)
	var parts := []
	var radius := 6.0
	match kind:
		"temple":
			radius = 8.0
			parts.append(box(Vector3(12.0, 0.4, 8.0), Vector3(0, 0.2, 0), stone))
			parts.append(box(Vector3(11.2, 0.4, 7.2), Vector3(0, 0.6, 0), stone))
			parts.append(box(Vector3(10.4, 0.4, 6.4), Vector3(0, 1.0, 0), marble))
			for i in 6:
				for row in [-1.0, 1.0]:
					if rng.randf() < 0.2:
						continue
					var h := 5.0 if rng.randf() < 0.6 else rng.randf_range(1.0, 3.2)
					_column(parts, Vector3(-4.5 + i * 1.8, 1.2, row * 2.6), h, marble)
			parts.append(box(Vector3(6.0, 0.7, 1.0), Vector3(-1.8, 6.9, -2.6), marble))
			var ped := PrismMesh.new()
			ped.size = Vector3(5.0, 1.6, 1.0)
			parts.append([ped, _t(Vector3(-2.2, 8.1, -2.6)), marble])
		"colonnade":
			for i in 8:
				var h := 4.5 if rng.randf() < 0.5 else rng.randf_range(0.8, 3.0)
				_column(parts, Vector3(-7.0 + i * 2.0, 0, 0), h, marble)
			var lying := Basis(Vector3(0, 0, 1), PI * 0.5) * Basis(Vector3(0, 1, 0), rng.randf())
			for k in 2:
				parts.append([_cone(0.4, 3.5, 0.36, 14), Transform3D(Basis(Vector3(0, 1, 0), rng.randf() * TAU) * lying, Vector3(-3.0 + k * 6.0, 0.4, 2.8)), marble])
			for k in 4:
				parts.append(box(Vector3(0.9, 0.6, 0.6), Vector3(rng.randf_range(-7, 7), 0.3, rng.randf_range(-3, 3)), stone))
			radius = 9.0
		"arch":
			parts.append(box(Vector3(1.8, 6.0, 2.0), Vector3(-2.8, 3.0, 0), brick))
			parts.append(box(Vector3(1.8, 6.0, 2.0), Vector3(2.8, 3.0, 0), brick))
			parts.append(box(Vector3(7.4, 1.6, 2.2), Vector3(0, 6.8, 0), stone))
			parts.append(box(Vector3(3.0, 0.8, 0.1), Vector3(0, 6.8, -1.12), marble))
			var t := TorusMesh.new()
			t.inner_radius = 1.9
			t.outer_radius = 2.4
			t.rings = 24
			parts.append([t, Transform3D(Basis(Vector3(1, 0, 0), PI * 0.5), Vector3(0, 5.2, 0)), brick])
			for k in 3:
				parts.append(box(Vector3(rng.randf_range(2, 4), rng.randf_range(0.8, 2.0), 0.7), Vector3(rng.randf_range(-6, 6), 0.5, rng.randf_range(3, 5)), brick))
		_: # amphitheater ring of arches, partly collapsed
			radius = 14.0
			var segs := 18
			for i in segs:
				if rng.randf() < 0.25:
					continue
				var a := i * TAU / segs
				var p := Vector3(cos(a), 0, sin(a)) * 12.0
				var rot := Basis(Vector3.UP, -a + PI * 0.5)
				var h := 5.0 if rng.randf() < 0.65 else rng.randf_range(1.5, 3.5)
				parts.append([BoxMesh.new(), Transform3D(rot * Basis.from_scale(Vector3(1.2, h, 1.6)), p + Vector3(0, h * 0.5, 0)), brick])
				if h > 4.0:
					parts.append([BoxMesh.new(), Transform3D(rot * Basis.from_scale(Vector3(4.2, 0.9, 1.7)), p + Vector3(0, h + 0.45, 0)), stone])
			for i in 3:
				var tier := _cone(10.5 - i * 1.6, 0.6, 10.5 - i * 1.6, 36)
				parts.append([tier, _t(Vector3(0, 0.3 + i * 0.6, 0)), stone])
			parts.append([_cone(6.0, 0.62, 6.0, 36), _t(Vector3(0, 0.31, 0)), _mat("arena_sand", Color(0.86, 0.76, 0.55))])
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = _merge(parts)
	root.add_child(mi)
	root.set_meta("radius", radius)
	return root


## Creates a configured Flammable prop of the given kind.
static func make(kind: String, rng: RandomNumberGenerator, style: String = "") -> Flammable:
	var p := Flammable.new()
	p.kind = kind
	var mi := MeshInstance3D.new()
	match kind:
		"palm":
			var pm: Array = _palm_meshes(rng.randi_range(0, 2))
			mi.mesh = pm[0]
			p.charred_mesh = pm[1]
		"bush":
			mi.mesh = _bush_mesh(rng.randi_range(0, 1))
		"grass":
			mi.mesh = _grass_mesh(rng.randi_range(0, 1))
		"hut":
			mi.mesh = _hut_mesh()
		"house":
			if style == "hut":
				mi.mesh = _hut_mesh()
			else:
				mi.mesh = _house_mesh(style, rng.randi_range(0, 3))
		"station":
			mi.mesh = _station_mesh()
		"pasta_rack":
			mi.mesh = _pasta_rack_mesh()
		"spaghetti":
			mi.mesh = _spaghetti_mesh()
		_:
			var tm: Array = _tree_meshes(kind, rng.randi_range(0, 2))
			mi.mesh = tm[0]
			p.charred_mesh = tm[1]
	var prm: Array = PARAMS.get(kind, PARAMS["bush"])
	p.fuel = prm[0]
	p.burn_time = prm[1]
	p.radius = prm[2]
	p.spread_radius = prm[3]
	p.ground_burn = prm[4]
	p.fire_size = prm[5]
	p.fire_height = prm[6]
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


static func _grow_curve() -> Curve:
	if _cache.has("grow_curve"):
		return _cache["grow_curve"]
	var c := Curve.new()
	c.add_point(Vector2(0.0, 0.3))
	c.add_point(Vector2(1.0, 1.0))
	_cache["grow_curve"] = c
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


## A quick one-shot puff of grey smoke (comic "hot foot", landing dust).
static func make_puff() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 14
	p.lifetime = 1.0
	p.mesh = _particle_quad("smoke_quad", false, 1.0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.5
	p.direction = Vector3.UP
	p.spread = 70.0
	p.gravity = Vector3(0, 1.0, 0)
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 3.5
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	p.scale_amount_curve = _grow_curve()
	p.color_ramp = _ramp([Color(0.35, 0.33, 0.32, 0.8), Color(0.5, 0.5, 0.5, 0.0)], [0.0, 1.0])
	return p


static func make_water_spray() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 90
	p.lifetime = 1.3
	p.emitting = false
	p.mesh = _particle_quad("water_quad", false, 1.0)
	p.direction = Vector3(0, 0, -1)
	p.spread = 3.5
	p.gravity = Vector3(0, -9.8, 0)
	p.initial_velocity_min = 15.0
	p.initial_velocity_max = 16.0
	p.scale_amount_min = 0.3
	p.scale_amount_max = 0.6
	p.scale_amount_curve = _grow_curve()
	p.color_ramp = _ramp([Color(0.8, 0.92, 1.0, 0.95), Color(0.6, 0.85, 1.0, 0.6), Color(0.9, 0.95, 1.0, 0.0)], [0.0, 0.6, 1.0])
	return p


## The finale: a towering fountain of lava from the crater.
static func make_eruption() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 280
	p.lifetime = 3.2
	p.mesh = _particle_quad("fire_quad", true, 0.9)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 3.0
	p.direction = Vector3.UP
	p.spread = 22.0
	p.gravity = Vector3(0, -22.0, 0)
	p.initial_velocity_min = 22.0
	p.initial_velocity_max = 38.0
	p.scale_amount_min = 1.5
	p.scale_amount_max = 3.5
	p.color_ramp = _ramp(
		[Color(1.0, 0.95, 0.6, 1.0), Color(1.0, 0.55, 0.1, 1.0), Color(0.9, 0.2, 0.03, 0.8), Color(0.25, 0.06, 0.02, 0.0)],
		[0.0, 0.35, 0.75, 1.0])
	return p


## Stone that got buried in lava (Pompeii!): dark crust with a faint glow.
static func lava_coat_material() -> StandardMaterial3D:
	return emissive("lava_coat", Color(0.16, 0.08, 0.05), 0.25)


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
