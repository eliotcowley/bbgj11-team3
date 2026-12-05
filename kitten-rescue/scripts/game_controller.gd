extends Node2D

@onready var remaining_label: Label = $CanvasLayer/RemainingLabel
@onready var caught_label: Label = $CanvasLayer/CaughtLabel
@onready var health_container: HBoxContainer = $CanvasLayer/HealthContainer
@onready var difficulty_label: Label = $CanvasLayer/DifficultyLabel
@onready var game_state_label: Label = $CanvasLayer/GameStateLabel
@export var spawner_path: NodePath = "../KittenSpawner"
@export var player_path: NodePath = "../Player"
@export var heart_texture: Texture2D
@export var heart_empty_texture: Texture2D
@export var max_health: int = 3

var kittens_remaining: int = 0
var kittens_caught: int = 0
var current_health: int

func _ready() -> void:
	current_health = max_health
	create_health_hearts()

	var spawner = get_node_or_null(spawner_path)
	if spawner != null:
		kittens_remaining = spawner.spawn_count
		update_remaining_label()
		update_caught_label()
		spawner.kitten_spawned.connect(_on_kitten_spawned)
		spawner.spawning_started.connect(_on_spawning_started)
		spawner.difficulty_increased.connect(_on_difficulty_increased)

	var player = get_node_or_null(player_path)
	if player != null:
		player.kitten_caught.connect(_on_kitten_caught)

	# Show READY at game start, will stay until spawning begins
	game_state_label.text = "READY"
	game_state_label.visible = true

func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("ui_cancel"):
		get_tree().quit()

func flash_text(text: String, duration: float) -> void:
	game_state_label.text = text
	game_state_label.visible = true
	await get_tree().create_timer(duration).timeout
	game_state_label.visible = false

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
	kittens_caught += 1
	update_caught_label()

func update_remaining_label() -> void:
	remaining_label.text = "Remaining: %d" % kittens_remaining

func update_caught_label() -> void:
	caught_label.text = "Caught: %d" % kittens_caught
