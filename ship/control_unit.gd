class_name ControlUnit
extends RocketPart

var control_power := 300.0

func _init() -> void:
	mass = 2.0
	attachment_directions = [Vector2i.UP, Vector2i.DOWN]

var exhaust_left_clear := true
var exhaust_right_clear := true

@onready var left_jet: ColorRect = $LeftJet/Rect
@onready var right_jet: ColorRect = $RightJet/Rect

func _ready() -> void:
	left_jet.material = left_jet.material.duplicate()
	right_jet.material = right_jet.material.duplicate()

func _effective_input() -> float:
	if rocket == null:
		return 0.0
	var ry: float = position.y - rocket.center_of_mass.y
	var effective: float = -rocket.rotation_input * signf(ry)
	if effective > 0.0 and not exhaust_left_clear:
		effective = 0.0
	elif effective < 0.0 and not exhaust_right_clear:
		effective = 0.0
	return effective

func _process(_delta: float) -> void:
	var effective := _effective_input()
	left_jet.material.set_shader_parameter("intensity", clampf(effective, 0.0, 1.0))
	right_jet.material.set_shader_parameter("intensity", clampf(-effective, 0.0, 1.0))

func _physics_process(delta: float) -> void:
	var effective := _effective_input()
	if effective == 0.0:
		return
	rocket.apply_force(Vector2.RIGHT.rotated(rocket.rotation) * control_power * effective,
			global_position - rocket.global_position)
