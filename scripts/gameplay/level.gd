extends Node3D
## Builds and runs one island level: terrain, water, props, the lava hero, camera and HUD.

const LEVEL_NAME := "Hawaii · Big Island"
const WORLD_SIZE := 170.0
const HASH_CELL := 6.0
const SPREAD_CHANCE := 0.12
const SPREAD_INTERVAL := 0.35
const START_LIVES := 3
const ROCK_SECONDS := 2.2

var terrain: IslandTerrain
var burn: BurnMask
var player: LavaBlob
var cam: OrbitCamera
var hud: Hud
var props: Array[Flammable] = []
var burning: Array[Flammable] = []
var burned_props := 0
var lives := START_LIVES
var percent := 0.0
var state := "playing" # playing, rock, won, lost
var spawn_point := Vector3.ZERO

var _hash := {}
var _rng := RandomNumberGenerator.new()
var _spread_t := 0.0
var _rock_t := 0.0
var _props_root: Node3D
var _elapsed := 0.0
var _auto_shot := ""
var _auto_time := 8.0


func _ready() -> void:
	InputSetup.ensure()
	_rng.seed = 20261230
	_make_environment()

	burn = BurnMask.new(256, WORLD_SIZE)
	terrain = IslandTerrain.new()
	terrain.size = WORLD_SIZE
	terrain.noise_seed = 7
	add_child(terrain)
	terrain.generate(burn.texture)
	burn.setup_land(terrain)

	_make_water()
	_make_volcano_extras()

	_props_root = Node3D.new()
	_props_root.name = "Props"
	add_child(_props_root)
	_spawn_props()

	# Start just below the crater, facing out over the island.
	spawn_point = Vector3(0.0, terrain.get_height(0.0, 14.0) + 1.0, 14.0)
	player = LavaBlob.new()
	player.name = "Lava"
	player.terrain = terrain
	player.position = spawn_point
	player.facing = PI
	add_child(player)
	player.turned_to_rock.connect(_on_player_rock)

	cam = OrbitCamera.new()
	cam.target = player
	cam.terrain = terrain
	cam.yaw = PI
	add_child(cam)

	hud = Hud.new()
	add_child(hud)
	hud.setup(LEVEL_NAME)
	hud.set_lives(lives)
	hud.show_message("Burn the whole island!\nClick to grab the mouse", 4.0)

	_parse_args()


func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--autoshot="):
			_auto_shot = a.substr(11)
		elif a.begins_with("--shottime="):
			_auto_time = a.substr(11).to_float()
		elif a == "--autodrive":
			player.auto_drive = true
		elif a.begins_with("--camyaw="):
			cam.yaw = a.substr(9).to_float()
		elif a.begins_with("--campitch="):
			cam.pitch = a.substr(11).to_float()
		elif a.begins_with("--camdist="):
			cam.distance = a.substr(10).to_float()


# ---------------------------------------------------------------- world building

func _make_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var psm := ProceduralSkyMaterial.new()
	psm.sky_top_color = Color(0.22, 0.48, 0.9)
	psm.sky_horizon_color = Color(0.72, 0.84, 0.95)
	psm.ground_horizon_color = Color(0.6, 0.75, 0.85)
	psm.ground_bottom_color = Color(0.1, 0.28, 0.42)
	psm.sun_angle_max = 30.0
	sky.sky_material = psm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.3
	env.ssao_enabled = true
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.82, 0.92)
	env.fog_density = 0.0025
	env.fog_sky_affect = 0.3
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.15
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -35, 0)
	sun.light_color = Color(1.0, 0.95, 0.85)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 140.0
	add_child(sun)


func _make_water() -> void:
	var water := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(700, 700)
	pm.subdivide_width = 160
	pm.subdivide_depth = 160
	water.mesh = pm
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/water.gdshader")
	water.material_override = mat
	water.position.y = IslandTerrain.WATER_LEVEL
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)

	var seabed := MeshInstance3D.new()
	var sb := PlaneMesh.new()
	sb.size = Vector2(700, 700)
	seabed.mesh = sb
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.55, 0.5, 0.38)
	seabed.material_override = sm
	seabed.position.y = -6.2
	add_child(seabed)


func _make_volcano_extras() -> void:
	var floor_h := terrain.get_height(0.0, 0.0)
	var pool := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 6.2
	cyl.bottom_radius = 5.0
	cyl.height = 1.0
	cyl.radial_segments = 40
	pool.mesh = cyl
	var lava := ShaderMaterial.new()
	lava.shader = load("res://shaders/lava.gdshader")
	lava.set_shader_parameter("heat", 1.0)
	lava.set_shader_parameter("wobble", 0.0)
	lava.set_shader_parameter("noise_scale", 0.5)
	lava.set_shader_parameter("flow_speed", 0.25)
	pool.material_override = lava
	pool.position = Vector3(0, floor_h + 0.5, 0)
	add_child(pool)

	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.45, 0.1)
	glow.light_energy = 4.0
	glow.omni_range = 18.0
	glow.position = Vector3(0, floor_h + 3.0, 0)
	add_child(glow)

	var smoke := PropFactory.make_smoke(1.6, 28)
	smoke.position = Vector3(0, floor_h + 4.0, 0)
	add_child(smoke)
	smoke.emitting = true


func _spawn_props() -> void:
	_place("hut", 8, 0.9, 4.0, 0.12)
	_place("palm", 140, 0.8, 7.0, 0.35)
	_place("bush", 120, 1.0, 13.0, 0.45)
	_place("grass", 300, 0.7, 17.0, 0.5)


func _place(kind: String, count: int, min_h: float, max_h: float, max_slope: float) -> void:
	var area := WORLD_SIZE * 0.46
	var placed := 0
	var tries := 0
	while placed < count and tries < count * 30:
		tries += 1
		var x := _rng.randf_range(-area, area)
		var z := _rng.randf_range(-area, area)
		if Vector2(x, z).length() < 11.0:
			continue
		var h := terrain.get_height(x, z)
		if h < min_h or h > max_h:
			continue
		if 1.0 - terrain.get_normal(x, z).y > max_slope:
			continue
		if kind == "hut" and _too_close_to(x, z, 6.0):
			continue
		var p := PropFactory.make(kind, _rng)
		p.position = Vector3(x, h - 0.1, z)
		p.rotation.y = _rng.randf() * TAU
		p.scale = Vector3.ONE * _rng.randf_range(0.85, 1.2)
		_props_root.add_child(p)
		props.append(p)
		_hash_add(p)
		placed += 1


func _too_close_to(x: float, z: float, dist: float) -> bool:
	for p in props:
		if Vector2(p.position.x - x, p.position.z - z).length() < dist:
			return true
	return false


# ---------------------------------------------------------------- fire

func _cell_of(pos: Vector3) -> Vector2i:
	return Vector2i(floori(pos.x / HASH_CELL), floori(pos.z / HASH_CELL))


func _hash_add(p: Flammable) -> void:
	var key := _cell_of(p.position)
	if not _hash.has(key):
		_hash[key] = []
	_hash[key].append(p)


func _ignite_near(pos: Vector3, radius: float, by_player: bool) -> void:
	var c := _cell_of(pos)
	var reach := int(ceil((radius + 2.0) / HASH_CELL))
	for dz in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var key := Vector2i(c.x + dx, c.y + dz)
			if not _hash.has(key):
				continue
			for p: Flammable in _hash[key]:
				if p.state != Flammable.State.FRESH:
					continue
				var d := Vector2(p.position.x - pos.x, p.position.z - pos.z).length()
				if d > radius + p.radius:
					continue
				if by_player or _rng.randf() < SPREAD_CHANCE:
					_ignite(p, by_player)


func _ignite(p: Flammable, by_player: bool) -> void:
	p.ignite()
	burning.append(p)
	burned_props += 1
	burn.paint(p.position.x, p.position.z, p.ground_burn)
	if by_player:
		player.on_burned(p.fuel)


func _spread_fire() -> void:
	var still: Array[Flammable] = []
	for p in burning:
		if p.state == Flammable.State.BURNING:
			still.append(p)
	burning = still
	for p in still:
		_ignite_near(p.position, p.spread_radius, false)


# ---------------------------------------------------------------- game loop

func _physics_process(delta: float) -> void:
	if state == "playing" and not player.is_rock:
		var r := player.heat.burn_radius()
		if player.grounded and not player.in_water:
			burn.paint(player.position.x, player.position.z, r)
		_ignite_near(player.position, r, true)

	_spread_t += delta
	if _spread_t >= SPREAD_INTERVAL:
		_spread_t = 0.0
		_spread_fire()
	burn.flush()

	percent = GameRules.burned_percent(burned_props, props.size(), burn.burned_cells, burn.land_cells)
	if state == "playing" and GameRules.is_win(percent):
		state = "won"
		hud.show_message("ISLAND BURNED!\nHawaii is yours.\n\nPress Enter to play again")

	if state == "rock":
		_rock_t -= delta
		if _rock_t <= 0.0:
			if lives > 0:
				player.respawn(spawn_point)
				state = "playing"
				hud.hide_message()
			else:
				state = "lost"
				hud.show_message("The island survived...\n\nPress Enter to try again")


func _process(delta: float) -> void:
	_elapsed += delta
	hud.set_heat(player.heat.ratio(), player.in_water and not player.is_rock)
	hud.set_burned(percent)
	if _auto_shot != "" and _elapsed >= _auto_time:
		_save_screenshot(_auto_shot)
		burn.image.save_png(_auto_shot.get_basename() + "_mask.png")
		get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		get_tree().reload_current_scene()
	elif event.is_action_pressed("screenshot"):
		DirAccess.make_dir_recursive_absolute("user://screenshots")
		_save_screenshot("user://screenshots/lavajava_%d.png" % Time.get_unix_time_from_system())


func _on_player_rock() -> void:
	lives -= 1
	hud.set_lives(lives)
	state = "rock"
	_rock_t = ROCK_SECONDS
	hud.show_message("Cooled to stone!")


func _save_screenshot(path: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("Saved screenshot: ", path, "  (", Engine.get_frames_per_second(), " fps, burned ", snappedf(percent, 0.1), "%)")
