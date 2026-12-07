extends Node
## Global game state, resource economy, Tech Tree, Infrastructure, and persistence manager.

signal resource_changed(resource_id: String, new_amount: float)
signal resources_changed()
signal tech_tree_changed()
signal infra_changed()
signal click_performed(result: Dictionary)
signal player_name_changed(new_name: String)
signal volume_changed(new_volume: float)
signal game_saved()
signal game_loaded()

const ResourceDef = preload("res://scripts/resources/resource_def.gd")
const TechNode = preload("res://scripts/tech/tech_node.gd")
const InfraData = preload("res://scripts/infra/infra_data.gd")
const EnemyData = preload("res://scripts/enemies/enemy_data.gd")

const SAVE_PATHS: Array[String] = [
	"user://savegame.json",
]
const AUTO_SAVE_INTERVAL: float = 15.0
const RESOURCES_JSON_PATH: String = "res://data/resources.json"
const TECH_TREE_JSON_PATH: String = "res://data/tech_tree.json"
const INFRA_JSON_PATH: String = "res://data/infrastructure.json"
const ENEMIES_JSON_PATH: String = "res://data/enemies.json"

var player_name: String = "Player":
	set(value):
		player_name = value.strip_edges()
		if player_name.is_empty():
			player_name = "Player"
		player_name_changed.emit(player_name)

var volume: float = 1.0:
	set(value):
		volume = clampf(value, 0.0, 1.0)
		_update_audio_server(volume)
		volume_changed.emit(volume)

# Resources & lifetime tracking
var resource_definitions: Array[ResourceDef] = []
var resource_definitions_by_id: Dictionary = {}
var resources: Dictionary = {}
var lifetime_resources: Dictionary = {}

# Tech Tree DAG
var tech_nodes: Array[TechNode] = []
var tech_nodes_by_id: Dictionary = {}

# Infrastructure definitions & active counts
var infra_definitions: Array[InfraData] = []
var infra_definitions_by_id: Dictionary = {}
var active_infra_counts: Dictionary = {}

# Enemy definitions
var enemy_definitions: Array[EnemyData] = []
var enemy_definitions_by_id: Dictionary = {}

# Counters & stats
var total_clicks: int = 0
var guaranteed_crit_counter: int = 0
var enemies_destroyed: int = 0

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _auto_click_accumulator: float = 0.0
var _auto_save_timer: float = 0.0


func _ready() -> void:
	_rng.randomize()
	_load_resource_definitions()
	_load_tech_tree_definitions()
	_load_infra_definitions()
	_load_enemy_definitions()
	_init_empty_state()
	if has_save_file():
		_load_settings_from_save()
	_update_audio_server(volume)


func _notification(what: int) -> void:
	if (
		what == NOTIFICATION_WM_CLOSE_REQUEST
		or what == NOTIFICATION_APPLICATION_PAUSED
		or what == NOTIFICATION_APPLICATION_FOCUS_OUT
		or what == NOTIFICATION_PREDELETE
	):
		if has_progress():
			save_game()


func _process(delta: float) -> void:
	var auto_rate: float = get_auto_click_rate()
	if auto_rate > 0.0:
		_auto_click_accumulator += delta * auto_rate
		if _auto_click_accumulator >= 1.0:
			var clicks_to_run: int = int(_auto_click_accumulator)
			_auto_click_accumulator -= float(clicks_to_run)
			for _i: int in range(clicks_to_run):
				perform_click(false)

	if has_progress():
		_auto_save_timer += delta
		if _auto_save_timer >= AUTO_SAVE_INTERVAL:
			_auto_save_timer = 0.0
			save_game()


# ---------------------------------------------------------
# Resources API
# ---------------------------------------------------------

## Returns the current balance for `resource_id`.
func get_resource(resource_id: String) -> float:
	return float(resources.get(resource_id, 0.0))


## Returns the lifetime earned total for `resource_id`.
func get_lifetime_resource(resource_id: String) -> float:
	return float(lifetime_resources.get(resource_id, 0.0))


## Sets the balance for `resource_id`, clamping at zero and updating lifetime totals if higher.
func set_resource(resource_id: String, amount: float) -> void:
	var clamped: float = maxf(0.0, amount)
	resources[resource_id] = clamped
	if clamped > get_lifetime_resource(resource_id):
		lifetime_resources[resource_id] = clamped
	resource_changed.emit(resource_id, clamped)
	resources_changed.emit()


## Adds `amount` to `resource_id`.
func add_resource(resource_id: String, amount: float, count_lifetime: bool = true) -> void:
	if amount == 0.0:
		return
	var next_val: float = maxf(0.0, get_resource(resource_id) + amount)
	resources[resource_id] = next_val
	if count_lifetime and amount > 0.0:
		lifetime_resources[resource_id] = get_lifetime_resource(resource_id) + amount
	resource_changed.emit(resource_id, next_val)
	resources_changed.emit()


## Returns the ResourceDef for `resource_id`, or null.
func get_resource_definition(resource_id: String) -> ResourceDef:
	return resource_definitions_by_id.get(resource_id, null) as ResourceDef


## Returns true if the resource is unlocked either by default or via its Tech Tree node.
func is_resource_unlocked(resource_id: String) -> bool:
	var def: ResourceDef = get_resource_definition(resource_id)
	if def == null:
		return false
	if def.unlocked_by_default:
		return true
	if def.unlock_tech_id.is_empty():
		return false
	return get_tech_level(def.unlock_tech_id) >= 1


## Returns all currently unlocked ResourceDef entries in display order.
func get_unlocked_resources() -> Array[ResourceDef]:
	var unlocked: Array[ResourceDef] = []
	for def: ResourceDef in resource_definitions:
		if is_resource_unlocked(def.id):
			unlocked.append(def)
	return unlocked


## Returns true if current resources satisfy every cost in `costs`.
func can_afford_costs(costs: Dictionary) -> bool:
	for res_id: Variant in costs.keys():
		var need: float = float(costs[res_id])
		if get_resource(str(res_id)) + 0.0001 < need:
			return false
	return true


## Deducts all resource costs in `costs` if affordable.
func spend_costs(costs: Dictionary) -> bool:
	if not can_afford_costs(costs):
		return false
	for res_id: Variant in costs.keys():
		var key: String = str(res_id)
		var need: float = float(costs[res_id])
		resources[key] = maxf(0.0, get_resource(key) - need)
		resource_changed.emit(key, float(resources[key]))
	resources_changed.emit()
	return true


## Sells up to `amount` of `resource_id` for Credits based on `sell_value`. Returns Credits earned.
func sell_resource(resource_id: String, amount: float) -> float:
	if amount <= 0.0:
		return 0.0
	var def: ResourceDef = get_resource_definition(resource_id)
	if def == null or def.sell_value <= 0.0 or not is_resource_unlocked(resource_id):
		return 0.0
	var owned: float = get_resource(resource_id)
	var sold: float = minf(owned, amount)
	if sold <= 0.0:
		return 0.0
	var credits_earned: float = sold * def.sell_value
	resources[resource_id] = maxf(0.0, owned - sold)
	resource_changed.emit(resource_id, float(resources[resource_id]))
	add_resource("credits", credits_earned, true)
	return credits_earned


## Steals up to `amount` of an appropriate resource from `preferred_ids`. Returns {resource_id, amount}.
func steal_resource(preferred_ids: Array[String], amount: float) -> Dictionary:
	var req: float = maxf(0.0, amount)
	if req <= 0.0:
		return {"resource_id": "matter", "amount": 0.0}

	var chosen_id: String = ""
	for candidate: String in preferred_ids:
		var def: ResourceDef = get_resource_definition(candidate)
		if def == null or not def.stealable:
			continue
		if is_resource_unlocked(candidate) and get_resource(candidate) > 0.0:
			chosen_id = candidate
			break

	if chosen_id.is_empty():
		chosen_id = "matter"

	var available: float = get_resource(chosen_id)
	var actual: float = minf(available, req)
	if actual > 0.0:
		resources[chosen_id] = maxf(0.0, available - actual)
		resource_changed.emit(chosen_id, float(resources[chosen_id]))
		resources_changed.emit()
	return {
		"resource_id": chosen_id,
		"amount": actual,
	}


## Rewards the player when an enemy is destroyed, awarding bounty and returning stolen cargo.
func reward_enemy_destroyed(
	bounty_resource_id: String,
	bounty: float,
	returned_resource_id: String = "",
	returned_amount: float = 0.0
) -> Dictionary:
	var safe_bounty_res: String = bounty_resource_id if get_resource_definition(bounty_resource_id) != null else "matter"
	var safe_bounty: float = maxf(0.0, bounty)
	if safe_bounty > 0.0:
		add_resource(safe_bounty_res, safe_bounty, true)

	var safe_ret_res: String = returned_resource_id if not returned_resource_id.is_empty() else safe_bounty_res
	var safe_ret_amt: float = maxf(0.0, returned_amount)
	if safe_ret_amt > 0.0:
		add_resource(safe_ret_res, safe_ret_amt, false)

	enemies_destroyed += 1
	return {
		"bounty_resource_id": safe_bounty_res,
		"bounty": safe_bounty,
		"returned_resource_id": safe_ret_res,
		"returned_amount": safe_ret_amt,
	}


# ---------------------------------------------------------
# Tech Tree & Click Mechanics
# ---------------------------------------------------------

## Returns the TechNode for `tech_id`, or null.
func get_tech_node(tech_id: String) -> TechNode:
	return tech_nodes_by_id.get(tech_id, null) as TechNode


## Returns the upgrade level of `tech_id` (0 if missing or unpurchased).
func get_tech_level(tech_id: String) -> int:
	var node: TechNode = get_tech_node(tech_id)
	return node.level if node != null else 0


## Returns true if all parent upgrade requirements for `node` are satisfied.
func is_tech_unlockable(node: TechNode) -> bool:
	if node == null:
		return false
	return node.is_parent_requirement_met(tech_nodes_by_id)


## Returns true if `node` is unlockable and the player can afford `count` upgrades.
func can_afford_tech(node: TechNode, count: int = 1) -> bool:
	if not is_tech_unlockable(node):
		return false
	return can_afford_costs(node.get_bulk_costs(count))


## Purchases `count` levels of `node`. Returns true on success.
func buy_tech(node: TechNode, count: int = 1) -> bool:
	var n: int = maxi(1, count)
	if not is_tech_unlockable(node):
		return false
	var costs: Dictionary = node.get_bulk_costs(n)
	if not spend_costs(costs):
		return false

	var was_zero: bool = node.level == 0
	node.level += n
	tech_tree_changed.emit()
	if was_zero and node.effect_type == "unlock_resource":
		resources_changed.emit()
	save_game()
	return true


## Returns effective Click Power (starts at 1.0, +1% / +0.01 per Click Power upgrade).
func get_click_power() -> float:
	var cp_node: TechNode = get_tech_node("click_power")
	var per_lvl: float = cp_node.effect_per_level if cp_node != null else 0.01
	return 1.0 + float(get_tech_level("click_power")) * per_lvl


## Returns current Anti Matter drop probability per click (starts at 0.000001 = 0.0001%).
func get_anti_matter_chance() -> float:
	var am_def: ResourceDef = get_resource_definition("anti_matter")
	var base_rate: float = am_def.base_drop_rate if am_def != null else 0.000001
	var am_node: TechNode = get_tech_node("anti_matter_capture")
	var per_lvl: float = am_node.effect_per_level if am_node != null else 0.0001
	return base_rate + float(get_tech_level("anti_matter_capture")) * per_lvl


## Returns passive clicks/second from the Auto Click Tech Tree node.
func get_auto_click_rate() -> float:
	var auto_node: TechNode = get_tech_node("auto_click")
	var per_lvl: float = auto_node.effect_per_level if auto_node != null else 1.0
	return float(get_tech_level("auto_click")) * per_lvl


## Returns combined passive clicks/second (Tech Auto Click + active Auto-Miners).
func get_total_cps() -> float:
	return get_auto_click_rate() + float(get_active_infra_count("auto_miner"))


## Returns Critical Click probability (supports values > 1.0 for multi-crits).
func get_crit_chance() -> float:
	var crit_node: TechNode = get_tech_node("critical_click")
	var per_lvl: float = crit_node.effect_per_level if crit_node != null else 0.01
	return float(get_tech_level("critical_click")) * per_lvl


## Returns Critical Hit Damage multiplier (starts at 2.0, +0.01 per Critical Damage upgrade).
func get_crit_damage() -> float:
	var dmg_node: TechNode = get_tech_node("critical_damage")
	var per_lvl: float = dmg_node.effect_per_level if dmg_node != null else 0.01
	return 2.0 + float(get_tech_level("critical_damage")) * per_lvl


## Returns guaranteed crit breakdown: {"guaranteed_per_click": int, "interval": int}.
## At level L:
##   - Every 1000 upgrades grants +1 guaranteed crit on every click (L / 1000).
##   - The remainder (L % 1000), if > 0, grants an extra crit every (1000 - remainder) clicks.
##   - Example: L=1 -> 0 per click, 1 crit every 999 clicks; L=1001 -> 1 per click, 2x crit every 999 clicks.
func get_guaranteed_crit_info() -> Dictionary:
	var lvl: int = get_tech_level("guaranteed_crit")
	if lvl <= 0:
		return {"guaranteed_per_click": 0, "interval": 0}
	var guaranteed_per_click: int = int(lvl / 1000)
	var extra: int = lvl % 1000
	var interval: int = (1000 - extra) if extra > 0 else 0
	return {
		"guaranteed_per_click": guaranteed_per_click,
		"interval": interval,
	}


## Executes a black hole click (manual or automated), handling crits, multi-crits, and resource drops.
func perform_click(is_manual: bool = true, rng_override: RandomNumberGenerator = null) -> Dictionary:
	var rng: RandomNumberGenerator = rng_override if rng_override != null else _rng
	total_clicks += 1

	# 1. Guaranteed crits
	var gc_info: Dictionary = get_guaranteed_crit_info()
	var guaranteed_crits: int = int(gc_info["guaranteed_per_click"])
	var gc_interval: int = int(gc_info["interval"])
	if gc_interval > 0:
		guaranteed_crit_counter += 1
		if guaranteed_crit_counter >= gc_interval:
			guaranteed_crit_counter = 0
			guaranteed_crits += 1
	else:
		guaranteed_crit_counter = 0

	# 2. Random crits (supports > 100% chance for multi-crits)
	var crit_chance: float = get_crit_chance()
	var random_crits: int = int(floor(crit_chance))
	var frac_crit: float = crit_chance - float(random_crits)
	if frac_crit > 0.0 and rng.randf() < frac_crit:
		random_crits += 1

	var total_crits: int = guaranteed_crits + random_crits
	var crit_dmg: float = get_crit_damage()
	var crit_mult: float = pow(crit_dmg, float(total_crits)) if total_crits > 0 else 1.0

	# 3. Primary Matter reward
	var matter_gain: float = get_click_power() * crit_mult
	var drops: Dictionary = {"matter": matter_gain}
	add_resource("matter", matter_gain, true)

	# 4. Anti Matter drop
	var am_chance: float = get_anti_matter_chance()
	var am_whole: int = int(floor(am_chance))
	var am_frac: float = am_chance - float(am_whole)
	var am_drops: int = am_whole + (1 if (am_frac > 0.0 and rng.randf() < am_frac) else 0)
	if am_drops > 0:
		var am_amount: float = float(am_drops) * crit_mult
		drops["anti_matter"] = am_amount
		add_resource("anti_matter", am_amount, true)

	# 5. Unlocked rare resources
	for def: ResourceDef in resource_definitions:
		if def.id == "matter" or def.id == "anti_matter" or def.id == "credits":
			continue
		if not is_resource_unlocked(def.id):
			continue
		var unlock_lvl: int = get_tech_level(def.unlock_tech_id)
		var unlock_node: TechNode = get_tech_node(def.unlock_tech_id)
		var per_lvl: float = unlock_node.effect_per_level if unlock_node != null else 0.0
		var chance: float = def.base_drop_rate + float(maxi(0, unlock_lvl - 1)) * per_lvl
		var whole_r: int = int(floor(chance))
		var frac_r: float = chance - float(whole_r)
		var drop_cnt: int = whole_r + (1 if (frac_r > 0.0 and rng.randf() < frac_r) else 0)
		if drop_cnt > 0:
			var amt: float = float(drop_cnt) * crit_mult
			drops[def.id] = amt
			add_resource(def.id, amt, true)

	var result: Dictionary = {
		"matter": matter_gain,
		"drops": drops,
		"crit_count": total_crits,
		"crit_multiplier": crit_mult,
		"is_manual": is_manual,
	}
	click_performed.emit(result)
	return result


# ---------------------------------------------------------
# Infrastructure API
# ---------------------------------------------------------

## Returns the InfraData definition for `infra_id`, or null.
func get_infra_definition(infra_id: String) -> InfraData:
	return infra_definitions_by_id.get(infra_id, null) as InfraData


## Returns the number of currently active Infrastructure units of class `infra_id`.
func get_active_infra_count(infra_id: String) -> int:
	return maxi(0, int(active_infra_counts.get(infra_id, 0)))


## Returns the purchase cost for the next unit of `infra_id` (+50% per active unit).
func get_infra_cost(infra_id: String) -> Dictionary:
	var def: InfraData = get_infra_definition(infra_id)
	if def == null:
		return {}
	return def.get_cost_for_active_count(get_active_infra_count(infra_id))


## Returns true if the player can afford the next unit of `infra_id`.
func can_afford_infra(infra_id: String) -> bool:
	var costs: Dictionary = get_infra_cost(infra_id)
	if costs.is_empty():
		return false
	return can_afford_costs(costs)


## Purchases one unit of `infra_id`. Returns true on success.
func buy_infra(infra_id: String) -> bool:
	var def: InfraData = get_infra_definition(infra_id)
	if def == null:
		return false
	var costs: Dictionary = get_infra_cost(infra_id)
	if not spend_costs(costs):
		return false
	active_infra_counts[infra_id] = get_active_infra_count(infra_id) + 1
	infra_changed.emit()
	save_game()
	return true


## Decrements active unit count when an Infrastructure unit is destroyed by enemies.
func notify_infra_destroyed(infra_id: String) -> void:
	var cur: int = get_active_infra_count(infra_id)
	if cur > 0:
		active_infra_counts[infra_id] = cur - 1
		infra_changed.emit()


## Awards Credits for a Freighter Trader completing its patrol (25 clicks worth of Matter in Credits).
func award_trader_payout(clicks_equivalent: float = 25.0) -> float:
	var matter_def: ResourceDef = get_resource_definition("matter")
	var matter_sell: float = matter_def.sell_value if matter_def != null else 1.0
	var credits_earned: float = maxf(0.0, clicks_equivalent * get_click_power() * matter_sell)
	if credits_earned > 0.0:
		add_resource("credits", credits_earned, true)
	return credits_earned


# ---------------------------------------------------------
# Enemies API
# ---------------------------------------------------------

## Returns the EnemyData definition for `id`, or null.
func get_enemy_definition_by_id(id: String) -> EnemyData:
	return enemy_definitions_by_id.get(id, null) as EnemyData


## Returns all enemy definitions unlocked for the player's current lifetime Matter.
func get_unlocked_enemies() -> Array[EnemyData]:
	var unlocked: Array[EnemyData] = []
	var earned_matter: float = get_lifetime_resource("matter")
	for def: EnemyData in enemy_definitions:
		if earned_matter >= def.unlock_matter:
			unlocked.append(def)
	return unlocked


# ---------------------------------------------------------
# Reset & Progress Helpers
# ---------------------------------------------------------

## Returns true if the player has non-default state worth persisting.
func has_progress() -> bool:
	if total_clicks > 0 or enemies_destroyed > 0:
		return true
	for res_id: Variant in resources.keys():
		if float(resources[res_id]) > 0.0:
			return true
	for node: TechNode in tech_nodes:
		if node.level > 0:
			return true
	for infra_id: Variant in active_infra_counts.keys():
		if int(active_infra_counts[infra_id]) > 0:
			return true
	return false


## Resets all run state (resources, Tech Tree levels, Infrastructure, and counters).
func reset_game() -> void:
	_init_empty_state()
	for node: TechNode in tech_nodes:
		node.reset()
	total_clicks = 0
	guaranteed_crit_counter = 0
	enemies_destroyed = 0
	_auto_click_accumulator = 0.0
	_auto_save_timer = 0.0
	resources_changed.emit()
	tech_tree_changed.emit()
	infra_changed.emit()


## Alias preserved for scene/test convenience.
func reset_score() -> void:
	reset_game()


# ---------------------------------------------------------
# Save & Load File System (user:// only)
# ---------------------------------------------------------

func _get_writable_save_path() -> String:
	return SAVE_PATHS[0]


func _get_existing_save_path() -> String:
	for path: String in SAVE_PATHS:
		if FileAccess.file_exists(path):
			var file: FileAccess = FileAccess.open(path, FileAccess.READ)
			if file:
				file.close()
				return path
	return ""


## Returns true if a save file exists in user://.
func has_save_file() -> bool:
	return _get_existing_save_path() != ""


## Saves full game state (schema v3) to user://savegame.json.
func save_game() -> bool:
	var path: String = _get_writable_save_path()
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if not file:
		printerr("Failed to save game to file at path: ", path, " error code: ", FileAccess.get_open_error())
		return false

	var tech_save_dict: Dictionary = {}
	for node: TechNode in tech_nodes:
		if node.level > 0:
			tech_save_dict[node.id] = node.level

	var save_data: Dictionary = {
		"version": 3,
		"player_name": player_name,
		"volume": volume,
		"resources": resources.duplicate(),
		"lifetime_resources": lifetime_resources.duplicate(),
		"total_clicks": total_clicks,
		"guaranteed_crit_counter": guaranteed_crit_counter,
		"enemies_destroyed": enemies_destroyed,
		"tech_levels": tech_save_dict,
		"active_infra_counts": active_infra_counts.duplicate(),
		"saved_at": Time.get_datetime_string_from_system(),
	}

	var json_str: String = JSON.stringify(save_data, "\t")
	file.store_string(json_str)
	file.flush()
	file.close()
	game_saved.emit()
	return true


## Loads game state from user://savegame.json (supports v3 and migrates v1/v2 saves).
func load_game() -> bool:
	var path: String = _get_existing_save_path()
	if path == "":
		return false

	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if not file:
		return false

	var content: String = file.get_as_text()
	file.close()

	var json: JSON = JSON.new()
	var err: Error = json.parse(content)
	if err != OK:
		printerr("Failed to parse save file JSON: ", json.get_error_message())
		return false

	if typeof(json.data) != TYPE_DICTIONARY:
		return false

	var data: Dictionary = json.data as Dictionary
	_init_empty_state()
	for node: TechNode in tech_nodes:
		node.reset()

	if data.has("player_name"):
		player_name = str(data["player_name"])
	if data.has("volume"):
		volume = float(data["volume"])
	if data.has("enemies_destroyed"):
		enemies_destroyed = maxi(0, int(data["enemies_destroyed"]))
	else:
		enemies_destroyed = 0

	var version: int = int(data.get("version", 1))
	if version >= 3:
		_apply_v3_save_data(data)
	else:
		_migrate_legacy_v1_v2_save(data)

	_auto_click_accumulator = 0.0
	_auto_save_timer = 0.0

	resources_changed.emit()
	tech_tree_changed.emit()
	infra_changed.emit()
	game_loaded.emit()
	return true


func _apply_v3_save_data(data: Dictionary) -> void:
	total_clicks = maxi(0, int(data.get("total_clicks", 0)))
	guaranteed_crit_counter = maxi(0, int(data.get("guaranteed_crit_counter", 0)))

	if data.has("resources") and typeof(data["resources"]) == TYPE_DICTIONARY:
		var res_dict: Dictionary = data["resources"] as Dictionary
		for res_id: Variant in res_dict.keys():
			resources[str(res_id)] = maxf(0.0, float(res_dict[res_id]))

	if data.has("lifetime_resources") and typeof(data["lifetime_resources"]) == TYPE_DICTIONARY:
		var life_dict: Dictionary = data["lifetime_resources"] as Dictionary
		for res_id: Variant in life_dict.keys():
			var key: String = str(res_id)
			lifetime_resources[key] = maxf(get_resource(key), float(life_dict[res_id]))

	for def: ResourceDef in resource_definitions:
		if get_resource(def.id) > get_lifetime_resource(def.id):
			lifetime_resources[def.id] = get_resource(def.id)

	if data.has("tech_levels") and typeof(data["tech_levels"]) == TYPE_DICTIONARY:
		var tech_dict: Dictionary = data["tech_levels"] as Dictionary
		for tech_id: Variant in tech_dict.keys():
			var node: TechNode = get_tech_node(str(tech_id))
			if node != null:
				node.level = maxi(0, int(tech_dict[tech_id]))

	if data.has("active_infra_counts") and typeof(data["active_infra_counts"]) == TYPE_DICTIONARY:
		var infra_dict: Dictionary = data["active_infra_counts"] as Dictionary
		for infra_id: Variant in infra_dict.keys():
			var key: String = str(infra_id)
			if infra_definitions_by_id.has(key):
				active_infra_counts[key] = maxi(0, int(infra_dict[infra_id]))


func _migrate_legacy_v1_v2_save(data: Dictionary) -> void:
	var legacy_score: float = maxf(0.0, float(data.get("score", 0.0)))
	var legacy_earned: float = maxf(legacy_score, float(data.get("total_clicks_earned", legacy_score)))
	resources["matter"] = legacy_score
	lifetime_resources["matter"] = legacy_earned
	total_clicks = int(legacy_earned)
	guaranteed_crit_counter = 0

	var legacy_auto: int = 0
	if data.has("upgrades") and typeof(data["upgrades"]) == TYPE_DICTIONARY:
		var up_dict: Dictionary = data["upgrades"] as Dictionary
		legacy_auto += maxi(0, int(up_dict.get("auto_clicker", 0)))
		legacy_auto += maxi(0, int(up_dict.get("double_clicker", 0))) * 2
		legacy_auto += maxi(0, int(up_dict.get("mega_clicker", 0))) * 5
	else:
		legacy_auto += maxi(0, int(data.get("auto_clickers", 0)))
		legacy_auto += maxi(0, int(data.get("double_clickers", 0))) * 2

	if legacy_auto > 0:
		var cp_node: TechNode = get_tech_node("click_power")
		if cp_node != null and cp_node.level < 1:
			cp_node.level = 1
		var auto_node: TechNode = get_tech_node("auto_click")
		if auto_node != null:
			auto_node.level = legacy_auto


func _load_settings_from_save() -> void:
	var path: String = _get_existing_save_path()
	if path == "":
		return
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if not file:
		return
	var content: String = file.get_as_text()
	file.close()
	var json: JSON = JSON.new()
	if json.parse(content) == OK and typeof(json.data) == TYPE_DICTIONARY:
		var data: Dictionary = json.data as Dictionary
		if data.has("player_name"):
			player_name = str(data["player_name"])
		if data.has("volume"):
			volume = float(data["volume"])


## Deletes the save file from user://.
func delete_save() -> void:
	for path: String in SAVE_PATHS:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


# ---------------------------------------------------------
# Initialization & JSON Loaders
# ---------------------------------------------------------

func _init_empty_state() -> void:
	resources.clear()
	lifetime_resources.clear()
	for def: ResourceDef in resource_definitions:
		resources[def.id] = 0.0
		lifetime_resources[def.id] = 0.0

	active_infra_counts.clear()
	for infra_def: InfraData in infra_definitions:
		active_infra_counts[infra_def.id] = 0


func _load_resource_definitions() -> void:
	resource_definitions.clear()
	resource_definitions_by_id.clear()
	var rows: Array = _read_json_array(RESOURCES_JSON_PATH)
	for item: Variant in rows:
		if typeof(item) == TYPE_DICTIONARY:
			var def: ResourceDef = ResourceDef.from_dict(item as Dictionary)
			resource_definitions.append(def)
			resource_definitions_by_id[def.id] = def


func _load_tech_tree_definitions() -> void:
	tech_nodes.clear()
	tech_nodes_by_id.clear()
	var rows: Array = _read_json_array(TECH_TREE_JSON_PATH)
	for item: Variant in rows:
		if typeof(item) == TYPE_DICTIONARY:
			var node: TechNode = TechNode.from_dict(item as Dictionary)
			tech_nodes.append(node)
			tech_nodes_by_id[node.id] = node

	# Wire reverse parent -> children relationships
	for node: TechNode in tech_nodes:
		node.children_ids.clear()
	for node: TechNode in tech_nodes:
		for pid: String in node.parent_ids:
			var parent_node: TechNode = get_tech_node(pid)
			if parent_node != null and not parent_node.children_ids.has(node.id):
				parent_node.children_ids.append(node.id)


func _load_infra_definitions() -> void:
	infra_definitions.clear()
	infra_definitions_by_id.clear()
	var rows: Array = _read_json_array(INFRA_JSON_PATH)
	for item: Variant in rows:
		if typeof(item) == TYPE_DICTIONARY:
			var def: InfraData = InfraData.from_dict(item as Dictionary)
			infra_definitions.append(def)
			infra_definitions_by_id[def.id] = def


func _load_enemy_definitions() -> void:
	enemy_definitions.clear()
	enemy_definitions_by_id.clear()
	var rows: Array = _read_json_array(ENEMIES_JSON_PATH)
	for item: Variant in rows:
		if typeof(item) == TYPE_DICTIONARY:
			var def: EnemyData = EnemyData.from_dict(item as Dictionary)
			enemy_definitions.append(def)
			enemy_definitions_by_id[def.id] = def


func _read_json_array(json_path: String) -> Array:
	if not FileAccess.file_exists(json_path):
		return []
	var file: FileAccess = FileAccess.open(json_path, FileAccess.READ)
	if not file:
		return []
	var content: String = file.get_as_text()
	file.close()
	var json: JSON = JSON.new()
	if json.parse(content) == OK and typeof(json.data) == TYPE_ARRAY:
		return json.data as Array
	return []


func _update_audio_server(vol: float) -> void:
	var master_bus_idx: int = AudioServer.get_bus_index("Master")
	if master_bus_idx >= 0:
		if vol <= 0.001:
			AudioServer.set_bus_mute(master_bus_idx, true)
		else:
			AudioServer.set_bus_mute(master_bus_idx, false)
			AudioServer.set_bus_volume_db(master_bus_idx, linear_to_db(vol))
