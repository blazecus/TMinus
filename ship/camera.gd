class_name RocketCamera
extends Camera2D

const ZOOM_STEP := 1.25
const MIN_ZOOM := 0.02
const MAX_ZOOM := 12.0
const ZOOM_SPEED := 10.0
const ROTATION_SPEED := 6.0

enum Mode { ROCKET, BODY, HELD }

var target_zoom := 4.0

var _mode := Mode.ROCKET
var _launch_rotation_captured := false
var _held_global_rotation := 0.0

func _ready() -> void:
	ignore_rotation = false

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			target_zoom = clampf(target_zoom * ZOOM_STEP, MIN_ZOOM, MAX_ZOOM)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			target_zoom = clampf(target_zoom / ZOOM_STEP, MIN_ZOOM, MAX_ZOOM)

func focus_rocket(rocket: Node2D) -> void:
	_mode = Mode.ROCKET
	_launch_rotation_captured = false
	if get_parent() != rocket:
		reparent(rocket, false)
	position = Vector2.ZERO
	rotation = 0.0

func focus_body(body: Node2D, local_offset: Vector2) -> void:
	_mode = Mode.BODY
	if get_parent() != body:
		reparent(body, false)
	position = local_offset

func hold_at(body: Node2D, local_offset: Vector2) -> void:
	var kept_global_rotation := global_rotation
	if get_parent() != body:
		reparent(body, false)
	position = local_offset
	rotation = kept_global_rotation - body.global_rotation
	_mode = Mode.HELD

func _process(delta: float) -> void:
	var blend := 1.0 - exp(-ROTATION_SPEED * delta)
	match _mode:
		Mode.ROCKET:
			var rocket: Node2D = get_parent()
			var target_local_rotation: float
			if rocket.launched and not rocket.guided:
				if not _launch_rotation_captured:
					_held_global_rotation = rocket.global_rotation
					_launch_rotation_captured = true
				target_local_rotation = _held_global_rotation - rocket.global_rotation
			else:
				_launch_rotation_captured = false
				target_local_rotation = 0.0
			rotation = lerp_angle(rotation, target_local_rotation, blend)
		Mode.BODY:
			var body: Node2D = get_parent()
			var target_local_rotation := -body.global_rotation
			rotation = lerp_angle(rotation, target_local_rotation, blend)
		Mode.HELD:
			pass
	zoom = zoom.lerp(Vector2.ONE * target_zoom, 1.0 - exp(-ZOOM_SPEED * delta))
