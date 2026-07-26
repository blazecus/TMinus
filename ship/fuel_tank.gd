class_name FuelTank
extends RocketPart

const FUEL_DENSITY := 4.0 / 300.0

var max_fuel := 150.0
var dry_mass := 1.0
var full_fuel_mass := 150.0 * FUEL_DENSITY

var fuel := 0.0:
	set(value):
		fuel = clampf(value, 0.0, max_fuel)
		var new_mass := dry_mass + full_fuel_mass * fuel / max_fuel
		if rocket != null:
			rocket.mass += new_mass - mass
			rocket.update_center_of_mass()
		mass = new_mass
		queue_redraw()

func _init() -> void:
	grid_size = Vector2i(1, 2)
	mass = dry_mass + full_fuel_mass
	fuel = max_fuel

func _draw() -> void:
	var size := Vector2(grid_size) * CELL_SIZE
	var margin := 2.0
	var bar_height := 3.0
	var bar := Rect2(-size.x * 0.5 + margin, -bar_height * 0.5, size.x - margin * 2.0, bar_height)
	draw_rect(bar, Color(0.0, 0.0, 0.0, 0.65))
	var fill := bar.grow(-1.0)
	fill.size.x *= fuel / max_fuel
	if fill.size.x > 0.0:
		draw_rect(fill, Color(0.3, 0.9, 0.4))
