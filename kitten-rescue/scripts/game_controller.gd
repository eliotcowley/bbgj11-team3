extends Node2D

@onready var remaining_label: Label = $CanvasLayer/RemainingLabel
@onready var caught_label: Label = $CanvasLayer/CaughtLabel
@onready var health_container: HBoxContainer = $CanvasLayer/HealthContainer
@onready var score_label: Label = $CanvasLayer/ScoreLabel
@onready var difficulty_label: Label = $CanvasLayer/DifficultyLabel
@onready var game_state_label: Label = $CanvasLayer/GameStateLabel
@export var spawner_path: NodePath = "../KittenSpawner"
@export var player_path: NodePath = "../Player"
@export var heart_texture: Texture2D
@export var heart_empty_texture: Texture2D
@export var max_health: int = 3
@export var points_per_catch: int = 10
@export var miss_penalty: int = 5
## Every this many catches in a row raises the point multiplier by 1, up to max_multiplier.
@export var streak_step: int = 10
## Highest point multiplier a streak can reach.
@export var max_multiplier: int = 2
## Points awarded when any power-up is caught.
@export var powerup_score_bonus: int = 50
## Catching the star (spawn boost) multiplies points per kitten by this for star_bonus_duration seconds.
@export var star_points_multiplier: int = 10
@export var star_bonus_duration: float = 5.0
## Colour of the score text and +points popups while the star bonus is on (gold, like the star).
@export var star_bonus_color: Color = Color(1, 0.82, 0.1, 1)

@export_group("Sounds")
## Played on every caught kitten. Empty = res://sounds/mixkit-unlock-game-notification-253.wav
@export var catch_sound: AudioStream
## Played for every power-up (star, stopwatch, wide basket) and the extra heart.
## Empty = res://sounds/mixkit-winning-a-coin-video-game-2069.wav
@export var powerup_sound: AudioStream
## Played when debris hits the net. Empty = res://sounds/mixkit-martial-arts-punch-2052.wav
@export var debris_sound: AudioStream
## Per-sound volumes, set so the three files sound about even
## (coin is recorded ~10 dB and punch ~6 dB louder than unlock).
@export_range(-40.0, 6.0) var catch_volume_db: float = -6.0
@export_range(-40.0, 6.0) var powerup_volume_db: float = -20.0
@export_range(-40.0, 6.0) var debris_volume_db: float = -12.0
@export_group("")

var _catch_player: AudioStreamPlayer
var _powerup_player: AudioStreamPlayer
var _debris_player: AudioStreamPlayer
var _star_bonus_time_left: float = 0.0  # seconds of x10 points left after catching the star

var kittens_remaining: int = 0
var kittens_caught: int = 0
var current_health: int
var score: int = 0
var streak: int = 0
var game_over: bool = false
var spawning_complete: bool = false
var cats_in_air: int = 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	current_health = max_health
	create_health_hearts()
	_catch_player = _make_sound_player(catch_sound, "res://sounds/mixkit-unlock-game-notification-253.wav", catch_volume_db)
	_powerup_player = _make_sound_player(powerup_sound, "res://sounds/mixkit-winning-a-coin-video-game-2069.wav", powerup_volume_db)
	_debris_player = _make_sound_player(debris_sound, "res://sounds/mixkit-martial-arts-punch-2052.wav", debris_volume_db)

	var spawner = get_node_or_null(spawner_path)
	if spawner != null:
		if spawner.debug_mode:
			spawner.spawn_count = spawner.debug_spawn_count
		kittens_remaining = spawner.spawn_count
		update_remaining_label()
		update_caught_label()
		spawner.kitten_spawned.connect(_on_kitten_spawned)
		spawner.kitten_missed.connect(_on_kitten_missed)
		spawner.spawning_started.connect(_on_spawning_started)
		spawner.difficulty_increased.connect(_on_difficulty_increased)
		spawner.all_kittens_spawned.connect(_on_all_kittens_spawned)

	var player = get_node_or_null(player_path)
	if player != null:
		player.kitten_caught.connect(_on_kitten_caught)
		player.debris_hit.connect(_on_debris_hit)
		player.powerup_caught.connect(_on_powerup_caught)
		player.heart_caught.connect(_on_heart_caught)

	GameState.slow_time_started.connect(_on_slow_time_started)
	GameState.slow_time_ended.connect(_on_slow_time_ended)
	GameState.spawn_rate_boost_started.connect(_on_spawn_rate_boost_started)
	GameState.spawn_rate_boost_ended.connect(_on_spawn_rate_boost_ended)
	GameState.extend_basket_started.connect(_on_extend_basket_started)
	GameState.extend_basket_ended.connect(_on_extend_basket_ended)

	# Show READY at game start, will stay until spawning begins
	game_state_label.text = "READY"
	game_state_label.visible = true
	update_score_label()

func _process(delta: float) -> void:
	if _star_bonus_time_left > 0.0:
		_star_bonus_time_left = maxf(_star_bonus_time_left - delta, 0.0)
		if _star_bonus_time_left == 0.0:
			score_label.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	if Input.is_action_just_pressed("ui_cancel"):
		get_tree().quit()
	if game_over and Input.is_action_just_pressed("ui_accept"):
		get_tree().paused = false
		get_tree().reload_current_scene()

func flash_text(text: String, duration: float, font_size: int = 128) -> void:
	if game_over:
		return
	game_state_label.add_theme_font_size_override("font_size", font_size)
	game_state_label.text = text
	game_state_label.visible = true
	await get_tree().create_timer(duration).timeout
	if game_over:
		return
	game_state_label.visible = false
	game_state_label.remove_theme_font_size_override("font_size")

func create_health_hearts() -> void:
	if heart_texture == null or heart_empty_texture == null:
		return

	for child in health_container.get_children():
		child.queue_free()

	for i in range(max_health):
		var heart := TextureRect.new()
		heart.texture = heart_texture
		heart.custom_minimum_size = Vector2(48, 48)
		heart.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
		heart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		heart.name = "Heart%d" % i
		heart.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		health_container.add_child(heart)

func update_health_display() -> void:
	var hearts := health_container.get_children()
	for i in range(hearts.size()):
		var heart := hearts[i] as TextureRect
		if i < current_health:
			heart.texture = heart_texture
		else:
			heart.texture = heart_empty_texture

func _on_debris_hit() -> void:
	_debris_player.play()
	take_damage()

func take_damage(amount: int = 1) -> void:
	current_health -= amount
	if current_health < 0:
		current_health = 0
	update_health_display()
	if current_health == 0:
		end_game()

func heal(amount: int = 1) -> void:
	current_health = mini(current_health + amount, max_health)
	update_health_display()

func end_game() -> void:
	if game_over:
		return
	game_over = true
	var spawner = get_node_or_null(spawner_path)
	if spawner != null:
		spawner.stop()
	get_tree().paused = true
	# The default READY/GO size (128) is too wide for the 540px screen.
	game_state_label.add_theme_font_size_override("font_size", 56)
	game_state_label.offset_left = -260.0
	game_state_label.offset_right = 260.0
	game_state_label.offset_top = -100.0
	game_state_label.offset_bottom = 100.0
	game_state_label.text = "GAME OVER\nScore: %d\nPress Enter" % score
	game_state_label.visible = true

func win_game() -> void:
	if game_over:
		return
	game_over = true
	GameState.clear_all_timers()
	game_state_label.add_theme_font_size_override("font_size", 56)
	game_state_label.offset_left = -260.0
	game_state_label.offset_right = 260.0
	game_state_label.offset_top = -100.0
	game_state_label.offset_bottom = 100.0
	game_state_label.text = "YOU WIN!\nCats: %d\nScore: %d\nPress Enter" % [kittens_caught, score]
	game_state_label.visible = true

func check_win_condition() -> void:
	if spawning_complete and cats_in_air == 0 and not game_over:
		win_game()

func _on_all_kittens_spawned() -> void:
	spawning_complete = true
	check_win_condition()

func _on_kitten_spawned() -> void:
	kittens_remaining -= 1
	cats_in_air += 1
	update_remaining_label()

func _on_spawning_started() -> void:
	# Hide READY, then flash GO in green
	game_state_label.visible = false
	game_state_label.add_theme_color_override("font_color", Color(0, 1, 0, 1))
	await flash_text("GO", 1.5)
	# Reset back to white for future uses
	game_state_label.add_theme_color_override("font_color", Color(1, 1, 1, 1))

func _on_difficulty_increased() -> void:
	difficulty_label.visible = true
	await get_tree().create_timer(2.0).timeout
	difficulty_label.visible = false

func _on_kitten_caught() -> void:
	if game_over:
		return
	kittens_caught += 1
	cats_in_air -= 1
	streak += 1
	var points := points_per_catch * get_multiplier()
	var star_bonus := _star_bonus_time_left > 0.0
	if star_bonus:
		points *= star_points_multiplier
	score += points
	update_streak_display()
	update_caught_label()
	update_score_label()
	if star_bonus:
		show_score_popup("+%d x%d" % [points, star_points_multiplier], true, star_bonus_color, 40)
	else:
		show_score_popup("+%d" % points, true)
	_catch_player.play()
	check_win_condition()

func _on_kitten_missed() -> void:
	if game_over:
		return
	cats_in_air -= 1
	streak = 0
	update_streak_display()
	score = max(score - miss_penalty, 0)
	update_score_label()
	show_score_popup("-%d" % miss_penalty, false)
	check_win_condition()

func update_remaining_label() -> void:
	remaining_label.text = "Remaining: %d" % kittens_remaining

func update_caught_label() -> void:
	caught_label.text = "Caught: %d" % kittens_caught

func update_score_label() -> void:
	score_label.text = "Score: %d" % score

func update_streak_display() -> void:
	var player = get_node_or_null(player_path)
	if player != null:
		player.show_streak(streak, get_multiplier(), get_multiplier() >= max_multiplier)

func get_multiplier() -> int:
	return 1 + maxi(0, streak - 1) / streak_step

func _on_powerup_caught() -> void:
	score += powerup_score_bonus
	update_score_label()
	show_score_popup("+%d" % powerup_score_bonus, true)

## color: leave transparent (alpha 0) for the normal green/red. font_size: popup text size.
func show_score_popup(text: String, is_positive: bool, color: Color = Color(0, 0, 0, 0), font_size: int = 28) -> void:
	var canvas_layer := score_label.get_parent() as CanvasLayer
	var popup := Label.new()
	popup.text = text
	popup.add_theme_font_override("font", score_label.get_theme_font("font"))
	popup.add_theme_font_size_override("font_size", font_size)
	popup.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	popup.add_theme_constant_override("outline_size", 3)
	if color.a > 0.0:
		popup.add_theme_color_override("font_color", color)
	elif is_positive:
		popup.add_theme_color_override("font_color", Color(0.3, 1, 0.3, 1))
	else:
		popup.add_theme_color_override("font_color", Color(1, 0.3, 0.3, 1))
	popup.horizontal_alignment = 1
	var player = get_node_or_null(player_path)
	if player != null:
		popup.position = player.get_global_transform_with_canvas().origin
		popup.position.y -= 40
	else:
		popup.position = score_label.position
	popup.offset_top -= 10
	canvas_layer.add_child(popup)
	# Keep wide popups (e.g. "+100 x10") inside the screen.
	var max_x := get_viewport_rect().size.x - popup.get_combined_minimum_size().x - 8.0
	popup.position.x = clampf(popup.position.x, 8.0, maxf(max_x, 8.0))
	var tween := popup.create_tween()
	tween.set_parallel(true)
	tween.tween_property(popup, "position:y", popup.position.y - 40, 0.8)
	tween.tween_property(popup, "modulate:a", 0.0, 0.8)
	tween.chain().tween_callback(popup.queue_free)

func _on_heart_caught() -> void:
	_powerup_player.play()
	if current_health < max_health:
		heal(1)
		flash_text("+1 HEART!", 1.0, 96)
	else:
		flash_text("MAX\nHEALTH!", 1.0, 96)

func _on_slow_time_started(_duration: float) -> void:
	_powerup_player.play()
	game_state_label.add_theme_color_override("font_color", Color(0.3, 0.6, 1, 1))
	flash_text("SLOW\nTIME!", 1.5)

func _on_slow_time_ended() -> void:
	game_state_label.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	flash_text("SPEED\nUP!", 1.0)

func _on_spawn_rate_boost_started(_duration: float) -> void:
	_powerup_player.play()
	_star_bonus_time_left = star_bonus_duration
	score_label.add_theme_color_override("font_color", star_bonus_color)
	game_state_label.add_theme_color_override("font_color", star_bonus_color)
	flash_text("x%d\nSCORE!" % star_points_multiplier, 1.5, 96)

func _on_spawn_rate_boost_ended() -> void:
	game_state_label.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	flash_text("NORMAL\nSPAWN", 1.0, 96)

func _on_extend_basket_started(_duration: float) -> void:
	_powerup_player.play()
	game_state_label.add_theme_color_override("font_color", Color(0.2, 1, 0.4, 1))
	flash_text("WIDE!", 1.5)

func _on_extend_basket_ended() -> void:
	game_state_label.add_theme_color_override("font_color", Color(1, 1, 1, 1))

## Creates an AudioStreamPlayer child. Several copies of the sound can overlap
## (max_polyphony), so quick catches don't cut each other off.
func _make_sound_player(stream: AudioStream, fallback_path: String, volume_db: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	if stream == null:
		stream = load(fallback_path) as AudioStream
	player.stream = stream
	player.volume_db = volume_db
	player.max_polyphony = 4
	add_child(player)
	return player
