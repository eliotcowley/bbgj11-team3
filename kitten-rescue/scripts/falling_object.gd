extends Area2D

@export var min_fall_speed: float = 200.0
@export var max_fall_speed: float = 400.0
@export var min_x_speed: float = -100.0
@export var max_x_speed: float = 100.0

var fall_speed: float
var x_speed: float

func _ready() -> void:
	fall_speed = randf_range(min_fall_speed, max_fall_speed)
	x_speed = randf_range(min_x_speed, max_x_speed)
	body_entered.connect(_on_body_entered)

func _process(delta: float) -> void:
	position.x += x_speed * delta
	position.y += fall_speed * delta

func _on_body_entered(body: Node) -> void:
	if body.is_in_group("ground"):
		queue_free()
