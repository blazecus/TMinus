extends Node2D

const COUNTDOWN_BEEP := preload("res://assets/sfx/beep.mp3")
const LIFTOFF_BEEP := preload("res://assets/sfx/beep2.mp3")

const PART_TYPES := [
	{"scene": preload("res://ship/Thruster.tscn"), "texture": preload("res://assets/thruster.png"), "container": "Thrusters"},
	{"scene": preload("res://ship/fuel_tank.tscn"), "texture": preload("res://assets/fuel_tank.png"), "container": "FuelTanks"},
	{"scene": preload("res://ship/warhead.tscn"), "texture": preload("res://assets/warhead.png"), "container": "Warheads"},
	{"scene": preload("res://ship/control_unit.tscn"), "texture": preload("res://assets/control_unit.png"), "container": "ControlUnits"},
	{"scene": preload("res://ship/nose.tscn"), "texture": preload("res://assets/nose.png"), "container": "Noses"},
	{"scene": preload("res://ship/Thruster2.tscn"), "texture": preload("res://assets/thruster2.png"), "container": "Thrusters", "tier": 2},
	{"scene": preload("res://ship/fuel_tank_2.tscn"), "texture": preload("res://assets/fuel_tank_2.png"), "container": "FuelTanks", "tier": 2},
	{"scene": preload("res://ship/warhead2.tscn"), "texture": preload("res://assets/warhead2.png"), "container": "Warheads", "tier": 2},
	{"scene": preload("res://ship/control_unit2.tscn"), "texture": preload("res://assets/control_unit2.png"), "container": "ControlUnits", "tier": 2},
]

const BUILD_TIME := 30.0
const TRAY_PART_COUNT := 8
const MAX_OF_EACH_PART := 2
const FUEL_TANK_WEIGHT := 3.0
const TIER2_RAMP_ATTEMPTS := 6.0

var attempt_number := 0

@onready var rocket: RigidBody2D = $Rocket
@onready var countdown_back: Panel = $UI/CountdownBack
@onready var countdown_label: Label = $UI/CountdownBack/Countdown
@onready var tray: HBoxContainer = $UI/TrayGroup/Tray
@onready var tray_group: Control = $UI/TrayGroup
@onready var throttle_meter_hand : Sprite2D = $UI/MeterSprites/Hand
@onready var meter_sprites: Node2D = $UI/MeterSprites
@onready var atmosphere_material: ShaderMaterial = $Planet/Atmosphere.material
@onready var launch_button: Button = $UI/LaunchButton
@onready var build_next_button: Button = $UI/BuildNextRocketButton
@onready var stabilize_button: Button = $UI/StabilizeButton
@onready var warning_label: Label = $UI/Warning
@onready var camera: RocketCamera = $Rocket/Camera2D
@onready var engine_audio: AudioStreamPlayer = $Rocket/EngineAudio
@onready var rcs_audio: AudioStreamPlayer = $Rocket/RCSAudio
@onready var drag_audio: AudioStreamPlayer = $Rocket/DragAudio
@onready var explosion_audio: AudioStreamPlayer = $Rocket/ExplosionAudio
@onready var explosion_blast: ColorRect = $ExplosionBlast
@onready var countdown_audio: AudioStreamPlayer = $CountdownAudio
@onready var ghost_layer: CanvasLayer = $GhostLayer
@onready var launchpad: StaticBody2D = $Planet/LaunchPad
@onready var launch_arm: StaticBody2D = $Planet/LaunchPad/Arm
@onready var launch_rig: Sprite2D = $Planet/LaunchPad/Arm/Rig
@onready var planet: StaticBody2D = $Planet
@onready var map_layer: CanvasLayer = $MapLayer
@onready var map_node: Node2D = $MapLayer/Map
@onready var asteroid_path: Path2D = $AsteroidPath
@onready var asteroid: PathFollow2D = $AsteroidPath/Asteroid
@onready var asteroid_label: Label = $UI/ImpactPanel/AsteroidLabel
@onready var velocity_panel: Panel = $UI/VelocityPanel
@onready var earth_vel_label: Label = $UI/VelocityPanel/EarthVelLabel
@onready var asteroid_vel_label: Label = $UI/VelocityPanel/AsteroidVelLabel
@onready var focus_buttons: HBoxContainer = $UI/FocusButtons
@onready var focus_rocket_button: Button = $UI/FocusButtons/RocketButton
@onready var focus_earth_button: Button = $UI/FocusButtons/EarthButton
@onready var focus_asteroid_button: Button = $UI/FocusButtons/AsteroidButton
@onready var warp_buttons: Array[BaseButton] = [
	$UI/TimeWarpButtons/Warp1xButton,
	$UI/TimeWarpButtons/Warp2xButton,
	$UI/TimeWarpButtons/Warp4xButton,
	$UI/TimeWarpButtons/Warp8xButton,
]
@onready var map_button: Button = $UI/FocusButtons/MapButton

const WARP_LEVELS := [1.0, 2.0, 4.0, 8.0]

var time_warp_target := 1.0

const MAP_FADE_TIME := 0.25

var map_shown := false
var map_tween: Tween

const PLANET_SPIN := 0.02
const PLANET_RADIUS := 80000.0
const ASTEROID_RADIUS := PLANET_RADIUS / 40.0
const IMPACT_DIRECTION := Vector2(1.0, -0.3)

const EXPLOSION_BASE_RADIUS := 150.0
const EXPLOSION_WARHEAD_RADIUS := 350.0
const EXPLOSION_FUEL_RADIUS := 0.6
const RESET_DELAY := 5.0
const LIFTOFF_LABEL_DURATION := 10.0
const END_SCREEN_DELAY := 5.0
const WARNING_DISPLAY_TIME := 6.0
const EXPLOSION_BLAST_SIZE_FACTOR := 4.0
const PLANET_IMPACT_RADIUS_FACTOR := 0.15
const EARTH_IMPACT_RADIUS := 30000.0
const EXPLOSION_STAGE_DURATION_MIN := 2.0
const EXPLOSION_STAGE_DURATION_MAX := 10.0

var explosion_blast_duration := EXPLOSION_STAGE_DURATION_MIN * 2.0
var explosion_blast_elapsed := explosion_blast_duration
var earth_impact_triggered := false
var game_over_triggered := false
var fuel_exhausted_triggered := false

var _warning_text := ""
var _warning_timer := 0.0
var entered_space_triggered := false

var explosion_follow_body: Node2D = null
var explosion_follow_local := Vector2.ZERO

const ENGINE_AUDIO_REFERENCE_DISTANCE := 500.0
const DRAG_AUDIO_GAIN := 3.0
const RCS_SMOOTHING_SPEED := 6.0

var rcs_intensity_smoothed := 0.0

var impact_handled := false

@export var close_asteroid_test := false

var countdown := BUILD_TIME
var launched := false

var drag_part_type: Dictionary = {}
var drag_button: Button = null
var ghost: RocketPart = null
var ghost_cell := Vector2i.ZERO
var ghost_valid := false

var lift_group: Array = []
var lift_offsets: Array = []
var lift_origins: Array = []
var lift_containers: Array = []
var lift_node: Node2D = null
var lift_cell := Vector2i.ZERO
var lift_valid := false

var hovered_part: RocketPart = null

var _liftoff_label_id := 0

var _prev_earth_distance := 0.0
var _prev_asteroid_distance := 0.0
var _has_prev_distances := false

func _apply_planet_size() -> void:
	planet.position = Vector2(576.0, 551.0 + PLANET_RADIUS)
	planet.get_node("CollisionShape2D").shape.radius = PLANET_RADIUS
	var display: ColorRect = planet.get_node("Display")
	display.offset_left = -PLANET_RADIUS
	display.offset_top = -PLANET_RADIUS
	display.offset_right = PLANET_RADIUS
	display.offset_bottom = PLANET_RADIUS
	display.material.set_shader_parameter("world_size", PLANET_RADIUS * 2.0)
	var field: Area2D = planet.get_node("GravityField")
	field.gravity_point_unit_distance = PLANET_RADIUS
	field.get_node("FieldShape").shape.radius = PLANET_RADIUS * 15.0
	var launch_angle := IMPACT_DIRECTION.angle() + PI
	var radial := Vector2.RIGHT.rotated(launch_angle)
	var tangent := Vector2(-radial.y, radial.x)
	launchpad.position = radial * PLANET_RADIUS + tangent * -80.0
	launchpad.rotation = launch_angle + PI / 2.0
	var atmosphere: ColorRect = planet.get_node("Atmosphere")
	var atmosphere_extent : float = (PLANET_RADIUS + rocket.ATMOSPHERE_HEIGHT + 5000.0) * 2.0
	atmosphere.offset_left = -atmosphere_extent * 0.5
	atmosphere.offset_top = -atmosphere_extent * 0.5
	atmosphere.offset_right = atmosphere_extent * 0.5
	atmosphere.offset_bottom = atmosphere_extent * 0.5
	atmosphere_material.set_shader_parameter("planet_radius", PLANET_RADIUS)
	atmosphere_material.set_shader_parameter("atmosphere_height", rocket.ATMOSPHERE_HEIGHT)
	atmosphere_material.set_shader_parameter("extent", atmosphere_extent)

func _build_asteroid_path() -> void:
	if close_asteroid_test:
		var curve := Curve2D.new()
		curve.add_point(planet.position)
		curve.add_point(planet.position)
		asteroid_path.curve = curve
		_apply_asteroid_size()
		_update_test_asteroid_position()
		return
	const STEPS := 9
	var impact_angle := IMPACT_DIRECTION.angle()
	var start_angle := impact_angle - deg_to_rad(40.0)
	var start_radius := PLANET_RADIUS * 9.0
	var end_radius := PLANET_RADIUS + ASTEROID_RADIUS
	var waypoints: Array[Vector2] = []
	for i in STEPS:
		var t := float(i) / float(STEPS - 1)
		var s := t * t
		var angle := lerp_angle(start_angle, impact_angle, s)
		var radius := lerpf(start_radius, end_radius, s)
		waypoints.append(planet.position + Vector2.RIGHT.rotated(angle) * radius)
	var curve := Curve2D.new()
	for i in waypoints.size():
		var prev: Vector2 = waypoints[i - 1] if i > 0 else waypoints[i]
		var next: Vector2 = waypoints[i + 1] if i < waypoints.size() - 1 else waypoints[i]
		var tangent := (next - prev) * 0.15
		var in_handle := Vector2.ZERO if i == 0 else -tangent
		var out_handle := Vector2.ZERO if i == waypoints.size() - 1 else tangent
		curve.add_point(waypoints[i], in_handle, out_handle)
	asteroid_path.curve = curve
	_apply_asteroid_size()

func _apply_asteroid_size() -> void:
	var display: ColorRect = asteroid.get_node("Body/Display")
	display.offset_left = -ASTEROID_RADIUS
	display.offset_top = -ASTEROID_RADIUS
	display.offset_right = ASTEROID_RADIUS
	display.offset_bottom = ASTEROID_RADIUS
	display.material.set_shader_parameter("world_size", ASTEROID_RADIUS * 2.0)
	asteroid.set_base_radius(ASTEROID_RADIUS)

func _ready() -> void:
	MusicPlayer.play_track(MusicPlayer.BABYLON)
	_apply_planet_size()
	_build_asteroid_path()
	rocket.freeze = true
	launch_button.pressed.connect(_launch)
	build_next_button.pressed.connect(_on_build_next_pressed)
	stabilize_button.toggled.connect(_on_stabilize_toggled)
	map_button.toggled.connect(_set_map_shown)
	launch_arm.visible = false
	launch_arm.get_node("CollisionShape2D").disabled = true
	_seat_rocket_in_build_anchor()
	map_node.modulate.a = 0.0
	focus_rocket_button.pressed.connect(func() -> void: _set_focus(map_node.Focus.ROCKET))
	focus_earth_button.pressed.connect(func() -> void: _set_focus(map_node.Focus.EARTH))
	focus_asteroid_button.pressed.connect(func() -> void: _set_focus(map_node.Focus.ASTEROID))
	for i in warp_buttons.size():
		warp_buttons[i].pressed.connect(_on_warp_button_pressed.bind(i))
	_refill_tray()
	_set_focus(map_node.Focus.ROCKET)
	focus_earth_button.disabled = true
	focus_asteroid_button.disabled = true
	rocket.asteroid_target = asteroid.body
	rocket.asteroid_hit.connect(_on_asteroid_hit)
	rocket.planet_hit.connect(_on_planet_hit)
	explosion_blast.material.set_shader_parameter("rect_world_size", explosion_blast.size)
	_set_flight_ui_visible(false)

func _set_flight_ui_visible(shown: bool) -> void:
	stabilize_button.visible = shown
	focus_buttons.visible = shown
	meter_sprites.visible = shown
	velocity_panel.visible = shown

func _on_warp_button_pressed(index: int) -> void:
	time_warp_target = WARP_LEVELS[index]

func _set_focus(focus: int) -> void:
	if not launched and focus != map_node.Focus.ROCKET:
		focus_rocket_button.button_pressed = true
		return
	map_node.set_focus(focus)
	match focus:
		map_node.Focus.EARTH:
			camera.focus_body(planet, launchpad.position)
		map_node.Focus.ASTEROID:
			camera.focus_body(asteroid, Vector2.ZERO)
		_:
			camera.focus_rocket(rocket)
			rocket.update_camera_center()

func _exit_tree() -> void:
	Engine.time_scale = 1.0

func _add_tray_button(part_type: Dictionary) -> void:
	var button := Button.new()
	button.icon = part_type.texture
	button.expand_icon = true
	button.custom_minimum_size = Vector2(56, 56)
	button.button_down.connect(_start_drag.bind(part_type, button))
	tray.add_child(button)

func _part_weight(part_type: Dictionary) -> float:
	var weight: float = FUEL_TANK_WEIGHT if part_type.container == "FuelTanks" else 1.0
	if part_type.get("tier", 1) == 2:
		weight *= clampf(float(attempt_number) / TIER2_RAMP_ATTEMPTS, 0.0, 1.0)
	return weight

func _generate_tray_parts() -> Array[Dictionary]:
	var counts := {}
	var result: Array[Dictionary] = []
	while result.size() < TRAY_PART_COUNT:
		var available: Array[int] = []
		var total_weight := 0.0
		for i in PART_TYPES.size():
			if counts.get(i, 0) < MAX_OF_EACH_PART:
				var weight := _part_weight(PART_TYPES[i])
				if weight <= 0.0:
					continue
				available.append(i)
				total_weight += weight
		if available.is_empty():
			break
		var roll := randf() * total_weight
		var chosen: int = available[0]
		for i in available:
			roll -= _part_weight(PART_TYPES[i])
			if roll <= 0.0:
				chosen = i
				break
		counts[chosen] = counts.get(chosen, 0) + 1
		result.append(PART_TYPES[chosen])
	return result

func _refill_tray() -> void:
	for child in tray.get_children():
		child.queue_free()
	for part_type in _generate_tray_parts():
		_add_tray_button(part_type)

func _process(delta: float) -> void:
	if not launched:
		countdown -= delta
		for i in range(1, 5):
			if countdown < i and countdown + delta > i:
				countdown_audio.stream = COUNTDOWN_BEEP
				countdown_audio.play()
		if countdown <= 0.0:
			countdown_audio.stream = LIFTOFF_BEEP
			countdown_audio.play()
			_launch()
		else:
			countdown_label.text = "T-%02d" % ceili(countdown)
	if ghost != null:
		_update_ghost()
	if not lift_group.is_empty():
		_update_lift()
	_update_hover()
	throttle_meter_hand.rotation = -PI * 0.5 + rocket.throttle * 0.01 * PI * 0.5
	_update_warnings(delta)
	_update_asteroid_label()
	_update_engine_audio(delta)
	_update_explosion_blast(delta)
	_update_explosion_follow()
	_check_earth_impact()
	_check_game_over()
	_check_fuel_exhausted()
	_check_entered_space()
	Engine.time_scale = time_warp_target

func _update_explosion_blast(delta: float) -> void:
	if explosion_blast_elapsed >= explosion_blast_duration:
		return
	explosion_blast_elapsed = minf(explosion_blast_elapsed + delta, explosion_blast_duration)
	var progress := explosion_blast_elapsed / explosion_blast_duration
	explosion_blast.material.set_shader_parameter("progress", progress)

func _update_explosion_follow() -> void:
	if explosion_follow_body == null or not is_instance_valid(explosion_follow_body):
		return
	var world_point: Vector2 = explosion_follow_body.to_global(explosion_follow_local)
	explosion_blast.global_position = world_point - explosion_blast.size * 0.5

func _update_engine_audio(delta: float) -> void:
	_apply_engine_volume(engine_audio, rocket.engine_intensity)
	var rcs_blend := clampf(RCS_SMOOTHING_SPEED * delta, 0.0, 1.0)
	rcs_intensity_smoothed = lerpf(rcs_intensity_smoothed, rocket.rcs_intensity, rcs_blend)
	_apply_engine_volume(rcs_audio, rcs_intensity_smoothed)
	_apply_engine_volume(drag_audio, rocket.drag_intensity, DRAG_AUDIO_GAIN)

func _apply_engine_volume(player: AudioStreamPlayer, intensity: float, gain: float = 1.0) -> void:
	var distance := rocket.global_position.distance_to(camera.global_position)
	var effective_distance := distance / maxf(camera.zoom.x, 0.001)
	var distance_factor := clampf(ENGINE_AUDIO_REFERENCE_DISTANCE / maxf(effective_distance, 1.0), 0.0, 1.0)
	var volume: float = intensity * gain * (0.4 + 0.8 * rocket.atmosphere_density) * distance_factor
	if volume <= 0.001:
		player.playing = false
	else:
		player.volume_db = linear_to_db(clampf(volume, 0.0, 2.0))
		if not player.playing:
			player.playing = true

func _update_relative_velocities(delta: float) -> void:
	var earth_distance := rocket.global_position.distance_to(planet.global_position)
	var asteroid_distance := rocket.global_position.distance_to(asteroid.global_position)
	if _has_prev_distances and delta > 0.0:
		var earth_speed := absf(earth_distance - _prev_earth_distance) / delta
		earth_vel_label.text = "REL. EARTH: %4d px/s" % roundi(earth_speed)
		var asteroid_speed := absf(asteroid_distance - _prev_asteroid_distance) / delta
		asteroid_vel_label.text = "REL. ASTEROID: %4d px/s" % roundi(asteroid_speed)
	_prev_earth_distance = earth_distance
	_prev_asteroid_distance = asteroid_distance
	_has_prev_distances = true

func _update_asteroid_label() -> void:
	var remaining: float = asteroid.time_remaining()
	var minutes := int(remaining) / 60
	var seconds := int(remaining) % 60
	if asteroid.impacted:
		asteroid_label.text = "IMPACT!"
	else:
		asteroid_label.text = "IMPACT: %02d:%02d" % [minutes, seconds]

func _compute_explosion_radius() -> float:
	var warhead_power := 0.0
	for warhead in rocket.get_node("Warheads").get_children():
		warhead_power += warhead.explosive_power
	var total_fuel := 0.0
	for tank in rocket.get_node("FuelTanks").get_children():
		total_fuel += tank.fuel
	return EXPLOSION_BASE_RADIUS + warhead_power * EXPLOSION_WARHEAD_RADIUS + total_fuel * EXPLOSION_FUEL_RADIUS

func _on_asteroid_hit(world_point: Vector2) -> void:
	if impact_handled:
		return
	impact_handled = true

	var radius := _compute_explosion_radius()
	var local_point: Vector2 = asteroid.to_local(world_point)
	asteroid.remove_sphere(local_point, radius)

	var direction := (world_point - asteroid.global_position).normalized()
	explosion_follow_body = asteroid
	explosion_follow_local = local_point
	_trigger_explosion(world_point, radius, direction)

func _on_planet_hit(world_point: Vector2, relative_speed: float) -> void:
	if impact_handled:
		return
	impact_handled = true

	var radius := _compute_explosion_radius() * PLANET_IMPACT_RADIUS_FACTOR
	var direction := (world_point - planet.global_position).normalized()
	explosion_follow_body = planet
	explosion_follow_local = planet.to_local(world_point)
	_trigger_explosion(world_point, radius, direction)

func _play_explosion_effect(world_point: Vector2, radius: float, direction := Vector2.UP) -> void:
	var intensity_t := clampf(radius / EARTH_IMPACT_RADIUS, 0.0, 1.0)
	var stage_duration := lerpf(EXPLOSION_STAGE_DURATION_MIN, EXPLOSION_STAGE_DURATION_MAX, intensity_t)

	var blast_size := Vector2.ONE * (radius * EXPLOSION_BLAST_SIZE_FACTOR)
	explosion_blast.size = blast_size
	explosion_blast.global_position = world_point - blast_size * 0.5
	explosion_blast.material.set_shader_parameter("rect_world_size", blast_size)
	explosion_blast_duration = stage_duration * 2.0
	explosion_blast_elapsed = 0.0

	explosion_audio.volume_db = 0.0
	explosion_audio.play()
	var fade_tween := create_tween()
	fade_tween.tween_interval(stage_duration)
	fade_tween.tween_property(explosion_audio, "volume_db", -80.0, stage_duration)
	fade_tween.tween_callback(explosion_audio.stop)

func _trigger_explosion(world_point: Vector2, radius: float, direction := Vector2.UP) -> void:
	_play_explosion_effect(world_point, radius, direction)

	rocket.visible = false
	rocket.stop_flight()

	focus_rocket_button.disabled = true

	if explosion_follow_body != null:
		camera.hold_at(explosion_follow_body, explosion_follow_local)

	await get_tree().create_timer(RESET_DELAY).timeout
	if not game_over_triggered:
		build_next_button.show()

func _on_build_next_pressed() -> void:
	build_next_button.hide()
	_reset_rocket()

func _check_earth_impact() -> void:
	if earth_impact_triggered or not asteroid.impacted:
		return
	earth_impact_triggered = true
	var direction := (asteroid.global_position - planet.global_position).normalized()
	explosion_follow_body = asteroid
	explosion_follow_local = Vector2.ZERO
	_play_explosion_effect(asteroid.global_position, EARTH_IMPACT_RADIUS, direction)

func _check_game_over() -> void:
	if game_over_triggered:
		return
	if asteroid.destroyed:
		game_over_triggered = true
		build_next_button.hide()
		get_tree().create_timer(END_SCREEN_DELAY).timeout.connect(func() -> void:
			get_tree().change_scene_to_file("res://menus/win.tscn"))
	elif asteroid.impacted:
		game_over_triggered = true
		build_next_button.hide()
		get_tree().create_timer(END_SCREEN_DELAY).timeout.connect(func() -> void:
			get_tree().change_scene_to_file("res://menus/lose.tscn"))

func _check_fuel_exhausted() -> void:
	if fuel_exhausted_triggered or not launched or impact_handled:
		return
	var thrusters := rocket.get_node("Thrusters").get_children()
	if thrusters.is_empty():
		return
	for thruster in thrusters:
		if thruster.has_fuel():
			return
	fuel_exhausted_triggered = true
	build_next_button.show()

func _check_entered_space() -> void:
	if entered_space_triggered or not launched:
		return
	if rocket.atmosphere_density > 0.0:
		return
	entered_space_triggered = true
	MusicPlayer.play_track(MusicPlayer.IT_IS_LOST)

func _reset_rocket() -> void:
	MusicPlayer.play_track(MusicPlayer.BABYLON)
	launched = false
	_liftoff_label_id += 1
	attempt_number += 1
	rocket.reset_for_relaunch()
	_seat_rocket_in_build_anchor()
	impact_handled = false
	fuel_exhausted_triggered = false
	entered_space_triggered = false
	_has_prev_distances = false
	_refill_tray()
	countdown = BUILD_TIME
	countdown_label.text = "T-%02d" % ceili(countdown)
	countdown_back.visible = true
	tray_group.visible = true
	_set_flight_ui_visible(false)
	launch_button.show()
	launch_arm.visible = false
	launch_arm.get_node("CollisionShape2D").disabled = true
	focus_earth_button.disabled = true
	focus_asteroid_button.disabled = true
	focus_rocket_button.disabled = false
	_set_focus(map_node.Focus.ROCKET)

func _update_warnings(delta: float) -> void:
	var warnings := PackedStringArray()
	var blocked := false
	var no_fuel := false
	for thruster in rocket.get_node("Thrusters").get_children():
		var thruster_no_fuel: bool = not thruster.has_fuel()
		if not thruster.exhaust_clear:
			blocked = true
		if thruster_no_fuel:
			no_fuel = true
		thruster.modulate = Color.WHITE if thruster.exhaust_clear and not thruster_no_fuel \
				else Color(1.0, 0.4, 0.4)
	if blocked:
		warnings.append("Rocket in the way of thruster!")
	if no_fuel:
		warnings.append("Thruster has no fuel!")
	for unit in rocket.get_node("ControlUnits").get_children():
		if not (unit.exhaust_left_clear and unit.exhaust_right_clear):
			warnings.append("Rocket in the way of control unit!")
			break
	var text := "\n".join(warnings)
	if text.is_empty():
		_warning_text = ""
		_warning_timer = 0.0
		warning_label.text = ""
	elif text != _warning_text:
		_warning_text = text
		_warning_timer = 0.0
		warning_label.text = text
	else:
		_warning_timer += delta
		warning_label.text = "" if _warning_timer >= WARNING_DISPLAY_TIME else text

func _physics_process(delta: float) -> void:
	if not close_asteroid_test:
		planet.rotation = wrapf(planet.rotation + PLANET_SPIN * delta, 0.0, TAU)
	if launched:
		_update_relative_velocities(delta)

func _update_test_asteroid_position() -> void:
	var direction := launchpad.position.rotated(planet.rotation).normalized()
	var point := planet.position + direction * (PLANET_RADIUS + ASTEROID_RADIUS + 500.0)
	var curve := asteroid_path.curve
	curve.set_point_position(0, point)
	curve.set_point_position(1, point + Vector2(0.01, 0.0))

func position_launch_rig() -> void:
	if rocket.grid.is_empty():
		return
	var cells: Array = rocket.grid.keys()
	var min_x: int = cells[0].x
	var min_y: int = cells[0].y
	var max_y: int = cells[0].y
	for cell: Vector2i in cells:
		min_x = mini(min_x, cell.x)
		min_y = mini(min_y, cell.y)
		max_y = maxi(max_y, cell.y)
	var rocket_in_pad: Transform2D = launchpad.global_transform.affine_inverse() * rocket.global_transform
	var rocket_origin := rocket_in_pad.origin
	var left_edge := rocket_origin.x + min_x * RocketPart.CELL_SIZE - RocketPart.CELL_SIZE * 0.5
	var arm_pos := Vector2(left_edge - 32.0 - 8.0, -8.0 - 96.0)
	launch_arm.position = arm_pos
	var rocket_mid_y := rocket_origin.y + (min_y + max_y) * 0.5 * RocketPart.CELL_SIZE
	launch_rig.position = Vector2(48.0, rocket_mid_y - arm_pos.y)

func _on_stabilize_toggled(enabled: bool) -> void:
	rocket.stabilize_enabled = enabled

func _launch() -> void:
	MusicPlayer.stop_track()
	countdown_label.text = "LIFTOFF!"
	_liftoff_label_id += 1
	var label_id := _liftoff_label_id
	get_tree().create_timer(LIFTOFF_LABEL_DURATION).timeout.connect(func() -> void:
		if label_id == _liftoff_label_id:
			countdown_back.visible = false)
	launch_button.hide()
	_cancel_drag()
	if not lift_group.is_empty():
		lift_valid = false
		_drop_lift()
	seat_rocket_on_pad()
	rocket.reset_physics_interpolation()
	launched = true
	tray_group.visible = false
	_set_flight_ui_visible(true)
	focus_earth_button.disabled = false
	focus_asteroid_button.disabled = false
	position_launch_rig()
	launch_arm.visible = true
	launch_arm.get_node("CollisionShape2D").disabled = false
	var r := rocket.global_position - planet.global_position
	var spin := 0.0 if close_asteroid_test else PLANET_SPIN
	rocket.launch(spin * Vector2(-r.y, r.x), planet, spin)

func _start_drag(part_type: Dictionary, button: Button) -> void:
	if launched or ghost != null:
		return
	drag_part_type = part_type
	drag_button = button
	button.disabled = true
	button.hide()
	ghost = part_type.scene.instantiate()
	ghost_layer.add_child(ghost)
	_update_ghost()

func _update_ghost() -> void:
	var mouse := get_global_mouse_position()
	var hovered := Vector2i((rocket.to_local(mouse) / RocketPart.CELL_SIZE).floor())
	ghost_valid = false
	for x in ghost.grid_size.x:
		for y in ghost.grid_size.y:
			var candidate: Vector2i = hovered - Vector2i(x, y)
			if rocket.can_place_part(ghost, candidate):
				ghost_cell = candidate
				ghost_valid = true
				break
		if ghost_valid:
			break
	if ghost_valid:
		var local_px := (Vector2(ghost_cell) + (Vector2(ghost.grid_size) - Vector2.ONE) * 0.5) * RocketPart.CELL_SIZE
		ghost.global_position = rocket.to_global(local_px)
		ghost.rotation = rocket.rotation
		ghost.modulate = Color(0.5, 1.0, 0.5, 0.8)
	else:
		ghost.global_position = mouse
		ghost.rotation = 0.0
		ghost.modulate = Color(1.0, 0.4, 0.4, 0.6)

func _set_hovered_part(part: RocketPart) -> void:
	if hovered_part == part:
		return
	if is_instance_valid(hovered_part):
		hovered_part.self_modulate = Color.WHITE
	hovered_part = part
	if is_instance_valid(hovered_part):
		hovered_part.self_modulate = Color(1.25, 1.25, 0.8)

func _update_hover() -> void:
	if launched or map_shown or ghost != null or not lift_group.is_empty():
		_set_hovered_part(null)
		return
	_set_hovered_part(rocket.part_at_point(get_global_mouse_position()))

func _set_map_shown(shown: bool) -> void:
	if map_shown == shown:
		return
	map_shown = shown
	map_button.button_pressed = shown
	if map_tween:
		map_tween.kill()
	map_tween = create_tween()
	if shown:
		map_layer.visible = true
		map_tween.tween_property(map_node, "modulate:a", 1.0, MAP_FADE_TIME)
	else:
		map_tween.tween_property(map_node, "modulate:a", 0.0, MAP_FADE_TIME)
		map_tween.tween_callback(func() -> void: map_layer.visible = false)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_map"):
		_set_map_shown(not map_shown)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN and map_shown:
			map_node.zoom_out()
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN \
				and camera.target_zoom <= camera.MIN_ZOOM:
			_set_map_shown(true)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and map_shown:
			if not map_node.zoom_in():
				_set_map_shown(false)
			get_viewport().set_input_as_handled()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if not launched and not map_shown and ghost == null and lift_group.is_empty():
				_try_begin_lift()
		elif ghost != null:
			_drop_ghost()
		elif not lift_group.is_empty():
			_drop_lift()

func _drop_ghost() -> void:
	if ghost_valid and not launched:
		var part: RocketPart = drag_part_type.scene.instantiate()
		rocket.get_node(drag_part_type.container).add_child(part)
		part.spawn(ghost_cell)
		_refresh_rocket()
		drag_button.queue_free()
		ghost.queue_free()
		ghost = null
		drag_button = null
	else:
		_cancel_drag()

func _refresh_rocket() -> void:
	rocket.rebuild_fuel_pockets()
	rocket.update_camera_center()
	rocket.update_center_of_mass()
	rocket.update_part_states()

func seat_rocket_on_pad() -> void:
	if rocket.grid.is_empty():
		return
	var cells: Array = rocket.grid.keys()
	var max_y: int = cells[0].y
	for cell: Vector2i in cells:
		max_y = maxi(max_y, cell.y)
	var bottom_edge := max_y * RocketPart.CELL_SIZE + RocketPart.CELL_SIZE * 0.5
	rocket.global_transform = launchpad.global_transform \
			* Transform2D(0.0, Vector2(0.0, -8.0 - bottom_edge))

func _seat_rocket_in_build_anchor() -> void:
	rocket.position = Vector2.ZERO
	rocket.rotation = 0.0
	rocket.reset_physics_interpolation()

func _try_begin_lift() -> void:
	var part: RocketPart = rocket.part_at_point(get_global_mouse_position())
	if part == null:
		return
	_set_hovered_part(null)
	var group: Array = [part]
	var components: Array = rocket.connected_components(part)
	if components.size() > 1:
		var largest: Array = components[0]
		for component: Array in components:
			if component.size() > largest.size():
				largest = component
		for component: Array in components:
			if component != largest:
				group.append_array(component)
	lift_group = group
	lift_offsets.clear()
	lift_origins.clear()
	lift_containers.clear()
	lift_node = Node2D.new()
	ghost_layer.add_child(lift_node)
	var anchor_origin: Vector2i = part.grid_position
	for p: RocketPart in group:
		lift_origins.append(p.grid_position)
		lift_offsets.append(p.grid_position - anchor_origin)
		lift_containers.append(p.get_parent())
	for i in group.size():
		var p: RocketPart = group[i]
		var off: Vector2i = lift_offsets[i]
		p.reparent(lift_node)
		p.rotation = 0.0
		p.position = (Vector2(off) + (Vector2(p.grid_size) - Vector2.ONE) * 0.5) * RocketPart.CELL_SIZE
	_refresh_rocket()
	_update_lift()

func _update_lift() -> void:
	var mouse := get_global_mouse_position()
	var anchor: RocketPart = lift_group[0]
	var hovered := Vector2i((rocket.to_local(mouse) / RocketPart.CELL_SIZE).floor())
	lift_valid = false
	for x in anchor.grid_size.x:
		for y in anchor.grid_size.y:
			var candidate := hovered - Vector2i(x, y)
			var targets: Array = []
			for off in lift_offsets:
				targets.append(candidate + off)
			if rocket.can_place_group(lift_group, targets):
				lift_cell = candidate
				lift_valid = true
				break
		if lift_valid:
			break
	if lift_valid:
		lift_node.global_transform = rocket.global_transform.translated_local(
				Vector2(lift_cell) * RocketPart.CELL_SIZE)
		lift_node.modulate = Color(0.5, 1.0, 0.5, 0.85)
	else:
		lift_node.rotation = rocket.rotation
		var anchor_center := (Vector2(anchor.grid_size) - Vector2.ONE) * 0.5 * RocketPart.CELL_SIZE
		lift_node.global_position = mouse - anchor_center.rotated(rocket.rotation)
		lift_node.modulate = Color(1.0, 0.45, 0.4, 0.7)

func _drop_lift() -> void:
	var keep := lift_valid and not launched
	for i in lift_group.size():
		var p: RocketPart = lift_group[i]
		var origin: Vector2i = lift_origins[i]
		var off: Vector2i = lift_offsets[i]
		p.reparent(lift_containers[i])
		p.rotation = 0.0
		p.spawn(lift_cell + off if keep else origin)
	lift_group = []
	lift_node.queue_free()
	lift_node = null
	lift_valid = false
	_refresh_rocket()

func _cancel_drag() -> void:
	if ghost == null:
		return
	drag_button.disabled = false
	drag_button.show()
	drag_button = null
	ghost.queue_free()
	ghost = null
