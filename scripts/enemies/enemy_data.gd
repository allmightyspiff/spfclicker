class_name EnemyData
extends RefCounted
## Data definition for an enemy ship type loaded from data/enemies.json.

var id: String = ""
var display_name: String = ""
var description: String = ""
var tier: int = 1
var unlock_clicks: int = 100
var max_hp: int = 3
var speed: float = 85.0
var steal_amount: int = 15
var bounty: int = 25
var path_type: String = "straight"
var evasion_type: String = "none"
var evasion_amplitude: float = 0.0
var evasion_frequency: float = 0.0
var speed_variance: float = 0.0
var curve_offset: float = 0.0
var steal_duration: float = 0.45
var spawn_weight: float = 1.0
var sprite_size: float = 116.0
var texture_path: String = ""
var accent_color: Color = Color(0.13, 0.83, 0.93, 1.0)


func _init(p_id: String = "", p_display_name: String = "", p_description: String = "") -> void:
	id = p_id
	display_name = p_display_name
	description = p_description


## Constructs an EnemyData instance from a parsed JSON dictionary.
static func from_dict(data: Dictionary) -> EnemyData:
	var item: EnemyData = new(
		str(data.get("id", "")),
		str(data.get("display_name", "")),
		str(data.get("description", ""))
	)
	item.tier = maxi(1, int(data.get("tier", 1)))
	item.unlock_clicks = maxi(0, int(data.get("unlock_clicks", 100)))
	item.max_hp = maxi(1, int(data.get("max_hp", 3)))
	item.speed = maxf(10.0, float(data.get("speed", 85.0)))
	item.steal_amount = maxi(0, int(data.get("steal_amount", 15)))
	item.bounty = maxi(0, int(data.get("bounty", 25)))
	item.path_type = str(data.get("path_type", "straight"))
	item.evasion_type = str(data.get("evasion_type", "none"))
	item.evasion_amplitude = maxf(0.0, float(data.get("evasion_amplitude", 0.0)))
	item.evasion_frequency = maxf(0.0, float(data.get("evasion_frequency", 0.0)))
	item.speed_variance = maxf(0.0, float(data.get("speed_variance", 0.0)))
	item.curve_offset = float(data.get("curve_offset", 0.0))
	item.steal_duration = maxf(0.05, float(data.get("steal_duration", 0.45)))
	item.spawn_weight = maxf(0.01, float(data.get("spawn_weight", 1.0)))
	item.sprite_size = maxf(64.0, float(data.get("sprite_size", 116.0)))
	item.texture_path = str(data.get("texture_path", ""))
	var color_str: String = str(data.get("accent_color", "#22D3EE"))
	item.accent_color = Color.from_string(color_str, Color(0.13, 0.83, 0.93, 1.0))
	return item


## Serializes this EnemyData back into a JSON-compatible dictionary.
func to_dict() -> Dictionary:
	return {
		"id": id,
		"display_name": display_name,
		"description": description,
		"tier": tier,
		"unlock_clicks": unlock_clicks,
		"max_hp": max_hp,
		"speed": speed,
		"steal_amount": steal_amount,
		"bounty": bounty,
		"path_type": path_type,
		"evasion_type": evasion_type,
		"evasion_amplitude": evasion_amplitude,
		"evasion_frequency": evasion_frequency,
		"speed_variance": speed_variance,
		"curve_offset": curve_offset,
		"steal_duration": steal_duration,
		"spawn_weight": spawn_weight,
		"sprite_size": sprite_size,
		"texture_path": texture_path,
		"accent_color": "#" + accent_color.to_html(false),
	}
