class_name Thruster
extends RocketPart

const HEAT_TIME := 15.0
const COOL_TIME := 25.0
const IDLE_HEAT_CEILING := 0.6
const GIMBAL_MAX_ANGLE := 0.5
const GIMBAL_RATE := 3.0
const GIMBAL_ENGAGE_THRESHOLD := 0.5

var fuel_multiplier := 1.0
var fuel_pocket: FuelPocket = null
var exhaust_clear := true
var temperature := 0.0
var burning := false
var gimbal_angle := 0.0

@onready var flame: ColorRect = $Flame

func _ready() -> void:
	flame.material = flame.material.duplicate()
	material = material.duplicate()
	flame.pivot_offset = Vector2(flame.size.x * 0.5, 0.0)

func _process(delta: float) -> void:
	var intensity := 0.0
	if rocket != null and exhaust_clear and has_fuel():
		intensity = rocket.throttle / 100.0
	flame.material.set_shader_parameter("intensity", intensity)
	flame.rotation = gimbal_angle

	if burning:
		var target: float = IDLE_HEAT_CEILING + (1.0 - IDLE_HEAT_CEILING) * rocket.throttle / 100.0
		temperature = move_toward(temperature, target, delta / HEAT_TIME)
	else:
		temperature = move_toward(temperature, 0.0, delta / COOL_TIME)
	material.set_shader_parameter("temperature", temperature)

func _init() -> void:
	mass = 2.0
	attachment_directions = [Vector2i.UP]

func calculate_thrust() -> float:
	return 1.0

func has_fuel() -> bool:
	return fuel_pocket != null and fuel_pocket.total_fuel() > 0.0

func _physics_process(delta: float) -> void:
	var target_gimbal := 0.0
	if rocket != null:
		var demand: float = clampf(rocket.rotation_input, -1.0, 1.0)
		var excess := 0.0
		if absf(demand) > GIMBAL_ENGAGE_THRESHOLD:
			excess = (absf(demand) - GIMBAL_ENGAGE_THRESHOLD) / (1.0 - GIMBAL_ENGAGE_THRESHOLD)
		var ry: float = position.y - rocket.center_of_mass.y
		target_gimbal = -GIMBAL_MAX_ANGLE * signf(demand) * excess * signf(ry)
	gimbal_angle = move_toward(gimbal_angle, target_gimbal, GIMBAL_RATE * delta)

	burning = false
	if rocket == null or rocket.throttle <= 0.0 or fuel_pocket == null or not exhaust_clear:
		return
	if not fuel_pocket.drain(rocket.throttle / 50.0 * fuel_multiplier * delta):
		return
	burning = true
	var thrust_dir := Vector2.UP.rotated(rocket.rotation + gimbal_angle)
	rocket.apply_force(thrust_dir * THRUST_POWER * thrust * rocket.throttle / 100.0,
			global_position - rocket.global_position)
