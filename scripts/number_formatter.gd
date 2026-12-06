class_name NumberFormatter
extends RefCounted
## Compact sci-fi number and multi-resource cost formatter.

const SUFFIXES: Array[String] = [
	"",
	"K",
	"M",
	"B",
	"T",
	"Qa",
	"Qi",
	"Sx",
	"Sp",
	"Oc",
	"No",
	"Dc",
]


## Formats a numeric value cleanly for portrait HUDs and tech cards.
static func format(value: float, max_decimals_under_1k: int = 2) -> String:
	if is_nan(value) or is_inf(value):
		return "0"

	var sign_prefix: String = "-" if value < 0.0 else ""
	var abs_val: float = absf(value)

	if abs_val < 1000.0:
		if absf(abs_val - round(abs_val)) < 0.005:
			return "%s%d" % [sign_prefix, int(round(abs_val))]
		var decimals: int = clampi(max_decimals_under_1k, 0, 4)
		var fmt_str: String = "%." + str(decimals) + "f"
		var formatted: String = fmt_str % abs_val
		while formatted.contains(".") and (formatted.ends_with("0") or formatted.ends_with(".")):
			if formatted.ends_with("."):
				formatted = formatted.substr(0, formatted.length() - 1)
				break
			formatted = formatted.substr(0, formatted.length() - 1)
		return sign_prefix + formatted

	var tier: int = 0
	var scaled: float = abs_val
	while scaled >= 1000.0 and tier < SUFFIXES.size() - 1:
		scaled /= 1000.0
		tier += 1

	if scaled >= 1000.0:
		var exp_val: int = int(floor(log(abs_val) / log(10.0)))
		var mantissa: float = abs_val / pow(10.0, float(exp_val))
		return "%s%.2fe%d" % [sign_prefix, mantissa, exp_val]

	return "%s%.2f%s" % [sign_prefix, scaled, SUFFIXES[tier]]


## Formats a dictionary of {resource_id: amount} into a compact cost label string.
static func format_costs(costs: Dictionary, resource_defs_by_id: Dictionary) -> String:
	if costs.is_empty():
		return "Free"
	var parts: Array[String] = []
	for res_id: Variant in costs.keys():
		var id_str: String = str(res_id)
		var amt: float = float(costs[res_id])
		var short_lbl: String = id_str.to_upper()
		if resource_defs_by_id.has(id_str):
			var def_obj: Variant = resource_defs_by_id[id_str]
			if def_obj != null:
				short_lbl = str(def_obj.short_label)
		parts.append("%s %s" % [format(amt), short_lbl])
	return ", ".join(parts)
