extends SpfTestCase
## Unit tests for resources.json schema, NumberFormatter, unlocking, selling, and enemy resource stealing.

const RESOURCES_PATH: String = "res://data/resources.json"
const NumberFormatter = preload("res://scripts/number_formatter.gd")
const ResourceDef = preload("res://scripts/resources/resource_def.gd")
const TechNode = preload("res://scripts/tech/tech_node.gd")


func before_each() -> void:
	GameManager.reset_game()


func after_each() -> void:
	GameManager.reset_game()


## Verifies data/resources.json defines all 8 required resources with exact defaults and unlock mappings.
func test_resources_json_schema_and_all_eight_resources() -> void:
	assert_true(FileAccess.file_exists(RESOURCES_PATH), "data/resources.json must exist")
	var file: FileAccess = FileAccess.open(RESOURCES_PATH, FileAccess.READ)
	assert_not_null(file)
	var json: JSON = JSON.new()
	assert_eq(json.parse(file.get_as_text()), OK)
	file.close()
	assert_eq(typeof(json.data), TYPE_ARRAY)

	var rows: Array = json.data as Array
	assert_eq(rows.size(), 8, "expected 8 resources defined")

	var expected_ids: Array[String] = [
		"matter",
		"anti_matter",
		"exotic_matter",
		"mundane_matter",
		"dark_matter",
		"plasma",
		"free_quarks",
		"credits",
	]
	var seen: Dictionary = {}
	for row: Variant in rows:
		assert_eq(typeof(row), TYPE_DICTIONARY)
		var def: ResourceDef = ResourceDef.from_dict(row as Dictionary)
		assert_ne(def.id, "")
		assert_false(seen.has(def.id), "unique resource id: %s" % def.id)
		seen[def.id] = def

	for req_id: String in expected_ids:
		assert_true(seen.has(req_id), "missing resource %s" % req_id)

	var matter_def: ResourceDef = seen["matter"] as ResourceDef
	assert_eq(matter_def.short_label, "Matter", "Matter must not be abbreviated as M")
	assert_eq(matter_def.icon_path, "res://textures/icons/matter_crate.png", "Matter must specify crate icon path")
	assert_true(ResourceLoader.exists(matter_def.icon_path), "matter_crate.png must exist")
	assert_not_null(load(matter_def.icon_path) as Texture2D, "matter_crate.png must load as Texture2D")

	var am_def: ResourceDef = seen["anti_matter"] as ResourceDef
	assert_approx(am_def.base_drop_rate, 0.000001, 0.0000001, "Anti Matter initial drop rate 0.0001% = 0.000001")

	for rare_id: String in ["exotic_matter", "mundane_matter", "dark_matter", "plasma", "free_quarks"]:
		var r_def: ResourceDef = seen[rare_id] as ResourceDef
		assert_false(r_def.unlocked_by_default, "%s must start locked" % rare_id)
		assert_not_null(GameManager.get_tech_node(r_def.unlock_tech_id), "%s must map to valid tech node" % rare_id)


## Verifies NumberFormatter formatting across small, compact K/M/B, and multi-resource cost strings.
func test_number_formatter() -> void:
	assert_eq(NumberFormatter.format(0.0), "0")
	assert_eq(NumberFormatter.format(42.0), "42")
	assert_eq(NumberFormatter.format(1.25), "1.25")
	assert_eq(NumberFormatter.format(1250.0), "1.25K")
	assert_eq(NumberFormatter.format(2500000.0), "2.50M")

	var cost_str: String = NumberFormatter.format_costs(
		{"matter": 250.0, "credits": 50.0},
		GameManager.resource_definitions_by_id
	)
	assert_true(cost_str.contains("250 Matter"), "cost string shows full Matter label")
	assert_false(cost_str.contains("250 M,"), "cost string must not abbreviate Matter as M")
	assert_true(cost_str.contains("50 CR"), "cost string shows Credits label")

	var bb_cost_str: String = NumberFormatter.format_costs_bbcode(
		{"matter": 3000.0, "credits": 50.0},
		GameManager.resource_definitions_by_id,
		14
	)
	assert_true(bb_cost_str.contains("3.00K [img=14x14]res://textures/icons/matter_crate.png[/img]"), "BBCode cost renders Matter crate icon")
	assert_false(bb_cost_str.contains("3.00K M"), "BBCode cost must not abbreviate Matter as M")
	assert_true(bb_cost_str.contains("50 CR"), "BBCode cost keeps CR label")


## Verifies rare resources unlock via Tech Tree and selling resources generates Credits.
func test_unlock_sell_and_steal_priority() -> void:
	assert_true(GameManager.is_resource_unlocked("matter"))
	assert_true(GameManager.is_resource_unlocked("anti_matter"))
	assert_true(GameManager.is_resource_unlocked("credits"))
	assert_false(GameManager.is_resource_unlocked("exotic_matter"))

	GameManager.add_resource("matter", 100.0)
	var earned: float = GameManager.sell_resource("matter", 40.0)
	assert_approx(earned, 40.0, 0.001, "selling 40 Matter yields 40 Credits")
	assert_approx(GameManager.get_resource("matter"), 60.0, 0.001)
	assert_approx(GameManager.get_resource("credits"), 40.0, 0.001)

	# Locked rare resources cannot be sold until unlocked
	GameManager.resources["exotic_matter"] = 5.0
	assert_approx(GameManager.sell_resource("exotic_matter", 5.0), 0.0, 0.001)

	var exotic_node: TechNode = GameManager.get_tech_node("unlock_exotic_matter")
	assert_not_null(exotic_node)
	exotic_node.level = 1
	assert_true(GameManager.is_resource_unlocked("exotic_matter"))
	var rare_credits: float = GameManager.sell_resource("exotic_matter", 2.0)
	assert_approx(rare_credits, 1000.0, 0.001, "2 Exotic Matter * 500 = 1000 CR")

	# steal_resource picks first unlocked positive resource in priority list
	var stolen_cr: Dictionary = GameManager.steal_resource(["credits", "matter"], 15.0)
	assert_eq(str(stolen_cr["resource_id"]), "credits")
	assert_approx(float(stolen_cr["amount"]), 15.0, 0.001)
