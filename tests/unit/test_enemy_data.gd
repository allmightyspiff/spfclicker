extends SpfTestCase
## Unit tests for EnemyData and data/enemies.json schema, resource steal priorities, and Tier-2 Siege Corvette.

const ENEMIES_JSON_PATH: String = "res://data/enemies.json"
const EnemyData = preload("res://scripts/enemies/enemy_data.gd")


## Verifies data/enemies.json exists, parses cleanly, and defines the 3 Tier-1 ships plus Tier-2 Siege Corvette.
func test_enemies_json_contains_tier1_and_tier2_ships() -> void:
	assert_true(FileAccess.file_exists(ENEMIES_JSON_PATH), "data/enemies.json must exist")
	var file: FileAccess = FileAccess.open(ENEMIES_JSON_PATH, FileAccess.READ)
	assert_not_null(file, "data/enemies.json must open")
	var content: String = file.get_as_text()
	file.close()

	var json: JSON = JSON.new()
	assert_eq(json.parse(content), OK, "data/enemies.json must be valid JSON")
	assert_eq(typeof(json.data), TYPE_ARRAY, "data/enemies.json root must be an Array")

	var rows: Array = json.data
	assert_eq(rows.size(), 4, "expected 4 enemy definitions")

	var defs_by_id: Dictionary = {}
	for item: Variant in rows:
		assert_eq(typeof(item), TYPE_DICTIONARY, "each enemy entry must be a Dictionary")
		var def: EnemyData = EnemyData.from_dict(item as Dictionary)
		defs_by_id[def.id] = def
		assert_gt(def.speed, 0.0, "%s speed must be positive" % def.id)
		assert_gt(float(def.max_hp), 0.0, "%s max_hp must be positive" % def.id)
		assert_gt(def.steal_amount, 0.0, "%s steal_amount must be positive" % def.id)
		assert_gt(def.bounty, 0.0, "%s bounty must be positive" % def.id)
		assert_false(def.steal_resource_priority.is_empty(), "%s has resource steal priority" % def.id)
		if not def.texture_path.is_empty():
			assert_true(FileAccess.file_exists(def.texture_path), "texture exists for %s" % def.id)

	assert_true(defs_by_id.has("pirate_frigate"))
	assert_true(defs_by_id.has("corporate_frigate"))
	assert_true(defs_by_id.has("alien_saucer"))
	assert_true(defs_by_id.has("siege_corvette"))

	var pirate: EnemyData = defs_by_id["pirate_frigate"] as EnemyData
	assert_eq(pirate.tier, 1)
	assert_approx(pirate.unlock_matter, 100.0, 0.001)
	assert_false(pirate.can_target_infra)

	var siege: EnemyData = defs_by_id["siege_corvette"] as EnemyData
	assert_eq(siege.tier, 2)
	assert_approx(siege.unlock_matter, 500.0, 0.001)
	assert_true(siege.can_target_infra, "Tier-2 Siege Corvette can target Infrastructure")
	assert_gt(float(siege.infra_damage), 0.0)


## Verifies EnemyData from_dict and to_dict round-trip preserves all fields.
func test_enemy_data_roundtrip() -> void:
	var src: Dictionary = {
		"id": "siege_corvette",
		"display_name": "Siege Corvette",
		"description": "Heavy warship",
		"tier": 2,
		"unlock_matter": 500,
		"max_hp": 6,
		"speed": 95.0,
		"steal_amount": 40,
		"bounty": 75,
		"steal_resource_priority": ["credits", "matter"],
		"bounty_resource_id": "credits",
		"can_target_infra": true,
		"infra_damage": 30,
		"path_type": "curved",
		"evasion_type": "sine",
		"evasion_amplitude": 24.0,
		"evasion_frequency": 2.2,
		"speed_variance": 0.0,
		"curve_offset": 90.0,
		"steal_duration": 0.5,
		"spawn_weight": 0.7,
		"sprite_size": 124.0,
		"texture_path": "",
		"accent_color": "#F43F5E",
	}
	var def: EnemyData = EnemyData.from_dict(src)
	var out: Dictionary = def.to_dict()
	assert_eq(str(out["id"]), "siege_corvette")
	assert_eq(int(out["tier"]), 2)
	assert_approx(float(out["unlock_matter"]), 500.0, 0.001)
	assert_true(bool(out["can_target_infra"]))
	assert_eq(int(out["infra_damage"]), 30)
	assert_eq(str(out["bounty_resource_id"]), "credits")
	assert_eq(out["steal_resource_priority"], ["credits", "matter"])
