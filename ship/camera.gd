extends Camera2D

const ZOOM_STEP := 1.25
const MIN_ZOOM := 0.02
const MAX_ZOOM := 12.0
const ZOOM_SPEED := 10.0
const ROTATION_SPEED := 6.0

var target_zoom := 4.0
var track_rocket_tilt := true

func _ready() -> void:
	ignore_rotation = false

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			target_zoom = clampf(target_zoom * ZOOM_STEP, MIN_ZOOM, MAX_ZOOM)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			target_zoom = clampf(target_zoom / ZOOM_STEP, MIN_ZOOM, MAX_ZOOM)

func _process(delta: float) -> void:
	var parent: Node2D = get_parent()
	var follow_tilt: bool = track_rocket_tilt and (not parent.launched or parent.guided)
	var target_local_rotation := 0.0 if follow_tilt else -parent.global_rotation
	var blend := 1.0 - exp(-ROTATION_SPEED * delta)
	rotation = lerp_angle(rotation, target_local_rotation, blend)
	zoom = zoom.lerp(Vector2.ONE * target_zoom, 1.0 - exp(-ZOOM_SPEED * delta))
