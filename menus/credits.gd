extends Control

@onready var back_button: Button = $BackButton

func _ready() -> void:
	MusicPlayer.play_track(MusicPlayer.ODYSSEY)
	back_button.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://menus/main_menu.tscn"))
