extends SpfTestCase
## Unit tests for Enemy state machine, click damage, subclasses, HD filtering, and explosion FX.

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
		"steal_amount": 15,
		"bounty": 25,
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

	var events: Dictionary = {"steal_req": 0, "escaped_stolen": -1}
	enemy.steal_attempted.connect(func(_e: Enemy, amt: int) -> void:
		events["steal_req"] = amt
		enemy.confirm_stolen_clicks(amt)
	)
	enemy.escaped.connect(func(_e: Enemy, stolen: int) -> void:
		events["escaped_stolen"] = stolen
	)

	assert_eq(enemy.state, Enemy.State.APPROACHING)
	for _i: int in range(15):
		enemy._process(0.1)
	assert_eq(int(events["steal_req"]), 15, "enemy should attempt steal at target")
	assert_eq(enemy.stolen_clicks, 15, "confirmed stolen clicks stored")

	for _j: int in range(5):
		enemy._process(0.1)
	assert_eq(enemy.state, Enemy.State.ESCAPING)

	for _k: int in range(15):
		if is_instance_valid(enemy) and not enemy.is_queued_for_deletion():
			enemy._process(0.1)
	assert_eq(int(events["escaped_stolen"]), 15, "escaped emits stolen clicks count")


## Verifies clicking destroys an enemy and reports bounty + any stolen clicks for return.
func test_enemy_click_damage_and_destroy_returns_bounty_and_stolen() -> void:
	var def: EnemyData = EnemyData.from_dict({
		"id": "corporate_frigate",
		"display_name": "Corporate Frigate",
		"max_hp": 2,
		"speed": 400.0,
		"steal_amount": 20,
		"bounty": 35,
		"steal_duration": 0.2,
		"sprite_size": 120.0,
		"texture_path": "res://textures/enemies/corporate_frigate.png",
	})
	var enemy: Enemy = CorporateFrigate.new()
	enemy.configure(def, Enemy.SpawnEdge.BOTTOM, Vector2(540.0, 1200.0), Vector2(540.0, 900.0), Vector2(540.0, 1200.0), Vector2(540.0, 800.0))
	_host.add_child(enemy)

	var result: Dictionary = {"destroyed": false, "bounty": 0, "returned": 0}
	enemy.destroyed.connect(func(_e: Enemy, b: int, ret: int, _pos: Vector2) -> void:
		result["destroyed"] = true
		result["bounty"] = b
		result["returned"] = ret
	)

	enemy.confirm_stolen_clicks(20)
	assert_false(enemy.apply_click_damage(1), "first click reduces HP to 1")
	assert_eq(enemy.current_hp, 1)
	assert_true(enemy.apply_click_damage(1), "second click destroys enemy")
	assert_eq(enemy.state, Enemy.State.DESTROYED)
	assert_true(bool(result["destroyed"]), "destroyed signal emitted")
	assert_eq(int(result["bounty"]), 35)
	assert_eq(int(result["returned"]), 20)


## Verifies all 3 ship subclasses use HD mipmap filtering and >= 96x96 touch target size.
func test_ship_subclasses_filtering_touch_target_and_explosion() -> void:
	var ships: Array[Enemy] = [PirateFrigate.new(), CorporateFrigate.new(), AlienSaucer.new()]
	var ids: Array[String] = ["pirate_frigate", "corporate_frigate", "alien_saucer"]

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
