class_name InfraManager
extends Node
## Spawns, tracks, and coordinates friendly Infrastructure units on the playfield.

signal unit_spawned(unit: InfraUnit)
signal unit_healed(unit: InfraUnit, amount: int, center_pos: Vector2)
signal unit_damaged(unit: InfraUnit, amount: int, center_pos: Vector2)
signal unit_destroyed(unit: InfraUnit, center_pos: Vector2)
signal trader_returned(unit: TraderUnit, credits_earned: float, center_pos: Vector2)
signal auto_miner_clicked(unit: AutoMinerUnit, click_result: Dictionary, center_pos: Vector2)

const InfraData = preload("res://scripts/infra/infra_data.gd")
const InfraUnitScript = preload("res://scripts/infra/infra_unit.gd")
const AutoMinerScript = preload("res://scripts/infra/auto_miner.gd")
const TurretScript = preload("res://scripts/infra/turret_unit.gd")
const TraderScript = preload("res://scripts/infra/trader_unit.gd")

@export var infra_layer: Control
@export var black_hole_node: Control
@export var enemy_spawner: Node

var active_units: Array[InfraUnit] = []


## Instantiates the concrete InfraUnit subclass for `data.id`.
static func create_infra_instance(data: InfraData) -> InfraUnit:
	if data == null:
		return InfraUnitScript.new()
	match data.id:
		"auto_miner":
			return AutoMinerScript.new()
		"turret":
			return TurretScript.new()
		"trader":
			return TraderScript.new()
		_:
			return InfraUnitScript.new()


## Synchronizes active spawned units with `GameManager.active_infra_counts`.
func sync_from_game_manager() -> void:
	_prune_units()
	if infra_layer == null:
		return

	for def: InfraData in GameManager.infra_definitions:
		var target_count: int = GameManager.get_active_infra_count(def.id)
		var current_count: int = get_active_count_for_id(def.id)
		while current_count < target_count:
			spawn_unit(def)
			current_count += 1


## Spawns a single Infrastructure unit onto `infra_layer`.
func spawn_unit(data: InfraData) -> InfraUnit:
	if infra_layer == null or data == null:
		return null

	var playfield_size: Vector2 = infra_layer.size
	if playfield_size.x < 100.0 or playfield_size.y < 100.0:
		playfield_size = Vector2(1080.0, 1920.0)

	var bh_center: Vector2 = playfield_size * 0.5
	if black_hole_node != null and black_hole_node.size.x > 0.0 and black_hole_node.size.y > 0.0:
		bh_center = black_hole_node.get_global_rect().get_center() - infra_layer.global_position

	var slot: int = get_active_count_for_id(data.id)
	var unit: InfraUnit = create_infra_instance(data)
	unit.configure(data, slot, bh_center, playfield_size)
	unit.healed.connect(_on_unit_healed)
	unit.damaged.connect(_on_unit_damaged)
	unit.destroyed.connect(_on_unit_destroyed)

	if unit is AutoMinerUnit:
		(unit as AutoMinerUnit).mining_click_triggered.connect(_on_auto_miner_clicked)
	elif unit is TurretUnit:
		(unit as TurretUnit).enemy_provider = Callable(self, "_get_active_enemies")
	elif unit is TraderUnit:
		(unit as TraderUnit).trade_completed.connect(_on_trader_trade_completed)

	infra_layer.add_child(unit)
	active_units.append(unit)
	unit_spawned.emit(unit)
	return unit


## Returns all currently alive Infrastructure units.
func get_active_units() -> Array[InfraUnit]:
	_prune_units()
	return active_units.duplicate()


## Returns the active unit count for a specific Infrastructure class ID.
func get_active_count_for_id(infra_id: String) -> int:
	_prune_units()
	var total: int = 0
	for u: InfraUnit in active_units:
		if u.infra_data != null and u.infra_data.id == infra_id:
			total += 1
	return total


## Returns the closest alive Infrastructure unit to `pos`, or null.
func get_closest_unit(pos: Vector2) -> InfraUnit:
	_prune_units()
	var best: InfraUnit = null
	var best_dist: float = INF
	for u: InfraUnit in active_units:
		var d_sq: float = pos.distance_squared_to(u.get_center_position())
		if d_sq < best_dist:
			best_dist = d_sq
			best = u
	return best


## Removes and frees all active Infrastructure units.
func clear_units() -> void:
	for unit: InfraUnit in active_units:
		if is_instance_valid(unit):
			if unit.get_parent() != null:
				unit.get_parent().remove_child(unit)
			unit.free()
	active_units.clear()


func _get_active_enemies() -> Array:
	if enemy_spawner != null and "active_enemies" in enemy_spawner:
		return enemy_spawner.get("active_enemies") as Array
	return []


func _prune_units() -> void:
	var kept: Array[InfraUnit] = []
	for u: InfraUnit in active_units:
		if is_instance_valid(u) and not u.is_queued_for_deletion() and not u.is_destroyed:
			kept.append(u)
	active_units = kept


func _on_unit_healed(unit: InfraUnit, amount: int, _cur_hp: int, _max_hp: int) -> void:
	unit_healed.emit(unit, amount, unit.get_center_position())


func _on_unit_damaged(unit: InfraUnit, amount: int, _cur_hp: int, _max_hp: int) -> void:
	unit_damaged.emit(unit, amount, unit.get_center_position())


func _on_unit_destroyed(unit: InfraUnit, center_pos: Vector2) -> void:
	active_units.erase(unit)
	if unit.infra_data != null:
		GameManager.notify_infra_destroyed(unit.infra_data.id)
	unit_destroyed.emit(unit, center_pos)


func _on_auto_miner_clicked(unit: AutoMinerUnit, center_pos: Vector2) -> void:
	var result: Dictionary = GameManager.perform_click(false)
	auto_miner_clicked.emit(unit, result, center_pos)


func _on_trader_trade_completed(unit: TraderUnit, clicks_equivalent: float, center_pos: Vector2) -> void:
	var credits_earned: float = GameManager.award_trader_payout(clicks_equivalent)
	trader_returned.emit(unit, credits_earned, center_pos)
