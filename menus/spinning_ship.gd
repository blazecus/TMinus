extends Node2D

var dir = 1.0

func _process(delta: float) -> void:
	position.x += delta * 100.0 * dir
	rotation += delta * dir
	
	if(position.x > 1000.0 and dir > 0.0 or position.x < 0.0 and dir < 0.0):
		dir =  1.0 if randf() > 0.5 else -1.0
		position.y = randf() * 400 + 100
		position.x = 500 - 1000 * dir
