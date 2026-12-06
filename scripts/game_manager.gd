extends Node

signal score_changed(new_score: int)
signal player_name_changed(new_name: String)
signal volume_changed(new_volume: float)
signal clickers_changed()
signal game_saved()
signal game_loaded()

var player_name: String = "Player":
	set(value):
		player_name = value.strip_edges()
		if player_name.is_empty():
			player_name = "Player"
		player_name_changed.emit(player_name)

var volume: float = 1.0: # 0.0 to 1.0
	set(value):
		volume = clampf(value, 0.0, 1.0)
		_update_audio_server(volume)
		volume_changed.emit(volume)

var score: int = 0:
	set(value):
		score = maxi(0, value)
		if score > total_clicks_earned:
			total_clicks_earned = score
		score_changed.emit(score)

var total_clicks_earned: int = 0
var enemies_destroyed: int = 0

const UpgradeSource = preload("res://scripts/upgrade_source.gd")
const EnemyData = preload("res://scripts/enemies/enemy_data.gd")

# Upgrades collection (UpgradeSource instances)
var upgrades: Array = []
var upgrades_by_id: Dictionary = {}

# Enemy definitions (EnemyData instances)
var enemy_definitions: Array[EnemyData] = []
var enemy_definitions_by_id: Dictionary = {}

# Backward-compatibility accessors
var auto_clickers: int:
	get:
		var u = get_upgrade_by_id("auto_clicker")
		return u.count if u else 0
	set(value):
		var u = get_upgrade_by_id("auto_clicker")
		if u:
			u.count = maxi(0, value)
			clickers_changed.emit()

var double_clickers: int:
	get:
		var u = get_upgrade_by_id("double_clicker")
		return u.count if u else 0
	set(value):
		var u = get_upgrade_by_id("double_clicker")
		if u:
			u.count = maxi(0, value)
			clickers_changed.emit()

const SAVE_PATHS: Array[String] = [
	"user://savegame.json",
	"res://savegame.json"
]

var _auto_click_accumulator: float = 0.0
var _auto_save_timer: float = 0.0
const AUTO_SAVE_INTERVAL: float = 15.0

func _ready() -> void:
	_load_upgrade_definitions()
	_load_enemy_definitions()
	if has_save_file():
		_load_settings_from_save()
	_update_audio_server(volume)

func _load_upgrade_definitions() -> void:
	upgrades.clear()
	upgrades_by_id.clear()
	
	var json_path = "res://data/upgrades.json"
	if FileAccess.file_exists(json_path):
		var file = FileAccess.open(json_path, FileAccess.READ)
		if file:
			var content = file.get_as_text()
			file.close()
			var json = JSON.new()
			if json.parse(content) == OK and typeof(json.data) == TYPE_ARRAY:
				for item in json.data:
					if typeof(item) == TYPE_DICTIONARY:
						var up = UpgradeSource.from_dict(item)
						upgrades.append(up)
						upgrades_by_id[up.id] = up
						up.count_changed.connect(func(_c): clickers_changed.emit())
						
	# Fallback default upgrades if JSON was empty or missing
	if upgrades.is_empty():
		var def_auto = UpgradeSource.new("auto_clicker", "Auto Clicker", "+1 click per second", 100, 1, 1.12)
		var def_double = UpgradeSource.new("double_clicker", "Double Clicker", "+2 clicks per second", 200, 2, 1.12)
		upgrades = [def_auto, def_double]
		upgrades_by_id["auto_clicker"] = def_auto
		upgrades_by_id["double_clicker"] = def_double
		def_auto.count_changed.connect(func(_c): clickers_changed.emit())
		def_double.count_changed.connect(func(_c): clickers_changed.emit())

func get_upgrade_by_id(id: String) -> UpgradeSource:
	return upgrades_by_id.get(id, null)

func _load_enemy_definitions() -> void:
	enemy_definitions.clear()
	enemy_definitions_by_id.clear()

	var json_path: String = "res://data/enemies.json"
	if FileAccess.file_exists(json_path):
		var file: FileAccess = FileAccess.open(json_path, FileAccess.READ)
		if file:
			var content: String = file.get_as_text()
			file.close()
			var json: JSON = JSON.new()
			if json.parse(content) == OK and typeof(json.data) == TYPE_ARRAY:
				for item: Variant in json.data:
					if typeof(item) == TYPE_DICTIONARY:
						var def: EnemyData = EnemyData.from_dict(item as Dictionary)
						enemy_definitions.append(def)
						enemy_definitions_by_id[def.id] = def

	if enemy_definitions.is_empty():
		var fallback_defs: Array[Dictionary] = [
			{
				"id": "pirate_frigate",
				"display_name": "Pirate Frigate",
				"description": "Scrap-welded junkrat cargo raider that plunders clicks in a straight run.",
				"tier": 1,
				"unlock_clicks": 100,
				"max_hp": 3,
				"speed": 85.0,
				"steal_amount": 15,
				"bounty": 25,
				"path_type": "straight",
				"evasion_type": "none",
				"texture_path": "res://textures/enemies/pirate_frigate.png",
				"accent_color": "#F97316",
			},
			{
				"id": "corporate_frigate",
				"display_name": "Corporate Frigate",
				"description": "Armored syndicate cargo vessel executing a steady extraction sweep.",
				"tier": 1,
				"unlock_clicks": 100,
				"max_hp": 4,
				"speed": 72.0,
				"steal_amount": 20,
				"bounty": 35,
				"path_type": "straight",
				"evasion_type": "none",
				"texture_path": "res://textures/enemies/corporate_frigate.png",
				"accent_color": "#38BDF8",
			},
			{
				"id": "alien_saucer",
				"display_name": "Alien Saucer",
				"description": "Classic spinning flying saucer darting in for a quick energy siphon.",
				"tier": 1,
				"unlock_clicks": 100,
				"max_hp": 2,
				"speed": 105.0,
				"steal_amount": 12,
				"bounty": 30,
				"path_type": "straight",
				"evasion_type": "none",
				"texture_path": "res://textures/enemies/alien_saucer.png",
				"accent_color": "#4ADE80",
			},
		]
		for fallback_item: Dictionary in fallback_defs:
			var fallback_def: EnemyData = EnemyData.from_dict(fallback_item)
			enemy_definitions.append(fallback_def)
			enemy_definitions_by_id[fallback_def.id] = fallback_def

func get_enemy_definition_by_id(id: String) -> EnemyData:
	return enemy_definitions_by_id.get(id, null) as EnemyData

func get_unlocked_enemies() -> Array[EnemyData]:
	var unlocked: Array[EnemyData] = []
	for def: EnemyData in enemy_definitions:
		if total_clicks_earned >= def.unlock_clicks:
			unlocked.append(def)
	return unlocked

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_PREDELETE:
		if score > 0 or get_total_cps() > 0:
			save_game()

func _process(delta: float) -> void:
	var cps = get_total_cps()
	if cps > 0:
		_auto_click_accumulator += delta * float(cps)
		if _auto_click_accumulator >= 1.0:
			var clicks_to_add = int(_auto_click_accumulator)
			_auto_click_accumulator -= float(clicks_to_add)
			add_click(clicks_to_add)
			
	if score > 0 or get_total_cps() > 0:
		_auto_save_timer += delta
		if _auto_save_timer >= AUTO_SAVE_INTERVAL:
			_auto_save_timer = 0.0
			save_game()

func add_click(amount: int = 1) -> void:
	if amount > 0:
		total_clicks_earned += amount
	score += amount

func steal_clicks(amount: int) -> int:
	var actual: int = mini(score, maxi(0, amount))
	if actual > 0:
		score -= actual
	return actual

func reward_enemy_destroyed(bounty: int, returned_clicks: int) -> int:
	var safe_bounty: int = maxi(0, bounty)
	var safe_returned: int = maxi(0, returned_clicks)
	total_clicks_earned += safe_bounty
	score += safe_bounty + safe_returned
	enemies_destroyed += 1
	return safe_bounty + safe_returned

func get_total_cps() -> int:
	var total = 0
	for u in upgrades:
		total += u.get_total_cps()
	return total

func can_afford_upgrade(upgrade: UpgradeSource) -> bool:
	if upgrade == null:
		return false
	return score >= upgrade.get_current_cost()

func buy_upgrade(upgrade: UpgradeSource) -> bool:
	if upgrade == null:
		return false
	var cost = upgrade.get_current_cost()
	if score >= cost:
		score -= cost
		upgrade.count += 1
		save_game()
		clickers_changed.emit()
		return true
	return false

# Backwards compatibility methods
func get_auto_clicker_cost() -> int:
	var u = get_upgrade_by_id("auto_clicker")
	return u.get_current_cost() if u else 100

func get_double_clicker_cost() -> int:
	var u = get_upgrade_by_id("double_clicker")
	return u.get_current_cost() if u else 200

func can_afford_auto_clicker() -> bool:
	return can_afford_upgrade(get_upgrade_by_id("auto_clicker"))

func can_afford_double_clicker() -> bool:
	return can_afford_upgrade(get_upgrade_by_id("double_clicker"))

func buy_auto_clicker() -> bool:
	return buy_upgrade(get_upgrade_by_id("auto_clicker"))

func buy_double_clicker() -> bool:
	return buy_upgrade(get_upgrade_by_id("double_clicker"))

func reset_score() -> void:
	score = 0
	total_clicks_earned = 0
	enemies_destroyed = 0
	for u in upgrades:
		u.reset()
	_auto_click_accumulator = 0.0
	_auto_save_timer = 0.0
	clickers_changed.emit()

# ---------------------------------------------------------
# Save & Load File System
# ---------------------------------------------------------

func _get_writable_save_path() -> String:
	for path in SAVE_PATHS:
		var file = FileAccess.open(path, FileAccess.WRITE)
		if file:
			file.close()
			return path
	return SAVE_PATHS[0]

func _get_existing_save_path() -> String:
	for path in SAVE_PATHS:
		if FileAccess.file_exists(path):
			var file = FileAccess.open(path, FileAccess.READ)
			if file:
				file.close()
				return path
	return ""

func has_save_file() -> bool:
	return _get_existing_save_path() != ""

func save_game() -> bool:
	var path = _get_writable_save_path()
	var file = FileAccess.open(path, FileAccess.WRITE)
	if not file:
		printerr("Failed to save game to file at path: ", path, " error code: ", FileAccess.get_open_error())
		return false
	
	var upgrades_save_dict: Dictionary = {}
	for u in upgrades:
		upgrades_save_dict[u.id] = u.count
	
	var save_data = {
		"version": 2,
		"player_name": player_name,
		"volume": volume,
		"score": score,
		"total_clicks_earned": total_clicks_earned,
		"enemies_destroyed": enemies_destroyed,
		"upgrades": upgrades_save_dict,
		"auto_clickers": auto_clickers, # Legacy field compatibility
		"double_clickers": double_clickers, # Legacy field compatibility
		"saved_at": Time.get_datetime_string_from_system()
	}
	
	var json_str = JSON.stringify(save_data, "\t")
	file.store_string(json_str)
	file.flush()
	file.close()
	game_saved.emit()
	return true

func load_game() -> bool:
	var path = _get_existing_save_path()
	if path == "":
		return false
	
	var file = FileAccess.open(path, FileAccess.READ)
	if not file:
		return false
	
	var content = file.get_as_text()
	file.close()
	
	var json = JSON.new()
	var err = json.parse(content)
	if err != OK:
		printerr("Failed to parse save file JSON: ", json.get_error_message())
		return false
	
	var data = json.data
	if typeof(data) != TYPE_DICTIONARY:
		return false
	
	if data.has("player_name"):
		player_name = str(data["player_name"])
	if data.has("volume"):
		volume = float(data["volume"])
	if data.has("score"):
		score = int(data["score"])
	if data.has("total_clicks_earned"):
		total_clicks_earned = maxi(score, int(data["total_clicks_earned"]))
	else:
		total_clicks_earned = score
	if data.has("enemies_destroyed"):
		enemies_destroyed = maxi(0, int(data["enemies_destroyed"]))
	else:
		enemies_destroyed = 0
		
	# Restore dynamic upgrades dictionary
	if data.has("upgrades") and typeof(data["upgrades"]) == TYPE_DICTIONARY:
		var u_dict: Dictionary = data["upgrades"]
		for up_id in u_dict:
			var u = get_upgrade_by_id(str(up_id))
			if u:
				u.count = int(u_dict[up_id])
	else:
		# Fallback to legacy save fields
		if data.has("auto_clickers"):
			var u = get_upgrade_by_id("auto_clicker")
			if u:
				u.count = int(data["auto_clickers"])
		if data.has("double_clickers"):
			var u = get_upgrade_by_id("double_clicker")
			if u:
				u.count = int(data["double_clickers"])
	
	_auto_click_accumulator = 0.0
	_auto_save_timer = 0.0
	
	clickers_changed.emit()
	game_loaded.emit()
	return true

func _load_settings_from_save() -> void:
	var path = _get_existing_save_path()
	if path == "":
		return
	var file = FileAccess.open(path, FileAccess.READ)
	if not file:
		return
	var content = file.get_as_text()
	file.close()
	var json = JSON.new()
	if json.parse(content) == OK and typeof(json.data) == TYPE_DICTIONARY:
		var data = json.data
		if data.has("player_name"):
			player_name = str(data["player_name"])
		if data.has("volume"):
			volume = float(data["volume"])

func delete_save() -> void:
	for path in SAVE_PATHS:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _update_audio_server(vol: float) -> void:
	var master_bus_idx = AudioServer.get_bus_index("Master")
	if master_bus_idx >= 0:
		if vol <= 0.001:
			AudioServer.set_bus_mute(master_bus_idx, true)
		else:
			AudioServer.set_bus_mute(master_bus_idx, false)
			AudioServer.set_bus_volume_db(master_bus_idx, linear_to_db(vol))
