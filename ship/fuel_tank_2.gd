extends FuelTank

const MIDDLE_ROW := 1

func _init() -> void:
	max_fuel = 300.0
	dry_mass = 1.0 * 1.25
	full_fuel_mass = max_fuel * FUEL_DENSITY
	super._init()
	grid_size = Vector2i(1, 3)

func can_attach_towards(dir: Vector2i, local_cell: Vector2i = Vector2i.ZERO) -> bool:
	if dir == Vector2i.LEFT or dir == Vector2i.RIGHT:
		return local_cell.y == MIDDLE_ROW
	return super.can_attach_towards(dir, local_cell)
