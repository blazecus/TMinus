class_name FuelPocket
extends RefCounted

var tanks: Array[FuelTank] = []

func total_fuel() -> float:
	var total := 0.0
	for tank in tanks:
		total += tank.fuel
	return total

func drain(amount: float) -> bool:
	var filled := tanks.filter(func(t: FuelTank) -> bool: return t.fuel > 0.0)
	if filled.is_empty():
		return false
	var share := amount / filled.size()
	for tank in filled:
		tank.fuel -= share
	return true
