class_name BurnMask
extends RefCounted
## Tracks which parts of the ground are burned. Rendered smoothly by the terrain shader.

var res: int
var world_size: float
var image: Image
var texture: ImageTexture
var land := PackedByteArray()
var burned := PackedByteArray()
var land_cells := 0
var burned_cells := 0
var _dirty := false


func _init(p_res: int, p_world_size: float) -> void:
	res = p_res
	world_size = p_world_size
	# R = burned, G = dirt (village plazas / roads).
	image = Image.create(res, res, false, Image.FORMAT_RG8)
	image.fill(Color(0, 0, 0))
	texture = ImageTexture.create_from_image(image)
	land.resize(res * res)
	burned.resize(res * res)
	land.fill(0)
	burned.fill(0)


## Marks which cells are land (they count toward the burn score).
func setup_land(terrain: IslandTerrain) -> void:
	land_cells = 0
	for cz in res:
		for cx in res:
			var w := cell_to_world(cx, cz)
			if terrain.get_height(w.x, w.y) > IslandTerrain.WATER_LEVEL + 0.3:
				land[cz * res + cx] = 1
				land_cells += 1


## For tests: treat every cell as land.
func set_all_land() -> void:
	land.fill(1)
	land_cells = res * res


func cell_to_world(cx: int, cz: int) -> Vector2:
	return Vector2((cx + 0.5) / res * world_size - world_size * 0.5, (cz + 0.5) / res * world_size - world_size * 0.5)


## Paints a soft burned circle. Returns how many land cells became burned.
func paint(x: float, z: float, radius: float) -> int:
	var cell := world_size / res
	var cx := (x + world_size * 0.5) / cell
	var cz := (z + world_size * 0.5) / cell
	var r := maxf(radius / cell, 0.5)
	var x0 := maxi(0, int(floor(cx - r)))
	var x1 := mini(res - 1, int(ceil(cx + r)))
	var z0 := maxi(0, int(floor(cz - r)))
	var z1 := mini(res - 1, int(ceil(cz + r)))
	var newly := 0
	for iz in range(z0, z1 + 1):
		for ix in range(x0, x1 + 1):
			var dx := ix + 0.5 - cx
			var dz := iz + 0.5 - cz
			var d := sqrt(dx * dx + dz * dz) / r
			if d > 1.0:
				continue
			var v := clampf((1.0 - d) * 1.6, 0.0, 1.0)
			var cur := image.get_pixel(ix, iz)
			if v > cur.r:
				image.set_pixel(ix, iz, Color(v, cur.g, 0.0))
				_dirty = true
			var i := iz * res + ix
			if v >= 0.35 and burned[i] == 0:
				burned[i] = 1
				if land[i] == 1:
					burned_cells += 1
					newly += 1
	return newly


## Paints dirt (plazas, streets) into the green channel. Doesn't affect the score.
func paint_dirt(x: float, z: float, radius: float) -> void:
	var cell := world_size / res
	var cx := (x + world_size * 0.5) / cell
	var cz := (z + world_size * 0.5) / cell
	var r := maxf(radius / cell, 0.5)
	for iz in range(maxi(0, int(floor(cz - r))), mini(res - 1, int(ceil(cz + r))) + 1):
		for ix in range(maxi(0, int(floor(cx - r))), mini(res - 1, int(ceil(cx + r))) + 1):
			var dx := ix + 0.5 - cx
			var dz := iz + 0.5 - cz
			var d := sqrt(dx * dx + dz * dz) / r
			if d > 1.0:
				continue
			var v := clampf((1.0 - d) * 2.0, 0.0, 1.0)
			var cur := image.get_pixel(ix, iz)
			if v > cur.g:
				image.set_pixel(ix, iz, Color(cur.r, v, 0.0))
				_dirty = true


## Uploads changes to the GPU (call once per frame).
func flush() -> void:
	if _dirty:
		texture.update(image)
		_dirty = false
