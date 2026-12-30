extends Node
## Autoload "GameState": which level is being played and what is unlocked (saved to disk).

const SAVE_PATH := "user://lavajava_save.cfg"

var current_level := 0
var unlocked := 1
var best_stars := {}   # level index -> 1..3


func _ready() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) == OK:
		unlocked = clampi(int(cf.get_value("progress", "unlocked", 1)), 1, Levels.count())
		best_stars = cf.get_value("progress", "best_stars", {})


func save() -> void:
	var cf := ConfigFile.new()
	cf.set_value("progress", "unlocked", unlocked)
	cf.set_value("progress", "best_stars", best_stars)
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
