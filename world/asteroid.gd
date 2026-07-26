extends PathFollow2D

const IMPACT_TIME := 900.0
const CIRCLE_SEGMENTS := 24
const HOLE_SEGMENTS := 16
const MIN_POLYGON_AREA := 200.0
const MIN_AREA_RATIO := 0.1
const MASK_SIZE := 256

var elapsed := 0.0
var impacted := false
var velocity := Vector2.ZERO
var destroyed := false

var _prev_position := Vector2.ZERO
var _has_prev := false

@onready var body: StaticBody2D = $Body
@onready var display: ColorRect = $Body/Display

var shape_polygons: Array[PackedVector2Array] = []
var original_area := 0.0

var _mask_viewport: SubViewport
var _mask_container: Node2D
var _mask_radius := 1.0

func _ready() -> void:
	_setup_damage_mask()
	var initial_collision: CollisionShape2D = body.get_node("CollisionShape2D")
	var initial_radius: float = (initial_collision.shape as CircleShape2D).radius
	initial_collision.free()
	set_base_radius(initial_radius)

func _setup_damage_mask() -> void:
	_mask_viewport = SubViewport.new()
	_mask_viewport.size = Vector2i(MASK_SIZE, MASK_SIZE)
	_mask_viewport.transparent_bg = true
	_mask_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_mask_viewport)
	_mask_container = Node2D.new()
	_mask_viewport.add_child(_mask_container)
	display.material.set_shader_parameter("damage_mask", _mask_viewport.get_texture())

func set_base_radius(radius: float) -> void:
	shape_polygons = [_circle_polygon(Vector2.ZERO, radius, CIRCLE_SEGMENTS)]
	original_area = absf(_polygon_area(shape_polygons[0]))
	_mask_radius = radius
	_rebuild_collision()

func _physics_process(delta: float) -> void:
	if not impacted:
		elapsed = minf(elapsed + delta, IMPACT_TIME)
		progress_ratio = elapsed / IMPACT_TIME
		if elapsed >= IMPACT_TIME:
			impacted = true
	if _has_prev and delta > 0.0:
		velocity = (global_position - _prev_position) / delta
	_prev_position = global_position
	_has_prev = true

func time_remaining() -> float:
	return maxf(IMPACT_TIME - elapsed, 0.0)

func remove_sphere(local_position: Vector2, radius: float) -> void:
	if destroyed:
		return
	var hole := _circle_polygon(local_position, radius, HOLE_SEGMENTS)
	var remaining: Array[PackedVector2Array] = []
	for polygon in shape_polygons:
		for piece in Geometry2D.clip_polygons(polygon, hole):
			if absf(_polygon_area(piece)) >= MIN_POLYGON_AREA:
				remaining.append(piece)
	shape_polygons = remaining
	if original_area > 0.0 and total_area() < original_area * MIN_AREA_RATIO:
		_destroy()
	else:
		_rebuild_collision()

func total_area() -> float:
	var total := 0.0
	for polygon in shape_polygons:
		total += absf(_polygon_area(polygon))
	return total

func _destroy() -> void:
	destroyed = true
	shape_polygons = []
	_rebuild_collision()
	display.visible = false

func _rebuild_collision() -> void:
	for child in body.get_children():
		if child is CollisionPolygon2D:
			child.free()
	for polygon in shape_polygons:
		var collision := CollisionPolygon2D.new()
		collision.polygon = polygon
		body.add_child(collision)
	_rebuild_mask()

func _rebuild_mask() -> void:
	if _mask_container == null:
		return
	for child in _mask_container.get_children():
		child.free()
	if _mask_radius <= 0.0:
		return
	var scale_factor := MASK_SIZE / (2.0 * _mask_radius)
	_mask_container.position = Vector2.ONE * (MASK_SIZE * 0.5)
	_mask_container.scale = Vector2.ONE * scale_factor
	for polygon in shape_polygons:
		var poly_node := Polygon2D.new()
		poly_node.polygon = polygon
		poly_node.color = Color.WHITE
		_mask_container.add_child(poly_node)

static func _circle_polygon(center: Vector2, radius: float, segments: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in segments:
		var angle := TAU * float(i) / float(segments)
		points.append(center + Vector2(cos(angle), sin(angle)) * radius)
	return points

static func _polygon_area(points: PackedVector2Array) -> float:
	var area := 0.0
	for i in points.size():
		var a := points[i]
		var b := points[(i + 1) % points.size()]
		area += a.x * b.y - b.x * a.y
	return area * 0.5
