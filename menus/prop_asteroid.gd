extends Sprite2D

var dir = Vector2.UP

func _ready() -> void:
	randomize()
	reset()

func reset() -> void:
	dir = Vector2(randf() - 0.5, randf() - 0.5).normalized()
	position = Vector2(450, 300) + Vector2((randf() - 0.5) * 450, (randf() - 0.5) * 300) - dir * (0.6 + randf()) * 800

func _process(delta: float) -> void:
	position += dir * 100.0 * delta
	rotation += delta * sign(dir.x)
	
	if(position.x > 1000.0 and dir.x > 0.0 or position.x < 0.0 and dir.x < 0.0 or position.y > 600 and dir.y > 0.0 or position.y < 0 and dir.y < 0.0):
		reset()
