extends Area2D

signal landed

@export var min_fall_speed: float = 200.0
@export var max_fall_speed: float = 400.0

var fall_speed: float

func _ready() -> void:
	fall_speed = randf_range(min_fall_speed, max_fall_speed)
	body_entered.connect(_on_body_entered)

func _process(delta: float) -> void:
	position.y += fall_speed * delta * GameState.fall_speed_multiplier

func _on_body_entered(body: Node) -> void:
	if body.is_in_group("ground"):
		landed.emit()
		queue_free()
