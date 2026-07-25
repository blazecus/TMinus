class_name FuelTank
extends RocketPart

const MAX_FUEL := 300.0
const DRY_MASS := 1.0
const FULL_FUEL_MASS := 4.0

var fuel := MAX_FUEL:
	set(value):
		fuel = clampf(value, 0.0, MAX_FUEL)
		var new_mass := DRY_MASS + FULL_FUEL_MASS * fuel / MAX_FUEL
		if rocket != null:
			rocket.mass += new_mass - mass
			rocket.update_center_of_mass()
		mass = new_mass
		queue_redraw()

func _init() -> void:
	mass = DRY_MASS + FULL_FUEL_MASS
	grid_size = Vector2i(1, 2)

func _draw() -> void:
	var size := Vector2(grid_size) * CELL_SIZE
	var margin := 2.0
	var bar_height := 3.0
	var bar := Rect2(-size.x * 0.5 + margin, -bar_height * 0.5, size.x - margin * 2.0, bar_height)
	draw_rect(bar, Color(0.0, 0.0, 0.0, 0.65))
	var fill := bar.grow(-1.0)
	fill.size.x *= fuel / MAX_FUEL
	if fill.size.x > 0.0:
		draw_rect(fill, Color(0.3, 0.9, 0.4))
