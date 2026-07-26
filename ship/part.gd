class_name RocketPart
extends Sprite2D

const THRUST_POWER := 1600.0
const CELL_SIZE := 16.0

var rocket: RigidBody2D = null

@export var mass := 1.0
@export var grid_size := Vector2i.ONE

var collision_nodes: Array[Node2D] = []
var grid_position := Vector2i.ZERO
var placed := false
var thrust := 1.0
var attachment_directions := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]

func can_attach_towards(dir: Vector2i, local_cell: Vector2i = Vector2i.ZERO) -> bool:
	return attachment_directions.has(dir)

func spawn(cell: Vector2i) -> void:
	rocket = get_parent().get_parent()
	grid_position = cell
	position = (Vector2(cell) + (Vector2(grid_size) - Vector2.ONE) * 0.5) * CELL_SIZE
	_create_hitbox()
	rocket.mass += mass
	rocket.register_part(self)
	placed = true

func _create_hitbox() -> void:
	if texture == null:
		var collision := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(grid_size) * CELL_SIZE
		collision.shape = shape
		_attach_collision_node(collision)
		return
	var bitmap := BitMap.new()
	bitmap.create_from_image_alpha(texture.get_image())
	var tex_size := Vector2(bitmap.get_size())
	for poly in bitmap.opaque_to_polygons(Rect2i(Vector2i.ZERO, bitmap.get_size()), 1.0):
		var collision := CollisionPolygon2D.new()
		var points := PackedVector2Array()
		for p in poly:
			points.append((p - tex_size * 0.5) * scale)
		collision.polygon = points
		_attach_collision_node(collision)

func _attach_collision_node(collision: Node2D) -> void:
	collision.position = rocket.to_local(global_position)
	rocket.add_child.call_deferred(collision)
	collision_nodes.append(collision)

func occupied_cells() -> Array[Vector2i]:
	return cells_at(grid_position)

func cells_at(cell: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for x in grid_size.x:
		for y in grid_size.y:
			cells.append(cell + Vector2i(x, y))
	return cells

func _exit_tree() -> void:
	if not placed:
		return
	placed = false
	for collision in collision_nodes:
		if is_instance_valid(collision):
			collision.queue_free()
	collision_nodes.clear()
	if is_instance_valid(rocket):
		rocket.mass -= mass
		rocket.unregister_part(self)
