extends "res://scripts/falling_object.gd"
## Falling kitten with hand-drawn pixel-art animations.
## Each kitten picks a random falling animation and a slightly different
## animation speed so they don't all look the same.
## When caught it sits on the catcher, plays the caught animation, then fades out.

@export var fall_animations: Array[StringName] = [&"fall_1", &"fall_2", &"fall_3"]
@export var caught_animation: StringName = &"caught"
@export var min_anim_speed: float = 0.8   # 1.0 = the animation's normal fps
@export var max_anim_speed: float = 1.25
## Seconds the caught kitten stays on the blanket before fading.
@export var caught_time: float = 1.0
@export var fade_time: float = 0.4
## Y of the surface the kitten sits on, relative to the catcher (0 = inside the net, below its front lip).
@export var caught_surface_y: float = 0.0
## How far left/right of the catcher's centre a caught kitten may sit (keeps it inside the net).
@export var caught_max_x: float = 20.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

var caught := false

func _ready() -> void:
	super._ready()
	if fall_animations.is_empty():
		return
	var anim: StringName = fall_animations.pick_random()
	sprite.speed_scale = randf_range(min_anim_speed, max_anim_speed)
	sprite.play(anim)
	# Start on a random frame so kittens don't animate in sync.
	sprite.frame = randi() % sprite.sprite_frames.get_frame_count(anim)

## Called by the catcher (player.gd) when the kitten lands on the blanket.
func catch(catcher: Node2D = null) -> void:
	if caught:
		return
	caught = true
	fall_speed = 0.0
	remove_from_group("kittens")
	# Stop colliding so it can't be caught twice or count as missed.
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	sprite.speed_scale = 1.0
	sprite.play(caught_animation)
	if catcher != null:
		# Changing parents inside a physics callback isn't allowed, so do it next frame.
		_sit_on.call_deferred(catcher)
	var tween := create_tween()
	tween.tween_interval(caught_time)
	tween.tween_property(self, "modulate:a", 0.0, fade_time)
	tween.tween_callback(queue_free)

func _sit_on(catcher: Node2D) -> void:
	if not is_instance_valid(catcher):
		return
	reparent(catcher)  # ride along with the blanket
	# Caught frames have the cat's feet on the bottom row of the 32x32 cell.
	var feet_offset := 16.0 * sprite.scale.y
	position = Vector2(clampf(position.x, -caught_max_x, caught_max_x), caught_surface_y - feet_offset)
