extends Node2D

const PLANET_MAP_DIAMETER := 100.0
const ZOOM_STEP := 1.25
const MIN_ZOOM := 0.25
const MAX_ZOOM := 4.0
const PATH_POINT_STRIDE := 4
const ASTEROID_TRAIL_STEPS := 40
const HOVER_THRESHOLD := 14.0
const PATH_WIDTH := 2.0
const PATH_WIDTH_HOVER := 4.5
const PATH_COLOR := Color(1.0, 1.0, 1.0, 0.5)
const PATH_COLOR_HOVER := Color(1.0, 1.0, 0.6, 0.9)

enum Focus { ROCKET, EARTH, ASTEROID }

var map_zoom := 1.0
var focus := Focus.ROCKET

@onready var world_node: Node2D = $"../.."
@onready var map_scale: float = PLANET_MAP_DIAMETER / (2.0 * world_node.PLANET_RADIUS)
@onready var rocket: RigidBody2D = $"../../Rocket"
@onready var planet: Node2D = $"../../Planet"
@onready var launchpad: StaticBody2D = $"../../Planet/LaunchPad"
@onready var trajectory: Node2D = $"../../Trajectory"
@onready var asteroid_path: Path2D = $"../../AsteroidPath"
@onready var asteroid: PathFollow2D = $"../../AsteroidPath/Asteroid"
@onready var earth_icon: Sprite2D = $EarthIcon
@onready var rocket_icon: Sprite2D = $RocketIcon
@onready var asteroid_icon: Sprite2D = $AsteroidIcon
@onready var path: Line2D = $Path
@onready var asteroid_trail: Line2D = $AsteroidTrail
@onready var ghost_asteroid: Sprite2D = $GhostAsteroid
@onready var hover_point: Sprite2D = $HoverPoint

func _ready() -> void:
	_make_dashed(path, PATH_COLOR)
	_make_dashed(asteroid_trail, Color(1.0, 0.6, 0.3, 0.4))
	var dot_img := Image.create(6, 6, false, Image.FORMAT_RGBA8)
	dot_img.fill(Color(1.0, 1.0, 1.0, 0.0))
	for x in 6:
		for y in 6:
			if Vector2(x, y).distance_to(Vector2(2.5, 2.5)) <= 2.5:
				dot_img.set_pixel(x, y, Color(1.0, 1.0, 0.6, 1.0))
	hover_point.texture = ImageTexture.create_from_image(dot_img)

func _make_dashed(line: Line2D, color: Color) -> void:
	var img := Image.create(12, 2, false, Image.FORMAT_RGBA8)
	img.fill(Color(1.0, 1.0, 1.0, 0.0))
	img.fill_rect(Rect2i(0, 0, 4, 2), Color.WHITE)
	line.texture = ImageTexture.create_from_image(img)
	line.texture_mode = Line2D.LINE_TEXTURE_TILE
	line.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	line.width = PATH_WIDTH
	line.default_color = color

func set_focus(f: Focus) -> void:
	focus = f

func zoom_out() -> void:
	map_zoom = maxf(map_zoom / ZOOM_STEP, MIN_ZOOM)

func zoom_in() -> bool:
	if map_zoom >= MAX_ZOOM:
		return false
	map_zoom = minf(map_zoom * ZOOM_STEP, MAX_ZOOM)
	return true

func _focus_position() -> Vector2:
	match focus:
		Focus.ROCKET:
			return rocket.global_position
		Focus.ASTEROID:
			return asteroid.global_position
		_:
			return launchpad.global_position

func _to_map(p: Vector2, center: Vector2) -> Vector2:
	return center + (p - _focus_position()) * map_scale * map_zoom

func _process(_delta: float) -> void:
	if not get_parent().visible:
		return
	var center := get_viewport_rect().size * 0.5
	earth_icon.position = _to_map(planet.global_position, center)
	earth_icon.scale = Vector2.ONE * (PLANET_MAP_DIAMETER * map_zoom / earth_icon.texture.get_width())
	rocket_icon.position = _to_map(rocket.global_position, center)
	rocket_icon.rotation = rocket.rotation
	rocket_icon.scale = Vector2.ONE * clampf(1.5 * map_zoom, 1.0, 4.0)
	asteroid_icon.position = _to_map(asteroid.global_position, center)
	asteroid_icon.scale = Vector2.ONE * clampf(1.5 * map_zoom, 1.0, 4.0)
	var pts := PackedVector2Array()
	for i in range(0, trajectory.points.size(), PATH_POINT_STRIDE):
		pts.append(_to_map(trajectory.points[i], center))
	path.points = pts
	_update_asteroid_trail(center)
	_update_path_hover(center)

func _update_path_hover(center: Vector2) -> void:
	var curve := asteroid_path.curve
	if trajectory.points.is_empty() or curve == null:
		ghost_asteroid.visible = false
		return
	var mouse := get_viewport().get_mouse_position()
	var best_dist := INF
	var best_time := 0.0
	var best_point := Vector2.ZERO
	for i in trajectory.points.size():
		var screen_p := _to_map(trajectory.points[i], center)
		var d := screen_p.distance_squared_to(mouse)
		if d < best_dist:
			best_dist = d
			best_time = trajectory.times[i]
			best_point = screen_p
	if sqrt(best_dist) > HOVER_THRESHOLD:
		ghost_asteroid.visible = false
		hover_point.visible = false
		path.width = PATH_WIDTH
		path.default_color = PATH_COLOR
		return
	var future_elapsed: float = clampf(asteroid.elapsed + best_time, 0.0, asteroid.IMPACT_TIME)
	var future_ratio: float = future_elapsed / asteroid.IMPACT_TIME
	var future_dist := future_ratio * curve.get_baked_length()
	var future_pos := asteroid_path.to_global(curve.sample_baked(future_dist))
	ghost_asteroid.position = _to_map(future_pos, center)
	ghost_asteroid.scale = Vector2.ONE * clampf(1.5 * map_zoom, 1.0, 4.0)
	ghost_asteroid.visible = true
	hover_point.position = best_point
	hover_point.visible = true
	path.width = PATH_WIDTH_HOVER
	path.default_color = PATH_COLOR_HOVER

func _update_asteroid_trail(center: Vector2) -> void:
	var curve := asteroid_path.curve
	if curve == null:
		return
	var total_len := curve.get_baked_length()
	var start_dist := asteroid.progress
	var pts := PackedVector2Array()
	for i in range(ASTEROID_TRAIL_STEPS + 1):
		var d := start_dist + (total_len - start_dist) * float(i) / float(ASTEROID_TRAIL_STEPS)
		var world_p := asteroid_path.to_global(curve.sample_baked(d))
		pts.append(_to_map(world_p, center))
	asteroid_trail.points = pts
