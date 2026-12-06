class_name UpgradeSource
extends RefCounted

signal count_changed(new_count: int)

var id: String = ""
var name: String = ""
var description: String = ""
var base_cost: int = 100
var cps: int = 1
var cost_multiplier: float = 1.12
var count: int = 0:
	set(value):
		count = maxi(0, value)
		count_changed.emit(count)

func _init(p_id: String = "", p_name: String = "", p_desc: String = "", p_base_cost: int = 100, p_cps: int = 1, p_multiplier: float = 1.12) -> void:
	id = p_id
	name = p_name
	description = p_desc
	base_cost = p_base_cost
	cps = p_cps
	cost_multiplier = p_multiplier
	count = 0

static func from_dict(data: Dictionary):
	var up = new(
		str(data.get("id", "")),
		str(data.get("name", "")),
		str(data.get("description", "")),
		int(data.get("base_cost", 100)),
		int(data.get("cps", 1)),
		float(data.get("cost_multiplier", 1.12))
	)
	if data.has("count"):
		up.count = int(data["count"])
	return up

func get_current_cost() -> int:
	return int(round(base_cost * pow(cost_multiplier, count)))

func get_total_cps() -> int:
	return count * cps

func can_afford(score: int) -> bool:
	return score >= get_current_cost()

func purchase(score: int) -> bool:
	var cost = get_current_cost()
	if score >= cost:
		count += 1
		return true
	return false

func reset() -> void:
	count = 0

func to_dict() -> Dictionary:
	return {
		"id": id,
		"name": name,
		"description": description,
		"base_cost": base_cost,
		"cps": cps,
		"cost_multiplier": cost_multiplier,
		"count": count
	}
