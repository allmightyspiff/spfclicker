extends SpfTestCase
## Unit tests for Tech Tree DAG structure, 15% scaling, color tiers, Click Power, Crits, and Guaranteed Crit.

const TECH_TREE_PATH: String = "res://data/tech_tree.json"
const TechNode = preload("res://scripts/tech/tech_node.gd")


func before_each() -> void:
	GameManager.reset_game()


func after_each() -> void:
	GameManager.reset_game()


## Verifies data/tech_tree.json schema, root Click Power node, required children, and multi-parent links.
func test_tech_tree_dag_and_node_definitions() -> void:
	assert_true(FileAccess.file_exists(TECH_TREE_PATH), "data/tech_tree.json must exist")
	var cp: TechNode = GameManager.get_tech_node("click_power")
	var am: TechNode = GameManager.get_tech_node("anti_matter_capture")
	var ac: TechNode = GameManager.get_tech_node("auto_click")
	var cc: TechNode = GameManager.get_tech_node("critical_click")
	var cd: TechNode = GameManager.get_tech_node("critical_damage")
	var gc: TechNode = GameManager.get_tech_node("guaranteed_crit")

	assert_not_null(cp, "Node0 click_power exists")
	assert_not_null(am, "anti_matter_capture exists")
	assert_not_null(ac, "auto_click exists")
	assert_not_null(cc, "critical_click exists")
	assert_not_null(cd, "critical_damage exists")
	assert_not_null(gc, "guaranteed_crit exists")

	assert_eq(cp.tier, 0)
	assert_approx(float(cp.base_costs.get("matter", 0.0)), 50.0, 0.001, "Click Power starts at 50 Matter")
	assert_approx(cp.cost_multiplier, 1.15, 0.0001, "15% cost scaling")
	assert_true(cp.children_ids.has("anti_matter_capture"))
	assert_true(cp.children_ids.has("auto_click"))
	assert_true(cp.children_ids.has("critical_click"))
	assert_true(cc.children_ids.has("critical_damage"))
	assert_true(cc.children_ids.has("guaranteed_crit"))

	# Verify multi-parent node with >1 required parent upgrades
	var plasma: TechNode = GameManager.get_tech_node("unlock_plasma")
	assert_not_null(plasma)
	assert_eq(plasma.parent_ids.size(), 2)
	assert_eq(plasma.required_parent_upgrades, 5)
	assert_false(GameManager.is_tech_unlockable(plasma))
	ac.level = 5
	assert_false(GameManager.is_tech_unlockable(plasma), "needs both parents >= 5")
	cc.level = 5
	assert_true(GameManager.is_tech_unlockable(plasma), "unlockable once both parents meet threshold")


## Verifies 15% infinite upgrade cost scaling and closed-form bulk pricing.
func test_fifteen_percent_cost_scaling() -> void:
	var cp: TechNode = GameManager.get_tech_node("click_power")
	assert_not_null(cp)
	assert_approx(float(cp.get_current_costs()["matter"]), 50.0, 0.001)

	cp.level = 1
	assert_approx(float(cp.get_current_costs()["matter"]), round(50.0 * 1.15), 0.001)

	cp.level = 10
	assert_approx(float(cp.get_current_costs()["matter"]), round(50.0 * pow(1.15, 10.0)), 0.001)

	cp.level = 0
	var bulk_3: float = float(cp.get_bulk_costs(3)["matter"])
	var manual_sum: float = 50.0 + 50.0 * 1.15 + 50.0 * pow(1.15, 2.0)
	assert_approx(bulk_3, round(manual_sum), 1.0)


## Verifies all TechNode color tier transitions every 100 upgrades up to sparkly.
func test_color_tier_progression() -> void:
	assert_eq(TechNode.get_color_tier(0, false), "locked_gray")
	assert_eq(TechNode.get_color_tier(0, true), "unlockable")
	assert_eq(TechNode.get_color_tier(1, true), "green")
	assert_eq(TechNode.get_color_tier(99, true), "green")
	assert_eq(TechNode.get_color_tier(100, true), "blue")
	assert_eq(TechNode.get_color_tier(199, true), "blue")
	assert_eq(TechNode.get_color_tier(200, true), "purple")
	assert_eq(TechNode.get_color_tier(300, true), "orange")
	assert_eq(TechNode.get_color_tier(400, true), "red")
	assert_eq(TechNode.get_color_tier(500, true), "silver")
	assert_eq(TechNode.get_color_tier(600, true), "gold")
	assert_eq(TechNode.get_color_tier(700, true), "sparkly")
	assert_eq(TechNode.get_color_tier(1250, true), "sparkly")


## Verifies Click Power, Anti Matter Capture, Critical Click multi-crit, and Critical Damage math.
func test_click_power_anti_matter_and_multi_crit() -> void:
	assert_approx(GameManager.get_click_power(), 1.0, 0.0001)
	assert_approx(GameManager.get_anti_matter_chance(), 0.000001, 0.0000001)
	assert_approx(GameManager.get_crit_damage(), 2.0, 0.0001)

	GameManager.get_tech_node("click_power").level = 10
	GameManager.get_tech_node("anti_matter_capture").level = 5
	GameManager.get_tech_node("critical_click").level = 250 # 250% => guaranteed 2x random crit + 50% for 3rd
	GameManager.get_tech_node("critical_damage").level = 50 # 2.0 + 0.5 = 2.5

	assert_approx(GameManager.get_click_power(), 1.10, 0.0001)
	assert_approx(GameManager.get_anti_matter_chance(), 0.000501, 0.0000001)
	assert_approx(GameManager.get_crit_damage(), 2.5, 0.0001)

	var fixed_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	fixed_rng.seed = 42
	# Force high roll (> 0.5) by inspecting or testing min multi-crit >= 2
	var res: Dictionary = GameManager.perform_click(true, fixed_rng)
	assert_gte(float(res["crit_count"]), 2.0, "250% crit chance guarantees at least 2x crit")
	var expected_min_gain: float = 1.10 * pow(2.5, float(res["crit_count"]))
	assert_approx(float(res["matter"]), expected_min_gain, 0.001)


## Verifies Guaranteed Crit countdown and >1000 multi-crit behavior (e.g., 1001 => 1x every click, 2x every 999).
func test_guaranteed_crit_mechanics() -> void:
	var gc: TechNode = GameManager.get_tech_node("guaranteed_crit")
	assert_not_null(gc)

	# Level 1 => 0 per click, +1 every 999 clicks
	gc.level = 1
	var info1: Dictionary = GameManager.get_guaranteed_crit_info()
	assert_eq(int(info1["guaranteed_per_click"]), 0)
	assert_eq(int(info1["interval"]), 999)

	# Level 1000 => 1 per click, interval 0
	gc.level = 1000
	var info1000: Dictionary = GameManager.get_guaranteed_crit_info()
	assert_eq(int(info1000["guaranteed_per_click"]), 1)
	assert_eq(int(info1000["interval"]), 0)

	# Level 1001 => 1 guaranteed crit every click, and 2x crit every 999th click
	gc.level = 1001
	var info1001: Dictionary = GameManager.get_guaranteed_crit_info()
	assert_eq(int(info1001["guaranteed_per_click"]), 1)
	assert_eq(int(info1001["interval"]), 999)

	GameManager.guaranteed_crit_counter = 0
	GameManager.get_tech_node("critical_click").level = 0
	var two_x_hits: int = 0
	for _i: int in range(999):
		var click_res: Dictionary = GameManager.perform_click(true)
		var cc_cnt: int = int(click_res["crit_count"])
		assert_gte(float(cc_cnt), 1.0, "every click at L=1001 is at least 1x crit")
		if cc_cnt == 2:
			two_x_hits += 1
	assert_eq(two_x_hits, 1, "exactly one 2x crit on the 999th click at L=1001")
