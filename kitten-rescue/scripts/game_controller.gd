extends Node2D

@onready var remaining_label: Label = $CanvasLayer/RemainingLabel
@onready var caught_label: Label = $CanvasLayer/CaughtLabel
@onready var health_container: HBoxContainer = $CanvasLayer/HealthContainer
@export var spawner_path: NodePath = "../KittenSpawner"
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

func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("ui_cancel"):
		get_tree().quit()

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

func update_remaining_label() -> void:
	remaining_label.text = "Remaining: %d" % kittens_remaining

func update_caught_label() -> void:
	caught_label.text = "Caught: %d" % kittens_caught
