extends Node
## Autoload "GameState": which level is being played and what is unlocked (saved to disk).

const SAVE_PATH := "user://lavajava_save.cfg"

var current_level := 0
var unlocked := 1
var best_stars := {}   # level index -> 1..3
## Player settings (saved alongside progress). Volumes and mouse speed are 0..1.5 multipliers.
var settings := {"music": 0.8, "sfx": 1.0, "mouse": 1.0, "invert_y": false, "fullscreen": false}


func _ready() -> void:
	TouchControls.active = TouchControls.wanted()
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) == OK:
		unlocked = clampi(int(cf.get_value("progress", "unlocked", 1)), 1, Levels.count())
		best_stars = cf.get_value("progress", "best_stars", {})
		for k in settings.keys():
			settings[k] = cf.get_value("settings", k, settings[k])
	var test_run := false   # screenshot / tour runs stay windowed at the size they ask for
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--autoshot") or x.begins_with("--tour"):
			test_run = true
	if settings["fullscreen"] and not _headless() and not test_run:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func _headless() -> bool:
	return DisplayServer.get_name() == "headless"


## Change one setting, apply it immediately, and save.
func set_setting(key: String, value) -> void:
	settings[key] = value
	match key:
		"music", "sfx":
			Audio.apply_volumes()
		"fullscreen":
			if not _headless():
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if value else DisplayServer.WINDOW_MODE_WINDOWED)
	save()


func save() -> void:
	var cf := ConfigFile.new()
	cf.set_value("progress", "unlocked", unlocked)
	cf.set_value("progress", "best_stars", best_stars)
	for k in settings.keys():
		cf.set_value("settings", k, settings[k])
	cf.save(SAVE_PATH)


func complete(i: int) -> void:
	unlocked = clampi(maxi(unlocked, i + 2), 1, Levels.count())
	save()


func record_stars(i: int, stars: int) -> void:
	best_stars[i] = maxi(int(best_stars.get(i, 0)), stars)
	save()


func unlock_all() -> void:
	unlocked = Levels.count()
	save()


func start(i: int) -> void:
	current_level = clampi(i, 0, Levels.count() - 1)
	get_tree().change_scene_to_file("res://scenes/level.tscn")


func to_menu() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
