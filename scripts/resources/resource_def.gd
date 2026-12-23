class_name ResourceDef
extends RefCounted
## Data definition for an in-game resource loaded from data/resources.json.

var id: String = ""
var display_name: String = ""
var short_label: String = ""
var icon_path: String = ""
var description: String = ""
var color: Color = Color(0.13, 0.83, 0.93, 1.0)
var unlocked_by_default: bool = true
var unlock_tech_id: String = ""
var sell_value: float = 1.0
var base_drop_rate: float = 0.0
var stealable: bool = true


func _init(p_id: String = "", p_display_name: String = "", p_short_label: String = "") -> void:
	id = p_id
	display_name = p_display_name
	short_label = p_short_label if not p_short_label.is_empty() else p_id.to_upper()


## Constructs a ResourceDef from a parsed JSON dictionary.
static func from_dict(data: Dictionary) -> ResourceDef:
	var item: ResourceDef = new(
		str(data.get("id", "")),
		str(data.get("display_name", "")),
		str(data.get("short_label", ""))
	)
	item.description = str(data.get("description", ""))
	item.icon_path = str(data.get("icon_path", ""))
	var color_str: String = str(data.get("color", "#22D3EE"))
	item.color = Color.from_string(color_str, Color(0.13, 0.83, 0.93, 1.0))
	item.unlocked_by_default = bool(data.get("unlocked_by_default", true))
	item.unlock_tech_id = str(data.get("unlock_tech_id", ""))
	item.sell_value = maxf(0.0, float(data.get("sell_value", 1.0)))
	item.base_drop_rate = maxf(0.0, float(data.get("base_drop_rate", 0.0)))
	item.stealable = bool(data.get("stealable", true))
	return item


## Serializes this ResourceDef to a JSON-compatible dictionary.
func to_dict() -> Dictionary:
	return {
		"id": id,
		"display_name": display_name,
		"short_label": short_label,
		"icon_path": icon_path,
		"description": description,
		"color": "#" + color.to_html(false),
		"unlocked_by_default": unlocked_by_default,
		"unlock_tech_id": unlock_tech_id,
		"sell_value": sell_value,
		"base_drop_rate": base_drop_rate,
		"stealable": stealable,
	}
