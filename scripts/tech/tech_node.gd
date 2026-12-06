class_name TechNode
extends RefCounted
## Tech tree upgrade node supporting DAG parents/children, 15% infinite scaling, and color tiers.

signal level_changed(new_level: int)

const COLOR_TIER_ORDER: Array[String] = [
	"locked_gray",
	"unlockable",
	"green",
	"blue",
	"purple",
	"orange",
	"red",
	"silver",
	"gold",
	"sparkly",
]

var id: String = ""
var name: String = ""
var description: String = ""
var tier: int = 0
var column: float = 0.0
var parent_ids: Array[String] = []
var children_ids: Array[String] = []
var required_parent_upgrades: int = 1
var parent_requirements: Dictionary = {}
var base_costs: Dictionary = {}
var cost_multiplier: float = 1.15
var effect_type: String = ""
var effect_per_level: float = 0.0
var effect_resource_id: String = ""

var level: int = 0:
	set(value):
		level = maxi(0, value)
		level_changed.emit(level)


func _init(p_id: String = "", p_name: String = "", p_desc: String = "") -> void:
	id = p_id
	name = p_name
	description = p_desc


## Constructs a TechNode from a parsed JSON dictionary.
static func from_dict(data: Dictionary) -> TechNode:
	var node: TechNode = new(
		str(data.get("id", "")),
		str(data.get("name", "")),
		str(data.get("description", ""))
	)
	node.tier = maxi(0, int(data.get("tier", 0)))
	node.column = float(data.get("column", 0.0))

	node.parent_ids.clear()
	var raw_parents: Variant = data.get("parent_ids", [])
	if typeof(raw_parents) == TYPE_ARRAY:
		for p: Variant in raw_parents:
			var p_str: String = str(p).strip_edges()
			if not p_str.is_empty():
				node.parent_ids.append(p_str)

	node.children_ids.clear()
	var raw_children: Variant = data.get("children_ids", [])
	if typeof(raw_children) == TYPE_ARRAY:
		for c: Variant in raw_children:
			var c_str: String = str(c).strip_edges()
			if not c_str.is_empty():
				node.children_ids.append(c_str)

	var default_req: int = 0 if node.parent_ids.is_empty() else 1
	node.required_parent_upgrades = maxi(0, int(data.get("required_parent_upgrades", default_req)))

	node.parent_requirements.clear()
	var raw_reqs: Variant = data.get("parent_requirements", {})
	if typeof(raw_reqs) == TYPE_DICTIONARY:
		for k: Variant in (raw_reqs as Dictionary).keys():
			node.parent_requirements[str(k)] = maxi(0, int((raw_reqs as Dictionary)[k]))

	node.base_costs.clear()
	var raw_costs: Variant = data.get("base_costs", {})
	if typeof(raw_costs) == TYPE_DICTIONARY:
		for k: Variant in (raw_costs as Dictionary).keys():
			node.base_costs[str(k)] = maxf(0.0, float((raw_costs as Dictionary)[k]))
	elif data.has("base_cost"):
		node.base_costs["matter"] = maxf(0.0, float(data.get("base_cost", 50.0)))

	node.cost_multiplier = maxf(1.01, float(data.get("cost_multiplier", 1.15)))
	node.effect_type = str(data.get("effect_type", ""))
	node.effect_per_level = float(data.get("effect_per_level", 0.0))
	node.effect_resource_id = str(data.get("effect_resource_id", ""))
	if data.has("level"):
		node.level = maxi(0, int(data["level"]))
	return node


## Serializes this TechNode into a JSON-compatible dictionary.
func to_dict() -> Dictionary:
	return {
		"id": id,
		"name": name,
		"description": description,
		"tier": tier,
		"column": column,
		"parent_ids": parent_ids.duplicate(),
		"children_ids": children_ids.duplicate(),
		"required_parent_upgrades": required_parent_upgrades,
		"parent_requirements": parent_requirements.duplicate(),
		"base_costs": base_costs.duplicate(),
		"cost_multiplier": cost_multiplier,
		"effect_type": effect_type,
		"effect_per_level": effect_per_level,
		"effect_resource_id": effect_resource_id,
		"level": level,
	}


## Returns the single-upgrade cost dictionary at the current level.
func get_current_costs() -> Dictionary:
	var result: Dictionary = {}
	for res_id: Variant in base_costs.keys():
		var base_val: float = float(base_costs[res_id])
		if base_val <= 0.0:
			continue
		result[str(res_id)] = maxf(1.0, round(base_val * pow(cost_multiplier, float(level))))
	return result


## Returns the bulk-buy cost dictionary for purchasing `count` upgrades using closed-form geometric series.
func get_bulk_costs(count: int) -> Dictionary:
	var n: int = maxi(1, count)
	if n == 1:
		return get_current_costs()

	var result: Dictionary = {}
	var r: float = cost_multiplier
	for res_id: Variant in base_costs.keys():
		var base_val: float = float(base_costs[res_id])
		if base_val <= 0.0:
			continue
		if r <= 1.0:
			result[str(res_id)] = round(base_val * float(n))
		else:
			var first_cost: float = base_val * pow(r, float(level))
			var bulk_raw: float = first_cost * (pow(r, float(n)) - 1.0) / (r - 1.0)
			result[str(res_id)] = maxf(float(n), round(bulk_raw))
	return result


## Returns the required upgrade level on a specific parent node.
func get_required_level_for_parent(parent_id: String) -> int:
	if parent_requirements.has(parent_id):
		return int(parent_requirements[parent_id])
	return required_parent_upgrades


## Returns true if all parent nodes meet their required upgrade count.
func is_parent_requirement_met(nodes_by_id: Dictionary) -> bool:
	if parent_ids.is_empty():
		return true
	for pid: String in parent_ids:
		var parent_node: TechNode = nodes_by_id.get(pid, null) as TechNode
		if parent_node == null:
			return false
		if parent_node.level < get_required_level_for_parent(pid):
			return false
	return true


## Returns true if the supplied resources dictionary covers `count` purchases.
func can_afford(resources: Dictionary, count: int = 1) -> bool:
	var costs: Dictionary = get_bulk_costs(count)
	for res_id: Variant in costs.keys():
		var need: float = float(costs[res_id])
		var have: float = float(resources.get(str(res_id), 0.0))
		if have + 0.0001 < need:
			return false
	return true


## Resets the node upgrade count to zero.
func reset() -> void:
	level = 0


## Maps upgrade level and unlockability to the node's visual color tier.
## Sequence: gray (locked / unlockable) -> green (1..99) -> blue (100..199) ->
## purple (200..299) -> orange (300..399) -> red (400..499) -> silver (500..599) ->
## gold (600..699) -> sparkly (700+).
static func get_color_tier(p_level: int, p_unlockable: bool) -> String:
	if p_level <= 0:
		return "unlockable" if p_unlockable else "locked_gray"
	if p_level < 100:
		return "green"
	if p_level < 200:
		return "blue"
	if p_level < 300:
		return "purple"
	if p_level < 400:
		return "orange"
	if p_level < 500:
		return "red"
	if p_level < 600:
		return "silver"
	if p_level < 700:
		return "gold"
	return "sparkly"


## Returns background, border, border_width, and sparkly flag for a given color tier.
static func get_tier_style_colors(tier_name: String) -> Dictionary:
	match tier_name:
		"unlockable":
			return {
				"bg": Color(0.165, 0.192, 0.259, 1.0),
				"border": Color(0.133, 0.773, 0.369, 1.0),
				"border_width": 3,
				"sparkly": false,
			}
		"green":
			return {
				"bg": Color(0.082, 0.502, 0.239, 1.0),
				"border": Color(0.290, 0.871, 0.502, 1.0),
				"border_width": 2,
				"sparkly": false,
			}
		"blue":
			return {
				"bg": Color(0.114, 0.306, 0.847, 1.0),
				"border": Color(0.376, 0.647, 0.980, 1.0),
				"border_width": 2,
				"sparkly": false,
			}
		"purple":
			return {
				"bg": Color(0.427, 0.157, 0.851, 1.0),
				"border": Color(0.753, 0.518, 0.988, 1.0),
				"border_width": 2,
				"sparkly": false,
			}
		"orange":
			return {
				"bg": Color(0.761, 0.255, 0.047, 1.0),
				"border": Color(0.984, 0.573, 0.235, 1.0),
				"border_width": 2,
				"sparkly": false,
			}
		"red":
			return {
				"bg": Color(0.725, 0.110, 0.110, 1.0),
				"border": Color(0.973, 0.443, 0.443, 1.0),
				"border_width": 2,
				"sparkly": false,
			}
		"silver":
			return {
				"bg": Color(0.392, 0.455, 0.545, 1.0),
				"border": Color(0.886, 0.910, 0.941, 1.0),
				"border_width": 3,
				"sparkly": false,
			}
		"gold":
			return {
				"bg": Color(0.631, 0.384, 0.027, 1.0),
				"border": Color(0.980, 0.800, 0.082, 1.0),
				"border_width": 3,
				"sparkly": false,
			}
		"sparkly":
			return {
				"bg": Color(0.460, 0.210, 0.720, 1.0),
				"border": Color(0.992, 0.878, 0.278, 1.0),
				"border_width": 3,
				"sparkly": true,
			}
		_:
			return {
				"bg": Color(0.165, 0.192, 0.259, 0.92),
				"border": Color(0.278, 0.333, 0.412, 1.0),
				"border_width": 2,
				"sparkly": false,
			}
