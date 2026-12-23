extends SpfTestCase
## Unit tests for Special Projects (Planets), upkeep, negative-matter Game Over, 666 CPS, fireworks, and fanfare audio.

const USER_SAVE_PATH: String = "user://savegame.json"
const SPECIAL_PROJECTS_PATH: String = "res://data/special_projects.json"
const FANFARE_AUDIO_PATH: String = "res://audio/planet_fanfare.wav"
const PlanetStageData = preload("res://scripts/projects/planet_stage_data.gd")
const PlanetOrbitNode = preload("res://scripts/projects/planet_orbit_node.gd")
const PlanetFireworks = preload("res://scripts/projects/planet_fireworks.gd")


func before_each() -> void:
	_remove_user_save()
	GameManager.reset_game()


func after_each() -> void:
	_remove_user_save()
	GameManager.reset_game()


## Verifies data/special_projects.json schema, exact stage costs, upkeep deltas, cumulative upkeep, and 666 CPS.
func test_special_projects_json_schema_and_costs_and_upkeep() -> void:
	assert_true(FileAccess.file_exists(SPECIAL_PROJECTS_PATH), "data/special_projects.json must exist")
	assert_eq(GameManager.get_planet_stage_count(), 7, "must define 7 planet stages")

	var expected_ids: Array[String] = [
		"planet_seed",
		"core",
		"plasma_shell",
		"crust",
		"water",
		"atmosphere",
		"inhabitants",
	]
	var expected_costs: Array[float] = [3000.0, 5000.0, 8000.0, 10000.0, 15000.0, 20000.0, 30000.0]
	var expected_deltas: Array[float] = [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0]
	var expected_totals: Array[float] = [1.0, 3.0, 6.0, 10.0, 15.0, 21.0, 28.0]

	for i: int in range(7):
		var def: PlanetStageData = GameManager.get_planet_stage_definition(i + 1)
		assert_not_null(def, "stage %d must exist" % (i + 1))
		assert_eq(def.id, expected_ids[i])
		assert_approx(def.cost_matter, expected_costs[i], 0.001)
		assert_approx(def.upkeep_delta, expected_deltas[i], 0.001)
		assert_approx(GameManager.get_stage_cumulative_upkeep(i + 1), expected_totals[i], 0.001)
		var expected_cps: float = 666.0 if i == 6 else 0.0
		assert_approx(def.completed_cps, expected_cps, 0.001)


## Verifies sequential planet upgrades, signals, 666 clicks/s production, and building a second planet.
func test_planet_upgrade_path_and_666_cps() -> void:
	var events: Dictionary = {"upgraded": 0, "completed": 0, "last_idx": -1, "last_stage": 0}
	var on_up := func(idx: int, stg: int, _data: PlanetStageData) -> void:
		events["upgraded"] = int(events["upgraded"]) + 1
		events["last_idx"] = idx
		events["last_stage"] = stg
	var on_done := func(idx: int, _data: PlanetStageData) -> void:
		events["completed"] = int(events["completed"]) + 1
		events["last_idx"] = idx

	GameManager.planet_stage_upgraded.connect(on_up)
	GameManager.planet_completed.connect(on_done)

	# Give exact total matter for all 7 stages (91,000) + 100 buffer
	var total_cost: float = 3000.0 + 5000.0 + 8000.0 + 10000.0 + 15000.0 + 20000.0 + 30000.0
	GameManager.set_resource("matter", total_cost + 100.0)

	var expected_upkeeps: Array[float] = [1.0, 3.0, 6.0, 10.0, 15.0, 21.0, 28.0]
	for s: int in range(1, 8):
		assert_true(GameManager.buy_next_planet_stage(), "should buy stage %d" % s)
		assert_approx(GameManager.get_total_matter_upkeep(), expected_upkeeps[s - 1], 0.001)
		if s < 7:
			assert_approx(GameManager.get_planet_click_rate(), 0.0, 0.001)
		else:
			assert_approx(GameManager.get_planet_click_rate(), 666.0, 0.001)

	assert_eq(int(events["upgraded"]), 7)
	assert_eq(int(events["completed"]), 1)
	assert_eq(int(events["last_idx"]), 0)
	assert_eq(GameManager.get_completed_planet_count(), 1)
	assert_true(GameManager.is_latest_planet_completed())
	assert_approx(GameManager.get_resource("matter"), 100.0, 0.001)
	assert_approx(GameManager.get_total_cps(), 666.0, 0.001)

	# Simulate 1.0s: 666 auto clicks (+666 M at base power 1.0, 0 crit) - 28 M upkeep = +638 net M
	var matter_before: float = GameManager.get_resource("matter")
	GameManager._process(1.0)
	assert_approx(GameManager.get_resource("matter"), matter_before + 638.0, 0.001, "1.0s nets +666 - 28 Matter")
	assert_false(GameManager.is_game_over)

	# Starting a second planet adds Planet Seed (3000 M, +1 M/s upkeep) while keeping planet 0 producing 666/s
	GameManager.set_resource("matter", 3500.0)
	assert_true(GameManager.buy_next_planet_stage(), "can start second planet")
	assert_eq(GameManager.planet_stages, [7, 1])
	assert_approx(GameManager.get_total_matter_upkeep(), 29.0, 0.001)
	assert_approx(GameManager.get_planet_click_rate(), 666.0, 0.001)
	assert_false(GameManager.is_latest_planet_completed())

	GameManager.planet_stage_upgraded.disconnect(on_up)
	GameManager.planet_completed.disconnect(on_done)


## Verifies exact 0 survives upkeep, negative Matter triggers Game Over, deletes save, and blocks actions.
func test_negative_matter_upkeep_triggers_game_over() -> void:
	var game_over_reasons: Array[String] = []
	var on_go := func(reason: String) -> void: game_over_reasons.append(reason)
	GameManager.game_over.connect(on_go)

	GameManager.set_resource("matter", 3001.0)
	assert_true(GameManager.buy_next_planet_stage(), "buy Planet Seed leaving 1.0 Matter")
	assert_true(FileAccess.file_exists(USER_SAVE_PATH), "save created after buying planet")

	# Drain exactly to 0.0 -> still alive
	GameManager._process(1.0)
	assert_approx(GameManager.get_resource("matter"), 0.0, 0.001)
	assert_false(GameManager.is_game_over, "exact 0 matter does not lose")

	# Drain 1.0 more -> -1.0 -> Game Over!
	GameManager._process(1.0)
	assert_true(GameManager.get_resource("matter") < 0.0, "matter went negative")
	assert_true(GameManager.is_game_over, "negative matter triggers game over")
	assert_eq(game_over_reasons.size(), 1)
	assert_false(FileAccess.file_exists(USER_SAVE_PATH), "save deleted on game over")

	# Actions are blocked during Game Over
	var click_res: Dictionary = GameManager.perform_click(true)
	assert_approx(float(click_res["matter"]), 0.0, 0.001)
	assert_false(GameManager.save_game(), "cannot save during game over")
	assert_false(GameManager.buy_next_planet_stage(), "cannot buy during game over")

	# Reset recovers cleanly
	GameManager.reset_game()
	assert_false(GameManager.is_game_over)
	assert_eq(GameManager.planet_stages.size(), 0)
	assert_approx(GameManager.get_total_matter_upkeep(), 0.0, 0.001)

	GameManager.game_over.disconnect(on_go)


## Verifies planet_stages persist across v3 save_game() and load_game().
func test_save_and_load_preserves_planet_stages() -> void:
	GameManager.set_resource("matter", 5000.0)
	GameManager.planet_stages = [7, 2]
	assert_true(GameManager.save_game())

	GameManager.reset_game()
	assert_eq(GameManager.planet_stages.size(), 0)

	assert_true(GameManager.load_game())
	assert_eq(GameManager.planet_stages, [7, 2])
	assert_eq(GameManager.get_completed_planet_count(), 1)
	assert_approx(GameManager.get_planet_click_rate(), 666.0, 0.001)
	assert_approx(GameManager.get_total_matter_upkeep(), 31.0, 0.001)


## Verifies PlanetOrbitNode orbits farther than Infrastructure, PlanetFireworks tracks planet for 15s, and fanfare audio is 15s.
func test_planet_orbit_fireworks_and_fanfare_audio() -> void:
	var planet: PlanetOrbitNode = PlanetOrbitNode.new()
	add_child(planet)
	var bh_center: Vector2 = Vector2(540.0, 540.0)
	var playfield: Vector2 = Vector2(1080.0, 1080.0)
	planet.configure(0, 1, bh_center, playfield)

	var radii: Vector2 = planet.get_orbit_radii()
	assert_gte(radii.x, 220.0, "planet orbit X radius is outside max infra orbit (190)")
	assert_gte(radii.y, 220.0, "planet orbit Y radius is outside max infra orbit (190)")

	var start_pos: Vector2 = planet.get_center_position()
	var start_dist: float = start_pos.distance_to(bh_center)
	assert_gte(start_dist, 215.0, "planet starts far from black hole")

	planet._process(1.0)
	var moved_pos: Vector2 = planet.get_center_position()
	assert_true(moved_pos.distance_to(start_pos) > 5.0, "planet moves along orbit over time")

	planet.set_stage(7, false)
	assert_eq(planet.stage, 7)

	# Fireworks track the live planet position and finish after 15s + burst lifetime
	var fireworks: PlanetFireworks = PlanetFireworks.new()
	add_child(fireworks)
	var finished_flag: Array[bool] = [false]
	var on_fin := func() -> void: finished_flag[0] = true
	fireworks.finished.connect(on_fin)

	fireworks.play(planet, Vector2.ZERO, PlanetFireworks.DURATION)
	assert_true(fireworks.is_playing())
	assert_gte(float(fireworks.get_active_burst_count()), 1.0)
	assert_approx(fireworks.resolve_origin_position().distance_to(planet.get_center_position()), 0.0, 1.0)

	for _i: int in range(36):
		fireworks.advance(0.5)
	assert_true(finished_flag[0], "fireworks complete after 15s + burst tail")

	# Verify fanfare audio asset loads and lasts ~15 seconds
	assert_true(ResourceLoader.exists(FANFARE_AUDIO_PATH), "planet_fanfare.wav must exist")
	var fanfare: AudioStream = load(FANFARE_AUDIO_PATH) as AudioStream
	assert_not_null(fanfare, "planet_fanfare.wav must load as AudioStream")
	assert_approx(fanfare.get_length(), 15.0, 0.25, "fanfare duration must be ~15s")

	if is_instance_valid(fireworks):
		fireworks.free()
	if is_instance_valid(planet):
		planet.free()


func _remove_user_save() -> void:
	if FileAccess.file_exists(USER_SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(USER_SAVE_PATH))
