extends SpfTestCase
## Unit tests for Enemy state machine, resource stealing, Infra targeting, subclasses, and explosion FX.

const Enemy = preload("res://scripts/enemies/enemy.gd")
const EnemyData = preload("res://scripts/enemies/enemy_data.gd")
const PirateFrigate = preload("res://scripts/enemies/pirate_frigate.gd")
const CorporateFrigate = preload("res://scripts/enemies/corporate_frigate.gd")
const AlienSaucer = preload("res://scripts/enemies/alien_saucer.gd")
const SiegeCorvette = preload("res://scripts/enemies/siege_corvette.gd")
const EnemyExplosion = preload("res://scripts/enemies/enemy_explosion.gd")
const InfraData = preload("res://scripts/infra/infra_data.gd")
const AutoMinerUnit = preload("res://scripts/infra/auto_miner.gd")

var _host: Control = null


func before_each() -> void:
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


## Verifies Enemy transitions APPROACHING -> STEALING -> ESCAPING -> escaped when unclicked.
func test_enemy_lifecycle_approach_steal_escape() -> void:
	var def: EnemyData = EnemyData.from_dict({
		"id": "pirate_frigate",
		"display_name": "Pirate Frigate",
		"max_hp": 3,
		"speed": 500.0,
		"steal_amount": 15.0,
		"bounty": 25.0,
		"steal_resource_priority": ["matter"],
		"bounty_resource_id": "matter",
		"path_type": "straight",
		"evasion_type": "none",
		"steal_duration": 0.2,
		"sprite_size": 116.0,
		"texture_path": "res://textures/enemies/pirate_frigate.png",
	})

	var enemy: Enemy = PirateFrigate.new()
	var spawn_pos: Vector2 = Vector2(540.0, -50.0)
	var target_pos: Vector2 = Vector2(540.0, 450.0)
	var exit_pos: Vector2 = Vector2(540.0, -50.0)
	enemy.configure(def, Enemy.SpawnEdge.TOP, spawn_pos, target_pos, exit_pos, Vector2(540.0, 960.0))
	_host.add_child(enemy)

	var events: Dictionary = {"steal_req": 0.0, "escaped_res": "", "escaped_amt": -1.0}
	enemy.steal_attempted.connect(func(_e: Enemy, amt: float) -> void:
		events["steal_req"] = amt
		enemy.confirm_stolen_resource("matter", amt)
	)
	enemy.escaped.connect(func(_e: Enemy, res_id: String, amt: float) -> void:
		events["escaped_res"] = res_id
		events["escaped_amt"] = amt
	)

	assert_eq(enemy.state, Enemy.State.APPROACHING)
	for _i: int in range(15):
		enemy._process(0.1)
	assert_approx(float(events["steal_req"]), 15.0, 0.001, "enemy attempts steal at target")
	assert_approx(enemy.stolen_amount, 15.0, 0.001, "confirmed stolen amount stored")

	for _j: int in range(5):
		enemy._process(0.1)
	assert_eq(enemy.state, Enemy.State.ESCAPING)

	for _k: int in range(15):
		if is_instance_valid(enemy) and not enemy.is_queued_for_deletion():
			enemy._process(0.1)
	assert_eq(str(events["escaped_res"]), "matter")
	assert_approx(float(events["escaped_amt"]), 15.0, 0.001)


## Verifies clicking destroys an enemy and reports bounty + stolen resources for return.
func test_enemy_click_damage_and_destroy_returns_bounty_and_stolen() -> void:
	var def: EnemyData = EnemyData.from_dict({
		"id": "corporate_frigate",
		"display_name": "Corporate Frigate",
		"max_hp": 2,
		"speed": 400.0,
		"steal_amount": 20.0,
		"bounty": 35.0,
		"steal_resource_priority": ["credits", "matter"],
		"bounty_resource_id": "matter",
		"steal_duration": 0.2,
		"sprite_size": 120.0,
		"texture_path": "res://textures/enemies/corporate_frigate.png",
	})
	var enemy: Enemy = CorporateFrigate.new()
	enemy.configure(def, Enemy.SpawnEdge.BOTTOM, Vector2(540.0, 1200.0), Vector2(540.0, 900.0), Vector2(540.0, 1200.0), Vector2(540.0, 800.0))
	_host.add_child(enemy)

	var result: Dictionary = {"destroyed": false, "bounty_res": "", "bounty": 0.0, "ret_res": "", "ret_amt": 0.0}
	enemy.destroyed.connect(func(_e: Enemy, b_res: String, b: float, r_res: String, r_amt: float, _pos: Vector2) -> void:
		result["destroyed"] = true
		result["bounty_res"] = b_res
		result["bounty"] = b
		result["ret_res"] = r_res
		result["ret_amt"] = r_amt
	)

	enemy.confirm_stolen_resource("credits", 20.0)
	assert_false(enemy.apply_click_damage(1), "first click reduces HP to 1")
	assert_eq(enemy.current_hp, 1)
	assert_true(enemy.apply_click_damage(1), "second click destroys enemy")
	assert_eq(enemy.state, Enemy.State.DESTROYED)
	assert_true(bool(result["destroyed"]), "destroyed signal emitted")
	assert_eq(str(result["bounty_res"]), "matter")
	assert_approx(float(result["bounty"]), 35.0, 0.001)
	assert_eq(str(result["ret_res"]), "credits")
	assert_approx(float(result["ret_amt"]), 20.0, 0.001)


## Verifies Tier-2 SiegeCorvette chases and attacks an assigned InfraUnit.
func test_enemy_targets_and_attacks_infra_unit() -> void:
	var miner_def: InfraData = GameManager.get_infra_definition("auto_miner")
	var miner: AutoMinerUnit = AutoMinerUnit.new()
	miner.configure(miner_def, 0, Vector2(540.0, 960.0), Vector2(1080.0, 1920.0))
	_host.add_child(miner)

	var siege_def: EnemyData = GameManager.get_enemy_definition_by_id("siege_corvette")
	var siege: Enemy = SiegeCorvette.new()
	siege.configure(siege_def, Enemy.SpawnEdge.TOP, miner.get_center_position() + Vector2(0.0, -100.0), Vector2(540.0, 900.0), Vector2(540.0, -100.0), Vector2(540.0, 960.0))
	siege.target_infra = miner
	_host.add_child(siege)

	var atk_state: Dictionary = {"hit": false, "dmg": 0}
	siege.infra_attack_attempted.connect(func(_e: Enemy, target: InfraUnit, dmg: int) -> void:
		atk_state["hit"] = true
		atk_state["dmg"] = dmg
		target.take_damage(dmg)
	)

	var hp_before: int = miner.current_hp
	for _i: int in range(25):
		siege._process(0.1)
		if bool(atk_state["hit"]):
			break

	assert_true(bool(atk_state["hit"]), "SiegeCorvette attacked targeted InfraUnit")
	assert_eq(int(atk_state["dmg"]), siege_def.infra_damage)
	assert_eq(miner.current_hp, hp_before - siege_def.infra_damage)


## Verifies all ship subclasses use HD mipmap filtering, >= 96x96 touch targets, and explosion FX.
func test_ship_subclasses_filtering_touch_target_and_explosion() -> void:
	var ships: Array[Enemy] = [PirateFrigate.new(), CorporateFrigate.new(), AlienSaucer.new(), SiegeCorvette.new()]
	var ids: Array[String] = ["pirate_frigate", "corporate_frigate", "alien_saucer", "siege_corvette"]

	for i: int in range(ships.size()):
		var ship: Enemy = ships[i]
		var def: EnemyData = GameManager.get_enemy_definition_by_id(ids[i])
		assert_not_null(def, "definition loaded for %s" % ids[i])
		ship.configure(def, Enemy.SpawnEdge.TOP, Vector2(400.0, 0.0), Vector2(400.0, 400.0), Vector2(400.0, 0.0), Vector2(540.0, 960.0))
		_host.add_child(ship)
		assert_gte(ship.size.x, 96.0, "%s touch width >= 96" % ids[i])
		assert_gte(ship.size.y, 96.0, "%s touch height >= 96" % ids[i])
		var tex_rect: TextureRect = ship.get_child(0) as TextureRect
		assert_not_null(tex_rect)
		assert_eq(tex_rect.texture_filter, CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, "%s uses HD mipmap filter" % ids[i])

	var saucer: AlienSaucer = ships[2] as AlienSaucer
	var saucer_sprite: TextureRect = saucer.get_child(0) as TextureRect
	var rot_before: float = saucer_sprite.rotation
	saucer._process(0.1)
	assert_gt(saucer_sprite.rotation, rot_before, "AlienSaucer spins continuously")

	var explosion: EnemyExplosion = EnemyExplosion.new()
	_host.add_child(explosion)
	var exp_state: Dictionary = {"done": false}
	explosion.finished.connect(func() -> void: exp_state["done"] = true)
	explosion.play(Vector2(540.0, 960.0), 72.0, Color.ORANGE)
	for _step: int in range(6):
		explosion._process(0.1)
	assert_true(bool(exp_state["done"]), "EnemyExplosion emits finished after duration")
