class_name Kitchen
extends Node3D
## The kitchen counter outside the coffee maker. Runs the intro (camera dives into the
## machine, into the island) and the outro (the eruption brews the coffee).

signal intro_done
signal outro_done

var machine_kind := "drip"
var terrain: IslandTerrain   # the island the miniature is modelled on
var data: Dictionary = {}
var machine: Node3D
var cam: Camera3D

var _layer: CanvasLayer
var _fade: ColorRect
var _mode := ""
var _t := 0.0
var _from := Transform3D()
var _brew_snd: AudioStreamPlayer3D
var _skip := false
var _switched := false
var _dinged := false

const INTRO_LEN := 4.4


func _ready() -> void:
	build_room(self, 44.0)
	machine = CoffeeMachines.make(machine_kind, terrain, data)
	add_child(machine)
	apply_timeline(machine.get_meta("timeline"), 0.0)   # the cold "before" state
	var probe := ReflectionProbe.new()   # real reflections in the steel and glass
	probe.size = Vector3(60, 36, 30)
	probe.position = Vector3(0, 10, 0)
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.interior = true
	add_child(probe)
	cam = Camera3D.new()
	cam.attributes = photo_attributes()
	cam.fov = 55.0
	cam.environment = kitchen_environment()  # warm indoor light, not the island's sky and fog
	add_child(cam)
	_layer = CanvasLayer.new()
	_layer.layer = 60
	add_child(_layer)
	_fade = ColorRect.new()
	_fade.color = Color(1.0, 0.97, 0.9, 0.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_fade)
	_brew_snd = Audio.loop_on(self, "brew_loop", 4.0, 20.0)
	set_process(false)


static func kitchen_environment() -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.2, 0.12, 0.08)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.7, 0.55)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_hdr_threshold = 1.3
	env.ssao_enabled = true
	env.ssr_enabled = true
	env.ssr_max_steps = 48
	# a little haze in the air so the window sun makes visible beams
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.006
	env.volumetric_fog_albedo = Color(1.0, 0.95, 0.88)
	env.volumetric_fog_length = 80.0
	return env


## Photographic depth of field: the counter is sharp, the back wall softly blurred.
static func photo_attributes() -> CameraAttributesPractical:
	var a := CameraAttributesPractical.new()
	a.dof_blur_far_enabled = true
	a.dof_blur_far_distance = 34.0
	a.dof_blur_far_transition = 18.0
	a.dof_blur_amount = 0.06
	return a


## Warm kitchen: counter, tiled back wall, window light, hanging lamp.
static func build_room(parent: Node3D, width: float) -> void:
	var wood := PropFactory._mat("counter_wood", Color(0.55, 0.37, 0.22), 0.6)
	var cream := PropFactory._mat("cabinet", Color(0.92, 0.86, 0.74), 0.7)
	var tile_a := PropFactory._mat("tile_a", Color(0.95, 0.93, 0.87), 0.3)
	var tile_b := PropFactory._mat("tile_b2", Color(0.9, 0.86, 0.78), 0.3)
	var wall := PropFactory._mat("kitchen_wall", Color(0.96, 0.88, 0.72), 0.9)
	var floor := PropFactory._mat("kitchen_floor", Color(0.42, 0.28, 0.18), 0.8)
	var parts := [
		PropFactory.box(Vector3(width, 0.6, 14.0), Vector3(0, -0.3, 0), wood),
		PropFactory.box(Vector3(width, 6.0, 0.4), Vector3(0, -3.6, 6.8), cream),
		PropFactory.box(Vector3(width + 20, 0.5, 60.0), Vector3(0, -6.8, 10.0), floor),
		PropFactory.box(Vector3(width + 20, 40.0, 0.5), Vector3(0, 13.0, -7.5), wall),
		PropFactory.box(Vector3(0.5, 40.0, 60.0), Vector3(-width * 0.5 - 10, 13.0, 10.0), wall),
		PropFactory.box(Vector3(0.5, 40.0, 60.0), Vector3(width * 0.5 + 10, 13.0, 10.0), wall),
		PropFactory.box(Vector3(width + 20, 0.5, 60.0), Vector3(0, 33.0, 10.0), wall),
		PropFactory.box(Vector3(10.0, 7.0, 0.12), Vector3(-width * 0.25, 19.0, -7.2), PropFactory.emissive("window_light", Color(0.7, 0.85, 1.0), 1.4)),
		PropFactory.box(Vector3(10.8, 0.4, 0.4), Vector3(-width * 0.25, 15.4, -7.0), cream),
	]
	for row in 7:
		for col in int(width / 2.4):
			var mat := tile_b if (row * 3 + col) % 2 == 0 else tile_a
			var off := 1.2 if row % 2 else 0.0   # subway-tile bond
			parts.append(PropFactory.box(Vector3(2.3, 1.1, 0.1), Vector3(-width * 0.5 + 1.2 + col * 2.4 + off, 0.65 + row * 1.2, -7.2), mat))
	var white := PropFactory._mat("cabinet_white", Color(0.96, 0.95, 0.92), 0.5)
	var pot := PropFactory._mat("terracotta", Color(0.72, 0.4, 0.26), 0.85)
	var herb := PropFactory._mat("herbs", Color(0.28, 0.55, 0.22), 0.8)
	var kraft := PropFactory._mat("kraft", Color(0.72, 0.58, 0.4), 0.9)
	var bean := PropFactory._mat("bean", Color(0.3, 0.17, 0.08), 0.6)
	# upper cabinets with knobs
	for k in 3:
		var x := width * 0.08 + k * 7.0
		parts.append(PropFactory.box(Vector3(6.6, 8.0, 3.0), Vector3(x, 22.0, -5.8), white))
		parts.append([PropFactory._sphere(0.3, 8, 4), PropFactory._t(Vector3(x + 2.6, 19.0, -4.25)), PropFactory._mat("chrome", Color(0.75, 0.76, 0.8), 0.3)])
	# window sill herbs
	for k in 3:
		var px := -width * 0.25 - 3.0 + k * 3.0
		parts.append([PropFactory._cone(0.9, 1.4, 1.2, 16), PropFactory._t(Vector3(px, 16.3, -6.4)), pot])
		for j in 4:
			parts.append([PropFactory._sphere(0.7, 10, 6), PropFactory._t(Vector3(px + cos(j * 1.6) * 0.5, 17.6 + (j % 2) * 0.5, -6.4 + sin(j * 1.6) * 0.4)), herb])
	# coffee bag, jar of beans, mug, utensil crock, cutting board: kept near the ends of the
	# counter so they never stand in front of a machine (the menu lines five of them up)
	var e := width * 0.5
	parts.append(PropFactory.box(Vector3(2.4, 3.6, 1.4), Vector3(-(e - 6.0), 1.8, -3.5), kraft))
	parts.append([PropFactory._cone(1.3, 3.2, 1.3, 20), PropFactory._t(Vector3(e - 8.5, 1.6, -4.6)), PropFactory._mat("jar_glass_tint", Color(0.85, 0.9, 0.9), 0.1)])
	for j in 14:
		parts.append([PropFactory._sphere(0.28, 6, 3), PropFactory._t(Vector3(e - 8.5 + cos(j * 2.4) * 0.8, 0.4 + (j / 4) * 0.5, -4.6 + sin(j * 2.4) * 0.8), Vector3(1, 0.7, 1.3)), bean])
	parts.append([PropFactory._cone(1.0, 2.0, 1.1, 20), PropFactory._t(Vector3(e - 4.5, 1.0, 2.5)), PropFactory._mat("mug", Color(0.93, 0.9, 0.84), 0.4)])
	parts.append([PropFactory._cone(1.0, 2.6, 1.0, 18), PropFactory._t(Vector3(-width * 0.4, 1.3, -5.0)), PropFactory._mat("crock", Color(0.9, 0.88, 0.82), 0.6)])
	for j in 3:
		parts.append([PropFactory._cone(0.12, 4.0, 0.12, 6), Transform3D(Basis(Vector3(0, 0, 1), (j - 1) * 0.2), Vector3(-width * 0.4 + (j - 1) * 0.3, 3.6, -5.0)), PropFactory._mat("spoon_wood", Color(0.7, 0.5, 0.3), 0.7)])
	parts.append(PropFactory.box(Vector3(3.6, 6.0, 0.4), Vector3(-width * 0.18, 3.0, -6.6), PropFactory._mat("board_wood", Color(0.62, 0.43, 0.26), 0.7)))
	parts.append([PropFactory._cone(1.6, 1.2, 0.3, 20), PropFactory._t(Vector3(width * 0.2, 17.0, 1.0)), PropFactory._mat("lamp_shade", Color(0.2, 0.35, 0.3), 0.5)])
	parts.append([PropFactory._sphere(0.45, 12, 6), PropFactory._t(Vector3(width * 0.2, 16.3, 1.0)), PropFactory.emissive("bulb", Color(1.0, 0.9, 0.7), 3.0)])
	parts.append([PropFactory._cone(0.04, 14.0, 0.04, 4), PropFactory._t(Vector3(width * 0.2, 24.5, 1.0)), PropFactory._mat("brewer_black", Color(0.08, 0.08, 0.09))])
	var mi := MeshInstance3D.new()
	mi.mesh = PropFactory.merge(parts)
	parent.add_child(mi)
	for spec in [[Vector3(0, 16, 6), 3.2, 45.0], [Vector3(width * 0.2, 15.5, 1.0), 2.0, 22.0], [Vector3(-width * 0.25, 10, -4), 1.6, 25.0]]:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.88, 0.7)
		l.position = spec[0]
		l.light_energy = spec[1]
		l.omni_range = spec[2]
		l.shadow_enabled = spec == [Vector3(0, 16, 6), 3.2, 45.0]
		parent.add_child(l)
	# warm morning sun streaming in through the window
	var sun := SpotLight3D.new()
	sun.light_color = Color(1.0, 0.86, 0.6)
	sun.light_energy = 9.0
	sun.spot_range = 70.0
	sun.spot_angle = 38.0
	sun.shadow_enabled = true
	sun.light_volumetric_fog_energy = 4.0
	sun.position = Vector3(-width * 0.25, 24.0, -6.0)
	parent.add_child(sun)
	sun.look_at_from_position(sun.position, Vector3(width * 0.05, 0.0, 3.0), Vector3.UP)


func _world(local: Vector3) -> Vector3:
	return machine.global_transform * local


func _look(from: Vector3, at: Vector3) -> Transform3D:
	return Transform3D(Basis.looking_at(at - from, Vector3.UP), from)


# ---------------------------------------------------------------- intro: dive into the machine

func play_intro() -> void:
	_mode = "intro"
	_t = 0.0
	_switched = false
	cam.current = true
	cam.global_transform = _look(_world(Vector3(5, 11, 36)), _world(Vector3(0, 6, 0)))
	_fade.color.a = 1.0
	Audio.sfx("steam", -6.0, 0.6, 0.0)
	set_process(true)


func skip() -> void:
	if _mode == "intro" and _t < INTRO_LEN - 0.6:
		_t = INTRO_LEN - 0.6


# ---------------------------------------------------------------- outro: the brew

func play_outro() -> void:
	_mode = "outro"
	_t = 0.0
	_switched = false
	_dinged = false
	_fade.color.a = 0.0
	set_process(true)


func _process(delta: float) -> void:
	_t += delta
	if _mode == "intro":
		_intro(delta)
	elif _mode == "outro":
		_outro(delta)


func _intro(_delta: float) -> void:
	var entry: Vector3 = _world(machine.get_meta("peak"))
	var centre := _world(Vector3(0, 6, 0))
	# fade in from white, glide in, dive through the opening, flash to white
	_fade.color.a = clampf(1.0 - _t / 0.6, 0.0, 1.0)
	var k := clampf(_t / (INTRO_LEN - 0.9), 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	var start := _world(Vector3(5, 11, 36))
	var near := entry + Vector3(0, 2.2, 5.5)
	var pos := start.lerp(near, k)
	var look := centre.lerp(entry, k)
	if _t > INTRO_LEN - 0.9:
		var d := clampf((_t - (INTRO_LEN - 0.9)) / 0.9, 0.0, 1.0)
		pos = near.lerp(entry + Vector3(0, 0.15, 0.15), d * d)
		look = entry + Vector3(0, -1.0, -0.3)
		_fade.color.a = clampf((d - 0.45) / 0.55, 0.0, 1.0)
		if not _switched and d > 0.3:
			_switched = true
			Audio.sfx("ignite", -4.0, 0.7, 0.0)
	cam.global_transform = _look(pos, look)
	if _t >= INTRO_LEN:
		_mode = "intro_fade"
		_t = 0.0
		intro_done.emit()
		var tw := create_tween()
		tw.tween_property(_fade, "color:a", 0.0, 0.7)
		tw.tween_callback(func(): set_process(false))


func _outro(delta: float) -> void:
	# 0-0.5 fade to white, cut to the kitchen; then the machine brews for real
	if _t < 0.5:
		_fade.color.a = _t / 0.5
		return
	var focus: Vector3 = _world(machine.get_meta("focus"))
	if not _switched:
		_switched = true
		cam.current = true
		cam.global_transform = _look(focus + Vector3(6, 2.5, 17), focus)
		CoffeeMachines.char_diorama(machine.get_meta("diorama"))
		_brew_snd.play()
	_fade.color.a = maxf(0.0, _fade.color.a - delta * 2.0)
	var length: float = machine.get_meta("length")
	var bt := _t - 0.5
	apply_timeline(machine.get_meta("timeline"), bt)
	# a slow product-shot dolly across the front of the machine
	var u := clampf(bt / length, 0.0, 1.0)
	var want := focus + Vector3(lerpf(6.0, -3.5, u), lerpf(2.5, 1.0, u), lerpf(17.0, 13.0, u))
	cam.global_transform = _look(cam.global_position.lerp(want, delta * 1.5), focus)
	if bt >= length and not _dinged:
		_dinged = true
		Audio.sfx("discover", 0.0, 1.0, 0.0)
	if bt >= length + 1.8:
		_brew_snd.stop()
		_mode = ""
		set_process(false)
		outro_done.emit()


## Advance a machine's brewing timeline to time t. Steps are applied in start order;
## a step that hasn't started yet only sets its "from" value if nothing earlier owns
## that target, so chained steps (rise, then fall) hand over cleanly.
static func apply_timeline(tl: Array, t: float) -> void:
	var ordered := tl.duplicate()
	ordered.sort_custom(func(a, b): return a["t0"] < b["t0"])
	var owned := {}
	for st in ordered:
		var target = st.get("node", st.get("mat"))
		var key := "%s:%d" % [st["k"], target.get_instance_id()]
		var started: bool = t >= st["t0"]
		if not started and owned.has(key):
			continue
		owned[key] = true
		var span: float = maxf(st["t1"] - st["t0"], 0.0001)
		var k := clampf((t - st["t0"]) / span, 0.0, 1.0)
		k = k * k * (3.0 - 2.0 * k)
		match st["k"]:
			"level":
				var n: Node3D = st["node"]
				n.scale.y = maxf(lerpf(st["from"], st["to"], k), 0.001)
			"scale":
				var n2: Node3D = st["node"]
				n2.scale = Vector3.ONE * maxf(lerpf(st["from"], st["to"], k), 0.001)
			"rot":
				var n3: Node3D = st["node"]
				n3.rotation.z = lerpf(st["from"], st["to"], k)
			"color":
				var mt: StandardMaterial3D = st["mat"]
				mt.albedo_color = (st["from"] as Color).lerp(st["to"], k)
			"light":
				var l: Light3D = st["node"]
				l.light_energy = lerpf(st["from"], st["to"], k)
			"emit":
				var p: CPUParticles3D = st["node"]
				var on: bool = t >= st["t0"] and t < st["t1"]
				if p.emitting != on:
					p.emitting = on
