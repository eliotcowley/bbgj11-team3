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

var kittens_remaining: int = 0
var kittens_caught: int = 0
var current_health: int
var score: int = 0
var streak: int = 0
var game_over: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	current_health = max_health
	create_health_hearts()

	var spawner = get_node_or_null(spawner_path)
	if spawner != null:
		kittens_remaining = spawner.spawn_count
		update_remaining_label()
		update_caught_label()
		spawner.kitten_spawned.connect(_on_kitten_spawned)
		spawner.kitten_missed.connect(_on_kitten_missed)
		spawner.spawning_started.connect(_on_spawning_started)
		spawner.difficulty_increased.connect(_on_difficulty_increased)

	var player = get_node_or_null(player_path)
	if player != null:
		player.kitten_caught.connect(_on_kitten_caught)
		player.debris_hit.connect(take_damage)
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

func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("ui_cancel"):
		get_tree().quit()
	if game_over and Input.is_action_just_pressed("ui_accept"):
		get_tree().paused = false
		get_tree().reload_current_scene()

func flash_text(text: String, duration: float, font_size: int = 128) -> void:
	game_state_label.add_theme_font_size_override("font_size", font_size)
	game_state_label.text = text
	game_state_label.visible = true
	await get_tree().create_timer(duration).timeout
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

func _on_kitten_spawned() -> void:
	kittens_remaining -= 1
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
	streak += 1
	var points := points_per_catch * get_multiplier()
	score += points
	update_streak_display()
	update_caught_label()
	update_score_label()
	show_score_popup("+%d" % points, true)

func _on_kitten_missed() -> void:
	if game_over:
		return
	streak = 0
	update_streak_display()
	score = max(score - miss_penalty, 0)
	update_score_label()
	show_score_popup("-%d" % miss_penalty, false)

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
	return mini(1 + streak / streak_step, max_multiplier)

func _on_powerup_caught() -> void:
	score += powerup_score_bonus
	update_score_label()
	show_score_popup("+%d" % powerup_score_bonus, true)

func show_score_popup(text: String, is_positive: bool) -> void:
	var canvas_layer := score_label.get_parent() as CanvasLayer
	var popup := Label.new()
	popup.text = text
	popup.add_theme_font_override("font", score_label.get_theme_font("font"))
	popup.add_theme_font_size_override("font_size", 28)
	popup.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	popup.add_theme_constant_override("outline_size", 3)
	if is_positive:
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
	var tween := popup.create_tween()
	tween.set_parallel(true)
	tween.tween_property(popup, "position:y", popup.position.y - 40, 0.8)
	tween.tween_property(popup, "modulate:a", 0.0, 0.8)
	tween.chain().tween_callback(popup.queue_free)

func _on_heart_caught() -> void:
	if current_health < max_health:
		heal(1)
		flash_text("+1 HEART!", 1.0, 96)
	else:
		flash_text("MAX\nHEALTH!", 1.0, 96)

func _on_slow_time_started(_duration: float) -> void:
	game_state_label.add_theme_color_override("font_color", Color(0.3, 0.6, 1, 1))
	flash_text("SLOW\nTIME!", 1.5)

func _on_slow_time_ended() -> void:
	game_state_label.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	flash_text("SPEED\nUP!", 1.0)

func _on_spawn_rate_boost_started(_duration: float) -> void:
	game_state_label.add_theme_color_override("font_color", Color(1, 0.8, 0.2, 1))
	flash_text("SPAWN\nBOOST!", 1.5, 96)

func _on_spawn_rate_boost_ended() -> void:
	game_state_label.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	flash_text("NORMAL\nSPAWN", 1.0, 96)

func _on_extend_basket_started(_duration: float) -> void:
	game_state_label.add_theme_color_override("font_color", Color(0.2, 1, 0.4, 1))
	flash_text("WIDE!", 1.5)

func _on_extend_basket_ended() -> void:
	game_state_label.add_theme_color_override("font_color", Color(1, 1, 1, 1))
