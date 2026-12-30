class_name LevelController
extends Node3D
## Builds and runs one region: terrain, water, forests, villages, people, animals,
## fire trucks, helicopters, the lava hero, camera and HUD.

const HASH_CELL := 6.0
const SPREAD_CHANCE := 0.14
const SPREAD_INTERVAL := 0.35
const START_LIVES := 3
const ROCK_SECONDS := 2.2
const TRUCK_RESPAWN := 25.0
const ARROW_SHOW_AFTER := 35.0  # % burned before the guide arrow appears

var data: Dictionary
var level_index := 0
var world_size := 200.0
var terrain: IslandTerrain
var burn: BurnMask
var player: LavaBlob
var cam: OrbitCamera
var hud: Hud
var props: Array[Flammable] = []
var burning: Array[Flammable] = []
var critters: Array[Critter] = []
var trucks: Array[FireTruck] = []
var station: Flammable
var station_pos := Vector3.ZERO
var burned_props := 0
var lives := START_LIVES
var percent := 0.0
var state := "playing" # playing, rock, finale, won, lost
var spawn_point := Vector3.ZERO

var _hash := {}
var _rng := RandomNumberGenerator.new()
var _spread_t := 0.0
var _rock_t := 0.0
var _props_root: Node3D
var _actors_root: Node3D
var _buildings: Array[Flammable] = []
var _village_centers: Array[Vector3] = []
var _truck_timer := -1.0
var _truck_count := 0
var _trucks_started := false
var _station_lost := false
var _arrow: MeshInstance3D
var _arrow_t := 0.0
var _arrow_target := Vector3.ZERO
var _arrow_on := false
var _finale_t := 0.0
var _flood_r := -1.0
var _flood_max := 100.0
var _flood_order: Array = []
var _flood_idx := 0
var _fountain: CPUParticles3D
var _steam_t := 0.0
var _boom_t := 0.0
var _grumble_warned := false
var _helis: Array[Helicopter] = []
var _pickups: Array[VolcanoPickup] = []
var kitchen: Kitchen
var _play_time := 0.0
var _deaths := 0
var _ruins: Array[Node3D] = []        # stone / water landmarks (finale buries or boils them)
var _sights: Array[Node3D] = []       # everything with a "title" the player can discover
var _found := {}
var _sight_t := 0.0
var _fire_snd: AudioStreamPlayer
var _rumble_snd: AudioStreamPlayer
var _fire_level := 0.0
var _fire_t := 0.0

const RUIN_TITLES := {"amphitheater": "Pompeii amphitheater", "temple": "Roman temple ruins", "colonnade": "Roman colonnade", "arch": "Roman arch"}
var _elapsed := 0.0
var _args := {}


func _ready() -> void:
	InputSetup.ensure()
	_read_args()
	level_index = GameState.current_level
	data = Levels.get_level(level_index)
	world_size = data["size"]
	_rng.seed = 1000 + level_index * 77
	_make_environment()

	burn = BurnMask.new(256, world_size)
	terrain = IslandTerrain.new()
	terrain.size = world_size
	terrain.resolution = int(world_size)
	terrain.noise_seed = data["seed"]
	terrain.volcano_height = data["volcano_height"]
	terrain.volcano_radius = data["volcano_radius"]
	terrain.lake_count = data["lakes"]
	terrain.lake_radius = data["lake_radius"]
	add_child(terrain)
	terrain.generate(burn.texture)
	terrain.apply_palette(data["palette"])
	burn.setup_land(terrain)

	_make_water()
	_make_volcano_extras()

	_props_root = Node3D.new()
	_props_root.name = "Props"
	add_child(_props_root)
	_actors_root = Node3D.new()
	_actors_root.name = "Actors"
	add_child(_actors_root)

	_build_villages()
	_spawn_ruins()
	_spawn_landmarks()
	_spawn_forests()
	_spawn_vineyards()
	_spawn_natural_ice()
	_spawn_animals()
	_spawn_powerups()

	# Start just below the crater, facing out over the island.
	var sz := terrain.crater_radius + 7.0
	spawn_point = Vector3(0.0, terrain.get_height(0.0, sz) + 1.0, sz)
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

	_arrow = MeshInstance3D.new()
	_arrow.mesh = PropFactory._cone(0.45, 1.3, 0.0, 12)
	_arrow.material_override = PropFactory.emissive("arrow", Color(1.0, 0.85, 0.2), 2.0)
	_arrow.visible = false
	add_child(_arrow)

	if TouchControls.active:
		var touch := TouchControls.new()
		touch.camera = cam
		add_child(touch)
	hud = Hud.new()
	add_child(hud)
	hud.setup(data["name"], level_index, Levels.count())
	hud.set_lives(lives)
	hud.show_message("%s\n%s%s" % [data["name"], data["blurb"], "" if TouchControls.active else "\nClick to grab the mouse"], 5.0)
	hud.set_sights(0, _sights.size())

	# The island lives inside a giant coffee maker on a kitchen counter.
	kitchen = Kitchen.new()
	kitchen.machine_kind = data.get("machine", "drip")
	kitchen.terrain = terrain
	kitchen.data = data
	kitchen.position = Vector3(0, 0, 6000)
	add_child(kitchen)
	kitchen.intro_done.connect(_on_intro_done)
	kitchen.outro_done.connect(_on_outro_done)
	var test_run := _args.has("autoshot") or _args.has("tour")
	if (not test_run or _args.has("intro")) and not _args.has("nointro"):
		state = "intro"
		hud.set_hud_visible(false)
		player.set_physics_process(false)
		kitchen.play_intro()

	var region: String = data.get("region", "hawaii")
	Audio.play_music("music_" + region)
	Audio.play_ambient("amb_" + region)
	_fire_snd = Audio.loop_2d(self, "fire_loop")
	_rumble_snd = Audio.loop_2d(self, "rumble_loop", "Eruption")
	_make_sky_extras()

	for i in (0 if _args.has("notrucks") else int(data["trucks"])):
		_spawn_truck()
	_trucks_started = true
	for i in int(data["helis"]):
		var h := Helicopter.new()
		h.level = self
		h.delay = float(_args.get("helidelay", data["heli_delay"])) + i * 12.0
		h.rng.seed = _rng.randi()
		_actors_root.add_child(h)
		_helis.append(h)

	if _args.has("autodrive"):
		player.auto_drive = true
	if _args.has("parbot"):
		Engine.time_scale = 4.0
		Engine.physics_ticks_per_second = 240   # keep physics steps small while fast-forwarding
	if _args.has("camyaw"):
		cam.yaw = float(_args["camyaw"])
	if _args.has("campitch"):
		cam.pitch = float(_args["campitch"])
	if _args.has("camdist"):
		cam.distance = float(_args["camdist"])
	if _args.has("inpond") and terrain._lakes.size() > 0:
		var lk: Vector3 = terrain._lakes[0]
		player.position = Vector3(lk.x + 6.0, terrain.get_height(lk.x + 6.0, lk.y) + 1.0, lk.y)
		player.auto_drive = false
		get_tree().create_timer(0.5).timeout.connect(func(): player.push(Vector3(-6.0, 2.0, 0.0)))
	if _args.has("minivolcano") and _pickups.size() > 0:
		# Test: stand inland of the first power-up, facing out to sea, and trigger it.
		var pk := _pickups[0]
		var out := Vector3(pk.position.x, 0, pk.position.z).normalized()
		var sp := pk.position + out * 8.0 + Vector3(-out.z, 0, out.x) * 12.0
		player.position = Vector3(sp.x, terrain.get_height(sp.x, sp.z) + 1.0, sp.z)
		cam.yaw = atan2(out.x, out.z)   # camera sits out over the sea, looking back up the river
		cam.pitch = -0.75
		cam.distance = 34.0
		get_tree().create_timer(1.5).timeout.connect(func():
			spawn_mini_volcano(pk.position, pk.river)
			pk.queue_free())
	if _args.has("nearruins") and _ruins.size() > 0:
		var rp := _ruins[0].position
		var off := rp.normalized() * 22.0
		player.position = Vector3(rp.x + off.x, terrain.get_height(rp.x + off.x, rp.z + off.z) + 1.0, rp.z + off.z)
		cam.yaw = atan2(off.x, off.z)
	if _args.has("nearvillage") and _village_centers.size() > 0:
		var vc := _village_centers[0] + Vector3(0, 0, 9)
		player.position = Vector3(vc.x, terrain.get_height(vc.x, vc.z) + 1.0, vc.z)
	if _args.has("nearstation") and station:
		var sp := station_pos + Vector3(18, 0, 0)
		player.position = Vector3(sp.x, terrain.get_height(sp.x, sp.z) + 1.0, sp.z)
		player.heat.value = 40.0
	if _args.has("startat"):
		var v: PackedStringArray = str(_args["startat"]).split(",")
		var x := v[0].to_float()
		var z := v[1].to_float()
		player.position = Vector3(x, terrain.get_height(x, z) + 1.0, z)


func _read_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			_args[kv[0]] = kv[1] if kv.size() > 1 else true


# ---------------------------------------------------------------- world building

func _make_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var psm := ProceduralSkyMaterial.new()
	var sky_cols: Array = data["sky"]
	psm.sky_top_color = sky_cols[0]
	psm.sky_horizon_color = sky_cols[1]
	psm.ground_horizon_color = (sky_cols[1] as Color).darkened(0.15)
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
	env.fog_light_color = data["fog"]
	env.fog_density = data["fog_density"]
	env.fog_sky_affect = 0.3
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.15
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -35, 0)
	sun.light_color = Color(1.0, 0.95, 0.85)
	sun.light_energy = float(data.get("sun_energy", 1.25))
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 150.0
	add_child(sun)


func _make_water() -> void:
	var water := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(world_size * 4.0, world_size * 4.0)
	pm.subdivide_width = 180
	pm.subdivide_depth = 180
	water.mesh = pm
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/water.gdshader")
	var wc: Array = data["water"]
	mat.set_shader_parameter("shallow_color", wc[0])
	mat.set_shader_parameter("deep_color", wc[1])
	water.material_override = mat
	water.position.y = IslandTerrain.WATER_LEVEL
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)

	var seabed := MeshInstance3D.new()
	var sb := PlaneMesh.new()
	sb.size = Vector2(world_size * 4.0, world_size * 4.0)
	seabed.mesh = sb
	var sm := StandardMaterial3D.new()
	sm.albedo_color = (data["palette"]["sand"] as Color).darkened(0.35)
	seabed.material_override = sm
	seabed.position.y = -6.2
	add_child(seabed)


func _make_volcano_extras() -> void:
	var floor_h := terrain.get_height(0.0, 0.0)
	var pool := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = terrain.crater_radius * 0.88
	cyl.bottom_radius = terrain.crater_radius * 0.7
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


func _spot_ok(x: float, z: float, min_h: float, max_h: float, max_slope: float, clearance: float) -> bool:
	if Vector2(x, z).length() < terrain.crater_radius + 5.0:
		return false
	var h := terrain.get_height(x, z)
	if h < min_h or h > max_h:
		return false
	if 1.0 - terrain.get_normal(x, z).y > max_slope:
		return false
	for c in _village_centers:
		if Vector2(c.x - x, c.z - z).length() < 8.0:
			return false
	for b in _buildings:
		if Vector2(b.position.x - x, b.position.z - z).length() < clearance + b.radius:
			return false
	for r in _ruins:
		if Vector2(r.position.x - x, r.position.z - z).length() < clearance + float(r.get_meta("radius", 3.0)):
			return false
	return true


## Stone ruins of an ancient Roman city (Italy). They don't burn — the finale buries them.
func _spawn_ruins() -> void:
	var kinds: Array = data.get("ruins", [])
	var area := world_size * 0.4
	for kind: String in kinds:
		var ruin := PropFactory.make_ruin(kind, _rng)
		var r: float = ruin.get_meta("radius")
		for t in 400:
			var x := _rng.randf_range(-area, area)
			var z := _rng.randf_range(-area, area)
			if Vector2(x, z).length() < terrain.volcano_radius * 0.7:
				continue
			if not _spot_ok(x, z, 1.2, 14.0, 0.18, r + 2.0):
				continue
			var flat := true
			for a in 8:
				var px := x + cos(a * TAU / 8.0) * r
				var pz := z + sin(a * TAU / 8.0) * r
				var ph := terrain.get_height(px, pz)
				if ph < 0.8 or absf(ph - terrain.get_height(x, z)) > 2.5:
					flat = false
					break
			if not flat:
				continue
			ruin.position = Vector3(x, terrain.get_height(x, z) - 0.3, z)
			ruin.rotation.y = _rng.randf() * TAU
			ruin.set_meta("title", RUIN_TITLES.get(kind, "Roman ruins"))
			_props_root.add_child(ruin)
			_ruins.append(ruin)
			_sights.append(ruin)
			burn.paint_dirt(x, z, r + 1.5)
			if kind == "amphitheater":
				_add_sign("POMPEII", Vector3(x, 0, z) + Vector3(cos(ruin.rotation.y), 0, sin(ruin.rotation.y)) * (r + 3.0))
			break


## Is the ground within r of (x, z) flat land?
func _flat(x: float, z: float, r: float, tolerance: float = 2.2) -> bool:
	var h0 := terrain.get_height(x, z)
	for a in 8:
		var ph := terrain.get_height(x + cos(a * TAU / 8.0) * r, z + sin(a * TAU / 8.0) * r)
		if ph < 0.6 or absf(ph - h0) > tolerance:
			return false
	return true


func _near_sea(x: float, z: float, d: float) -> bool:
	for a in 12:
		if terrain.get_height(x + cos(a * TAU / 12.0) * d, z + sin(a * TAU / 12.0) * d) < -0.2:
			return true
	return false


## Finds a spot for a landmark: "coast", "village" outskirts, "field" or "any".
func _find_spot(place: String, r: float) -> Variant:
	# Strict first, then relaxed: every landmark should find a home.
	for pass_i in 3:
		var spot = _find_spot_pass(place if pass_i < 2 else "any", r, pass_i)
		if spot != null:
			return spot
	return null


func _find_spot_pass(place: String, r: float, relax: int) -> Variant:
	var area := world_size * 0.42
	var slope := 0.3 + relax * 0.12
	var tol := (1.6 if place == "field" else 2.2) + relax * 1.5
	for t in 600:
		var x := 0.0
		var z := 0.0
		if place == "village" and not _village_centers.is_empty():
			var c: Vector3 = _village_centers[_rng.randi_range(0, _village_centers.size() - 1)]
			var a := _rng.randf() * TAU
			var d := _rng.randf_range(16.0, 28.0) + r
			x = c.x + cos(a) * d
			z = c.z + sin(a) * d
		else:
			x = _rng.randf_range(-area, area)
			z = _rng.randf_range(-area, area)
		if Vector2(x, z).length() < terrain.volcano_radius * (0.55 if place == "any" else 0.8):
			continue
		var max_h := 2.4 if place == "coast" else 16.0
		var min_h := 0.5 if place == "coast" else 1.0
		if relax > 0 and place == "coast":
			max_h = 4.0
		if not _spot_ok(x, z, min_h, max_h, slope, r + 2.0 - relax * 0.5):
			continue
		if place == "coast" and not _near_sea(x, z, r + 7.0 + relax * 6.0):
			continue
		if not _flat(x, z, r, tol):
			continue
		return Vector3(x, terrain.get_height(x, z), z)
	return null


## Culturally themed sights for this region (see Landmarks).
func _spawn_landmarks() -> void:
	for kind: String in data.get("landmarks", []):
		var lm := Landmarks.make(kind, _rng, self)
		if lm == null:
			continue
		var r: float = lm.get_meta("radius")
		var spot = _find_spot(lm.get_meta("place"), r)
		if spot == null:
			lm.free()
			continue
		var pos: Vector3 = spot
		lm.position = Vector3(pos.x, pos.y - 0.1, pos.z)
		lm.rotation.y = _rng.randf() * TAU
		if lm.has_meta("topple"):
			lm.rotation.z = 0.1 # it leans!
		if lm.has_meta("field"):
			_plant_field(lm, pos)
			continue
		_props_root.add_child(lm)
		_sights.append(lm)
		burn.paint_dirt(pos.x, pos.z, r + 1.0)
		if lm is Flammable:
			props.append(lm)
			_hash_add(lm)
			_buildings.append(lm)
		else:
			_ruins.append(lm)
		for i in int(lm.get_meta("dancers", 0)):
			_spawn_villager(pos + Vector3(-1.8 + i * 1.2, 0, 0.3).rotated(Vector3.UP, lm.rotation.y), pos, false, true)
		for i in int(lm.get_meta("monkeys", 0)):
			var a := Animal.new()
			a.kind = "snowmonkey"
			a.level = self
			a.rng.seed = _rng.randi()
			a.home = pos
			a.position = pos + Vector3(cos(i * 2.1), 0, sin(i * 2.1)) * 1.6
			a.ground_offset = -0.35
			_actors_root.add_child(a)
			a.wander_radius = 1.2
			critters.append(a)


func _plant_field(marker: Node3D, center: Vector3) -> void:
	var info: Array = marker.get_meta("field")
	var rows: int = info[1]
	var cols: int = info[2]
	var gap: float = info[3]
	var yaw := marker.rotation.y
	var first: Flammable = null
	for r in rows:
		for c in cols:
			var off := Vector3((c - (cols - 1) * 0.5) * gap, 0, (r - (rows - 1) * 0.5) * gap).rotated(Vector3.UP, yaw)
			var p := center + off + Vector3(_rng.randf_range(-0.2, 0.2), 0, _rng.randf_range(-0.2, 0.2))
			if terrain.get_height(p.x, p.z) < 0.6:
				continue
			var f := Landmarks.make_field_item(info[0], _rng)
			f.position = Vector3(p.x, terrain.get_height(p.x, p.z) - 0.05, p.z)
			f.rotation.y = _rng.randf() * TAU
			_props_root.add_child(f)
			props.append(f)
			_hash_add(f)
			if first == null:
				first = f
	burn.paint_dirt(center.x, center.z, float(marker.get_meta("radius")) * 0.9)
	if first:
		first.set_meta("title", marker.get_meta("title"))
		_sights.append(first)
	marker.set_meta("radius", float(marker.get_meta("radius")))
	marker.position = center
	_props_root.add_child(marker)
	_ruins.append(marker) # keeps forests out of the field


## Hawaii rainbow and Iceland's northern lights.
func _make_sky_extras() -> void:
	if data.get("rainbow", false):
		var rb := MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = 150.0
		t.outer_radius = 165.0
		t.rings = 96
		t.ring_segments = 16
		rb.mesh = t
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/rainbow.gdshader")
		rb.material_override = mat
		rb.rotation.x = PI * 0.5
		rb.position = Vector3(40, -30, -world_size * 1.1)
		rb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(rb)
	if data.get("aurora", false):
		for i in 3:
			var au := MeshInstance3D.new()
			var pm := PlaneMesh.new()
			pm.size = Vector2(world_size * 2.2, 70.0)
			pm.subdivide_width = 80
			pm.orientation = PlaneMesh.FACE_Z
			au.mesh = pm
			var mat := ShaderMaterial.new()
			mat.shader = load("res://shaders/aurora.gdshader")
			mat.set_shader_parameter("phase", i * 2.1)
			au.material_override = mat
			au.position = Vector3(-30 + i * 40, 95 + i * 12, -world_size * 0.9 - i * 30)
			au.rotation.y = -0.25 + i * 0.25
			au.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(au)


func _add_sign(text: String, p: Vector3) -> void:
	var board := Node3D.new()
	board.position = Vector3(p.x, terrain.get_height(p.x, p.z), p.z)
	board.rotation.y = atan2(p.x, p.z) # face away from the volcano, toward visitors
	var mi := MeshInstance3D.new()
	var wood := PropFactory._mat("sign_wood", Color(0.5, 0.34, 0.2))
	mi.mesh = PropFactory.merge([
		[PropFactory._cone(0.1, 2.4, 0.1, 6), PropFactory._t(Vector3(-1.2, 1.2, 0)), wood],
		[PropFactory._cone(0.1, 2.4, 0.1, 6), PropFactory._t(Vector3(1.2, 1.2, 0)), wood],
		PropFactory.box(Vector3(3.2, 1.0, 0.15), Vector3(0, 2.1, 0), PropFactory._mat("sign_face", Color(0.95, 0.9, 0.78))),
	])
	board.add_child(mi)
	var label := Label3D.new()
	label.text = text
	label.font_size = 96
	label.pixel_size = 0.008
	label.modulate = Color(0.45, 0.12, 0.08)
	label.position = Vector3(0, 2.1, 0.09)
	board.add_child(label)
	_props_root.add_child(board)
	_ruins.append(board)
	board.set_meta("radius", 2.0)


func _add_prop(kind: String, x: float, z: float, style: String = "") -> Flammable:
	var p := PropFactory.make(kind, _rng, style)
	p.position = Vector3(x, terrain.get_height(x, z) - 0.1, z)
	p.rotation.y = _rng.randf() * TAU
	if kind != "house" and kind != "station":
		p.scale = Vector3.ONE * _rng.randf_range(0.85, 1.2)
	_props_root.add_child(p)
	props.append(p)
	_hash_add(p)
	return p


## Plants grow in groves/forests (not scattered singly) so burning them is satisfying.
func _spawn_forests() -> void:
	var area := world_size * 0.46
	for entry in data["props"]:
		var kind: String = entry[0]
		var count: int = entry[1]
		var min_h: float = entry[2]
		var max_h: float = entry[3]
		var slope: float = entry[4]
		var per := 22 if kind == "grass" else 16
		var groves := maxi(1, count / per)
		var placed := 0
		for g in groves:
			var cx := 0.0
			var cz := 0.0
			var found := false
			for t in 200:
				cx = _rng.randf_range(-area, area)
				cz = _rng.randf_range(-area, area)
				if _spot_ok(cx, cz, min_h, max_h, slope, 6.0):
					found = true
					break
			if not found:
				continue
			var radius := _rng.randf_range(9.0, 15.0)
			var want := count / groves
			var made := 0
			var tries := 0
			while made < want and tries < want * 15:
				tries += 1
				var a := _rng.randf() * TAU
				var r := sqrt(_rng.randf()) * radius
				var x := cx + cos(a) * r
				var z := cz + sin(a) * r
				if absf(x) > area or absf(z) > area:
					continue
				if not _spot_ok(x, z, min_h, max_h, slope, 3.0):
					continue
				_add_prop(kind, x, z)
				made += 1
			placed += made


func _spawn_vineyards() -> void:
	var fields: int = data["vineyards"]
	var area := world_size * 0.42
	for f in fields:
		for t in 200:
			var cx := _rng.randf_range(-area, area)
			var cz := _rng.randf_range(-area, area)
			if not _spot_ok(cx, cz, 1.0, 12.0, 0.25, 8.0):
				continue
			var ang := _rng.randf() * TAU
			var along := Vector3(cos(ang), 0, sin(ang))
			var across := Vector3(-along.z, 0, along.x)
			for row in 5:
				for i in 9:
					var p := Vector3(cx, 0, cz) + along * (i - 4) * 1.7 + across * (row - 2) * 3.0
					if _spot_ok(p.x, p.z, 0.8, 14.0, 0.35, 2.0):
						var v := _add_prop("vine", p.x, p.z)
						v.rotation.y = atan2(-along.x, -along.z) + PI * 0.5
			break


func _spawn_natural_ice() -> void:
	var n: int = data["ice_blocks"]
	var snow_h: float = data["palette"]["snow_height"]
	var area := world_size * 0.44
	for i in n:
		for t in 200:
			var x := _rng.randf_range(-area, area)
			var z := _rng.randf_range(-area, area)
			var h := terrain.get_height(x, z)
			var want_high := i % 2 == 0 and snow_h < 100.0
			if h < 1.0 or (want_high and h < snow_h - 4.0):
				continue
			if Vector2(x, z).length() < terrain.crater_radius + 22.0:
				continue # keep the start area (just below the crater) ice-free
			if not _spot_ok(x, z, 1.0, 60.0, 0.5, 4.0):
				continue
			for k in _rng.randi_range(2, 4):
				var c := IceCube.new()
				c.level = self
				c.permanent = true
				c.size = _rng.randf_range(1.8, 3.2)
				c.position = Vector3(x + _rng.randf_range(-3, 3), 0, z + _rng.randf_range(-3, 3))
				_actors_root.add_child(c)
			break


func _spawn_animals() -> void:
	var kinds: Array = data["animals"]
	var n: int = data["animal_count"]
	var area := world_size * 0.42
	var made := 0
	while made < n:
		var found := false
		var hx := 0.0
		var hz := 0.0
		for t in 200:
			hx = _rng.randf_range(-area, area)
			hz = _rng.randf_range(-area, area)
			if _spot_ok(hx, hz, 1.0, 16.0, 0.4, 4.0):
				found = true
				break
		if not found:
			break
		var kind: String = kinds[_rng.randi_range(0, kinds.size() - 1)]
		for k in _rng.randi_range(3, 5):
			var a := Animal.new()
			a.kind = kind
			a.level = self
			a.rng.seed = _rng.randi()
			a.home = Vector3(hx, 0, hz)
			var px := hx + _rng.randf_range(-3, 3)
			var pz := hz + _rng.randf_range(-3, 3)
			a.position = Vector3(px, terrain.get_height(px, pz), pz)
			_actors_root.add_child(a)
			critters.append(a)
			made += 1


# ---------------------------------------------------------------- villages

func _build_villages() -> void:
	var count: int = data["villages"]
	var area := world_size * 0.38
	var tries := 0
	while _village_centers.size() < count and tries < 6000:
		tries += 1
		var x := _rng.randf_range(-area, area)
		var z := _rng.randf_range(-area, area)
		if Vector2(x, z).length() < terrain.volcano_radius * 0.8:
			continue
		var h := terrain.get_height(x, z)
		if h < 1.2 or h > 10.0 or 1.0 - terrain.get_normal(x, z).y > 0.12:
			continue
		var ok := true
		for a in 8:
			var px := x + cos(a * TAU / 8.0) * 16.0
			var pz := z + sin(a * TAU / 8.0) * 16.0
			if terrain.get_height(px, pz) < 0.8:
				ok = false
		for o in _village_centers:
			if Vector2(o.x - x, o.z - z).length() < 45.0:
				ok = false
		if ok:
			_village_centers.append(Vector3(x, h, z))
	for vi in _village_centers.size():
		_build_village(vi, _village_centers[vi])
	for vi in range(1, _village_centers.size()):
		_paint_road(_village_centers[vi - 1], _village_centers[vi])


func _building_spot_ok(p: Vector3, clearance: float) -> bool:
	var h := terrain.get_height(p.x, p.z)
	if h < 0.9 or h > 16.0 or 1.0 - terrain.get_normal(p.x, p.z).y > 0.3:
		return false
	if Vector2(p.x, p.z).length() < terrain.crater_radius + 8.0:
		return false
	for b in _buildings:
		if Vector2(b.position.x - p.x, b.position.z - p.z).length() < clearance + b.radius:
			return false
	return true


func _add_building(kind: String, p: Vector3, center: Vector3, style: String) -> Flammable:
	var b := PropFactory.make(kind, _rng, style)
	var y := terrain.get_height(p.x, p.z)
	for o in [Vector2(2, 2), Vector2(-2, 2), Vector2(2, -2), Vector2(-2, -2)]:
		y = minf(y, terrain.get_height(p.x + o.x, p.z + o.y))
	b.position = Vector3(p.x, y - 0.05, p.z)
	var to_c := center - p
	b.rotation.y = atan2(-to_c.x, -to_c.z) # front door faces the plaza
	_props_root.add_child(b)
	props.append(b)
	_hash_add(b)
	_buildings.append(b)
	burn.paint_dirt(p.x, p.z, 3.6)
	return b


func _build_village(vi: int, c: Vector3) -> void:
	var styles: Array = data["house_styles"]
	var hr: Vector2i = data["houses"]
	burn.paint_dirt(c.x, c.z, 7.5)
	if vi == 0:
		for k in 8:
			var a := k * TAU / 8.0
			var sp := c + Vector3(cos(a), 0, sin(a)) * 9.0
			if _building_spot_ok(sp, 3.5):
				station = _add_building("station", sp, c, "")
				station_pos = sp
				break
	var n := _rng.randi_range(hr.x, hr.y)
	var placed := 0
	var ring_r := 12.0
	for ring in 4:
		if placed >= n:
			break
		var slots := int(TAU * ring_r / 8.0)
		var off := _rng.randf() * TAU
		for s in slots:
			if placed >= n:
				break
			var a := off + s * TAU / slots
			var p := c + Vector3(cos(a), 0, sin(a)) * (ring_r + _rng.randf_range(-1.2, 1.2))
			if not _building_spot_ok(p, 3.2):
				continue
			var style: String = styles[_rng.randi_range(0, styles.size() - 1)]
			_add_building("house", p, c, style)
			placed += 1
		# Ring street in front of the houses.
		var sr := ring_r - 4.2
		for k in int(TAU * sr / 2.0):
			var a := k * 2.0 / sr
			var q := c + Vector3(cos(a), 0, sin(a)) * sr
			if terrain.get_height(q.x, q.z) > 0.5:
				burn.paint_dirt(q.x, q.z, 1.6)
		ring_r += 8.5

	if data.get("pasta", false):
		# Giant spaghetti monument in the plaza, pasta drying racks around it.
		var s := _add_prop("spaghetti", c.x, c.z)
		s.scale = Vector3.ONE * 1.6
		for k in 3:
			var a := _rng.randf() * TAU / 3.0 + k * TAU / 3.0
			var rp := c + Vector3(cos(a), 0, sin(a)) * 6.0
			if terrain.get_height(rp.x, rp.z) > 0.8:
				var rack := _add_prop("pasta_rack", rp.x, rp.z)
				rack.rotation.y = a

	var people: int = data["villagers"] + placed / 3
	for i in people:
		var a := _rng.randf() * TAU
		var p := c + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(2.0, 12.0)
		_spawn_villager(p, c, false)


func _paint_road(a: Vector3, b: Vector3) -> void:
	var d := Vector2(b.x - a.x, b.z - a.z).length()
	var steps := int(d / 1.6)
	for i in steps + 1:
		var t := float(i) / maxf(steps, 1)
		var x := lerpf(a.x, b.x, t) + sin(t * 9.0) * 3.0
		var z := lerpf(a.z, b.z, t) + cos(t * 7.0) * 3.0
		if terrain.get_height(x, z) > 0.5:
			burn.paint_dirt(x, z, 1.7)


func _spawn_villager(p: Vector3, home_pos: Vector3, firefighter: bool, dancer: bool = false) -> Villager:
	var v := Villager.new()
	v.level = self
	v.home = home_pos if not dancer else p
	v.firefighter = firefighter
	v.dancer = dancer
	if dancer:
		v.ground_offset = 0.6
	v.shirts = data["shirts"]
	v.toga = _rng.randf() < float(data.get("togas", 0.0))
	v.lei = data.get("leis", false) and _rng.randf() < 0.6
	v.rng.seed = _rng.randi()
	v.position = Vector3(p.x, terrain.get_height(p.x, p.z), p.z)
	_actors_root.add_child(v)
	critters.append(v)
	return v


func _spawn_truck() -> void:
	if station == null or station.state != Flammable.State.FRESH:
		return
	var t := FireTruck.new()
	t.level = self
	t.index = _truck_count
	var c := _village_centers[0]
	var out := (c - station_pos)
	out.y = 0.0
	out = out.normalized()
	# Each truck patrols its own village, so they come from different directions.
	var zone := _village_centers[_truck_count % _village_centers.size()]
	var home := station_pos + out * 6.0
	if _truck_count % _village_centers.size() != 0:
		var dir := Vector3(zone.x, 0, zone.z).normalized()
		home = zone + dir * 8.0
		if not is_land(home.x, home.z):
			home = zone
	t.home = home
	# The first wave starts in its zone; replacements leave the station and drive out.
	t.position = home if not _trucks_started else station_pos + out * 6.0
	t.rotation.y = atan2(-out.x, -out.z)
	_actors_root.add_child(t)
	trucks.append(t)
	_truck_count += 1


func on_truck_wrecked(t: FireTruck) -> void:
	hud.toast("Fire truck melted! The crew runs for it!")
	burn.paint(t.position.x, t.position.z, 5.0)
	for i in 2:
		var p := t.position + Vector3(_rng.randf_range(-2, 2), 0, _rng.randf_range(-2, 2))
		var v := _spawn_villager(p, _village_centers[0] if _village_centers.size() > 0 else p, true)
		v.panic_now(p - player.position, 8.0)


# ---------------------------------------------------------------- services for actors

func add_actor(n: Node3D) -> void:
	_actors_root.add_child(n)


func is_land(x: float, z: float) -> bool:
	var half := world_size * 0.5 - 3.0
	if absf(x) > half or absf(z) > half:
		return false
	return terrain.get_height(x, z) > 0.35


## Mini-volcano power-ups: placed where a lava river can run all the way to the sea.
func _spawn_powerups() -> void:
	var want: int = data.get("powerups", 1)  # one per island: a treat, not a shortcut
	var area := world_size * 0.4
	var placed: Array[Vector3] = []
	for t in 800:
		if placed.size() >= want:
			break
		var x := _rng.randf_range(-area, area)
		var z := _rng.randf_range(-area, area)
		var h := terrain.get_height(x, z)
		if h < 4.0 or h > 16.0 or Vector2(x, z).length() < terrain.crater_radius + 22.0:
			continue
		if not _spot_ok(x, z, 4.0, 16.0, 0.35, 5.0):
			continue
		var ok := true
		for o in placed:
			if Vector2(o.x - x, o.z - z).length() < 45.0:
				ok = false
		if not ok:
			continue
		var river := MiniVolcano.compute_path(terrain, Vector3(x, h, z), _rng.randf() * 10.0)
		if river.size() < 12 or river[river.size() - 1].y > -0.3:
			continue
		var pk := VolcanoPickup.new()
		pk.level = self
		pk.river = river
		pk.position = Vector3(x, h, z)
		_actors_root.add_child(pk)
		_pickups.append(pk)
		placed.append(Vector3(x, h, z))


func spawn_mini_volcano(pos: Vector3, river: PackedVector3Array) -> void:
	var mv := MiniVolcano.new()
	mv.level = self
	mv.path = river
	mv.position = Vector3(pos.x, 0.0, pos.z)
	add_child(mv)


## Sets everything burnable within r alight (lava flows, lava bombs).
func ignite_radius(pos: Vector3, r: float) -> void:
	var c := _cell_of(pos)
	var reach := int(ceil((r + 4.0) / HASH_CELL))
	for dz in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var key := Vector2i(c.x + dx, c.y + dz)
			if not _hash.has(key):
				continue
			for p: Flammable in _hash[key]:
				if p.state == Flammable.State.FRESH and Vector2(p.position.x - pos.x, p.position.z - pos.z).length() < r + p.radius:
					p.wet = 0.0
					_ignite(p, false)


## People and animals near danger run for it (and hop if it's right under them).
func scare_near(pos: Vector3, r: float) -> void:
	for c in critters:
		if not is_instance_valid(c):
			continue
		var away := Vector3(c.position.x - pos.x, 0, c.position.z - pos.z)
		var d := away.length()
		if d < 4.0:
			c.hot_foot(away)
		elif d < r:
			c.panic_now(away, 3.0)


## Fire trucks and ice caught by a lava flow melt.
func melt_near(pos: Vector3, r: float) -> void:
	for t in trucks:
		if not t.is_wrecked() and Vector2(t.position.x - pos.x, t.position.z - pos.z).length() < r + 2.0:
			t.melt()
	for n in _actors_root.get_children():
		if n is IceCube and Vector2(n.position.x - pos.x, n.position.z - pos.z).length() < r + 1.0:
			puff(n.position, "steam")
			n.queue_free()


## Only the two trucks nearest the lava chase it; the rest keep fighting fires.
func may_chase(t: FireTruck) -> bool:
	var d := t.position.distance_to(player.position)
	var closer := 0
	for o in trucks:
		if o != t and not o.is_wrecked() and o.position.distance_to(player.position) < d:
			closer += 1
	return closer < 2


## Position of the closest burning thing within r, or null.
func nearest_fire(pos: Vector3, r: float) -> Variant:
	var best = null
	var bd := r
	for p in burning:
		if p.state != Flammable.State.BURNING:
			continue
		var d := Vector2(p.position.x - pos.x, p.position.z - pos.z).length()
		if d < bd:
			bd = d
			best = p.position
	return best


## Douses fires around pos (fire hoses, ice). Doused things must be burned again.
func extinguish(pos: Vector3, r: float) -> int:
	var n := 0
	for p in burning:
		if p.state == Flammable.State.BURNING and Vector2(p.position.x - pos.x, p.position.z - pos.z).length() < r + p.radius:
			p.extinguish()
			burned_props -= 1
			n += 1
			if n <= 2:
				puff(p.position + Vector3(0, 1.0, 0), "steam")
	return n


func puff(pos: Vector3, kind: String) -> void:
	var p := PropFactory.make_steam() if kind == "steam" else PropFactory.make_puff()
	p.one_shot = true
	p.explosiveness = 0.85
	p.position = pos
	add_child(p)
	p.emitting = true
	get_tree().create_timer(p.lifetime + 0.6).timeout.connect(p.queue_free)


const TALL_KINDS := {"palm": 6.0, "pine": 7.5, "cypress": 8.5, "olive": 4.0, "cherry": 4.6, "jungle": 11.0, "house": 6.0, "station": 7.5, "hut": 3.6}


var _faded: Array[Flammable] = []


## Trees/houses between the camera and the lava turn see-through.
func _update_camera_fade() -> void:
	var now: Array[Flammable] = []
	var a := player.global_position + Vector3(0, 1.0, 0)
	var b := cam.cam.global_position
	for i in 10:
		var p := a.lerp(b, (i + 1) / 10.0)
		var c := _cell_of(p)
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				var key := Vector2i(c.x + dx, c.y + dz)
				if not _hash.has(key):
					continue
				for f: Flammable in _hash[key]:
					if not TALL_KINDS.has(f.kind) or now.has(f):
						continue
					var top: float = f.position.y + TALL_KINDS[f.kind] * f.scale.y
					if p.y > top or p.y < f.position.y:
						continue
					if Vector2(f.position.x - p.x, f.position.z - p.z).length() < f.radius + 1.6:
						now.append(f)
	for f in _faded:
		if not now.has(f) and is_instance_valid(f.mesh):
			f.mesh.transparency = 0.0
	for f in now:
		f.mesh.transparency = 0.75
	_faded = now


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
	var reach := int(ceil((radius + 4.0) / HASH_CELL))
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
	if not p.ignite():
		return
	burning.append(p)
	burned_props += 1
	burn.paint(p.position.x, p.position.z, p.ground_burn)
	if by_player:
		player.on_burned(p.fuel)
	if p.kind == "spaghetti" and state == "playing":
		hud.toast("Mamma mia! The giant spaghetti is overcooked!")
	elif p.has_meta("title") and state == "playing":
		hud.toast("The %s is burning!" % str(p.get_meta("title")).to_lower())
	if p.has_meta("cold") and by_player:
		player.hit_cool(6.0)
		hud.toast("BRAIN FREEZE! The shave ice chills you!")
	if p == station and not _station_lost:
		_station_lost = true
		hud.toast("FIRE STATION BURNING! No more fire trucks!")
		Audio.sfx("alarm", -16.0, 1.0, 0.0)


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
	if state in ["playing", "rock", "finale"]:
		_play_time += delta
	if _args.has("godmode"):
		player.heat.value = HeatModel.MAX_HEAT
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

	if state == "won":
		percent = 100.0
	else:
		percent = GameRules.burned_percent(burned_props, props.size(), burn.burned_cells, burn.land_cells)
	if state == "playing" and GameRules.is_win(percent):
		_start_finale()
	# The volcano grumbles as you get close to the eruption threshold.
	if state == "playing":
		var near := clampf((percent - (GameRules.WIN_PERCENT - 12.0)) / 12.0, 0.0, 1.0)
		Audio.drive_loop(_rumble_snd, near * 0.7, -2.0, delta)
		if near > 0.0:
			cam.shake = maxf(cam.shake, near * 0.18)
			if not _grumble_warned:
				_grumble_warned = true
				hud.toast("The volcano is rumbling... keep burning!")

	if state == "finale":
		_run_finale(delta)

	if state == "rock":
		_rock_t -= delta
		if _rock_t <= 0.0:
			if lives > 0:
				player.respawn(spawn_point)
				state = "playing"
				hud.hide_message()
			else:
				state = "lost"
				Audio.stop_music(1.0)
				Audio.sfx("lose", -3.0, 1.0, 0.0)
				hud.show_message("The island survived...\n\nPress Enter (or A) to try again\nM / Back for menu")

	_update_trucks(delta)


func _update_trucks(delta: float) -> void:
	var alive := 0
	for t in trucks:
		if not t.is_wrecked():
			alive += 1
	if alive >= int(data["trucks"]) or station == null or station.state != Flammable.State.FRESH:
		_truck_timer = -1.0
		return
	if _truck_timer < 0.0:
		_truck_timer = TRUCK_RESPAWN
	_truck_timer -= delta
	if _truck_timer <= 0.0:
		_truck_timer = -1.0
		_spawn_truck()
		hud.toast("A new fire truck leaves the station! (Burn the station to stop them)")


## At the win threshold the volcano ERUPTS: a fountain of lava, then a flood that
## pours down over the whole island and buries everything.
## Test-only: a greedy player that heads for the nearest unburned thing, for timing par.
var _bot_t := 0.0
var _bot_goal: Vector3 = Vector3.INF
func _parbot(delta: float) -> void:
	if state in ["won", "lost", "outro"] or (state == "finale" and _finale_t > 0.1):
		return
	if state == "playing" and (_play_time > 1800.0):
		print("PARBOT level=%d TIMEOUT burned=%.1f deaths=%d" % [level_index + 1, percent, _deaths])
		get_tree().quit()
		return
	_bot_t -= delta
	if _bot_t <= 0.0 or _bot_goal == Vector3.INF or Vector2(player.position.x - _bot_goal.x, player.position.z - _bot_goal.z).length() < 1.5:
		_bot_t = 1.0
		var best := INF
		_bot_goal = Vector3.INF
		for f in props:
			if f.state != Flammable.State.FRESH or f.wet > 0.0:
				continue
			var d := Vector2(f.position.x - player.position.x, f.position.z - player.position.z).length()
			if terrain.is_inland_water(f.position.x, f.position.z):
				continue
			if d < best:
				best = d
				_bot_goal = f.position
		if _bot_goal == Vector3.INF:   # nothing left standing: sweep unburned ground in a spiral
			var a := _play_time * 0.7
			var r := fmod(_play_time * 2.0, world_size * 0.42)
			_bot_goal = Vector3(cos(a) * r, 0, sin(a) * r)
	var to := Vector3(_bot_goal.x - player.position.x, 0, _bot_goal.z - player.position.z)
	# steer away from ponds ahead
	var ahead := player.position + to.normalized() * 3.0
	if terrain.is_inland_water(ahead.x, ahead.z):
		to = to.rotated(Vector3.UP, PI * 0.5)
	player.bot_dir = to.normalized() if to.length() > 0.2 else Vector3.ZERO


func _start_finale() -> void:
	if _args.has("parbot"):
		print("PARBOT level=%d time=%.1f deaths=%d" % [level_index + 1, _play_time, _deaths])
		get_tree().quit()
	state = "finale"
	player.invulnerable = true
	_finale_t = 0.0
	_flood_r = terrain.crater_radius
	_flood_max = world_size * 0.72
	_flood_order = props.duplicate()
	_flood_order.sort_custom(func(a, b): return Vector2(a.position.x, a.position.z).length() < Vector2(b.position.x, b.position.z).length())
	_flood_idx = 0
	hud.show_message("ERUPTION!", 3.0)
	cam.shake = 1.0
	Audio.sfx("eruption", 8.0, 1.0, 0.0, 0.0, "Eruption")
	Audio.duck_music(-16.0, 13.0, -6.0)
	var top := terrain.get_height(0.0, 0.0)
	_fountain = PropFactory.make_eruption()
	_fountain.position = Vector3(0, top + 1.0, 0)
	add_child(_fountain)
	_fountain.emitting = true
	var plume := PropFactory.make_smoke(4.0, 40)
	plume.position = Vector3(0, top + 8.0, 0)
	add_child(plume)
	plume.emitting = true
	var flash := OmniLight3D.new()
	flash.light_color = Color(1.0, 0.45, 0.1)
	flash.light_energy = 3.0
	flash.omni_range = 40.0
	flash.position = Vector3(0, top + 10.0, 0)
	add_child(flash)
	for h in _helis:
		h.flee()


func _run_finale(delta: float) -> void:
	_finale_t += delta
	player.heat.value = HeatModel.MAX_HEAT # the lava is unstoppable now

	# 1 s of fountain, then the flood races down the slopes and spreads to the coast.
	var k := clampf((_finale_t - 1.0) / 10.0, 0.0, 1.0)
	_flood_r = lerpf(terrain.crater_radius, _flood_max, k * k * (3.0 - 2.0 * k))
	var glow := 1.0
	if _finale_t > 11.5:
		glow = clampf(1.0 - (_finale_t - 11.5) / 3.5, 0.0, 1.0)
	terrain.material.set_shader_parameter("flood_radius", _flood_r)
	terrain.material.set_shader_parameter("flood_glow", glow)
	if k < 1.0:
		cam.shake = maxf(cam.shake, 0.45)
	if _finale_t > 10.0 and _fountain:
		_fountain.emitting = false
	cam.distance = lerpf(cam.distance, 34.0, 1.0 - exp(-0.8 * delta))
	cam.pitch = lerpf(cam.pitch, -0.75, 1.0 - exp(-0.8 * delta))

	# Everything the front reaches goes up in flames.
	var front := _flood_r - 3.0
	while _flood_idx < _flood_order.size():
		var p: Flammable = _flood_order[_flood_idx]
		if Vector2(p.position.x, p.position.z).length() > front:
			break
		p.wet = 0.0
		if p.state == Flammable.State.FRESH:
			_ignite(p, false)
		_flood_idx += 1
	for c in critters:
		if not is_instance_valid(c):
			continue
		var away := Vector3(c.position.x, 0, c.position.z)
		var d := away.length()
		if d < front:
			c.hot_foot(away)
		elif d < _flood_r + 18.0:
			c.panic_now(away, 3.0)
	for t in trucks:
		if not t.is_wrecked() and Vector2(t.position.x, t.position.z).length() < front:
			t.melt()
	for n in _actors_root.get_children():
		if n is IceCube and Vector2(n.position.x, n.position.z).length() < front:
			puff(n.position, "steam")
			n.queue_free()
	for r in _ruins:
		if not r.has_meta("coated") and Vector2(r.position.x, r.position.z).length() < front:
			r.set_meta("coated", true)
			if r is WaterFeature:
				(r as WaterFeature).boil_away()
				continue
			if r.has_meta("topple"):
				var tw := create_tween()
				tw.tween_property(r, "rotation:z", 1.45, 2.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				tw.tween_callback(Audio.sfx_at.bind("stone", r.position, 6.0))
			for mi in r.find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).material_override = PropFactory.lava_coat_material()

	# Lava hitting the sea makes huge clouds of steam.
	_steam_t -= delta
	if _steam_t <= 0.0 and k < 1.0:
		_steam_t = 0.1
		for i in 4:
			var a := _rng.randf() * TAU
			var x := cos(a) * _flood_r
			var z := sin(a) * _flood_r
			var h := terrain.get_height(x, z)
			if h > -1.5 and h < 0.5:
				puff(Vector3(x, 0.5, z), "steam")

	Audio.drive_loop(_rumble_snd, 1.0 if _finale_t < 13.0 else 0.0, 8.0, delta)
	# Random ground-shaking booms while the volcano erupts.
	_boom_t -= delta
	if _boom_t <= 0.0 and _finale_t < 12.0:
		_boom_t = _rng.randf_range(0.7, 1.8)
		# Booms burst from all around: some right on top of you, others off to the sides or far away.
		if _rng.randf() < 0.35:
			Audio.sfx("boom", 8.0, _rng.randf_range(0.85, 1.15), 0.05, 0.0, "Eruption")
		else:
			var a := _rng.randf() * TAU
			var d := _rng.randf_range(12.0, 55.0)
			var at := player.position + Vector3(cos(a) * d, 4.0, sin(a) * d)
			Audio.sfx_at("boom", at, 14.0, _rng.randf_range(0.8, 1.2), 0.05, 0.0, "Eruption", 40.0)
			puff(at, "smoke")
		cam.shake = maxf(cam.shake, 0.85)
	if _finale_t > 15.0:
		# The eruption has heated the coffee: back out to the kitchen to watch it brew.
		state = "outro"
		Audio.drive_loop(_rumble_snd, 0.0, -4.0, 1.0)
		hud.set_hud_visible(false)
		kitchen.play_outro()


func _on_intro_done() -> void:
	cam.cam.current = true
	state = "playing"
	player.set_physics_process(true)
	hud.set_hud_visible(true)
	hud.show_message("%s\n%s%s" % [data["name"], data["blurb"], "" if TouchControls.active else "\nClick to grab the mouse"], 5.0)


func _on_outro_done() -> void:
	state = "won"
	Audio.stop_music(0.5)
	Audio.sfx("win", -2.0, 1.0, 0.0)
	GameState.complete(level_index)
	var par: float = data.get("par", 480.0)
	var no_melt := _deaths == 0
	var fast := _play_time <= par
	var stars := 1 + (1 if no_melt else 0) + (1 if fast else 0)
	GameState.record_stars(level_index, stars)
	var checks := [
		["Brewed!", true],
		["No meltdowns", no_melt],
		["Under %d:%02d (you: %d:%02d)" % [int(par) / 60, int(par) % 60, int(_play_time) / 60, int(_play_time) % 60], fast],
		["Sights seen: %d / %d" % [_found.size(), _sights.size()], _found.size() == _sights.size()],
	]
	var footer := "Press Enter (or A) for the menu"
	if level_index < Levels.count() - 1:
		footer = "Press Enter (or A) to travel to %s" % Levels.get_level(level_index + 1)["name"]
	hud.set_hud_visible(true)
	hud.show_rating("%s: Brewed!" % data.get("coffee", "Coffee"), stars, checks, footer)


func _process(delta: float) -> void:
	_elapsed += delta
	if _args.has("parbot"):
		if state == "lost":
			print("PARBOT level=%d LOST burned=%.1f time=%.1f" % [level_index + 1, percent, _play_time])
			get_tree().quit()
		_parbot(delta)
	var cooling := player.in_water or player.touching_ice_recent()
	hud.set_heat(player.heat.ratio(), cooling and not player.is_rock)
	hud.set_burned(percent)
	_update_arrow(delta)
	_update_camera_fade()
	_update_sights(delta)
	_update_fire_sound(delta)
	if _args.has("tour"):
		_run_tour(delta)
		return
	if _args.has("finale") and _elapsed > 3.0 and state == "playing":
		_start_finale()
	if _args.has("autoshot") and _elapsed >= float(_args.get("shottime", 8.0)):
		var path: String = _args["autoshot"]
		_save_screenshot(path)
		get_tree().quit()


var _tour_i := -1
var _tour_t := 0.0


## Test mode: visit every sight and screenshot it (--tour=<path prefix>).
func _run_tour(delta: float) -> void:
	state = "tour"
	hud.hide_message()
	_tour_t -= delta
	if _tour_t > 0.0:
		return
	if _tour_i >= 0 and _tour_i < _sights.size():
		_save_screenshot("%s_%02d.png" % [_args["tour"], _tour_i])
	_tour_i += 1
	if _tour_i >= _sights.size():
		get_tree().quit()
		return
	var s := _sights[_tour_i]
	var r: float = s.get_meta("radius", 4.0)
	# Look at the sight from the inland side, with the lava hidden.
	var dir := -Vector3(s.position.x, 0, s.position.z).normalized()
	if dir.length() < 0.1:
		dir = Vector3.BACK
	var p := s.position + dir * 2.0
	player.position = Vector3(p.x, terrain.get_height(p.x, p.z) + 1.0, p.z)
	player.velocity = Vector3.ZERO
	player.heat.value = 60.0
	player.visible = false
	_arrow.visible = false
	cam.yaw = atan2(dir.x, dir.z)
	cam.pitch = -0.38
	cam.distance = 8.0 + r * 1.3
	cam.global_position = player.global_position
	_tour_t = 1.4


## Coming close to a landmark "discovers" it.
func _update_sights(delta: float) -> void:
	_sight_t -= delta
	if _sight_t > 0.0 or state != "playing":
		return
	_sight_t = 0.4
	for s in _sights:
		if _found.has(s) or not is_instance_valid(s):
			continue
		var d := Vector2(s.position.x - player.position.x, s.position.z - player.position.z).length()
		if d < float(s.get_meta("radius", 4.0)) + 18.0:
			_found[s] = true
			hud.toast("Sight discovered: %s!" % s.get_meta("title"))
			hud.set_sights(_found.size(), _sights.size())
			Audio.sfx("discover", -4.0, 1.0, 0.0)


## Crackling gets louder the more is burning around the lava.
func _update_fire_sound(delta: float) -> void:
	_fire_t -= delta
	if _fire_t <= 0.0:
		_fire_t = 0.3
		var n := 0
		for p in burning:
			if p.state == Flammable.State.BURNING and p.position.distance_to(player.position) < 30.0:
				n += 1
		_fire_level = clampf(n / 6.0, 0.0, 1.0)
		if state == "finale":
			_fire_level = 1.0
	Audio.drive_loop(_fire_snd, _fire_level, -6.0, delta)


## A glowing arrow over the lava points at the nearest unburned stuff.
func _update_arrow(delta: float) -> void:
	_arrow_t -= delta
	if _arrow_t <= 0.0:
		_arrow_t = 0.5
		_arrow_on = false
		if state == "playing" and percent >= ARROW_SHOW_AFTER:
			var best := 1e9
			for p in props:
				if p.state != Flammable.State.FRESH:
					continue
				var d := Vector2(p.position.x - player.position.x, p.position.z - player.position.z).length()
				if d < best:
					best = d
					_arrow_target = p.position
			_arrow_on = best > 12.0 and best < 1e8
	_arrow.visible = _arrow_on and not player.is_rock
	if _arrow.visible:
		var to := _arrow_target - player.position
		to.y = 0.0
		var dir := to.normalized()
		var bob := sin(_elapsed * 4.0) * 0.25
		_arrow.global_position = player.global_position + Vector3(0, player.radius() * 1.6 + 1.6 + bob, 0) + dir * 1.2
		# Cone tip (+Y) points along dir.
		var b := Basis()
		b.y = dir
		b.x = Vector3.UP.cross(dir).normalized()
		b.z = b.x.cross(b.y)
		_arrow.global_basis = b


func _unhandled_input(event: InputEvent) -> void:
	if state == "intro" and (event.is_action_pressed("confirm") or event.is_action_pressed("hop") or event.is_action_pressed("ui_accept")):
		kitchen.skip()
		return
	if state == "outro":
		return
	if event.is_action_pressed("confirm"):
		if state == "won":
			if level_index < Levels.count() - 1:
				GameState.start(level_index + 1)
			else:
				GameState.to_menu()
		elif state == "lost":
			get_tree().reload_current_scene()
	elif event.is_action_pressed("restart"):
		get_tree().reload_current_scene()
	elif event.is_action_pressed("menu"):
		GameState.to_menu()
	elif event.is_action_pressed("screenshot"):
		DirAccess.make_dir_recursive_absolute("user://screenshots")
		_save_screenshot("user://screenshots/lavajava_%d.png" % Time.get_unix_time_from_system())


func _on_player_rock() -> void:
	_deaths += 1
	lives -= 1
	hud.set_lives(lives)
	state = "rock"
	_rock_t = ROCK_SECONDS
	var why := {
		"pond": "Fizzled out in a pond!",
		"onsen": "Even a hot spring is too cold for lava!",
		"geyser": "Doused by the geyser!",
	}
	hud.show_message(why.get(player.rock_reason, "Cooled to stone!"))
	player.rock_reason = ""
	puff(player.position + Vector3(0, 1.0, 0), "steam")


func _save_screenshot(path: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("Power-ups placed: ", _pickups.size())
	print("Saved screenshot: ", path, "  (", Engine.get_frames_per_second(), " fps, burned ",
		snappedf(percent, 0.1), "%, props ", props.size(), ", critters ", critters.size(), ")")
