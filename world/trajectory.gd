extends Node2D

const STEP := 0.25
const MAX_TIME := 300.0
const MAX_STEPS := 1500
const RESIM_INTERVAL := 3

@onready var rocket: RigidBody2D = $"../Rocket"
@onready var gravity_field: Area2D = $"../Planet/GravityField"

var points := PackedVector2Array()
var times := PackedFloat32Array()
var frame := 0

func _physics_process(_delta: float) -> void:
	frame += 1
	if frame % RESIM_INTERVAL != 0:
		return
	points.clear()
	times.clear()
	if rocket.launched:
		_simulate()

func _simulate() -> void:
	var center: Vector2 = gravity_field.global_position
	var g0: float = gravity_field.gravity
	var r0: float = gravity_field.gravity_point_unit_distance
	var p := rocket.global_position
	var v := rocket.linear_velocity
	var t := 0.0
	for i in MAX_STEPS:
		var to_center := center - p
		var d := to_center.length()
		if d <= r0:
			break
		var dt := STEP * pow(d / r0, 1.5)
		v += to_center / d * g0 * (r0 / d) * (r0 / d) * dt
		p += v * dt
		t += dt
		points.append(p)
		times.append(t)
		if t >= MAX_TIME:
			break
