extends Node
## Background audio for the level:
## - a faint New York street recording that loops the whole time
## - a faint Christmas song that plays now and then, fading in and out

@export var street_sound: AudioStream = preload("res://sounds/freesound_community-recording-of-busy-new-york-city-street-18289.mp3")
## Street file is about -27.5 LUFS; -10 dB puts it far under the sound effects.
@export_range(-60.0, 6.0) var street_volume_db: float = -10.0

@export var christmas_music: AudioStream = preload("res://sounds/nastelbom-christmas-638551.mp3")
## Music file is about -17.8 LUFS (loud); -24 dB puts it ~4 dB quieter than the street.
@export_range(-60.0, 6.0) var christmas_volume_db: float = -24.0
## Seconds before the first song, picked at random between these.
@export var first_song_delay_min: float = 20.0
@export var first_song_delay_max: float = 40.0
## Seconds of silence after a song ends before the next one, picked at random.
@export var song_gap_min: float = 45.0
@export var song_gap_max: float = 90.0
@export var fade_time: float = 2.0

const SILENT_DB := -60.0

var _street: AudioStreamPlayer
var _music: AudioStreamPlayer
var _wait_left: float = 0.0


func _ready() -> void:
	# Keep playing while the game is paused (game over screen).
	process_mode = Node.PROCESS_MODE_ALWAYS

	_street = AudioStreamPlayer.new()
	_street.stream = _looping(street_sound)
	_street.volume_db = SILENT_DB
	add_child(_street)
	# Start at a random spot so every run doesn't open with the same honk.
	_street.play(randf() * maxf(_street.stream.get_length() - 5.0, 0.0))
	_fade(_street, street_volume_db)

	_music = AudioStreamPlayer.new()
	_music.stream = christmas_music
	_music.volume_db = SILENT_DB
	_music.finished.connect(_on_song_finished)
	add_child(_music)
	_wait_left = randf_range(first_song_delay_min, first_song_delay_max)


func _process(delta: float) -> void:
	if _music.playing or _wait_left <= 0.0:
		return
	_wait_left -= delta
	if _wait_left <= 0.0:
		_play_song()


func _play_song() -> void:
	_music.volume_db = SILENT_DB
	_music.play()
	_fade(_music, christmas_volume_db)
	# Fade out near the end instead of stopping abruptly.
	var length := _music.stream.get_length()
	if length > fade_time * 2.0:
		var t := create_tween()
		t.tween_interval(length - fade_time)
		t.tween_property(_music, "volume_db", SILENT_DB, fade_time)


func _on_song_finished() -> void:
	_wait_left = randf_range(song_gap_min, song_gap_max)


func _fade(player: AudioStreamPlayer, to_db: float) -> void:
	create_tween().tween_property(player, "volume_db", to_db, fade_time)


func _looping(stream: AudioStream) -> AudioStream:
	var s := stream.duplicate()
	if "loop" in s:
		s.loop = true
	return s
