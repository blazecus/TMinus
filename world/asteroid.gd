extends PathFollow2D

const IMPACT_TIME := 900.0

var elapsed := 0.0
var impacted := false
var velocity := Vector2.ZERO

var _prev_position := Vector2.ZERO
var _has_prev := false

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
