extends "res://scripts/falling_object.gd"
## Falling kitten with hand-drawn pixel-art animations.
## Each kitten picks a random falling animation and a slightly different
## animation speed so they don't all look the same.
## When caught it sits on the catcher, plays the caught animation, then fades out.
## When missed it lands on the floor and runs off the nearest screen edge.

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

## Missed kitten: runs off the nearest screen edge with run_animation.
## If pause_before_run is on, it first plays missed_animation (land + startled, not looping).
@export var pause_before_run: bool = false
@export var missed_animation: StringName = &"missed"
@export var run_animation: StringName = &"run"
## Screen y the missed kitten's feet stand on (the pavement; the net's base is at 930).
@export var floor_y: float = 930.0
@export var run_speed: float = 300.0  # px/s
## Missed kittens are moved just before this sibling node so they draw behind it (the net).
@export var draw_behind: NodePath = ^"../Player"

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

var caught := false
var missed := false
var _run_dir := 0.0  # -1 left, 1 right, 0 = not running yet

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

func _process(delta: float) -> void:
	super._process(delta)
	if _run_dir != 0.0:
		position.x += _run_dir * run_speed * delta
		var margin := 16.0 * sprite.scale.x
		if position.x < -margin or position.x > get_viewport_rect().size.x + margin:
			queue_free()

## Replaces falling_object's "free on hitting the ground": still emits landed (counts as a miss),
## but the kitten stays and runs away.
func _on_body_entered(body: Node) -> void:
	if caught or missed or not body.is_in_group("ground"):
		return
	missed = true
	fall_speed = 0.0
	remove_from_group("kittens")
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	landed.emit()
	_run_away.call_deferred()

func _run_away() -> void:
	# Missed frames have the cat's feet on the bottom row of the 32x32 cell.
	global_position.y = floor_y - 16.0 * sprite.scale.y
	var behind := get_node_or_null(draw_behind)
	if behind != null and behind.get_parent() == get_parent() and get_index() > behind.get_index():
		get_parent().move_child(self, behind.get_index())
	# The art faces right; run to the nearer edge.
	var dir := -1.0 if global_position.x < get_viewport_rect().size.x * 0.5 else 1.0
	sprite.flip_h = dir < 0.0
	sprite.speed_scale = 1.0
	if pause_before_run:
		sprite.play(missed_animation)
		await sprite.animation_finished
	sprite.play(run_animation)
	_run_dir = dir
