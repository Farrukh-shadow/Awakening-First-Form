extends Node

const MUSIC_SOURCE: AudioStreamWAV = preload("res://assets/audio/forest_theme.wav")
const UI_CLICK_SOURCE: AudioStreamWAV = preload("res://assets/audio/ui_click.wav")
const ATTACK_SOURCE: AudioStreamWAV = preload("res://assets/audio/slime_attack.wav")
const LEVEL_UP_SOURCE: AudioStreamWAV = preload("res://assets/audio/level_up.wav")

var _music_player: AudioStreamPlayer
var _ui_player: AudioStreamPlayer
var _attack_player: AudioStreamPlayer
var _level_player: AudioStreamPlayer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music_player = _create_player("BackgroundMusic", -18.0)
	var music := MUSIC_SOURCE.duplicate() as AudioStreamWAV
	music.loop_mode = AudioStreamWAV.LOOP_FORWARD
	music.loop_begin = 0
	music.loop_end = int(music.data.size() / 4) # 16-bit stereo: 4 bytes per sample frame.
	_music_player.stream = music
	_music_player.play()

	_ui_player = _create_player("UISound", -5.0)
	_attack_player = _create_player("AttackSound", -7.0)
	_level_player = _create_player("LevelUpSound", -5.0)

func _create_player(player_name: String, volume_db: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = player_name
	player.volume_db = volume_db
	player.bus = "Master"
	add_child(player)
	return player

func play_ui_click() -> void:
	if is_instance_valid(_ui_player):
		_ui_player.stream = UI_CLICK_SOURCE
		_ui_player.play()

func play_attack() -> void:
	if is_instance_valid(_attack_player):
		_attack_player.stream = ATTACK_SOURCE
		_attack_player.play()

func play_level_up() -> void:
	if is_instance_valid(_level_player):
		_level_player.stream = LEVEL_UP_SOURCE
		_level_player.play()

func play_test_sound() -> void:
	play_ui_click()
