extends SpfTestCase
## Unit tests validating res://data/upgrades.json schema and balance bounds.

const UPGRADES_PATH: String = "res://data/upgrades.json"
const UpgradeSourceScript = preload("res://scripts/upgrade_source.gd")


## Verifies data/upgrades.json exists and parses as a non-empty JSON array.
func test_upgrades_json_exists_and_valid() -> void:
	assert_true(FileAccess.file_exists(UPGRADES_PATH), "upgrades.json must exist")
	var file: FileAccess = FileAccess.open(UPGRADES_PATH, FileAccess.READ)
	assert_not_null(file, "upgrades.json must open for reading")
	var content: String = file.get_as_text()
	file.close()

	var json: JSON = JSON.new()
	var err: Error = json.parse(content)
	assert_eq(err, OK, "upgrades.json must parse cleanly")
	assert_eq(typeof(json.data), TYPE_ARRAY, "top-level JSON must be an Array")

	var items: Array = json.data as Array
	assert_gt(float(items.size()), 0.0, "upgrades.json must contain at least one upgrade")


## Verifies every entry has required fields, unique IDs, positive costs/CPS, and >1x scaling.
func test_upgrades_json_schema_and_bounds() -> void:
	var file: FileAccess = FileAccess.open(UPGRADES_PATH, FileAccess.READ)
	var json: JSON = JSON.new()
	assert_eq(json.parse(file.get_as_text()), OK)
	file.close()

	var items: Array = json.data as Array
	var seen_ids: Dictionary = {}
	var required_keys: Array[String] = [
		"id",
		"name",
		"description",
		"base_cost",
		"cps",
		"cost_multiplier",
	]

	for i: int in range(items.size()):
		assert_eq(typeof(items[i]), TYPE_DICTIONARY, "entry %d must be a Dictionary" % i)
		var entry: Dictionary = items[i] as Dictionary
		for key: String in required_keys:
			assert_true(entry.has(key), "entry %d missing key '%s'" % [i, key])

		var id_str: String = str(entry["id"]).strip_edges()
		assert_ne(id_str, "", "entry %d id must not be empty" % i)
		assert_false(seen_ids.has(id_str), "duplicate upgrade id: %s" % id_str)
		seen_ids[id_str] = true

		assert_ne(str(entry["name"]).strip_edges(), "", "entry %s name must not be empty" % id_str)
		assert_gt(float(entry["base_cost"]), 0.0, "entry %s base_cost > 0" % id_str)
		assert_gt(float(entry["cps"]), 0.0, "entry %s cps > 0" % id_str)
		assert_gt(float(entry["cost_multiplier"]), 1.0, "entry %s cost_multiplier > 1.0" % id_str)

		var up: UpgradeSource = UpgradeSourceScript.from_dict(entry)
		assert_eq(up.id, id_str)
		assert_gt(float(up.get_current_cost()), 0.0)
