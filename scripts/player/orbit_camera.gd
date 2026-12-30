class_name OrbitCamera
extends Node3D
## 3D-platformer style camera: orbits the player, follows smoothly, recenters behind movement.

const MOUSE_SENS := 0.0035
const STICK_SPEED := 2.6
const MIN_PITCH := -1.25
const MAX_PITCH := 0.1

var target: LavaBlob
var terrain: IslandTerrain
var yaw := 0.0
var pitch := -0.38
var distance := 9.0
var cam: Camera3D
var _idle := 0.0
var shake := 0.0  # 0..1, decays; eruptions set it


func _ready() -> void:
	cam = Camera3D.new()
	cam.fov = 62.0
	cam.far = 900.0
	add_child(cam)
	cam.current = true
	if target:
		global_position = target.global_position


func _unhandled_input(event: InputEvent) -> void:
	if TouchControls.active and (event is InputEventMouse):
		return   # on touchscreens, look comes from TouchControls (touches also arrive as fake mouse events)
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens: float = MOUSE_SENS * float(GameState.settings["mouse"])
		var inv := -1.0 if GameState.settings["invert_y"] else 1.0
		yaw -= event.relative.x * sens
		pitch = clampf(pitch - event.relative.y * sens * inv, MIN_PITCH, MAX_PITCH)
		_idle = 0.0
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			MOUSE_BUTTON_WHEEL_UP:
				distance = maxf(4.0, distance - 0.8)
			MOUSE_BUTTON_WHEEL_DOWN:
				distance = minf(22.0, distance + 0.8)
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(delta: float) -> void:
	if target == null:
		return
	var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if look.length() > 0.05:
		yaw -= look.x * STICK_SPEED * delta
		var inv := -1.0 if GameState.settings["invert_y"] else 1.0
		pitch = clampf(pitch - look.y * inv * STICK_SPEED * 0.6 * delta, MIN_PITCH, MAX_PITCH)
		_idle = 0.0
	_idle += delta

	# Gently swing behind the lava when the player isn't steering the camera.
	var v := Vector2(target.velocity.x, target.velocity.z)
	if _idle > 1.5 and v.length() > 2.0:
		var behind := atan2(-v.x, -v.y)
		yaw = lerp_angle(yaw, behind, 1.0 - exp(-0.8 * delta))

	var focus := target.global_position + Vector3(0, 1.0 + target.radius() * 0.6, 0)
	global_position = global_position.lerp(focus, 1.0 - exp(-10.0 * delta))
	var dist := distance + target.radius() * 2.5
	var offset := Vector3(0, 0, dist).rotated(Vector3.RIGHT, pitch).rotated(Vector3.UP, yaw)
	var cam_pos := global_position + offset
	if terrain:
		var floor_h := maxf(terrain.get_height(cam_pos.x, cam_pos.z), IslandTerrain.WATER_LEVEL) + 1.2
		cam_pos.y = maxf(cam_pos.y, floor_h)
	shake = move_toward(shake, 0.0, delta * 0.6)
	var jolt := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * shake * shake * 0.9
	cam.global_position = cam_pos + jolt
	cam.look_at(global_position + jolt * 0.5, Vector3.UP)
	target.camera_yaw = yaw
