extends Node
## Autoload "Audio": regional music, ambience, and sound effects (2D and positional 3D).
## All sounds live in res://audio and are built by tools/music/compose.py and tools/music/sfx.py.

const MUSIC_DB := -9.0
const AMB_DB := -14.0

var music_volume := 1.0
var sfx_volume := 1.0

var _streams := {}
var _music: Array[AudioStreamPlayer] = []
var _music_idx := 0
var _music_name := ""
var _music_tween: Tween
var _bus_base := {}   # bus name -> volume (dB) from the player's settings
var _amb: AudioStreamPlayer
var _pool: Array[AudioStreamPlayer] = []
var _pool_i := 0
var _recent := {}
var _variants := {}
var _active_3d := 0
const MAX_3D := 16


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_buses()
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.volume_db = -80.0
		p.bus = "Music"
		add_child(p)
		_music.append(p)
	_amb = AudioStreamPlayer.new()
	_amb.bus = "Ambience"
	add_child(_amb)
	for i in 12:
		var s := AudioStreamPlayer.new()
		s.bus = "SFX"
		add_child(s)
		_pool.append(s)


## Mixer: Music / SFX / Ambience buses into a limited master.
func _setup_buses() -> void:
	for bus_name in ["Music", "SFX", "Ambience", "Eruption"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus_name)
			AudioServer.set_bus_send(i, "Master")
	var sfx_i := AudioServer.get_bus_index("SFX")
	if AudioServer.get_bus_effect_count(sfx_i) == 0:
		var comp := AudioEffectCompressor.new()
		comp.threshold = -14.0
		comp.ratio = 3.0
		AudioServer.add_bus_effect(sfx_i, comp)
	if AudioServer.get_bus_effect_count(0) == 0:
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -0.8
		AudioServer.add_bus_effect(0, lim)
	# The eruption gets its own loud, uncompressed bus.
	apply_volumes()


## Bus volumes from the player's settings (the eruption bus sits +6 dB above SFX).
func apply_volumes() -> void:
	var music := linear_to_db(maxf(float(GameState.settings["music"]), 0.0001))
	var sfx := linear_to_db(maxf(float(GameState.settings["sfx"]), 0.0001))
	_bus_base = {"Music": music, "SFX": sfx, "Ambience": sfx, "Eruption": sfx + 6.0}
	for bus_name in _bus_base:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus_name), _bus_base[bus_name])


## Briefly lower the music under a big moment (eruption, win jingle).
func duck_music(amount_db: float = -10.0, seconds: float = 2.5, also_sfx_db: float = 0.0) -> void:
	for bus_name in ["Music", "Ambience", "SFX"]:
		var amt := amount_db if bus_name != "SFX" else also_sfx_db
		if bus_name == "Ambience":
			amt = amount_db * 0.8
		if amt == 0.0:
			continue
		var i := AudioServer.get_bus_index(bus_name)
		var tw := create_tween()
		# relative to the player's volume, read live so a settings change mid-duck sticks
		tw.tween_method(func(v): AudioServer.set_bus_volume_db(i, _bus_base[bus_name] + v), 0.0, amt, 0.15)
		tw.tween_interval(seconds)
		tw.tween_method(func(v): AudioServer.set_bus_volume_db(i, _bus_base[bus_name] + v), amt, 0.0, 1.5)


## Recorded variants (sfx_name_1.ogg, sfx_name_2.ogg...) are preferred; one is picked at random.
func _pick(sound: String) -> AudioStream:
	if not _variants.has(sound):
		var list: Array[AudioStream] = []
		for i in range(1, 13):
			for ext in ["ogg", "wav"]:
				var p := "res://audio/%s_%d.%s" % [sound, i, ext]
				if ResourceLoader.exists(p):
					list.append(load(p))
		if list.is_empty():
			var s := get_stream(sound)
			if s:
				list.append(s)
		_variants[sound] = list
	var l: Array = _variants[sound]
	return null if l.is_empty() else l[randi() % l.size()]


func _is_loop(sound: String) -> bool:
	return sound.begins_with("music_") or sound.begins_with("amb_") or sound.ends_with("_loop")


func get_stream(sound: String) -> AudioStream:
	if _streams.has(sound):
		return _streams[sound]
	var path := "res://audio/%s.wav" % sound
	var s: AudioStream = null
	if ResourceLoader.exists(path):
		s = load(path)
		if s is AudioStreamWAV and _is_loop(sound):
			var w: AudioStreamWAV = s.duplicate()
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_begin = 0
			w.loop_end = int(w.get_length() * w.mix_rate)
			s = w
	_streams[sound] = s
	return s


func _limited(key: String, seconds: float) -> bool:
	if seconds <= 0.0:
		return false
	var now := Time.get_ticks_msec() / 1000.0
	if _recent.has(key) and now - float(_recent[key]) < seconds:
		return true
	_recent[key] = now
	return false


# ---------------------------------------------------------------- music & ambience

func play_music(track: String, fade: float = 1.5) -> void:
	if track == _music_name:
		return
	_music_name = track
	_kill_music_tween()   # a fade-out still running must not stop the new track
	var old := _music[_music_idx]
	_music_idx = 1 - _music_idx
	var nw := _music[_music_idx]
	nw.stream = get_stream(track)
	nw.volume_db = -40.0
	nw.play()
	_music_tween = create_tween()
	_music_tween.set_parallel()
	_music_tween.tween_property(nw, "volume_db", MUSIC_DB + linear_to_db(maxf(music_volume, 0.001)), fade)
	_music_tween.tween_property(old, "volume_db", -60.0, fade)
	_music_tween.chain().tween_callback(old.stop)


func stop_music(fade: float = 1.0) -> void:
	_music_name = ""
	_kill_music_tween()
	_music_tween = create_tween()
	_music_tween.set_parallel()
	for p in _music:
		_music_tween.tween_property(p, "volume_db", -60.0, fade)
	_music_tween.chain().tween_callback(func():
		for p in _music:
			p.stop())


func _kill_music_tween() -> void:
	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()


func play_ambient(track: String) -> void:
	_amb.stream = get_stream(track)
	_amb.volume_db = AMB_DB + linear_to_db(maxf(sfx_volume, 0.001))
	_amb.play()


func stop_ambient() -> void:
	_amb.stop()


# ---------------------------------------------------------------- effects

## One-shot, non-positional. limit = minimum seconds between repeats of this sound.
func sfx(sound: String, vol_db: float = 0.0, pitch: float = 1.0, rand: float = 0.08, limit: float = 0.0, bus: String = "SFX") -> void:
	if _limited(sound, limit):
		return
	var s := _pick("sfx_" + sound)
	if s == null:
		return
	var p := _pool[_pool_i]
	_pool_i = (_pool_i + 1) % _pool.size()
	p.bus = bus
	p.stream = s
	p.volume_db = vol_db + linear_to_db(maxf(sfx_volume, 0.001))
	p.pitch_scale = pitch * (1.0 + randf_range(-rand, rand))
	p.play()


## One-shot at a world position.
func sfx_at(sound: String, pos: Vector3, vol_db: float = 0.0, pitch: float = 1.0, rand: float = 0.1, limit: float = 0.0, bus: String = "SFX", unit: float = 12.0) -> void:
	if _limited(sound, limit) or _active_3d >= MAX_3D:
		return
	var s := _pick("sfx_" + sound)
	var scene := get_tree().current_scene
	if s == null or scene == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.bus = bus
	p.stream = s
	p.volume_db = vol_db + linear_to_db(maxf(sfx_volume, 0.001))
	p.pitch_scale = pitch * (1.0 + randf_range(-rand, rand))
	p.unit_size = unit
	p.max_distance = maxf(110.0, unit * 10.0)
	scene.add_child(p)
	p.global_position = pos
	_active_3d += 1
	p.finished.connect(func():
		_active_3d -= 1
		p.queue_free())
	p.play()


## A looping positional sound attached to a node (helicopter rotor, siren...). Starts stopped.
func loop_on(parent: Node3D, sound: String, vol_db: float = 0.0, unit_size: float = 10.0) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = "SFX"
	p.stream = get_stream("sfx_" + sound)
	p.volume_db = vol_db + linear_to_db(maxf(sfx_volume, 0.001))
	p.unit_size = unit_size
	p.max_distance = 160.0
	parent.add_child(p)
	return p


## A looping non-positional sound owned by `parent` (sizzle, crackle). Starts stopped.
func loop_2d(parent: Node, sound: String, bus: String = "SFX") -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	p.stream = get_stream("sfx_" + sound)
	p.volume_db = -80.0
	parent.add_child(p)
	return p


## Smoothly drive a loop's loudness (0 = silent). Starts/stops it as needed.
func drive_loop(p: Node, amount: float, max_db: float, delta: float) -> void:
	if p == null:
		return
	var target := -60.0 if amount <= 0.001 else max_db + linear_to_db(clampf(amount, 0.001, 1.0)) + linear_to_db(maxf(sfx_volume, 0.001))
	p.volume_db = lerpf(p.volume_db, target, 1.0 - exp(-6.0 * delta))
	var on: bool = p.volume_db > -55.0
	if on and not p.playing:
		p.play()
	elif not on and p.playing:
		p.stop()
