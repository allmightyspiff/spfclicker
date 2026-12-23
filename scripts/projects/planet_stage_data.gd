class_name PlanetStageData
extends RefCounted
## Data model for a single stage in the Special Projects planet construction path.

var id: String = ""
var stage: int = 1
var name: String = ""
var description: String = ""
var cost_matter: float = 0.0
var upkeep_delta: float = 0.0
var completed_cps: float = 0.0
var accent_color: Color = Color(0.58, 0.64, 0.72, 1.0)


func _init(p_id: String = "", p_stage: int = 1, p_name: String = "", p_desc: String = "") -> void:
	id = p_id
	stage = maxi(1, p_stage)
	name = p_name
	description = p_desc


## Constructs a PlanetStageData instance from a parsed JSON dictionary.
static func from_dict(data: Dictionary) -> PlanetStageData:
	var item: PlanetStageData = new(
		str(data.get("id", "")),
		maxi(1, int(data.get("stage", 1))),
		str(data.get("name", "")),
		str(data.get("description", ""))
	)
	item.cost_matter = maxf(0.0, float(data.get("cost_matter", 0.0)))
	item.upkeep_delta = maxf(0.0, float(data.get("upkeep_delta", 0.0)))
	item.completed_cps = maxf(0.0, float(data.get("completed_cps", 0.0)))
	var color_str: String = str(data.get("accent_color", "#94A3B8"))
	if color_str.is_valid_html_color():
		item.accent_color = Color.html(color_str)
	return item


## Serializes this stage definition to a JSON-compatible dictionary.
func to_dict() -> Dictionary:
	return {
		"id": id,
		"stage": stage,
		"name": name,
		"description": description,
		"cost_matter": cost_matter,
		"upkeep_delta": upkeep_delta,
		"completed_cps": completed_cps,
		"accent_color": "#" + accent_color.to_html(false).to_upper(),
	}


## Returns the single-resource cost dictionary compatible with GameManager.can_afford_costs().
func get_costs() -> Dictionary:
	return {
		"matter": cost_matter,
	}
