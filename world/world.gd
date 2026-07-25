extends Node2D

const PART_TYPES := [
	{"scene": preload("res://ship/Thruster.tscn"), "texture": preload("res://assets/thruster.png"), "container": "Thrusters"},
	{"scene": preload("res://ship/fuel_tank.tscn"), "texture": preload("res://assets/fuel_tank.png"), "container": "FuelTanks"},
	{"scene": preload("res://ship/warhead.tscn"), "texture": preload("res://assets/warhead.png"), "container": "Warheads"},
	{"scene": preload("res://ship/control_unit.tscn"), "texture": preload("res://assets/control_unit.png"), "container": "ControlUnits"},
	{"scene": preload("res://ship/nose.tscn"), "texture": preload("res://assets/nose.png"), "container": "Noses"},
]

const BUILD_TIME := 30.0
const TRAY_PART_COUNT := 3

@onready var rocket: RigidBody2D = $Rocket
@onready var countdown_label: Label = $UI/Countdown
@onready var tray: HBoxContainer = $UI/Tray
@onready var throttle_bar: ProgressBar = $UI/ThrottleBar
@onready var throttle_label: Label = $UI/ThrottleLabel
@onready var sky_material: ShaderMaterial = $Background/Sky.material
@onready var launch_button: Button = $UI/LaunchButton
@onready var stabilize_button: Button = $UI/StabilizeButton
@onready var warning_label: Label = $UI/Warning
@onready var camera: Camera2D = $Rocket/Camera2D
@onready var launchpad: StaticBody2D = $Planet/LaunchPad
@onready var launch_arm: StaticBody2D = $Planet/LaunchPad/Arm
@onready var launch_rig: Sprite2D = $Planet/LaunchPad/Arm/Rig
@onready var planet: StaticBody2D = $Planet
@onready var map_layer: CanvasLayer = $MapLayer
@onready var map_node: Node2D = $MapLayer/Map
@onready var asteroid_path: Path2D = $AsteroidPath
@onready var asteroid: PathFollow2D = $AsteroidPath/Asteroid
@onready var asteroid_label: Label = $UI/AsteroidLabel
@onready var earth_vel_label: Label = $UI/EarthVelLabel
@onready var asteroid_vel_label: Label = $UI/AsteroidVelLabel
@onready var focus_rocket_button: Button = $UI/FocusButtons/RocketButton
@onready var focus_earth_button: Button = $UI/FocusButtons/EarthButton
@onready var focus_asteroid_button: Button = $UI/FocusButtons/AsteroidButton
@onready var warp_buttons: Array[Button] = [
	$UI/TimeWarpButtons/Warp1xButton,
	$UI/TimeWarpButtons/Warp2xButton,
	$UI/TimeWarpButtons/Warp4xButton,
	$UI/TimeWarpButtons/Warp8xButton,
]

const WARP_LEVELS := [1.0, 2.0, 4.0, 8.0]

var time_warp_target := 1.0

const MAP_FADE_TIME := 0.25

var map_shown := false
var map_tween: Tween

const PLANET_SPIN := 0.02
const PLANET_RADIUS := 80000.0
const ASTEROID_RADIUS := PLANET_RADIUS / 40.0

var pad_transform := Transform2D()

var countdown := BUILD_TIME
var launched := false

var drag_part_type: Dictionary = {}
var drag_button: TextureButton = null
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
	launchpad.position = Vector2(-80.0, -PLANET_RADIUS)
	sky_material.set_shader_parameter("space_altitude", rocket.ATMOSPHERE_HEIGHT)

func _build_asteroid_path() -> void:
	const STEPS := 9
	var impact_angle := Vector2(1.0, -0.3).angle()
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
	asteroid.get_node("Body/CollisionShape2D").shape.radius = ASTEROID_RADIUS

func _ready() -> void:
	_apply_planet_size()
	_build_asteroid_path()
	rocket.freeze = true
	launch_button.pressed.connect(_launch)
	stabilize_button.toggled.connect(_on_stabilize_toggled)
	launch_arm.visible = false
	launch_arm.get_node("CollisionShape2D").disabled = true
	seat_rocket_on_pad()
	map_node.modulate.a = 0.0
	focus_rocket_button.pressed.connect(func() -> void: _set_focus(map_node.Focus.ROCKET))
	focus_earth_button.pressed.connect(func() -> void: _set_focus(map_node.Focus.EARTH))
	focus_asteroid_button.pressed.connect(func() -> void: _set_focus(map_node.Focus.ASTEROID))
	for i in warp_buttons.size():
		warp_buttons[i].pressed.connect(_on_warp_button_pressed.bind(i))
	for i in TRAY_PART_COUNT:
		_add_tray_button(PART_TYPES.pick_random())
	_set_focus(map_node.Focus.ROCKET)
	focus_earth_button.disabled = true
	focus_asteroid_button.disabled = true

func _on_warp_button_pressed(index: int) -> void:
	time_warp_target = WARP_LEVELS[index]

func _set_focus(focus: int) -> void:
	if not launched and focus != map_node.Focus.ROCKET:
		focus_rocket_button.button_pressed = true
		return
	map_node.set_focus(focus)
	camera.track_rocket_tilt = focus == map_node.Focus.ROCKET
	var target: Node2D = rocket
	var focus_offset := Vector2.ZERO
	match focus:
		map_node.Focus.EARTH:
			target = planet
			focus_offset = launchpad.position
		map_node.Focus.ASTEROID:
			target = asteroid
			focus_offset = Vector2.ZERO
	if camera.get_parent() != target:
		camera.reparent(target, false)
	if target == rocket:
		rocket.update_camera_center()
	else:
		camera.position = focus_offset

func _exit_tree() -> void:
	Engine.time_scale = 1.0

func _add_tray_button(part_type: Dictionary) -> void:
	var button := TextureButton.new()
	button.texture_normal = part_type.texture
	button.ignore_texture_size = true
	button.custom_minimum_size = Vector2(64, 64)
	button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	button.button_down.connect(_start_drag.bind(part_type, button))
	tray.add_child(button)

func _process(delta: float) -> void:
	if not launched:
		countdown -= delta
		if countdown <= 0.0:
			_launch()
		else:
			countdown_label.text = "T-%02d" % ceili(countdown)
	if ghost != null:
		_update_ghost()
	if not lift_group.is_empty():
		_update_lift()
	_update_hover()
	throttle_bar.value = rocket.throttle
	throttle_label.text = "%d%%" % roundi(rocket.throttle)
	var altitude := camera.global_position.distance_to(planet.global_position) - PLANET_RADIUS
	sky_material.set_shader_parameter("altitude", maxf(altitude, 0.0))
	var to_planet := planet.global_position - camera.global_position
	var away_from_planet := -to_planet.normalized().rotated(-camera.global_rotation)
	sky_material.set_shader_parameter("away_from_planet", away_from_planet)
	_update_warnings()
	_update_asteroid_label()
	Engine.time_scale = time_warp_target

func _update_relative_velocities(delta: float) -> void:
	var earth_distance := rocket.global_position.distance_to(planet.global_position)
	var asteroid_distance := rocket.global_position.distance_to(asteroid.global_position)
	if _has_prev_distances and delta > 0.0:
		var earth_speed := absf(earth_distance - _prev_earth_distance) / delta
		earth_vel_label.text = "REL. EARTH: %d px/s" % roundi(earth_speed)
		var asteroid_speed := absf(asteroid_distance - _prev_asteroid_distance) / delta
		asteroid_vel_label.text = "REL. ASTEROID: %d px/s" % roundi(asteroid_speed)
	_prev_earth_distance = earth_distance
	_prev_asteroid_distance = asteroid_distance
	_has_prev_distances = true

func _update_asteroid_label() -> void:
	var remaining: float = asteroid.time_remaining()
	var minutes := int(remaining) / 60
	var seconds := int(remaining) % 60
	if asteroid.impacted:
		asteroid_label.text = "ASTEROID IMPACT!"
	else:
		asteroid_label.text = "ASTEROID IMPACT: %d:%02d" % [minutes, seconds]

func _update_warnings() -> void:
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
	warning_label.text = "\n".join(warnings)

func _physics_process(delta: float) -> void:
	planet.rotation = wrapf(planet.rotation + PLANET_SPIN * delta, 0.0, TAU)
	if not launched:
		rocket.global_transform = planet.global_transform * pad_transform
	_update_relative_velocities(delta)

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
	stabilize_button.text = "STABILIZE: ON" if enabled else "STABILIZE: OFF"

func _launch() -> void:
	countdown_label.text = "LIFTOFF"
	launch_button.hide()
	_cancel_drag()
	if not lift_group.is_empty():
		lift_valid = false
		_drop_lift()
	seat_rocket_on_pad()
	launched = true
	focus_earth_button.disabled = false
	focus_asteroid_button.disabled = false
	position_launch_rig()
	launch_arm.visible = true
	launch_arm.get_node("CollisionShape2D").disabled = false
	var r := rocket.global_position - planet.global_position
	rocket.launch(PLANET_SPIN * Vector2(-r.y, r.x), planet, PLANET_SPIN)

func _start_drag(part_type: Dictionary, button: TextureButton) -> void:
	if launched or ghost != null:
		return
	drag_part_type = part_type
	drag_button = button
	button.disabled = true
	ghost = part_type.scene.instantiate()
	add_child(ghost)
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
			map_node.zoom_in()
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
	if launched or rocket.grid.is_empty():
		return
	var cells: Array = rocket.grid.keys()
	var max_y: int = cells[0].y
	for cell: Vector2i in cells:
		max_y = maxi(max_y, cell.y)
	var bottom_edge := max_y * RocketPart.CELL_SIZE + RocketPart.CELL_SIZE * 0.5
	rocket.global_transform = launchpad.global_transform \
			* Transform2D(0.0, Vector2(0.0, -8.0 - bottom_edge))
	pad_transform = planet.global_transform.affine_inverse() * rocket.global_transform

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
	add_child(lift_node)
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
	drag_button = null
	ghost.queue_free()
	ghost = null
