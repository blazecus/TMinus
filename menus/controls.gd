extends Control

@onready var play_button: Button = $PlayButton

func _ready() -> void:
	MusicPlayer.play_track(MusicPlayer.ODYSSEY)
	play_button.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://world/world.tscn"))
