extends Node

const ECHOES_OF_TIME := preload("res://assets/music/Echoes of Time.mp3")
const ODYSSEY := preload("res://assets/music/Odyssey.mp3")
const BABYLON := preload("res://assets/music/Babylon.mp3")
const BASEMENT_FLOOR := preload("res://assets/music/Basement Floor.mp3")
const IT_IS_LOST := preload("res://assets/music/It is Lost.mp3")

const FADE_TIME := 1.5
const TARGET_VOLUME_DB := 6.0

@onready var player: AudioStreamPlayer = $Player

var _fade_tween: Tween

func _ready() -> void:
	player.finished.connect(player.play)

func play_track(stream: AudioStream) -> void:
	if player.stream == stream and player.playing:
		return
	if _fade_tween:
		_fade_tween.kill()
	_fade_tween = create_tween()
	if player.playing:
		_fade_tween.tween_property(player, "volume_db", -80.0, FADE_TIME)
	_fade_tween.tween_callback(func() -> void:
		player.stream = stream
		player.volume_db = -80.0
		player.play())
	_fade_tween.tween_property(player, "volume_db", TARGET_VOLUME_DB, FADE_TIME)

func stop_track() -> void:
	if not player.playing:
		return
	if _fade_tween:
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(player, "volume_db", -80.0, FADE_TIME)
	_fade_tween.tween_callback(player.stop)
