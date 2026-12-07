class_name EnemySpawner
extends Node
## Spawns unlocked enemy ships from top/bottom edges once the player reaches unlock thresholds.

signal enemy_spawned(enemy: Enemy)
signal enemy_stole_resource(enemy: Enemy, resource_id: String, amount: float, center_pos: Vector2)
signal enemy_attacked_infra(enemy: Enemy, target_infra: InfraUnit, damage: int, center_pos: Vector2)
signal enemy_destroyed(
	enemy: Enemy,
	bounty_resource_id: String,
	bounty: float,
	returned_resource_id: String,
	returned_amount: float,
	center_pos: Vector2
)
signal enemy_escaped(enemy: Enemy, stolen_resource_id: String, stolen_amount: float)

const EnemyData = preload("res://scripts/enemies/enemy_data.gd")
const EnemyScript = preload("res://scripts/enemies/enemy.gd")
const PirateFrigateScript = preload("res://scripts/enemies/pirate_frigate.gd")
const CorporateFrigateScript = preload("res://scripts/enemies/corporate_frigate.gd")
const AlienSaucerScript = preload("res://scripts/enemies/alien_saucer.gd")
const SiegeCorvetteScript = preload("res://scripts/enemies/siege_corvette.gd")

@export var enemy_layer: Control
@export var black_hole_node: Control
@export var infra_manager: InfraManager
@export var min_spawn_interval: float = 7.0
@export var max_spawn_interval: float = 13.0
@export var initial_spawn_delay: float = 2.5
@export var max_concurrent_enemies: int = 3
@export var steal_stop_radius: float = 65.0

var spawning_paused: bool = false
var active_enemies: Array[Enemy] = []

var _spawn_timer: float = 0.0
var _has_unlocked_yet: bool = false


func _process(delta: float) -> void:
	_prune_active_enemies()
	if spawning_paused or enemy_layer == null:
		return
	if active_enemies.size() >= max_concurrent_enemies:
		return

	var eligible: Array[EnemyData] = get_eligible_enemy_defs()
	if eligible.is_empty():
		_has_unlocked_yet = false
		return

	if not _has_unlocked_yet:
		_has_unlocked_yet = true
		_spawn_timer = initial_spawn_delay

	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		spawn_enemy()
		_spawn_timer = randf_range(min_spawn_interval, max_spawn_interval)


## Instantiates the concrete Enemy subclass for a given EnemyData id.
static func create_enemy_instance(data: EnemyData) -> Enemy:
	if data == null:
		return EnemyScript.new()
	match data.id:
		"pirate_frigate":
			return PirateFrigateScript.new()
		"corporate_frigate":
			return CorporateFrigateScript.new()
		"alien_saucer":
			return AlienSaucerScript.new()
		"siege_corvette":
			return SiegeCorvetteScript.new()
		_:
			return EnemyScript.new()


## Returns all enemy definitions unlocked for the player's current lifetime Matter.
func get_eligible_enemy_defs() -> Array[EnemyData]:
	return GameManager.get_unlocked_enemies()


## Chooses a random enemy definition weighted by `spawn_weight`.
func pick_random_enemy_def(defs: Array[EnemyData]) -> EnemyData:
	if defs.is_empty():
		return null
	var total_weight: float = 0.0
	for def: EnemyData in defs:
		total_weight += maxf(0.01, def.spawn_weight)
	var roll: float = randf_range(0.0, total_weight)
	var acc: float = 0.0
	for def: EnemyData in defs:
		acc += maxf(0.01, def.spawn_weight)
		if roll <= acc:
			return def
	return defs[defs.size() - 1]


## Spawns an enemy ship on `enemy_layer` from top or bottom edge.
func spawn_enemy(data: EnemyData = null, forced_edge: int = -1) -> Enemy:
	if enemy_layer == null:
		return null

	var chosen: EnemyData = data
	if chosen == null:
		var eligible: Array[EnemyData] = get_eligible_enemy_defs()
		chosen = pick_random_enemy_def(eligible)
	if chosen == null:
		return null

	var playfield_size: Vector2 = enemy_layer.size
	if playfield_size.x < 100.0 or playfield_size.y < 100.0:
		playfield_size = Vector2(1080.0, 1920.0)

	var bh_center: Vector2 = playfield_size * 0.5
	if black_hole_node != null and black_hole_node.is_inside_tree() and enemy_layer.is_inside_tree():
		if black_hole_node.size.x > 0.0 and black_hole_node.size.y > 0.0:
			var parent_ctrl: Control = black_hole_node.get_parent() as Control
			var layout_ready: bool = (
				parent_ctrl == null
				or parent_ctrl.size == Vector2.ZERO
				or black_hole_node.position != Vector2.ZERO
				or parent_ctrl.size.is_equal_approx(black_hole_node.size)
			)
			if layout_ready:
				var world_center: Vector2 = black_hole_node.get_global_transform() * (black_hole_node.size * 0.5)
				bh_center = enemy_layer.get_global_transform().affine_inverse() * world_center

	var edge: Enemy.SpawnEdge
	if forced_edge == 0:
		edge = EnemyScript.SpawnEdge.TOP
	elif forced_edge == 1:
		edge = EnemyScript.SpawnEdge.BOTTOM
	else:
		edge = EnemyScript.SpawnEdge.TOP if randi() % 2 == 0 else EnemyScript.SpawnEdge.BOTTOM

	var margin: float = maxf(90.0, chosen.sprite_size * 0.6)
	var max_x: float = maxf(margin, playfield_size.x - margin)
	var spawn_x: float = randf_range(margin, max_x)
	var edge_y: float = -chosen.sprite_size * 0.55 if edge == EnemyScript.SpawnEdge.TOP else playfield_size.y + chosen.sprite_size * 0.55
	var spawn_pos: Vector2 = Vector2(spawn_x, edge_y)

	var to_spawn: Vector2 = spawn_pos - bh_center
	var approach_dir: Vector2 = to_spawn.normalized() if to_spawn.length_squared() > 0.001 else Vector2.UP
	var target_pos: Vector2 = bh_center + approach_dir * steal_stop_radius

	var exit_x: float = clampf(spawn_x + randf_range(-120.0, 120.0), margin, max_x)
	var exit_pos: Vector2 = Vector2(exit_x, edge_y)

	var enemy: Enemy = create_enemy_instance(chosen)
	enemy.configure(chosen, edge, spawn_pos, target_pos, exit_pos, bh_center)

	if chosen.can_target_infra and infra_manager != null:
		var infra_target: InfraUnit = infra_manager.get_closest_unit(spawn_pos)
		if infra_target != null:
			enemy.target_infra = infra_target

	enemy.steal_attempted.connect(_on_enemy_steal_attempted)
	enemy.infra_attack_attempted.connect(_on_enemy_infra_attack_attempted)
	enemy.destroyed.connect(_on_enemy_destroyed)
	enemy.escaped.connect(_on_enemy_escaped)

	enemy_layer.add_child(enemy)
	active_enemies.append(enemy)
	enemy_spawned.emit(enemy)
	return enemy


## Removes and frees all active enemies cleanly.
func clear_enemies() -> void:
	for enemy: Enemy in active_enemies:
		if is_instance_valid(enemy):
			if enemy.get_parent() != null:
				enemy.get_parent().remove_child(enemy)
			enemy.free()
	active_enemies.clear()


func _prune_active_enemies() -> void:
	var kept: Array[Enemy] = []
	for enemy: Enemy in active_enemies:
		if is_instance_valid(enemy) and not enemy.is_queued_for_deletion():
			kept.append(enemy)
	active_enemies = kept


func _on_enemy_steal_attempted(enemy: Enemy, requested_amount: float) -> void:
	var res: Dictionary = GameManager.steal_resource(enemy.enemy_data.steal_resource_priority, requested_amount)
	var res_id: String = str(res.get("resource_id", "matter"))
	var actual: float = float(res.get("amount", 0.0))
	enemy.confirm_stolen_resource(res_id, actual)
	enemy_stole_resource.emit(enemy, res_id, actual, enemy.get_center_position())


func _on_enemy_infra_attack_attempted(enemy: Enemy, target_unit: InfraUnit, dmg: int) -> void:
	if target_unit != null and is_instance_valid(target_unit) and not target_unit.is_destroyed:
		target_unit.take_damage(dmg)
		enemy_attacked_infra.emit(enemy, target_unit, dmg, target_unit.get_center_position())


func _on_enemy_destroyed(
	enemy: Enemy,
	bounty_resource_id: String,
	bounty: float,
	returned_resource_id: String,
	returned_amount: float,
	center_pos: Vector2
) -> void:
	active_enemies.erase(enemy)
	GameManager.reward_enemy_destroyed(bounty_resource_id, bounty, returned_resource_id, returned_amount)
	enemy_destroyed.emit(enemy, bounty_resource_id, bounty, returned_resource_id, returned_amount, center_pos)


func _on_enemy_escaped(enemy: Enemy, stolen_resource_id: String, stolen_amount: float) -> void:
	active_enemies.erase(enemy)
	enemy_escaped.emit(enemy, stolen_resource_id, stolen_amount)
