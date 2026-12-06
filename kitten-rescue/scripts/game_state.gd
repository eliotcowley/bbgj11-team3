extends Node
## Global game state singleton. Holds values that many scenes need to read,
## such as the current fall-speed multiplier for power-up effects.

signal slow_time_started(duration: float)
signal slow_time_ended
signal spawn_rate_boost_started(duration: float)
signal spawn_rate_boost_ended
signal extend_basket_started(duration: float)
signal extend_basket_ended

## Slow-time power-up: how long it lasts (seconds).
@export var slow_time_duration: float = 30.0
## Slow-time power-up: multiplier for fall speed (0.5 = half speed).
@export var slow_time_multiplier: float = 0.5

## Increase-spawns power-up: how long it lasts (seconds).
@export var spawn_rate_boost_duration: float = 30.0
## Increase-spawns power-up: multiplier for spawn intervals (0.5 = twice as fast).
@export var spawn_rate_boost_multiplier: float = 0.33

## Extend-basket power-up: how long it lasts (seconds).
@export var extend_basket_duration: float = 15.0
## Extend-basket power-up: scale multiplier for the basket width (2.0 = double width).
@export var extend_basket_scale: float = 2.0

var fall_speed_multiplier: float = 1.0
var spawn_rate_multiplier: float = 1.0

var slow_time_timer: Timer
var spawn_rate_timer: Timer
var extend_basket_timer: Timer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Create internal timers so we don't rely on any scene node.
	slow_time_timer = Timer.new()
	slow_time_timer.one_shot = true
	slow_time_timer.timeout.connect(_on_slow_time_timeout)
	add_child(slow_time_timer)

	spawn_rate_timer = Timer.new()
	spawn_rate_timer.one_shot = true
	spawn_rate_timer.timeout.connect(_on_spawn_rate_timeout)
	add_child(spawn_rate_timer)

	extend_basket_timer = Timer.new()
	extend_basket_timer.one_shot = true
	extend_basket_timer.timeout.connect(_on_extend_basket_timeout)
	add_child(extend_basket_timer)

## Activate slow time. falling_object.gd reads fall_speed_multiplier every frame.
func activate_slow_time(duration: float = 30.0, multiplier: float = 0.5) -> void:
	fall_speed_multiplier = multiplier
	slow_time_timer.start(duration)
	slow_time_started.emit(duration)

func _on_slow_time_timeout() -> void:
	fall_speed_multiplier = 1.0
	slow_time_ended.emit()

## Activate spawn-rate boost. kitten_spawner.gd reads spawn_rate_multiplier when waiting.
func activate_spawn_rate_boost(duration: float = 30.0, multiplier: float = 0.5) -> void:
	spawn_rate_multiplier = multiplier
	spawn_rate_timer.start(duration)
	spawn_rate_boost_started.emit(duration)

func _on_spawn_rate_timeout() -> void:
	spawn_rate_multiplier = 1.0
	spawn_rate_boost_ended.emit()

## Activate extend-basket effect. player.gd reads the scale and scales the basket.
func activate_extend_basket(duration: float = 30.0, scale: float = 2.0) -> void:
	extend_basket_timer.start(duration)
	extend_basket_started.emit(duration)

func _on_extend_basket_timeout() -> void:
	extend_basket_ended.emit()

## Stop all active power-up timers and reset multipliers. Called when the game ends.
func clear_all_timers() -> void:
	if slow_time_timer.time_left > 0:
		slow_time_timer.stop()
		fall_speed_multiplier = 1.0
		GameState.slow_time_ended.emit()
	if spawn_rate_timer.time_left > 0:
		spawn_rate_timer.stop()
		spawn_rate_multiplier = 1.0
		GameState.spawn_rate_boost_ended.emit()
	if extend_basket_timer.time_left > 0:
		extend_basket_timer.stop()
		GameState.extend_basket_ended.emit()
