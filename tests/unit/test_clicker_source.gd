extends SpfTestCase
## Unit tests for ClickerSource click behavior, FX spawning, and upgrade tracking.

const ClickerSourceScript = preload("res://scripts/clicker_source.gd")
const UpgradeSourceScript = preload("res://scripts/upgrade_source.gd")

var _fx_container: Control
var _clicker: ClickerSource


func before_each() -> void:
	GameManager.reset_score()
	_fx_container = Control.new()
	add_child(_fx_container)

	_clicker = ClickerSourceScript.new()
	_clicker.custom_minimum_size = Vector2(200, 200)
	_clicker.fx_container_node = _fx_container
	add_child(_clicker)


func after_each() -> void:
	for child: Node in _fx_container.get_children():
		_fx_container.remove_child(child)
		child.free()
	if is_instance_valid(_clicker):
		remove_child(_clicker)
		_clicker.free()
		_clicker = null
	if is_instance_valid(_fx_container):
		remove_child(_fx_container)
		_fx_container.free()
		_fx_container = null
	GameManager.reset_score()


## Verifies click() updates GameManager.score, emits clicked, boosts spin, and spawns a Label.
func test_click_increments_score_emits_signal_and_spawns_fx() -> void:
	_clicker.click_power = 3
	var emitted_amounts: Array[int] = []
	_clicker.clicked.connect(func(amount: int) -> void:
		emitted_amounts.append(amount)
	)

	var spin_before: float = _clicker._extra_spin
	var fx_before: int = _fx_container.get_child_count()

	_clicker.click()

	assert_eq(GameManager.score, 3, "GameManager.score increases by click_power")
	assert_eq(emitted_amounts, [3], "clicked signal emits click_power")
	assert_gt(_clicker._extra_spin, spin_before, "_extra_spin increases on click")
	assert_eq(_fx_container.get_child_count(), fx_before + 1, "spawns floating text label")
	var spawned: Node = _fx_container.get_child(_fx_container.get_child_count() - 1)
	assert_true(spawned is Label, "spawned FX node is a Label")
	assert_eq((spawned as Label).text, "+3")
	assert_false(_clicker.has_method("play_click_sound"), "black hole should not have click sound method")
	assert_false("bong_player_node" in _clicker, "black hole should not expose bong_player_node")


## Verifies add_upgrade() deduplication, get_upgrade(), get_total_cps(), and reset_upgrades().
func test_upgrade_attachment_dedup_cps_and_reset() -> void:
	var u1: UpgradeSource = UpgradeSourceScript.new("u1", "U1", "+2/s", 50, 2, 1.12)
	var u2: UpgradeSource = UpgradeSourceScript.new("u2", "U2", "+5/s", 200, 5, 1.12)
	u1.count = 3
	u2.count = 2

	_clicker.add_upgrade(u1)
	_clicker.add_upgrade(u1)
	_clicker.add_upgrade(u2)

	assert_eq(_clicker.upgrades.size(), 2, "duplicate upgrade should not be appended twice")
	assert_eq(_clicker.get_upgrade("u1"), u1)
	assert_null(_clicker.get_upgrade("missing_id"))
	assert_eq(_clicker.get_total_cps(), 16, "3*2 + 2*5 = 16 CPS")

	_clicker.reset_upgrades()
	assert_eq(u1.count, 0)
	assert_eq(u2.count, 0)
	assert_eq(_clicker.get_total_cps(), 0)
