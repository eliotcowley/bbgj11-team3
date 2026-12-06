extends Area2D
## Safety net. Moves left/right and catches falling objects.
## Emits signals only; the game system decides what they mean (score, health, ...).

signal kitten_caught
signal debris_hit
signal powerup_caught
signal heart_caught

@export var speed: float = 500.0
## Distance kept between the player's center and each screen edge.
@export var edge_margin: float = 130.0
## Combo popup ("x5") shown next to a caught kitten.
@export var combo_min_streak: int = 2     # first streak number that shows a popup
## Pixel font strip: 11 cells of 5x7 px in the order "x0123456789" (outline included).
@export var combo_digits: Texture2D  # empty = res://images/combo_digits.png
@export var combo_scale: float = 5.0      # same pixel size as the cats
@export var combo_time: float = 0.8       # seconds the popup is visible
@export var combo_rise: float = 24.0      # pixels it floats up while fading

@onready var visual: Node2D = $Visual
@onready var collision_shape: CollisionShape2D = $CollisionShape2D

var flash_tween: Tween
var _last_catch_x: float = 0.0  # x (relative to the net) where the last kitten sits
var _original_visual_scale_x: float
var _original_collision_scale_x: float

func _ready() -> void:
	area_entered.connect(_on_area_entered)
	_original_visual_scale_x = visual.scale.x
	_original_collision_scale_x = collision_shape.scale.x
	GameState.extend_basket_started.connect(_on_extend_basket_started)
	GameState.extend_basket_ended.connect(_on_extend_basket_ended)

func _physics_process(delta: float) -> void:
	var direction := Input.get_axis("move_left", "move_right")
	var screen_width := get_viewport_rect().size.x
	position.x = clampf(position.x + direction * speed * delta, edge_margin, screen_width - edge_margin)

func _on_area_entered(area: Area2D) -> void:
	if area.is_in_group("debris"):
		area.queue_free()
		_flash()
		debris_hit.emit()
	elif area.is_in_group("slow_time_powerups"):
		area.queue_free()
		GameState.activate_slow_time(GameState.slow_time_duration, GameState.slow_time_multiplier)
		powerup_caught.emit()
	elif area.is_in_group("increase_spawns_powerups"):
		area.queue_free()
		GameState.activate_spawn_rate_boost(GameState.spawn_rate_boost_duration, GameState.spawn_rate_boost_multiplier)
		powerup_caught.emit()
	elif area.is_in_group("extend_basket_powerups"):
		area.queue_free()
		GameState.activate_extend_basket(GameState.extend_basket_duration, GameState.extend_basket_scale)
		powerup_caught.emit()
	elif area.is_in_group("extra_hearts"):
		area.queue_free()
		heart_caught.emit()
	elif area.is_in_group("kittens"):
		# Kittens with a catch() play their caught animation on the blanket, then remove themselves.
		_last_catch_x = to_local(area.global_position).x
		if "caught_max_x" in area:
			_last_catch_x = clampf(_last_catch_x, -area.caught_max_x, area.caught_max_x)
		if area.has_method("catch"):
			area.catch(self)
		else:
			area.queue_free()
		kitten_caught.emit()

## Called by the game system after every catch/miss. Pops up a short "x5"
## at the top-left of the kitten that was just caught, then fades it away.
func show_streak(streak: int, _multiplier: int, _is_max: bool = false) -> void:
	if streak < combo_min_streak:
		return
	if combo_digits == null:
		combo_digits = load("res://images/combo_digits.png")
	var popup := Node2D.new()
	popup.scale = Vector2(combo_scale, combo_scale)
	popup.z_index = 2
	var text := "x%d" % streak
	var x := 0
	for ch in text:
		var cell := "x0123456789".find(ch)
		if cell < 0:
			continue
		var glyph := Sprite2D.new()
		glyph.texture = combo_digits
		glyph.centered = false
		glyph.region_enabled = true
		glyph.region_rect = Rect2(cell * 5, 0, 5, 7)
		glyph.position = Vector2(x, 0)
		popup.add_child(glyph)
		x += 5 if ch == "x" else 4  # outlines overlap by 1 px; a 1 px gap after the x
	var size := Vector2(x + 1, 7) * combo_scale
	# Caught kitten: 5x sprite centred 80 px above the net centre; its body's
	# top-left is about 35 px left of the kitten and 60 px above the net centre.
	var cat_top_left := Vector2(_last_catch_x - 35.0, -60.0)
	popup.position = cat_top_left - size + Vector2(8, 8)
	# Near the left screen edge: keep the text on screen.
	popup.position.x = maxf(popup.position.x, 8.0 - global_position.x)
	add_child(popup)
	var tween := popup.create_tween()
	tween.set_parallel(true)
	tween.tween_property(popup, "position:y", popup.position.y - combo_rise, combo_time)
	tween.tween_property(popup, "modulate:a", 0.0, combo_time * 0.5).set_delay(combo_time * 0.5)
	tween.chain().tween_callback(popup.queue_free)

func _flash() -> void:
	if flash_tween != null:
		flash_tween.kill()
	visual.modulate = Color(1, 0.3, 0.3)
	flash_tween = create_tween()
	flash_tween.tween_property(visual, "modulate", Color.WHITE, 0.3)

func _on_extend_basket_started(_duration: float) -> void:
	visual.scale.x = _original_visual_scale_x * GameState.extend_basket_scale
	collision_shape.scale.x = _original_collision_scale_x * GameState.extend_basket_scale

func _on_extend_basket_ended() -> void:
	visual.scale.x = _original_visual_scale_x
	collision_shape.scale.x = _original_collision_scale_x
