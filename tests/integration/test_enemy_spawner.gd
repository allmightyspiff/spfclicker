extends SpfTestCase
## Integration tests for 100-click unlock gate, EnemySpawner, GameManager steal/bounty, and GameScene wiring.

const GAME_SCENE_PATH: String = "res://scenes/game_scene.tscn"
const USER_SAVE_PATH: String = "user://savegame.json"

var _layer: Control = null
var _spawner: EnemySpawner = null


func before_each() -> void:
	_remove_user_save()
	GameManager.reset_score()
	_layer = Control.new()
	_layer.size = Vector2(1080.0, 1856.0)
	add_child(_layer)
	_spawner = EnemySpawner.new()
	_spawner.enemy_layer = _layer
	add_child(_spawner)


func after_each() -> void:
	if _spawner != null:
		_spawner.clear_enemies()
		remove_child(_spawner)
		_spawner.free()
		_spawner = null
	if _layer != null:
		for child: Node in _layer.get_children():
			_layer.remove_child(child)
			child.free()
		remove_child(_layer)
		_layer.free()
		_layer = null
	_remove_user_save()
	GameManager.reset_score()


## Verifies no enemies unlock or spawn below 100 total clicks, and all 3 unlock at >= 100 clicks.
func test_unlock_gate_at_100_clicks_persists_after_spending() -> void:
	GameManager.add_click(99)
	assert_eq(GameManager.total_clicks_earned, 99)
	assert_true(GameManager.get_unlocked_enemies().is_empty(), "locked below 100 clicks")

	_spawner.initial_spawn_delay = 0.05
	_spawner._process(0.2)
	assert_eq(_spawner.active_enemies.size(), 0, "spawner must not spawn below 100 clicks")

	GameManager.add_click(1)
	assert_eq(GameManager.total_clicks_earned, 100)
	assert_eq(GameManager.get_unlocked_enemies().size(), 3, "all 3 low-level ships unlock at 100 clicks")

	# Spend 60 clicks on an upgrade; enemies must remain unlocked because lifetime earned >= 100
	var auto_up: UpgradeSource = GameManager.get_upgrade_by_id("auto_clicker")
	assert_not_null(auto_up)
	assert_true(GameManager.buy_upgrade(auto_up))
	assert_eq(GameManager.score, 50)
	assert_eq(GameManager.get_unlocked_enemies().size(), 3, "enemies stay unlocked after spending clicks")

	_spawner._process(0.1)
	assert_eq(_spawner.active_enemies.size(), 1, "spawner spawns once unlocked")


## Verifies saving and loading preserves total_clicks_earned and enemies_destroyed.
func test_total_clicks_and_enemies_destroyed_save_roundtrip() -> void:
	GameManager.add_click(120)
	GameManager.reward_enemy_destroyed(25, 0)
	assert_eq(GameManager.total_clicks_earned, 145)
	assert_eq(GameManager.enemies_destroyed, 1)
	assert_true(GameManager.save_game())

	GameManager.reset_score()
	assert_eq(GameManager.total_clicks_earned, 0)
	assert_eq(GameManager.enemies_destroyed, 0)

	assert_true(GameManager.load_game())
	assert_eq(GameManager.total_clicks_earned, 145)
	assert_eq(GameManager.enemies_destroyed, 1)


## Verifies top and bottom spawns across all 3 ship types and full steal->destroy recovery flow.
func test_spawner_top_bottom_and_steal_then_destroy_returns_clicks() -> void:
	GameManager.add_click(100)
	var pirate_def: EnemyData = GameManager.get_enemy_definition_by_id("pirate_frigate")
	var corp_def: EnemyData = GameManager.get_enemy_definition_by_id("corporate_frigate")
	var saucer_def: EnemyData = GameManager.get_enemy_definition_by_id("alien_saucer")

	var e_top: Enemy = _spawner.spawn_enemy(pirate_def, 0)
	assert_true(e_top is PirateFrigate)
	assert_eq(e_top.spawn_edge, Enemy.SpawnEdge.TOP)
	assert_true(e_top.get_center_position().y < 0.0, "top edge spawns above playfield")

	var e_bot: Enemy = _spawner.spawn_enemy(corp_def, 1)
	assert_true(e_bot is CorporateFrigate)
	assert_eq(e_bot.spawn_edge, Enemy.SpawnEdge.BOTTOM)
	assert_true(e_bot.get_center_position().y > _layer.size.y, "bottom edge spawns below playfield")

	var e_saucer: Enemy = _spawner.spawn_enemy(saucer_def, 0)
	assert_true(e_saucer is AlienSaucer)

	# Force fast approach on e_top to test steal + return + bounty
	e_top.inbound_path.base_speed = 2000.0
	var score_before_steal: int = GameManager.score
	for _i: int in range(15):
		e_top._process(0.1)
	assert_eq(e_top.stolen_clicks, 15, "pirate steals 15 clicks")
	assert_eq(GameManager.score, score_before_steal - 15, "score reduced by stolen clicks")

	# Destroy pirate while carrying stolen clicks
	while not e_top.apply_click_damage(1):
		pass
	assert_eq(GameManager.score, score_before_steal + 25, "stolen clicks returned plus 25 bounty")
	assert_eq(GameManager.enemies_destroyed, 1)


## Verifies game_scene.tscn instantiates with EnemyLayer, EnemySpawner, and ExplosionPlayer wired.
func test_game_scene_enemy_nodes_wired() -> void:
	var packed: PackedScene = load(GAME_SCENE_PATH) as PackedScene
	assert_not_null(packed)
	var scene: Node2D = packed.instantiate() as Node2D
	assert_not_null(scene)
	add_child(scene)
	await get_tree().process_frame

	var enemy_layer: Control = scene.get_node_or_null("%EnemyLayer") as Control
	var spawner: EnemySpawner = scene.get_node_or_null("%EnemySpawner") as EnemySpawner
	var exp_player: AudioStreamPlayer = scene.get_node_or_null("%ExplosionPlayer") as AudioStreamPlayer

	assert_not_null(enemy_layer, "%EnemyLayer present")
	assert_not_null(spawner, "%EnemySpawner present")
	assert_not_null(exp_player, "%ExplosionPlayer present")
	assert_eq(spawner.enemy_layer, enemy_layer, "spawner wired to %EnemyLayer")
	assert_eq(enemy_layer.mouse_filter, Control.MOUSE_FILTER_IGNORE, "%EnemyLayer passes background clicks through")

	remove_child(scene)
	scene.free()


func _remove_user_save() -> void:
	if FileAccess.file_exists(USER_SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(USER_SAVE_PATH))
