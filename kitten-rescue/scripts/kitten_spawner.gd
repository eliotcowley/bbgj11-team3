@tool
extends Node2D

signal kitten_spawned
signal kitten_missed
signal spawning_started
signal difficulty_increased
signal all_kittens_spawned

@export var cat_scene: PackedScene
@export var debris_scene: PackedScene
@export var slow_powerup_scene: PackedScene
@export var increase_spawns_scene: PackedScene
@export var extend_basket_scene: PackedScene
@export var extra_heart_scene: PackedScene
@export var spawn_count: int = 1000

@export_group("Debug")
## When true, overrides spawn_count with debug_spawn_count for quick end-game testing.
@export var debug_mode: bool = false
@export var debug_spawn_count: int = 100
@export_group("")

@export var building_path: NodePath = "../building"
@export var initial_delay: float = 3.0
@export var min_spawn_interval: float = 1.0
@export var max_spawn_interval: float = 3.0
@export var spawn_height_percent: float = 0.5
@export var debris_spawn_chance: float = 0.0
@export var slow_powerup_spawn_chance: float = 0.01
@export var increase_spawns_chance: float = 0.05
@export var extend_basket_chance: float = 0.01
@export var extra_heart_chance: float = 0.05
## Cat types are introduced gradually: unlock_animations[i] can appear once more than
## unlock_after[i] kittens have spawned. Default: kittens 1-10 fall_1 only, 11-20 add fall_2, 21+ add fall_3.
@export var unlock_animations: Array[StringName] = [&"fall_1", &"fall_2", &"fall_3"]
@export var unlock_after: Array[int] = [0, 10, 20]

@export var difficulty_every_n_spawns: int = 10
@export var min_spawn_interval_reduction: float = 0.00889
@export var max_spawn_interval_reduction: float = 0.02778
@export var debris_chance_increase: float = 0.00393
@export var max_debris_spawn_chance: float = 0.4
## Initial debris chance set after the first difficulty bump (at 10 kittens).
@export var debris_start_chance: float = 0.05
@export var min_spawn_interval_limit: float = 0.2
@export var max_spawn_interval_limit: float = 0.5

var current_min_spawn_interval: float
var current_max_spawn_interval: float
var current_debris_spawn_chance: float
var kitten_spawn_count: int = 0
var running: bool = true

func _ready() -> void:
	if Engine.is_editor_hint():
		return

	current_min_spawn_interval = min_spawn_interval
	current_max_spawn_interval = max_spawn_interval
	current_debris_spawn_chance = debris_spawn_chance

	await get_tree().create_timer(initial_delay).timeout
	spawning_started.emit()

	var building = get_node_or_null(building_path)
	if building == null:
		push_error("Building not found at path: ", building_path)
		return

	if cat_scene == null:
		push_error("Cat scene not assigned!")
		return

	var sprite = building.get_node_or_null("Sprite2D")
	if sprite == null:
		push_error("Building has no Sprite2D")
		return

	var texture_size: Vector2 = sprite.texture.get_size()
	var building_width: float = texture_size.x * sprite.scale.x
	var building_height: float = texture_size.y * sprite.scale.y

	var building_pos: Vector2 = building.global_position
	var spawn_height: float = building_height * spawn_height_percent

	while kitten_spawn_count < spawn_count:
		if not running:
			return

		# Random position across the building area (excluding bottom portion)
		var random_x := randf_range(
			building_pos.x - building_width / 2.0,
			building_pos.x + building_width / 2.0
		)
		var random_y := randf_range(
			building_pos.y - building_height / 2.0,
			building_pos.y - building_height / 2.0 + spawn_height
		)

		var spawned: Node2D
		var is_debris := false
		var is_powerup := false

		if slow_powerup_scene != null and randf() < slow_powerup_spawn_chance:
			spawned = slow_powerup_scene.instantiate() as Node2D
			is_powerup = true
		elif increase_spawns_scene != null and randf() < increase_spawns_chance:
			spawned = increase_spawns_scene.instantiate() as Node2D
			is_powerup = true
		elif extend_basket_scene != null and randf() < extend_basket_chance:
			spawned = extend_basket_scene.instantiate() as Node2D
			is_powerup = true
		elif extra_heart_scene != null and randf() < extra_heart_chance:
			spawned = extra_heart_scene.instantiate() as Node2D
			is_powerup = true
		elif debris_scene != null and randf() < current_debris_spawn_chance:
			spawned = debris_scene.instantiate() as Node2D
			is_debris = true
		else:
			spawned = cat_scene.instantiate() as Node2D
			spawned.add_to_group("kittens")
			spawned.landed.connect(kitten_missed.emit)
			kitten_spawn_count += 1
			if "fall_animations" in spawned:
				var unlocked: Array[StringName] = []
				for a in unlock_animations.size():
					if a >= unlock_after.size() or kitten_spawn_count > unlock_after[a]:
						unlocked.append(unlock_animations[a])
				if not unlocked.is_empty():
					spawned.fall_animations = unlocked
			kitten_spawned.emit()
			check_difficulty_increase()

		spawned.global_position = Vector2(random_x, random_y)
		get_parent().add_child(spawned)

		# Wait before spawning the next one
		var wait_time := randf_range(current_min_spawn_interval, current_max_spawn_interval) * GameState.spawn_rate_multiplier
		await get_tree().create_timer(wait_time).timeout

	all_kittens_spawned.emit()

func stop() -> void:
	running = false


func check_difficulty_increase() -> void:
	if kitten_spawn_count % difficulty_every_n_spawns == 0 and kitten_spawn_count > 0:
		current_min_spawn_interval = max(current_min_spawn_interval - min_spawn_interval_reduction, min_spawn_interval_limit)
		current_max_spawn_interval = max(current_max_spawn_interval - max_spawn_interval_reduction, max_spawn_interval_limit)
		if kitten_spawn_count == difficulty_every_n_spawns:
			current_debris_spawn_chance = debris_start_chance
		else:
			current_debris_spawn_chance = min(current_debris_spawn_chance + debris_chance_increase, max_debris_spawn_chance)
		difficulty_increased.emit()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		queue_redraw()


func _draw() -> void:
	if not Engine.is_editor_hint():
		return

	var building = get_node_or_null(building_path)
	if building == null:
		return

	var sprite = building.get_node_or_null("Sprite2D")
	if sprite == null or sprite.texture == null:
		return

	var texture_size: Vector2 = sprite.texture.get_size()
	var building_width: float = texture_size.x * sprite.scale.x
	var building_height: float = texture_size.y * sprite.scale.y
	var spawn_height: float = building_height * spawn_height_percent

	# Convert building global position to local position relative to this node
	var local_pos: Vector2 = to_local(building.global_position)
	var rect = Rect2(
		local_pos.x - building_width / 2.0,
		local_pos.y - building_height / 2.0,
		building_width,
		spawn_height
	)

	draw_rect(rect, Color.GREEN, false, 2.0)
