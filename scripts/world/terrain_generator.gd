class_name IslandTerrain
extends Node3D
## Generates a smooth volcanic island heightmap mesh and answers height queries.

const WATER_LEVEL := 0.0

@export var size: float = 170.0
@export var resolution: int = 170
@export var noise_seed: int = 1
@export var volcano_height: float = 28.0
@export var volcano_radius: float = 38.0
@export var crater_radius: float = 7.0
@export var crater_depth: float = 5.0
@export var lake_count: int = 2
@export var lake_radius: Vector2 = Vector2(8.0, 11.0)

var heights := PackedFloat32Array()
var mesh_instance: MeshInstance3D
var material: ShaderMaterial

var _noise := FastNoiseLite.new()
var _edge_noise := FastNoiseLite.new()
var _lakes: Array[Vector3] = [] # x, z, radius


func generate(burn_texture: Texture2D) -> void:
	generate_heights()
	_build_mesh(burn_texture)


## Height field only (no mesh) — used for the miniature islands inside the coffee makers.
func generate_heights() -> void:
	_noise.seed = noise_seed
	_noise.frequency = 0.02
	_noise.fractal_octaves = 4
	_edge_noise.seed = noise_seed + 7
	_edge_noise.frequency = 0.02

	var rng := RandomNumberGenerator.new()
	rng.seed = noise_seed * 31 + 5
	_lakes.clear()
	for i in lake_count:
		var ang := rng.randf() * TAU
		var dist := rng.randf_range(maxf(volcano_radius * 0.75, size * 0.17), size * 0.3)
		_lakes.append(Vector3(cos(ang) * dist, sin(ang) * dist, rng.randf_range(lake_radius.x, lake_radius.y)))

	var n := resolution + 1
	heights.resize(n * n)
	for iz in n:
		for ix in n:
			var p := _grid_to_world(ix, iz)
			heights[iz * n + ix] = _sample_shape(p.x, p.y)
	_mark_ocean()


var ocean := PackedByteArray()  # 1 = water connected to the map edge (sea); inland pools stay 0


## Flood-fill from the map border: water reachable from the edge is the ocean.
func _mark_ocean() -> void:
	var n := resolution + 1
	ocean.resize(n * n)
	ocean.fill(0)
	var stack: Array[int] = []
	for i in n:
		for idx in [i, (n - 1) * n + i, i * n, i * n + n - 1]:
			if heights[idx] < WATER_LEVEL and ocean[idx] == 0:
				ocean[idx] = 1
				stack.append(idx)
	while not stack.is_empty():
		var idx: int = stack.pop_back()
		var ix := idx % n
		var iz := idx / n
		for nb in [[ix - 1, iz], [ix + 1, iz], [ix, iz - 1], [ix, iz + 1]]:
			if nb[0] < 0 or nb[1] < 0 or nb[0] >= n or nb[1] >= n:
				continue
			var j: int = nb[1] * n + nb[0]
			if ocean[j] == 0 and heights[j] < WATER_LEVEL:
				ocean[j] = 1
				stack.append(j)


## True inside a pond, lake or paddy (water that isn't the sea).
func is_inland_water(x: float, z: float) -> bool:
	if get_height(x, z) >= WATER_LEVEL - 0.15:
		return false
	var n := resolution + 1
	var ix := clampi(int(round((x + size * 0.5) / size * resolution)), 0, resolution)
	var iz := clampi(int(round((z + size * 0.5) / size * resolution)), 0, resolution)
	return ocean[iz * n + ix] == 0


func _grid_to_world(ix: int, iz: int) -> Vector2:
	var step := size / resolution
	return Vector2(-size * 0.5 + ix * step, -size * 0.5 + iz * step)


func _sample_shape(x: float, z: float) -> float:
	var d := Vector2(x, z).length()
	var angle := atan2(z, x)
	# Wobbly coastline.
	var edge := size * 0.40 + _edge_noise.get_noise_2d(cos(angle) * 40.0, sin(angle) * 40.0) * size * 0.09
	var t := d / edge
	var land := 1.0 - smoothstep(0.72, 1.02, t)
	var hills := (_noise.get_noise_2d(x, z) * 0.5 + 0.5) * 8.0 + 1.5
	var h := lerpf(-6.0, hills, land)

	for lake in _lakes:
		var ld := Vector2(x - lake.x, z - lake.y).length()
		var w := 1.0 - smoothstep(lake.z * 0.35, lake.z, ld)
		h = lerpf(h, -2.0, w)

	# Volcano cone with a crater bowl at the top.
	if d < crater_radius:
		var rim := volcano_height * pow(1.0 - crater_radius / volcano_radius, 1.6)
		var q := d / crater_radius
		h += rim - crater_depth * (1.0 - q * q)
	else:
		h += volcano_height * pow(clampf(1.0 - d / volcano_radius, 0.0, 1.0), 1.6)
	return h


func _build_mesh(burn_texture: Texture2D) -> void:
	var n := resolution + 1
	var step := size / resolution
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	verts.resize(n * n)
	norms.resize(n * n)
	uvs.resize(n * n)
	for iz in n:
		for ix in n:
			var i := iz * n + ix
			var p := _grid_to_world(ix, iz)
			verts[i] = Vector3(p.x, heights[i], p.y)
			uvs[i] = Vector2(float(ix) / resolution, float(iz) / resolution)
			var hl := heights[iz * n + maxi(ix - 1, 0)]
			var hr := heights[iz * n + mini(ix + 1, n - 1)]
			var hd := heights[maxi(iz - 1, 0) * n + ix]
			var hu := heights[mini(iz + 1, n - 1) * n + ix]
			norms[i] = Vector3(hl - hr, 2.0 * step, hd - hu).normalized()

	var idx := PackedInt32Array()
	idx.resize(resolution * resolution * 6)
	var k := 0
	for iz in resolution:
		for ix in resolution:
			var a := iz * n + ix
			var b := a + 1
			var c := a + n
			var d := c + 1
			idx[k] = a
			idx[k + 1] = b
			idx[k + 2] = c
			idx[k + 3] = b
			idx[k + 4] = d
			idx[k + 5] = c
			k += 6

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	if mesh_instance == null:
		mesh_instance = MeshInstance3D.new()
		add_child(mesh_instance)
		material = ShaderMaterial.new()
		material.shader = load("res://shaders/terrain.gdshader")
		mesh_instance.material_override = material
	material.set_shader_parameter("burn_mask", burn_texture)
	material.set_shader_parameter("world_size", size)
	mesh_instance.mesh = am


## Sets the regional ground colors (sand, grass, rock, snow, dirt) on the terrain shader.
func apply_palette(p: Dictionary) -> void:
	for key in ["sand", "grass", "grass_dark", "rock", "snow", "dirt"]:
		if p.has(key):
			material.set_shader_parameter(key + "_color", p[key] as Color)
	if p.has("snow_height"):
		material.set_shader_parameter("snow_height", p["snow_height"])


## Raise a mini-volcano cone into the height field (gameplay height; the cone has its own mesh).
func add_bulge(x: float, z: float, radius: float) -> void:
	var n := resolution + 1
	var step := size / resolution
	var x0 := maxi(0, int((x - radius + size * 0.5) / step))
	var x1 := mini(resolution, int((x + radius + size * 0.5) / step) + 1)
	var z0 := maxi(0, int((z - radius + size * 0.5) / step))
	var z1 := mini(resolution, int((z + radius + size * 0.5) / step) + 1)
	for iz in range(z0, z1 + 1):
		for ix in range(x0, x1 + 1):
			var p := _grid_to_world(ix, iz)
			var rad := Vector2(p.x - x, p.y - z).length()
			if rad < radius:
				heights[iz * n + ix] += MiniVolcano.bulge(rad)


## A height-only island for a region (menu dioramas). Free it when done.
static func for_level(d: Dictionary, res: int = 72) -> IslandTerrain:
	var t := IslandTerrain.new()
	t.size = d["size"]
	t.resolution = res
	t.noise_seed = d["seed"]
	t.volcano_height = d["volcano_height"]
	t.volcano_radius = d["volcano_radius"]
	t.lake_count = d["lakes"]
	t.lake_radius = d["lake_radius"]
	t.generate_heights()
	return t


## Bilinear height at a world position.
func get_height(x: float, z: float) -> float:
	var n := resolution + 1
	var fx := clampf((x + size * 0.5) / size * resolution, 0.0, resolution - 0.001)
	var fz := clampf((z + size * 0.5) / size * resolution, 0.0, resolution - 0.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var h00 := heights[iz * n + ix]
	var h10 := heights[iz * n + ix + 1]
	var h01 := heights[(iz + 1) * n + ix]
	var h11 := heights[(iz + 1) * n + ix + 1]
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)


func get_normal(x: float, z: float) -> Vector3:
	var e := 0.75
	var hl := get_height(x - e, z)
	var hr := get_height(x + e, z)
	var hd := get_height(x, z - e)
	var hu := get_height(x, z + e)
	return Vector3(hl - hr, 2.0 * e, hd - hu).normalized()
