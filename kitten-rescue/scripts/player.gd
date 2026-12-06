extends Area2D
## Firefighters holding a blanket. Moves left/right and catches falling objects.
## Emits signals only; the game system decides what they mean (score, health, ...).

signal kitten_caught
signal debris_hit

@export var speed: float = 500.0
## Distance kept between the player's center and each screen edge.
@export var edge_margin: float = 130.0

@onready var visual: Node2D = $Visual
@onready var streak_label: Label = $StreakLabel

var flash_tween: Tween

func _ready() -> void:
	area_entered.connect(_on_area_entered)

func _physics_process(delta: float) -> void:
	var direction := Input.get_axis("move_left", "move_right")
	var screen_width := get_viewport_rect().size.x
	position.x = clampf(position.x + direction * speed * delta, edge_margin, screen_width - edge_margin)

func _on_area_entered(area: Area2D) -> void:
	if area.is_in_group("debris"):
		area.queue_free()
		_flash()
		debris_hit.emit()
	elif area.is_in_group("kittens"):
		area.queue_free()
		kitten_caught.emit()

## Called by the game system to display the current streak above the blanket.
func show_streak(streak: int, multiplier: int, is_max: bool = false) -> void:
	streak_label.visible = streak > 0
	streak_label.text = "Streak: %d" % streak
	if is_max:
		streak_label.text += " MAX"
	elif multiplier > 1:
		streak_label.text += " x%d" % multiplier

func _flash() -> void:
	if flash_tween != null:
		flash_tween.kill()
	visual.modulate = Color(1, 0.3, 0.3)
	flash_tween = create_tween()
	flash_tween.tween_property(visual, "modulate", Color.WHITE, 0.3)
