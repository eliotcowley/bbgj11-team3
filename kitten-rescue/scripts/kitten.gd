extends "res://scripts/falling_object.gd"
## Falling kitten with hand-drawn pixel-art animations.
## Each kitten picks a random falling animation and a slightly different
## animation speed so they don't all look the same.

@export var fall_animations: Array[StringName] = [&"fall_1", &"fall_2", &"fall_3"]
@export var caught_animation: StringName = &"caught"
@export var min_anim_speed: float = 0.8   # 1.0 = the animation's normal fps
@export var max_anim_speed: float = 1.25

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

func _ready() -> void:
	super._ready()
	if fall_animations.is_empty():
		return
	var anim: StringName = fall_animations.pick_random()
	sprite.speed_scale = randf_range(min_anim_speed, max_anim_speed)
	sprite.play(anim)
	# Start on a random frame so kittens don't animate in sync.
	sprite.frame = randi() % sprite.sprite_frames.get_frame_count(anim)

## Ready for when catching is added: stops the kitten and plays the caught animation.
func catch() -> void:
	fall_speed = 0.0
	sprite.speed_scale = 1.0
	sprite.play(caught_animation)
