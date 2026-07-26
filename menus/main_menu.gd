extends Control

@onready var play_button: Button = $VBoxContainer/PlayButton
@onready var credits_button: Button = $VBoxContainer/CreditsButton
@onready var quit_button: Button = $VBoxContainer/QuitButton

func _ready() -> void:
	MusicPlayer.play_track(MusicPlayer.ODYSSEY)
	play_button.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://menus/context.tscn"))
	credits_button.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://menus/credits.tscn"))
	quit_button.pressed.connect(func() -> void:
		get_tree().quit())
