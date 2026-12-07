extends SpfTestCase
## Unit tests for Infrastructure definitions, +50% active scaling, healing, AutoMiner, Turret, and Trader.

const INFRA_JSON_PATH: String = "res://data/infrastructure.json"
const InfraData = preload("res://scripts/infra/infra_data.gd")
const InfraManager = preload("res://scripts/infra/infra_manager.gd")
const InfraUnit = preload("res://scripts/infra/infra_unit.gd")
const AutoMinerUnit = preload("res://scripts/infra/auto_miner.gd")
const TurretUnit = preload("res://scripts/infra/turret_unit.gd")
const TraderUnit = preload("res://scripts/infra/trader_unit.gd")
const Enemy = preload("res://scripts/enemies/enemy.gd")
const EnemyData = preload("res://scripts/enemies/enemy_data.gd")

var _host: Control = null


func before_each() -> void:
	GameManager.reset_game()
	_host = Control.new()
	_host.size = Vector2(1080.0, 1920.0)
	add_child(_host)


func after_each() -> void:
	if _host != null:
		for child: Node in _host.get_children():
			_host.remove_child(child)
			child.free()
		remove_child(_host)
		_host.free()
		_host = null
	GameManager.reset_game()


## Verifies infrastructure.json schema and +50% cost scaling per active unit (including drop on destruction).
func test_infra_json_and_fifty_percent_active_scaling() -> void:
	assert_true(FileAccess.file_exists(INFRA_JSON_PATH))
	assert_eq(GameManager.infra_definitions.size(), 3)

	var miner_def: InfraData = GameManager.get_infra_definition("auto_miner")
	assert_not_null(miner_def)
	assert_approx(miner_def.cost_multiplier, 1.5, 0.001)

	GameManager.add_resource("matter", 1000.0)
	assert_approx(float(GameManager.get_infra_cost("auto_miner")["matter"]), 75.0, 0.001)
	assert_true(GameManager.buy_infra("auto_miner"))
	assert_eq(GameManager.get_active_infra_count("auto_miner"), 1)
	assert_approx(float(GameManager.get_infra_cost("auto_miner")["matter"]), round(75.0 * 1.5), 0.001)

	assert_true(GameManager.buy_infra("auto_miner"))
	assert_eq(GameManager.get_active_infra_count("auto_miner"), 2)
	assert_approx(float(GameManager.get_infra_cost("auto_miner")["matter"]), round(75.0 * 2.25), 0.001)

	# Destruction reduces active count and cost scales back down
	GameManager.notify_infra_destroyed("auto_miner")
	assert_eq(GameManager.get_active_infra_count("auto_miner"), 1)
	assert_approx(float(GameManager.get_infra_cost("auto_miner")["matter"]), round(75.0 * 1.5), 0.001)


## Verifies InfraUnit health pool, click-to-heal clamping, damage, and destruction.
func test_infra_unit_health_damage_and_click_heal() -> void:
	var def: InfraData = GameManager.get_infra_definition("turret")
	var unit: TurretUnit = TurretUnit.new()
	unit.configure(def, 0, Vector2(540.0, 960.0), Vector2(1080.0, 1920.0))
	_host.add_child(unit)

	assert_eq(unit.current_hp, def.max_hp)
	assert_false(unit.take_damage(30))
	assert_eq(unit.current_hp, def.max_hp - 30)

	var healed: int = unit.heal(def.heal_per_click)
	assert_eq(healed, def.heal_per_click)
	assert_eq(unit.current_hp, def.max_hp - 30 + def.heal_per_click)

	# Over-healing clamps to max_hp
	unit.heal(999)
	assert_eq(unit.current_hp, def.max_hp)

	# Fatal damage destroys unit
	var destroyed_flag: Dictionary = {"hit": false}
	unit.destroyed.connect(func(_u: InfraUnit, _pos: Vector2) -> void:
		destroyed_flag["hit"] = true
	)
	assert_true(unit.take_damage(def.max_hp + 10))
	assert_true(unit.is_destroyed)
	assert_true(bool(destroyed_flag["hit"]))


## Verifies AutoMiner orbits the black hole and emits mining clicks at 1/second.
func test_auto_miner_orbit_and_cps() -> void:
	var def: InfraData = GameManager.get_infra_definition("auto_miner")
	var miner: AutoMinerUnit = AutoMinerUnit.new()
	miner.configure(def, 0, Vector2(540.0, 960.0), Vector2(1080.0, 1920.0))
	_host.add_child(miner)

	var start_pos: Vector2 = miner.get_center_position()
	var triggers: Dictionary = {"count": 0}
	miner.mining_click_triggered.connect(func(_u: AutoMinerUnit, _pos: Vector2) -> void:
		triggers["count"] = int(triggers["count"]) + 1
	)

	miner._process(0.5)
	assert_ne(miner.get_center_position(), start_pos, "AutoMiner moves along orbit")
	assert_eq(int(triggers["count"]), 0, "does not fire before 1.0s")

	miner._process(0.5)
	assert_eq(int(triggers["count"]), 1, "fires once at 1.0s")


## Verifies Turret targets the closest incoming enemy and clicks it at 1/second.
func test_turret_targets_closest_enemy_and_fires() -> void:
	var turret_def: InfraData = GameManager.get_infra_definition("turret")
	var turret: TurretUnit = TurretUnit.new()
	turret.configure(turret_def, 0, Vector2(540.0, 960.0), Vector2(1080.0, 1920.0))
	_host.add_child(turret)

	var enemy_def: EnemyData = GameManager.get_enemy_definition_by_id("pirate_frigate")
	var far_enemy: Enemy = Enemy.new()
	far_enemy.configure(enemy_def, Enemy.SpawnEdge.TOP, Vector2(540.0, 100.0), Vector2(540.0, 900.0), Vector2(540.0, 100.0), Vector2(540.0, 960.0))
	_host.add_child(far_enemy)

	var near_enemy: Enemy = Enemy.new()
	near_enemy.configure(enemy_def, Enemy.SpawnEdge.BOTTOM, turret.get_center_position() + Vector2(80.0, 0.0), Vector2(540.0, 900.0), Vector2(540.0, 1800.0), Vector2(540.0, 960.0))
	_host.add_child(near_enemy)

	var enemy_list: Array = [far_enemy, near_enemy]
	turret.enemy_provider = func() -> Array: return enemy_list

	assert_eq(turret.find_closest_enemy(), near_enemy, "turret locks onto closest enemy")
	var hp_before: int = near_enemy.current_hp
	turret._process(1.0)
	assert_eq(near_enemy.current_hp, hp_before - 1, "turret auto-clicks closest enemy for 1 damage")
	assert_eq(far_enemy.current_hp, enemy_def.max_hp, "far enemy untouched")


## Verifies Trader patrols to screen edge, sleeps 10s, returns, and delivers 25 clicks worth of Credits.
func test_trader_patrol_sleep_and_credit_payout() -> void:
	var trader_def: InfraData = GameManager.get_infra_definition("trader")
	var trader: TraderUnit = TraderUnit.new()
	trader.configure(trader_def, 0, Vector2(540.0, 960.0), Vector2(1080.0, 1920.0))
	_host.add_child(trader)

	var payouts: Array[float] = []
	trader.trade_completed.connect(func(_u: TraderUnit, clicks_eq: float, _pos: Vector2) -> void:
		payouts.append(GameManager.award_trader_payout(clicks_eq))
	)

	assert_eq(trader.patrol_state, TraderUnit.PatrolState.OUTBOUND)
	for _i: int in range(60):
		trader._process(0.2)
		if trader.patrol_state == TraderUnit.PatrolState.SLEEPING:
			break
	assert_eq(trader.patrol_state, TraderUnit.PatrolState.SLEEPING, "Trader enters 10s sleep at edge")

	# Sleep for 9.5s -> still sleeping
	trader._process(9.5)
	assert_eq(trader.patrol_state, TraderUnit.PatrolState.SLEEPING)

	# Finish 10s sleep -> RETURNING
	trader._process(0.6)
	assert_eq(trader.patrol_state, TraderUnit.PatrolState.RETURNING)

	for _j: int in range(60):
		trader._process(0.2)
		if not payouts.is_empty():
			break

	assert_eq(payouts.size(), 1, "Trader completed return trip")
	assert_approx(payouts[0], 25.0, 0.001, "25 clicks worth of Credits awarded")
	assert_approx(GameManager.get_resource("credits"), 25.0, 0.001)


## Verifies AutoMiner stays strictly centered on a rotated/scaled black hole and uses HD ship TextureRect.
func test_auto_miner_stays_centered_on_rotated_and_scaled_black_hole() -> void:
	var bh_node: Control = Control.new()
	bh_node.size = Vector2(130.0, 130.0)
	bh_node.pivot_offset = Vector2(65.0, 65.0)
	var true_center: Vector2 = Vector2(540.0, 918.0)
	bh_node.position = true_center - Vector2(65.0, 65.0)
	bh_node.rotation = 2.1
	bh_node.scale = Vector2(0.88, 0.88)
	_host.add_child(bh_node)

	var mgr: InfraManager = InfraManager.new()
	mgr.infra_layer = _host
	mgr.black_hole_node = bh_node
	_host.add_child(mgr)

	var resolved: Vector2 = mgr.resolve_black_hole_center()
	assert_approx(resolved.x, true_center.x, 0.5, "resolved X matches invariant black hole center")
	assert_approx(resolved.y, true_center.y, 0.5, "resolved Y matches invariant black hole center")

	var miner_def: InfraData = GameManager.get_infra_definition("auto_miner")
	assert_not_null(miner_def)
	var miner: AutoMinerUnit = mgr.spawn_unit(miner_def) as AutoMinerUnit
	assert_not_null(miner)

	# Verify HD cel-shaded TextureRect ship sprite
	var ship_tex_rect: TextureRect = null
	for child: Node in miner.get_children():
		if child is TextureRect:
			ship_tex_rect = child as TextureRect
			break
	assert_not_null(ship_tex_rect, "AutoMinerUnit creates TextureRect ship sprite")
	assert_not_null(ship_tex_rect.texture, "AutoMinerUnit loads auto_miner.png texture")
	assert_eq(ship_tex_rect.texture_filter, CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)

	# Step across a full orbit while black hole rotates/bounces; orbit radius must stay invariant
	for step_i: int in range(12):
		bh_node.rotation += 0.45
		bh_node.scale = Vector2(0.92, 0.92) if step_i % 2 == 0 else Vector2.ONE
		mgr._process(0.5)
		miner._process(0.5)
		var dist: float = miner.get_center_position().distance_to(true_center)
		assert_approx(dist, miner_def.orbit_radius, 0.5, "orbit radius invariant at step %d" % step_i)

	mgr.clear_units()
