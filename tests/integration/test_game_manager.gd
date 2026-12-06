extends SpfTestCase
## Integration tests for GameManager resources, Tech Tree, Infrastructure, auto-click, and v3/v2 saves.

const USER_SAVE_PATH: String = "user://savegame.json"
const TechNode = preload("res://scripts/tech/tech_node.gd")


func before_each() -> void:
	_remove_user_save()
	GameManager.reset_game()
	GameManager.player_name = "Player"
	GameManager.volume = 1.0


func after_each() -> void:
	_remove_user_save()
	GameManager.reset_game()
	GameManager.player_name = "Player"
	GameManager.volume = 1.0


## Verifies resources, tech tree, and infrastructure definitions load from JSON on startup.
func test_definitions_loaded_from_json() -> void:
	assert_eq(GameManager.resource_definitions.size(), 8)
	assert_gte(float(GameManager.tech_nodes.size()), 6.0)
	assert_eq(GameManager.infra_definitions.size(), 3)
	assert_not_null(GameManager.get_tech_node("click_power"))
	assert_not_null(GameManager.get_infra_definition("auto_miner"))


## Verifies resource clamping, player_name, and volume clamping and signal emission.
func test_resource_name_and_volume_clamping() -> void:
	var names: Array[String] = []
	var volumes: Array[float] = []
	var on_name := func(v: String) -> void: names.append(v)
	var on_vol := func(v: float) -> void: volumes.append(v)

	GameManager.player_name_changed.connect(on_name)
	GameManager.volume_changed.connect(on_vol)

	GameManager.set_resource("matter", -10.0)
	assert_approx(GameManager.get_resource("matter"), 0.0, 0.001, "negative resource clamps to 0")

	GameManager.player_name = "   "
	assert_eq(GameManager.player_name, "Player")
	GameManager.player_name = "  Nova  "
	assert_eq(GameManager.player_name, "Nova")

	GameManager.volume = 1.75
	assert_approx(GameManager.volume, 1.0, 0.0001)
	GameManager.volume = -0.5
	assert_approx(GameManager.volume, 0.0, 0.0001)

	assert_eq(names, ["Player", "Nova"])
	assert_eq(volumes.size(), 2)

	GameManager.player_name_changed.disconnect(on_name)
	GameManager.volume_changed.disconnect(on_vol)


## Verifies Tech Tree parent gating, cost deduction, and Auto Click passive accumulation.
func test_buy_tech_and_auto_click_accumulation() -> void:
	var cp: TechNode = GameManager.get_tech_node("click_power")
	var auto_node: TechNode = GameManager.get_tech_node("auto_click")
	assert_not_null(cp)
	assert_not_null(auto_node)

	# Auto Click locked until Click Power >= 1
	GameManager.set_resource("matter", 500.0)
	assert_false(GameManager.buy_tech(auto_node, 1), "cannot buy child before parent unlocked")

	# Buy Click Power (50 Matter)
	assert_true(GameManager.buy_tech(cp, 1))
	assert_approx(GameManager.get_resource("matter"), 450.0, 0.001)
	assert_eq(cp.level, 1)

	# Now Auto Click is unlockable (100 Matter)
	assert_true(GameManager.buy_tech(auto_node, 1))
	assert_approx(GameManager.get_resource("matter"), 350.0, 0.001)
	assert_approx(GameManager.get_auto_click_rate(), 1.0, 0.001)

	var matter_before: float = GameManager.get_resource("matter")
	GameManager._process(0.5)
	assert_approx(GameManager.get_resource("matter"), matter_before, 0.001, "0.5s does not tick 1/s yet")
	GameManager._process(0.5)
	assert_approx(GameManager.get_resource("matter"), matter_before + GameManager.get_click_power(), 0.001, "1.0s adds 1 click worth of Matter")


## Verifies v3 save_game() and load_game() round-trip via user://savegame.json.
func test_save_and_load_v3_roundtrip() -> void:
	var signal_counts: Dictionary = {"saved": 0, "loaded": 0}
	var on_saved := func() -> void: signal_counts["saved"] = int(signal_counts["saved"]) + 1
	var on_loaded := func() -> void: signal_counts["loaded"] = int(signal_counts["loaded"]) + 1
	GameManager.game_saved.connect(on_saved)
	GameManager.game_loaded.connect(on_loaded)

	GameManager.player_name = "Commander"
	GameManager.volume = 0.65
	GameManager.set_resource("matter", 1234.5)
	GameManager.set_resource("credits", 300.0)
	GameManager.set_resource("anti_matter", 4.0)
	GameManager.get_tech_node("click_power").level = 5
	GameManager.get_tech_node("critical_click").level = 2
	GameManager.active_infra_counts["auto_miner"] = 2

	assert_true(GameManager.save_game())
	assert_eq(int(signal_counts["saved"]), 1)
	assert_true(FileAccess.file_exists(USER_SAVE_PATH))

	GameManager.reset_game()
	GameManager.player_name = "ResetTemp"
	GameManager.volume = 0.2

	assert_true(GameManager.load_game())
	assert_eq(int(signal_counts["loaded"]), 1)
	assert_eq(GameManager.player_name, "Commander")
	assert_approx(GameManager.volume, 0.65, 0.001)
	assert_approx(GameManager.get_resource("matter"), 1234.5, 0.001)
	assert_approx(GameManager.get_resource("credits"), 300.0, 0.001)
	assert_approx(GameManager.get_resource("anti_matter"), 4.0, 0.001)
	assert_eq(GameManager.get_tech_level("click_power"), 5)
	assert_eq(GameManager.get_tech_level("critical_click"), 2)
	assert_eq(GameManager.get_active_infra_count("auto_miner"), 2)

	GameManager.game_saved.disconnect(on_saved)
	GameManager.game_loaded.disconnect(on_loaded)


## Verifies legacy v2 save files migrate cleanly into Matter and Tech Tree levels.
func test_legacy_v2_save_migration() -> void:
	var legacy: Dictionary = {
		"version": 2,
		"player_name": "LegacyPilot",
		"volume": 0.8,
		"score": 450,
		"total_clicks_earned": 900,
		"enemies_destroyed": 3,
		"upgrades": {
			"auto_clicker": 2,
			"double_clicker": 1,
		},
	}
	var file: FileAccess = FileAccess.open(USER_SAVE_PATH, FileAccess.WRITE)
	assert_not_null(file)
	file.store_string(JSON.stringify(legacy))
	file.close()

	assert_true(GameManager.load_game())
	assert_eq(GameManager.player_name, "LegacyPilot")
	assert_approx(GameManager.get_resource("matter"), 450.0, 0.001)
	assert_approx(GameManager.get_lifetime_resource("matter"), 900.0, 0.001)
	assert_eq(GameManager.enemies_destroyed, 3)
	assert_eq(GameManager.get_tech_level("click_power"), 1)
	assert_eq(GameManager.get_tech_level("auto_click"), 4)


func _remove_user_save() -> void:
	if FileAccess.file_exists(USER_SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(USER_SAVE_PATH))
