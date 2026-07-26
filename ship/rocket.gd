extends RigidBody2D

signal asteroid_hit(world_point: Vector2)
signal planet_hit(world_point: Vector2, relative_speed: float)

const THRUSTER_SCENE := preload("res://ship/Thruster.tscn")
const FUEL_TANK_SCENE := preload("res://ship/fuel_tank.tscn")
const WARHEAD_SCENE := preload("res://ship/warhead.tscn")
const CONTROL_UNIT_SCENE := preload("res://ship/control_unit.tscn")
const NOSE_SCENE := preload("res://ship/nose.tscn")

const THROTTLE_RATE := 30.0
const TARGET_ANGULAR_RATE := 1.0
const STABILIZE_DEADZONE := 0.02
const MAX_WIDTH := 8
const MAX_HEIGHT := 12
const GUIDED_ASCENT_HEIGHT := 150.0
const ATMOSPHERE_HEIGHT := 25000.0
const ENTRY_HEAT_MIN_SPEED := 75.0
const ENTRY_HEAT_MAX_SPEED := 800.0
const DRAG_COEFFICIENT := 2.0
const COLUMN_DRAG := 1.0
const NOSE_COLUMN_DRAG := 0.15

var aero_coefficient := 1.0
var explosive_power := 0.0
var thrust := 0.0
var throttle := 0.0
var rotation_input := 0.0
var launched := false
var guided := false
var planet: Node2D = null
var planet_center := Vector2.ZERO
var planet_spin := 0.0
var launch_distance := 0.0
var launch_ray_angle := 0.0
var grid := {}
var collision_owner := {}
var stabilize_enabled := true

var asteroid_target: StaticBody2D = null
var _hit_asteroid := false
var _hit_planet := false

var engine_intensity := 0.0
var rcs_intensity := 0.0
var drag_intensity := 0.0
var atmosphere_density := 1.0

func _build_entry_mask() -> void:
	if grid.is_empty():
		return
	var cells: Array = grid.keys()
	var min_c: Vector2i = cells[0]
	var max_c: Vector2i = cells[0]
	for c: Vector2i in cells:
		min_c = Vector2i(mini(min_c.x, c.x), mini(min_c.y, c.y))
		max_c = Vector2i(maxi(max_c.x, c.x), maxi(max_c.y, c.y))
	const PAD := 5
	var size := (max_c - min_c + Vector2i.ONE) * int(RocketPart.CELL_SIZE)
	var padded_size := size + Vector2i.ONE * PAD * 2
	var mask := Image.create(padded_size.x, padded_size.y, false, Image.FORMAT_RGBA8)
	var counted := {}
	for part: RocketPart in grid.values():
		if counted.has(part) or part.texture == null:
			continue
		counted[part] = true
		var img: Image = part.texture.get_image()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		var dst: Vector2i = (part.grid_position - min_c) * int(RocketPart.CELL_SIZE) + Vector2i.ONE * PAD
		mask.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), dst)
	var half := RocketPart.CELL_SIZE * 0.5
	var entry: ColorRect = $EntryHeat
	entry.offset_left = min_c.x * RocketPart.CELL_SIZE - half - PAD
	entry.offset_top = min_c.y * RocketPart.CELL_SIZE - half - PAD
	entry.offset_right = entry.offset_left + padded_size.x
	entry.offset_bottom = entry.offset_top + padded_size.y
	entry.material.set_shader_parameter("ship_mask", ImageTexture.create_from_image(mask))
	entry.material.set_shader_parameter("tex_size", Vector2(padded_size))
	entry.visible = true

func launch(initial_velocity := Vector2.ZERO, planet_node: Node2D = null, spin := 0.0) -> void:
	launched = true
	guided = true
	planet = planet_node
	planet_center = planet.global_position
	planet_spin = spin
	var r := global_position - planet_center
	launch_distance = r.length()
	launch_ray_angle = r.angle() - planet.rotation
	freeze = false
	linear_velocity = initial_velocity
	angular_velocity = spin
	_build_entry_mask()

func _ready():
	spawn_initial_ship()

func stop_flight() -> void:
	linear_velocity = Vector2.ZERO
	angular_velocity = 0.0
	throttle = 0.0
	rotation_input = 0.0
	launched = false
	guided = false
	freeze = true

func reset_for_relaunch() -> void:
	stop_flight()
	_hit_asteroid = false
	_hit_planet = false
	visible = true
	for tank in $FuelTanks.get_children():
		tank.fuel = tank.max_fuel
	$EntryHeat.visible = false

func calculate_stats() -> void:
	pass

func register_part(part: RocketPart) -> void:
	for cell in part.occupied_cells():
		grid[cell] = part
	for c in part.collision_nodes:
		collision_owner[c] = part

func unregister_part(part: RocketPart) -> void:
	for cell in part.occupied_cells():
		if grid.get(cell) == part:
			grid.erase(cell)
	for c in part.collision_nodes:
		collision_owner.erase(c)

func part_at_point(world_point: Vector2) -> RocketPart:
	var space := get_world_2d().direct_space_state
	var params := PhysicsPointQueryParameters2D.new()
	params.position = world_point
	params.collide_with_areas = false
	params.collide_with_bodies = true
	for result in space.intersect_point(params, 32):
		if result.collider != self:
			continue
		var owner_id: int = shape_find_owner(result.shape)
		var node := shape_owner_get_owner(owner_id)
		if collision_owner.has(node):
			return collision_owner[node]
	return null

const DIRECTIONS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]

func attached_neighbors(part: RocketPart) -> Array[RocketPart]:
	var result: Array[RocketPart] = []
	for cell in part.occupied_cells():
		var local_cell := cell - part.grid_position
		for dir in DIRECTIONS:
			var neighbor: RocketPart = grid.get(cell + dir)
			if neighbor == null or neighbor == part or result.has(neighbor):
				continue
			if part.can_attach_towards(dir, local_cell) and neighbor.can_attach_towards(-dir, cell + dir - neighbor.grid_position):
				result.append(neighbor)
	return result

func can_place_part(part: RocketPart, cell: Vector2i) -> bool:
	var new_cells := part.cells_at(cell)
	for c in new_cells:
		if grid.has(c):
			return false
	var min_c := new_cells[0]
	var max_c := new_cells[0]
	for c in new_cells:
		min_c = Vector2i(mini(min_c.x, c.x), mini(min_c.y, c.y))
		max_c = Vector2i(maxi(max_c.x, c.x), maxi(max_c.y, c.y))
	for c: Vector2i in grid.keys():
		min_c = Vector2i(mini(min_c.x, c.x), mini(min_c.y, c.y))
		max_c = Vector2i(maxi(max_c.x, c.x), maxi(max_c.y, c.y))
	if max_c.x - min_c.x + 1 > MAX_WIDTH or max_c.y - min_c.y + 1 > MAX_HEIGHT:
		return false
	if grid.is_empty():
		return true
	for c in part.cells_at(cell):
		var local_cell := c - cell
		for dir in DIRECTIONS:
			var neighbor: RocketPart = grid.get(c + dir)
			if neighbor != null and part.can_attach_towards(dir, local_cell) \
					and neighbor.can_attach_towards(-dir, c + dir - neighbor.grid_position):
				return true
	return false

func connected_components(excluding: RocketPart) -> Array:
	var remaining := {}
	for p in grid.values():
		if p != excluding:
			remaining[p] = true
	var components: Array = []
	var visited := {}
	for p in remaining:
		if visited.has(p):
			continue
		var component: Array = []
		var queue: Array = [p]
		visited[p] = true
		while not queue.is_empty():
			var current: RocketPart = queue.pop_back()
			component.append(current)
			for neighbor in attached_neighbors(current):
				if remaining.has(neighbor) and not visited.has(neighbor):
					visited[neighbor] = true
					queue.append(neighbor)
		components.append(component)
	return components

func can_place_group(parts: Array, targets: Array) -> bool:
	var new_cells: Array[Vector2i] = []
	for i in parts.size():
		for c in (parts[i] as RocketPart).cells_at(targets[i]):
			if grid.has(c):
				return false
			new_cells.append(c)
	var min_c := new_cells[0]
	var max_c := new_cells[0]
	for c in new_cells:
		min_c = Vector2i(mini(min_c.x, c.x), mini(min_c.y, c.y))
		max_c = Vector2i(maxi(max_c.x, c.x), maxi(max_c.y, c.y))
	for c: Vector2i in grid.keys():
		min_c = Vector2i(mini(min_c.x, c.x), mini(min_c.y, c.y))
		max_c = Vector2i(maxi(max_c.x, c.x), maxi(max_c.y, c.y))
	if max_c.x - min_c.x + 1 > MAX_WIDTH or max_c.y - min_c.y + 1 > MAX_HEIGHT:
		return false
	if grid.is_empty():
		return true
	for i in parts.size():
		var part := parts[i] as RocketPart
		var target: Vector2i = targets[i]
		for c in part.cells_at(target):
			var local_cell: Vector2i = c - target
			for dir in DIRECTIONS:
				var neighbor: RocketPart = grid.get(c + dir)
				if neighbor != null and part.can_attach_towards(dir, local_cell) \
						and neighbor.can_attach_towards(-dir, c + dir - neighbor.grid_position):
					return true
	return false

func rebuild_fuel_pockets() -> void:
	var tank_pockets := {}
	for tank in $FuelTanks.get_children():
		if tank_pockets.has(tank):
			continue
		var pocket := FuelPocket.new()
		tank_pockets[tank] = pocket
		var queue: Array = [tank]
		while not queue.is_empty():
			var current: FuelTank = queue.pop_back()
			pocket.tanks.append(current)
			for neighbor in attached_neighbors(current):
				if neighbor is FuelTank and not tank_pockets.has(neighbor):
					tank_pockets[neighbor] = pocket
					queue.append(neighbor)
	for thruster in $Thrusters.get_children():
		thruster.fuel_pocket = null
		for neighbor in attached_neighbors(thruster):
			if neighbor is FuelTank:
				thruster.fuel_pocket = tank_pockets[neighbor]
				break

func spawn_initial_ship() -> void:
	var stack: Array = [
		[THRUSTER_SCENE, $Thrusters],
		[FUEL_TANK_SCENE, $FuelTanks],
		[CONTROL_UNIT_SCENE, $ControlUnits],
		[WARHEAD_SCENE, $Warheads],
		[NOSE_SCENE, $Noses],
	]
	var bottom_row := 0
	for entry in stack:
		var part: RocketPart = entry[0].instantiate()
		entry[1].add_child(part)
		var top_row := bottom_row - part.grid_size.y + 1
		part.spawn(Vector2i(0, top_row))
		bottom_row = top_row - 1
	rebuild_fuel_pockets()
	update_camera_center()
	update_center_of_mass()
	update_part_states()

func update_part_states() -> void:
	if grid.is_empty():
		return
	var max_y: int = grid.keys()[0].y
	for cell: Vector2i in grid.keys():
		max_y = maxi(max_y, cell.y)

	for thruster in $Thrusters.get_children():
		var blocker: RocketPart = null
		for cell in thruster.occupied_cells():
			for y in range(cell.y + 1, max_y + 1):
				var below: RocketPart = grid.get(Vector2i(cell.x, y))
				if below == null or below == thruster:
					continue
				blocker = below
				break
			if blocker != null:
				break
		thruster.exhaust_clear = blocker == null or blocker is Nose

	for unit in $ControlUnits.get_children():
		var left: RocketPart = grid.get(unit.grid_position + Vector2i.LEFT)
		var right: RocketPart = grid.get(unit.grid_position + Vector2i.RIGHT)
		unit.exhaust_left_clear = left == null or left is Nose
		unit.exhaust_right_clear = right == null or right is Nose
		unit.modulate = Color.WHITE if unit.exhaust_left_clear and unit.exhaust_right_clear \
				else Color(1.0, 0.4, 0.4)

	var columns := {}
	for cell: Vector2i in grid.keys():
		if grid[cell] is Nose:
			columns[cell.x] = true
		elif not columns.has(cell.x):
			columns[cell.x] = false
	aero_coefficient = 0.0
	for has_nose in columns.values():
		aero_coefficient += NOSE_COLUMN_DRAG if has_nose else COLUMN_DRAG

func update_center_of_mass() -> void:
	var total := 0.0
	var weighted := Vector2.ZERO
	var counted := {}
	for part in grid.values():
		if counted.has(part):
			continue
		counted[part] = true
		total += part.mass
		weighted += part.position * part.mass
	if total <= 0.0:
		return
	center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = weighted / total

func update_camera_center() -> void:
	if grid.is_empty():
		return
	var min_x: int = grid.keys()[0].x
	var max_x := min_x
	var min_y: int = grid.keys()[0].y
	var max_y := min_y
	for cell: Vector2i in grid.keys():
		min_x = mini(min_x, cell.x)
		max_x = maxi(max_x, cell.x)
		min_y = mini(min_y, cell.y)
		max_y = maxi(max_y, cell.y)
	var cam := get_node_or_null("Camera2D")
	if cam:
		cam.position.x = (min_x + max_x) * 0.5 * RocketPart.CELL_SIZE
		cam.position.y = (min_y + max_y) * 0.5 * RocketPart.CELL_SIZE

func _physics_process(delta: float) -> void:
	if not launched:
		return

	if Input.is_action_pressed("thrust"):
		throttle += THROTTLE_RATE * delta
	if Input.is_action_pressed("thrust_down"):
		throttle -= THROTTLE_RATE * delta
	throttle = clampf(throttle, 0.0, 100.0)

	if guided:
		var dist := (global_position - planet_center).length()
		if dist - launch_distance > GUIDED_ASCENT_HEIGHT:
			guided = false
		else:
			var ray := planet.rotation + launch_ray_angle
			var dir := Vector2.from_angle(ray)
			var tangent := Vector2(-dir.y, dir.x)
			global_position = planet_center + dir * dist
			rotation = ray + PI / 2.0
			angular_velocity = planet_spin
			linear_velocity = dir * linear_velocity.dot(dir) + tangent * planet_spin * dist

	if guided:
		rotation_input = 0.0
	else:
		var axis := Input.get_axis("control_left", "control_right")
		if axis != 0.0:
			var target_rate := axis * TARGET_ANGULAR_RATE
			rotation_input = clampf((target_rate - angular_velocity) / TARGET_ANGULAR_RATE, -1.0, 1.0)
		elif stabilize_enabled and absf(angular_velocity) > STABILIZE_DEADZONE:
			rotation_input = -signf(angular_velocity)
		else:
			rotation_input = 0.0

	var altitude := (global_position - planet_center).length() - launch_distance
	atmosphere_density = clampf(1.0 - altitude / ATMOSPHERE_HEIGHT, 0.0, 1.0)
	atmosphere_density *= atmosphere_density
	if atmosphere_density > 0.0:
		apply_central_force(-DRAG_COEFFICIENT * aero_coefficient * atmosphere_density * linear_velocity)

func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	if _hit_asteroid and _hit_planet:
		return
	var contact_count := state.get_contact_count()
	for i in contact_count:
		var collider := state.get_contact_collider_object(i)
		if not _hit_asteroid and asteroid_target != null and collider == asteroid_target:
			_hit_asteroid = true
			call_deferred("emit_signal", "asteroid_hit", state.get_contact_collider_position(i))
		elif not _hit_planet and planet != null and collider == planet:
			_hit_planet = true
			var r := global_position - planet_center
			var air_velocity := planet_spin * Vector2(-r.y, r.x)
			var relative_speed := (linear_velocity - air_velocity).length()
			call_deferred("emit_signal", "planet_hit", state.get_contact_collider_position(i), relative_speed)

func _process(delta: float) -> void:
	calculate_stats()
	_update_entry_heat()
	_update_engine_intensity()
	_update_rcs_intensity()

func _update_engine_intensity() -> void:
	var burning_count := 0
	for thruster in $Thrusters.get_children():
		if thruster.burning:
			burning_count += 1
	engine_intensity = (throttle / 100.0) * burning_count

func _update_rcs_intensity() -> void:
	var total := 0.0
	for unit in $ControlUnits.get_children():
		total += absf(unit._effective_input())
	rcs_intensity = total

func _update_entry_heat() -> void:
	var intensity := 0.0
	if launched:
		var r := global_position - planet_center
		var altitude := r.length() - launch_distance
		var density := clampf(1.0 - altitude / ATMOSPHERE_HEIGHT, 0.0, 1.0)
		density *= density
		var air_velocity := planet_spin * Vector2(-r.y, r.x)
		var rel_velocity := linear_velocity - air_velocity
		var speed_factor := clampf((rel_velocity.length() - ENTRY_HEAT_MIN_SPEED)
				/ (ENTRY_HEAT_MAX_SPEED - ENTRY_HEAT_MIN_SPEED), 0.0, 1.0)
		intensity = density * speed_factor
		if intensity > 0.02:
			$EntryHeat.material.set_shader_parameter("wind_dir",
					rel_velocity.rotated(-rotation).normalized())
	$EntryHeat.material.set_shader_parameter("intensity", intensity)
	drag_intensity = intensity
