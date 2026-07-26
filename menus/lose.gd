extends Control

@onready var main_menu_button: Button = $MainMenuButton

func _ready() -> void:
	MusicPlayer.play_track(MusicPlayer.BASEMENT_FLOOR)
	main_menu_button.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://menus/main_menu.tscn"))
