extends Control

@onready var view_controls_button: Button = $ViewControlsButton

func _ready() -> void:
	MusicPlayer.play_track(MusicPlayer.ODYSSEY)
	view_controls_button.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://menus/controls.tscn"))
