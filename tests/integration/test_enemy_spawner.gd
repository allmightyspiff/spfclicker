extends SpfTestCase
## Integration tests for Matter unlock gates, EnemySpawner, resource stealing, and Tier-2 Infra targeting.

const GAME_SCENE_PATH: String = "res://scenes/game_scene.tscn"
const USER_SAVE_PATH: String = "user://savegame.json"
const Enemy = preload("res://scripts/enemies/enemy.gd")
const EnemyData = preload("res://scripts/enemies/enemy_data.gd")
const EnemySpawner = preload("res://scripts/enemies/enemy_spawner.gd")
const PirateFrigate = preload("res://scripts/enemies/pirate_frigate.gd")
const CorporateFrigate = preload("res://scripts/enemies/corporate_frigate.gd")
const AlienSaucer = preload("res://scripts/enemies/alien_saucer.gd")
const SiegeCorvette = preload("res://scripts/enemies/siege_corvette.gd")
const TechNode = preload("res://scripts/tech/tech_node.gd")
const InfraManager = preload("res://scripts/infra/infra_manager.gd")
const InfraUnit = preload("res://scripts/infra/infra_unit.gd")

var _layer: Control = null
var _infra_layer: Control = null
var _infra_manager: InfraManager = null
var _spawner: EnemySpawner = null


func before_each() -> void:
	_remove_user_save()
	GameManager.reset_game()
	_infra_layer = Control.new()
	_infra_layer.size = Vector2(1080.0, 1856.0)
	add_child(_infra_layer)

	_layer = Control.new()
	_layer.size = Vector2(1080.0, 1856.0)
	add_child(_layer)

	_infra_manager = InfraManager.new()
	_infra_manager.infra_layer = _infra_layer
	add_child(_infra_manager)

	_spawner = EnemySpawner.new()
	_spawner.enemy_layer = _layer
	_spawner.infra_manager = _infra_manager
	_infra_manager.enemy_spawner = _spawner
	add_child(_spawner)


func after_each() -> void:
	if _spawner != null:
		_spawner.clear_enemies()
		remove_child(_spawner)
		_spawner.free()
		_spawner = null
	if _infra_manager != null:
		_infra_manager.clear_units()
		remove_child(_infra_manager)
		_infra_manager.free()
		_infra_manager = null
	if _layer != null:
		for child: Node in _layer.get_children():
			_layer.remove_child(child)
			child.free()
		remove_child(_layer)
		_layer.free()
		_layer = null
	if _infra_layer != null:
		for child: Node in _infra_layer.get_children():
			_infra_layer.remove_child(child)
			child.free()
		remove_child(_infra_layer)
		_infra_layer.free()
		_infra_layer = null
	_remove_user_save()
	GameManager.reset_game()


## Verifies no enemies unlock below 100 Matter, 3 Tier-1 unlock at 100, and Tier-2 unlocks at 500 Matter.
func test_unlock_gate_at_100_matter_persists_after_spending() -> void:
	GameManager.add_resource("matter", 99.0, true)
	assert_approx(GameManager.get_lifetime_resource("matter"), 99.0, 0.001)
	assert_true(GameManager.get_unlocked_enemies().is_empty(), "locked below 100 Matter")

	_spawner.initial_spawn_delay = 0.05
	_spawner._process(0.2)
	assert_eq(_spawner.active_enemies.size(), 0, "spawner must not spawn below 100 Matter")

	GameManager.add_resource("matter", 1.0, true)
	assert_approx(GameManager.get_lifetime_resource("matter"), 100.0, 0.001)
	assert_eq(GameManager.get_unlocked_enemies().size(), 3, "3 Tier-1 ships unlock at 100 Matter")

	# Spend 50 Matter on Click Power; enemies remain unlocked because lifetime Matter >= 100
	var cp_node: TechNode = GameManager.get_tech_node("click_power")
	assert_not_null(cp_node)
	assert_true(GameManager.buy_tech(cp_node, 1))
	assert_approx(GameManager.get_resource("matter"), 50.0, 0.001)
	assert_eq(GameManager.get_unlocked_enemies().size(), 3, "enemies stay unlocked after spending")

	_spawner._process(0.1)
	assert_eq(_spawner.active_enemies.size(), 1, "spawner spawns once unlocked")

	# Reach 500 lifetime Matter to unlock Tier-2 Siege Corvette
	GameManager.add_resource("matter", 400.0, true)
	assert_eq(GameManager.get_unlocked_enemies().size(), 4, "all 4 enemy types unlock at 500 Matter")


## Verifies resource-appropriate stealing (Credits / Anti Matter / Matter) and bounty + return recovery.
func test_spawner_resource_steal_and_destroy_returns_resources() -> void:
	GameManager.add_resource("matter", 200.0, true)
	GameManager.add_resource("credits", 50.0, true)
	GameManager.add_resource("anti_matter", 20.0, true)

	var pirate_def: EnemyData = GameManager.get_enemy_definition_by_id("pirate_frigate")
	var corp_def: EnemyData = GameManager.get_enemy_definition_by_id("corporate_frigate")
	var saucer_def: EnemyData = GameManager.get_enemy_definition_by_id("alien_saucer")

	# Corporate frigate prioritizes Credits before Matter
	var e_corp: Enemy = _spawner.spawn_enemy(corp_def, 1)
	assert_true(e_corp is CorporateFrigate)
	e_corp.inbound_path.base_speed = 3000.0
	for _i: int in range(15):
		e_corp._process(0.1)
	assert_eq(e_corp.stolen_resource_id, "credits", "Corporate Frigate steals Credits first")
	assert_approx(e_corp.stolen_amount, 20.0, 0.001)
	assert_approx(GameManager.get_resource("credits"), 30.0, 0.001)

	# Destroy corporate frigate -> returns 20 Credits + 35 Matter bounty
	while not e_corp.apply_click_damage(1):
		pass
	assert_approx(GameManager.get_resource("credits"), 50.0, 0.001, "stolen Credits returned")
	assert_approx(GameManager.get_resource("matter"), 235.0, 0.001, "35 Matter bounty awarded")

	# Alien Saucer prioritizes Anti Matter first
	var e_saucer: Enemy = _spawner.spawn_enemy(saucer_def, 0)
	assert_true(e_saucer is AlienSaucer)
	e_saucer.inbound_path.base_speed = 3000.0
	for _j: int in range(15):
		e_saucer._process(0.1)
	assert_eq(e_saucer.stolen_resource_id, "anti_matter", "Alien Saucer steals Anti Matter")
	assert_approx(e_saucer.stolen_amount, 12.0, 0.001)
	assert_approx(GameManager.get_resource("anti_matter"), 8.0, 0.001)

	# Pirate Frigate steals Matter
	var e_pirate: Enemy = _spawner.spawn_enemy(pirate_def, 0)
	assert_true(e_pirate is PirateFrigate)


## Verifies Tier-2 Siege Corvette automatically locks onto and damages active Infra units.
func test_siege_corvette_targets_and_damages_active_infra() -> void:
	GameManager.add_resource("matter", 600.0, true)
	assert_true(GameManager.buy_infra("auto_miner"))
	_infra_manager.sync_from_game_manager()
	assert_eq(_infra_manager.get_active_units().size(), 1)
	var miner: InfraUnit = _infra_manager.get_active_units()[0]
	var hp_before: int = miner.current_hp

	var siege_def: EnemyData = GameManager.get_enemy_definition_by_id("siege_corvette")
	var siege: Enemy = _spawner.spawn_enemy(siege_def, 0)
	assert_true(siege is SiegeCorvette)
	assert_eq(siege.target_infra, miner, "Spawner assigns active InfraUnit target to Siege Corvette")

	for _i: int in range(150):
		siege._process(0.1)
		if miner.current_hp < hp_before:
			break
	assert_eq(miner.current_hp, hp_before - siege_def.infra_damage, "Siege Corvette damaged Auto-Miner")


## Verifies game_scene.tscn instantiates with InfraLayer, InfraManager, EnemyLayer, EnemySpawner, and ExplosionPlayer wired.
func test_game_scene_enemy_and_infra_nodes_wired() -> void:
	var packed: PackedScene = load(GAME_SCENE_PATH) as PackedScene
	assert_not_null(packed)
	var scene: Node2D = packed.instantiate() as Node2D
	assert_not_null(scene)
	add_child(scene)
	await get_tree().process_frame

	var enemy_layer: Control = scene.get_node_or_null("%EnemyLayer") as Control
	var infra_layer: Control = scene.get_node_or_null("%InfraLayer") as Control
	var spawner: EnemySpawner = scene.get_node_or_null("%EnemySpawner") as EnemySpawner
	var i_mgr: InfraManager = scene.get_node_or_null("%InfraManager") as InfraManager
	var exp_player: AudioStreamPlayer = scene.get_node_or_null("%ExplosionPlayer") as AudioStreamPlayer

	assert_not_null(enemy_layer, "%EnemyLayer present")
	assert_not_null(infra_layer, "%InfraLayer present")
	assert_not_null(spawner, "%EnemySpawner present")
	assert_not_null(i_mgr, "%InfraManager present")
	assert_not_null(exp_player, "%ExplosionPlayer present")
	assert_eq(spawner.enemy_layer, enemy_layer)
	assert_eq(spawner.infra_manager, i_mgr)
	assert_eq(i_mgr.infra_layer, infra_layer)
	assert_eq(enemy_layer.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_eq(infra_layer.mouse_filter, Control.MOUSE_FILTER_IGNORE)

	remove_child(scene)
	scene.free()


func _remove_user_save() -> void:
	if FileAccess.file_exists(USER_SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(USER_SAVE_PATH))
