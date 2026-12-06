extends SpfTestCase
## Integration tests for GameManager autoload state, passive income, and user:// persistence.

const USER_SAVE_PATH: String = "user://savegame.json"


func before_each() -> void:
	_remove_user_save()
	GameManager.reset_score()
	GameManager.player_name = "Player"
	GameManager.volume = 1.0


func after_each() -> void:
	_remove_user_save()
	GameManager.reset_score()
	GameManager.player_name = "Player"
	GameManager.volume = 1.0


## Verifies upgrades are loaded from data/upgrades.json on startup.
func test_upgrades_loaded_from_json() -> void:
	assert_gte(float(GameManager.upgrades.size()), 3.0, "expected >= 3 upgrades loaded")
	var auto_up: UpgradeSource = GameManager.get_upgrade_by_id("auto_clicker")
	assert_not_null(auto_up, "auto_clicker should exist")
	assert_eq(auto_up.base_cost, 50)
	assert_eq(auto_up.cps, 1)


## Verifies score, player_name, and volume clamping and signal emission.
func test_score_name_and_volume_clamping() -> void:
	var scores: Array[int] = []
	var names: Array[String] = []
	var volumes: Array[float] = []

	var on_score := func(v: int) -> void: scores.append(v)
	var on_name := func(v: String) -> void: names.append(v)
	var on_vol := func(v: float) -> void: volumes.append(v)

	GameManager.score_changed.connect(on_score)
	GameManager.player_name_changed.connect(on_name)
	GameManager.volume_changed.connect(on_vol)

	GameManager.score = -10
	assert_eq(GameManager.score, 0, "negative score clamps to 0")

	GameManager.player_name = "   "
	assert_eq(GameManager.player_name, "Player", "blank player_name defaults to Player")

	GameManager.player_name = "  Nova  "
	assert_eq(GameManager.player_name, "Nova", "player_name trims whitespace")

	GameManager.volume = 1.75
	assert_approx(GameManager.volume, 1.0, 0.0001, "volume upper clamp")
	GameManager.volume = -0.5
	assert_approx(GameManager.volume, 0.0, 0.0001, "volume lower clamp")

	assert_eq(scores, [0])
	assert_eq(names, ["Player", "Nova"])
	assert_eq(volumes.size(), 2)

	GameManager.score_changed.disconnect(on_score)
	GameManager.player_name_changed.disconnect(on_name)
	GameManager.volume_changed.disconnect(on_vol)


## Verifies upgrade purchase checks, cost deduction, CPS update, and clickers_changed signal.
func test_buy_upgrade_and_cps() -> void:
	var clicker_state: Dictionary = {"count": 0}
	var on_clickers := func() -> void: clicker_state["count"] = int(clicker_state["count"]) + 1
	GameManager.clickers_changed.connect(on_clickers)

	var auto_up: UpgradeSource = GameManager.get_upgrade_by_id("auto_clicker")
	assert_not_null(auto_up)

	GameManager.score = 49
	assert_false(GameManager.buy_upgrade(auto_up), "purchase must fail when unaffordable")
	assert_eq(auto_up.count, 0)

	GameManager.score = 50
	assert_true(GameManager.buy_upgrade(auto_up), "purchase must succeed at exact cost")
	assert_eq(GameManager.score, 0, "exact cost deducted")
	assert_eq(auto_up.count, 1)
	assert_eq(GameManager.get_total_cps(), 1)
	assert_gte(float(clicker_state["count"]), 1.0, "clickers_changed emitted")

	GameManager.clickers_changed.disconnect(on_clickers)


## Verifies passive income accumulates accurately across _process(delta) ticks.
func test_passive_income_accumulation() -> void:
	var auto_up: UpgradeSource = GameManager.get_upgrade_by_id("auto_clicker")
	assert_not_null(auto_up)
	GameManager.score = 100
	assert_true(GameManager.buy_upgrade(auto_up))
	var score_after_buy: int = GameManager.score

	GameManager._process(0.5)
	assert_eq(GameManager.score, score_after_buy, "half second should not tick 1 CPS yet")

	GameManager._process(0.5)
	assert_eq(GameManager.score, score_after_buy + 1, "one full second should add 1 CPS")


## Verifies save_game() and load_game() round-trip via user://savegame.json.
func test_save_and_load_roundtrip() -> void:
	var signal_counts: Dictionary = {"saved": 0, "loaded": 0}
	var on_saved := func() -> void: signal_counts["saved"] = int(signal_counts["saved"]) + 1
	var on_loaded := func() -> void: signal_counts["loaded"] = int(signal_counts["loaded"]) + 1
	GameManager.game_saved.connect(on_saved)
	GameManager.game_loaded.connect(on_loaded)

	GameManager.player_name = "Commander"
	GameManager.volume = 0.65
	GameManager.score = 1234
	var auto_up: UpgradeSource = GameManager.get_upgrade_by_id("auto_clicker")
	var mega_up: UpgradeSource = GameManager.get_upgrade_by_id("mega_clicker")
	assert_not_null(auto_up)
	assert_not_null(mega_up)
	auto_up.count = 3
	mega_up.count = 2

	assert_true(GameManager.save_game(), "save_game should succeed")
	assert_eq(int(signal_counts["saved"]), 1, "game_saved signal emitted")
	assert_true(FileAccess.file_exists(USER_SAVE_PATH), "user://savegame.json created")

	GameManager.reset_score()
	GameManager.player_name = "ResetTemp"
	GameManager.volume = 0.2

	assert_true(GameManager.load_game(), "load_game should succeed")
	assert_eq(int(signal_counts["loaded"]), 1, "game_loaded signal emitted")
	assert_eq(GameManager.player_name, "Commander")
	assert_approx(GameManager.volume, 0.65, 0.001)
	assert_eq(GameManager.score, 1234)
	assert_eq(auto_up.count, 3)
	assert_eq(mega_up.count, 2)

	GameManager.game_saved.disconnect(on_saved)
	GameManager.game_loaded.disconnect(on_loaded)


func _remove_user_save() -> void:
	# Never call GameManager.delete_save() here because SAVE_PATHS still includes res://savegame.json.
	if FileAccess.file_exists(USER_SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(USER_SAVE_PATH))
