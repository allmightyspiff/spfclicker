extends SpfTestCase
## Unit tests for EnemyData and data/enemies.json schema & low-level ship definitions.

const ENEMIES_JSON_PATH: String = "res://data/enemies.json"


## Verifies data/enemies.json exists, parses as a JSON array, and contains all 3 low-level ships.
func test_enemies_json_contains_three_low_level_ships() -> void:
	assert_true(FileAccess.file_exists(ENEMIES_JSON_PATH), "data/enemies.json must exist")
	var file: FileAccess = FileAccess.open(ENEMIES_JSON_PATH, FileAccess.READ)
	assert_not_null(file, "data/enemies.json must open")
	var content: String = file.get_as_text()
	file.close()

	var json: JSON = JSON.new()
	assert_eq(json.parse(content), OK, "data/enemies.json must be valid JSON")
	assert_eq(typeof(json.data), TYPE_ARRAY, "data/enemies.json root must be an Array")

	var rows: Array = json.data
	assert_eq(rows.size(), 3, "expected 3 low-level enemy definitions")

	var ids: Array[String] = []
	for item: Variant in rows:
		assert_eq(typeof(item), TYPE_DICTIONARY, "each enemy entry must be a Dictionary")
		var def: EnemyData = EnemyData.from_dict(item as Dictionary)
		ids.append(def.id)
		assert_eq(def.tier, 1, "%s should be tier 1" % def.id)
		assert_eq(def.unlock_clicks, 100, "%s should unlock at 100 clicks" % def.id)
		assert_eq(def.path_type, "straight", "%s low-level path should be straight" % def.id)
		assert_eq(def.evasion_type, "none", "%s low-level evasion should be none" % def.id)
		assert_gt(def.speed, 0.0, "%s speed must be positive" % def.id)
		assert_gt(float(def.max_hp), 0.0, "%s max_hp must be positive" % def.id)
		assert_gt(float(def.steal_amount), 0.0, "%s steal_amount must be positive" % def.id)
		assert_gt(float(def.bounty), 0.0, "%s bounty must be positive" % def.id)
		assert_true(FileAccess.file_exists(def.texture_path), "texture exists for %s" % def.id)

	assert_true(ids.has("pirate_frigate"), "pirate_frigate present")
	assert_true(ids.has("corporate_frigate"), "corporate_frigate present")
	assert_true(ids.has("alien_saucer"), "alien_saucer present")


## Verifies EnemyData from_dict and to_dict round-trip preserves values.
func test_enemy_data_roundtrip() -> void:
	var src: Dictionary = {
		"id": "pirate_frigate",
		"display_name": "Pirate Frigate",
		"description": "Junkrat raider",
		"tier": 1,
		"unlock_clicks": 100,
		"max_hp": 3,
		"speed": 85.0,
		"steal_amount": 15,
		"bounty": 25,
		"path_type": "straight",
		"evasion_type": "none",
		"evasion_amplitude": 0.0,
		"evasion_frequency": 0.0,
		"speed_variance": 0.0,
		"curve_offset": 0.0,
		"steal_duration": 0.45,
		"spawn_weight": 1.0,
		"sprite_size": 116.0,
		"texture_path": "res://textures/enemies/pirate_frigate.png",
		"accent_color": "#F97316",
	}
	var def: EnemyData = EnemyData.from_dict(src)
	var out: Dictionary = def.to_dict()
	assert_eq(str(out["id"]), "pirate_frigate")
	assert_eq(str(out["display_name"]), "Pirate Frigate")
	assert_eq(int(out["unlock_clicks"]), 100)
	assert_eq(int(out["max_hp"]), 3)
	assert_approx(float(out["speed"]), 85.0, 0.001)
	assert_eq(int(out["steal_amount"]), 15)
	assert_eq(int(out["bounty"]), 25)
	assert_eq(str(out["path_type"]), "straight")
	assert_eq(str(out["evasion_type"]), "none")
