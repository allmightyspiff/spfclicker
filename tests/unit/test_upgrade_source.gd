extends SpfTestCase
## Unit tests for UpgradeSource economy math and serialization.

const UpgradeSourceScript = preload("res://scripts/upgrade_source.gd")


## Verifies default and explicit constructor initialization.
func test_default_and_custom_init() -> void:
	var default_up: UpgradeSource = UpgradeSourceScript.new()
	assert_eq(default_up.id, "", "default id")
	assert_eq(default_up.base_cost, 100, "default base_cost")
	assert_eq(default_up.cps, 1, "default cps")
	assert_approx(default_up.cost_multiplier, 1.12, 0.0001, "default multiplier")
	assert_eq(default_up.count, 0, "default count")

	var custom_up: UpgradeSource = UpgradeSourceScript.new(
		"plasma_drone",
		"Plasma Drone",
		"+4 clicks/sec",
		250,
		4,
		1.15
	)
	assert_eq(custom_up.id, "plasma_drone")
	assert_eq(custom_up.name, "Plasma Drone")
	assert_eq(custom_up.description, "+4 clicks/sec")
	assert_eq(custom_up.base_cost, 250)
	assert_eq(custom_up.cps, 4)
	assert_approx(custom_up.cost_multiplier, 1.15, 0.0001)
	assert_eq(custom_up.count, 0)


## Verifies from_dict() parsing and to_dict() round-trip integrity.
func test_from_dict_and_to_dict_roundtrip() -> void:
	var raw_without_count: Dictionary = {
		"id": "ion_tap",
		"name": "Ion Tap",
		"description": "+3 clicks/sec",
		"base_cost": 120,
		"cps": 3,
		"cost_multiplier": 1.14,
	}
	var up: UpgradeSource = UpgradeSourceScript.from_dict(raw_without_count)
	assert_eq(up.id, "ion_tap")
	assert_eq(up.count, 0)

	up.count = 4
	var exported: Dictionary = up.to_dict()
	assert_eq(exported["id"], "ion_tap")
	assert_eq(exported["name"], "Ion Tap")
	assert_eq(exported["description"], "+3 clicks/sec")
	assert_eq(exported["base_cost"], 120)
	assert_eq(exported["cps"], 3)
	assert_approx(float(exported["cost_multiplier"]), 1.14, 0.0001)
	assert_eq(exported["count"], 4)

	var restored: UpgradeSource = UpgradeSourceScript.from_dict(exported)
	assert_eq(restored.count, 4)
	assert_eq(restored.get_total_cps(), 12)


## Verifies geometric cost scaling formula at counts 0, 1, 5, and 10.
func test_cost_scaling_curve() -> void:
	var up: UpgradeSource = UpgradeSourceScript.new("auto", "Auto", "+1/s", 50, 1, 1.12)
	for target_count: int in [0, 1, 5, 10]:
		up.count = target_count
		var expected_cost: int = int(round(50.0 * pow(1.12, target_count)))
		assert_eq(up.get_current_cost(), expected_cost, "cost at count %d" % target_count)


## Verifies negative counts clamp to 0 and total CPS multiplies count * cps.
func test_count_clamping_and_total_cps() -> void:
	var up: UpgradeSource = UpgradeSourceScript.new("mega", "Mega", "+5/s", 500, 5, 1.12)
	up.count = -7
	assert_eq(up.count, 0, "negative count clamps to 0")
	assert_eq(up.get_total_cps(), 0)

	up.count = 6
	assert_eq(up.get_total_cps(), 30)


## Verifies affordability checks, purchase behavior, count_changed signal, and reset().
func test_can_afford_purchase_signal_and_reset() -> void:
	var up: UpgradeSource = UpgradeSourceScript.new("auto", "Auto", "+1/s", 50, 1, 1.12)
	var observed_counts: Array[int] = []
	up.count_changed.connect(func(new_count: int) -> void:
		observed_counts.append(new_count)
	)

	assert_false(up.can_afford(49), "cannot afford below cost")
	assert_true(up.can_afford(50), "can afford at exact cost")
	assert_false(up.purchase(49), "purchase fails below cost")
	assert_eq(up.count, 0)

	assert_true(up.purchase(50), "purchase succeeds at exact cost")
	assert_eq(up.count, 1)
	assert_eq(observed_counts, [1])

	up.reset()
	assert_eq(up.count, 0)
	assert_eq(observed_counts, [1, 0])
