extends PathFollow2D

const IMPACT_TIME := 900.0

var elapsed := 0.0
var impacted := false

func _process(delta: float) -> void:
	if impacted:
		return
	elapsed = minf(elapsed + delta, IMPACT_TIME)
	progress_ratio = elapsed / IMPACT_TIME
	if elapsed >= IMPACT_TIME:
		impacted = true

func time_remaining() -> float:
	return maxf(IMPACT_TIME - elapsed, 0.0)
