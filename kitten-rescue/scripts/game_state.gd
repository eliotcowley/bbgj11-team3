extends Node
## Global game state singleton. Holds values that many scenes need to read,
## such as the current fall-speed multiplier for power-up effects.

signal slow_time_started(duration: float)
signal slow_time_ended

var fall_speed_multiplier: float = 1.0
var slow_time_timer: Timer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Create an internal timer so we don't rely on any scene node.
	slow_time_timer = Timer.new()
	slow_time_timer.one_shot = true
	slow_time_timer.timeout.connect(_on_slow_time_timeout)
	add_child(slow_time_timer)

## Activate slow time.  falling_object.gd reads fall_speed_multiplier every frame.
func activate_slow_time(duration: float = 30.0, multiplier: float = 0.5) -> void:
	fall_speed_multiplier = multiplier
	slow_time_timer.start(duration)
	slow_time_started.emit(duration)

func _on_slow_time_timeout() -> void:
	fall_speed_multiplier = 1.0
	slow_time_ended.emit()
