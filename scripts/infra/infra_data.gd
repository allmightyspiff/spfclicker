class_name InfraData
extends RefCounted
## Data definition for an Infrastructure unit class loaded from data/infrastructure.json.

var id: String = ""
var name: String = ""
var description: String = ""
var base_costs: Dictionary = {}
var cost_multiplier: float = 1.5
var max_hp: int = 50
var heal_per_click: int = 10
var action_interval: float = 1.0
var orbit_radius: float = 135.0
var orbit_speed: float = 0.9
var patrol_speed: float = 145.0
var sleep_duration: float = 10.0
var credit_clicks_equivalent: float = 25.0
var texture_path: String = ""
var sprite_size: float = 58.0
var accent_color: Color = Color(0.13, 0.83, 0.93, 1.0)


func _init(p_id: String = "", p_name: String = "", p_desc: String = "") -> void:
	id = p_id
	name = p_name
	description = p_desc


## Constructs an InfraData instance from a parsed JSON dictionary.
static func from_dict(data: Dictionary) -> InfraData:
	var item: InfraData = new(
		str(data.get("id", "")),
		str(data.get("name", "")),
		str(data.get("description", ""))
	)
	item.base_costs.clear()
	var raw_costs: Variant = data.get("base_costs", {})
	if typeof(raw_costs) == TYPE_DICTIONARY:
		for k: Variant in (raw_costs as Dictionary).keys():
			item.base_costs[str(k)] = maxf(0.0, float((raw_costs as Dictionary)[k]))
	item.cost_multiplier = maxf(1.01, float(data.get("cost_multiplier", 1.5)))
	item.max_hp = maxi(1, int(data.get("max_hp", 50)))
	item.heal_per_click = maxi(1, int(data.get("heal_per_click", 10)))
	item.action_interval = maxf(0.0, float(data.get("action_interval", 1.0)))
	item.orbit_radius = maxf(60.0, float(data.get("orbit_radius", 135.0)))
	item.orbit_speed = float(data.get("orbit_speed", 0.9))
	item.patrol_speed = maxf(0.0, float(data.get("patrol_speed", 145.0)))
	item.sleep_duration = maxf(0.0, float(data.get("sleep_duration", 10.0)))
	item.credit_clicks_equivalent = maxf(0.0, float(data.get("credit_clicks_equivalent", 25.0)))
	item.texture_path = str(data.get("texture_path", ""))
	item.sprite_size = maxf(24.0, float(data.get("sprite_size", 58.0)))
	var col_str: String = str(data.get("accent_color", "#22D3EE"))
	item.accent_color = Color.from_string(col_str, Color(0.13, 0.83, 0.93, 1.0))
	return item


## Serializes this InfraData back to a JSON-compatible dictionary.
func to_dict() -> Dictionary:
	return {
		"id": id,
		"name": name,
		"description": description,
		"base_costs": base_costs.duplicate(),
		"cost_multiplier": cost_multiplier,
		"max_hp": max_hp,
		"heal_per_click": heal_per_click,
		"action_interval": action_interval,
		"orbit_radius": orbit_radius,
		"orbit_speed": orbit_speed,
		"patrol_speed": patrol_speed,
		"sleep_duration": sleep_duration,
		"credit_clicks_equivalent": credit_clicks_equivalent,
		"texture_path": texture_path,
		"sprite_size": sprite_size,
		"accent_color": "#" + accent_color.to_html(false),
	}


## Returns the cost dictionary scaled by +50% (cost_multiplier) per active unit of this class.
func get_cost_for_active_count(active_count: int) -> Dictionary:
	var count: int = maxi(0, active_count)
	var result: Dictionary = {}
	for res_id: Variant in base_costs.keys():
		var base_val: float = float(base_costs[res_id])
		if base_val <= 0.0:
			continue
		result[str(res_id)] = maxf(1.0, round(base_val * pow(cost_multiplier, float(count))))
	return result
