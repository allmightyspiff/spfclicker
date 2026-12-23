class_name TechNodeCard
extends Control
## Sci-fi Tech Tree node widget displaying level, cost, lock/color tier state, and sparkly tier FX.

signal node_selected(node: TechNode)
signal node_quick_buy(node: TechNode)

const TechNode = preload("res://scripts/tech/tech_node.gd")
const NumberFormatter = preload("res://scripts/number_formatter.gd")

static var _tier_styles: Dictionary = {}

var tech_node: TechNode = null
var is_selected: bool = false
var current_tier: String = "locked_gray"

var _panel: PanelContainer
var _name_label: Label
var _level_label: Label
var _cost_label: RichTextLabel
var _is_sparkly: bool = false
var _sparkle_phase: float = 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(180.0, 96.0)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_NONE

	_build_ui()
	refresh()


func _process(delta: float) -> void:
	if _is_sparkly:
		_sparkle_phase += delta * 3.8
		queue_redraw()


func _draw() -> void:
	if is_selected:
		var sel_rect: Rect2 = Rect2(Vector2(-3.0, -3.0), size + Vector2(6.0, 6.0))
		draw_rect(sel_rect, Color(0.13, 0.83, 0.93, 0.95), false, 3.0)

	if not _is_sparkly:
		return

	# Animated prismatic star sparks for level >= 700 ("sparkly" tier)
	var perimeter_pts: Array[Vector2] = [
		Vector2(10.0, 8.0),
		Vector2(size.x * 0.5, 4.0),
		Vector2(size.x - 10.0, 8.0),
		Vector2(size.x - 6.0, size.y * 0.5),
		Vector2(size.x - 10.0, size.y - 8.0),
		Vector2(size.x * 0.5, size.y - 4.0),
		Vector2(10.0, size.y - 8.0),
		Vector2(6.0, size.y * 0.5),
	]
	for i: int in range(perimeter_pts.size()):
		var pt: Vector2 = perimeter_pts[i]
		var wave: float = 0.5 + 0.5 * sin(_sparkle_phase + float(i) * 0.9)
		var r: float = 2.0 + 3.2 * wave
		var spark_col: Color = Color.from_hsv(fmod(0.12 + float(i) * 0.11 + _sparkle_phase * 0.08, 1.0), 0.75, 1.0, 0.45 + 0.55 * wave)
		draw_line(pt - Vector2(r, 0.0), pt + Vector2(r, 0.0), spark_col, 2.0, true)
		draw_line(pt - Vector2(0.0, r), pt + Vector2(0.0, r), spark_col, 2.0, true)


func _gui_input(event: InputEvent) -> void:
	if tech_node == null:
		return
	var tapped: bool = false
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			tapped = true
	elif event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		if touch.pressed:
			tapped = true

	if tapped:
		if is_selected:
			node_quick_buy.emit(tech_node)
		else:
			node_selected.emit(tech_node)
		accept_event()


## Binds a TechNode to this card and refreshes visuals.
func bind(p_node: TechNode, p_selected: bool = false) -> void:
	tech_node = p_node
	is_selected = p_selected
	refresh()


## Updates selection highlight state and redraws.
func set_selected(p_selected: bool) -> void:
	is_selected = p_selected
	queue_redraw()


## Refreshes labels and color-tier styling from GameManager state.
func refresh() -> void:
	if tech_node == null or _panel == null:
		return

	var unlockable: bool = GameManager.is_tech_unlockable(tech_node)
	current_tier = TechNode.get_color_tier(tech_node.level, unlockable)
	var style: StyleBoxFlat = _get_style_for_tier(current_tier)
	_panel.add_theme_stylebox_override("panel", style)

	var tier_info: Dictionary = TechNode.get_tier_style_colors(current_tier)
	_is_sparkly = bool(tier_info.get("sparkly", false))
	set_process(_is_sparkly)

	_name_label.text = tech_node.name
	_level_label.text = "Lv %d" % tech_node.level
	var cost_text: String = NumberFormatter.format_costs_bbcode(tech_node.get_current_costs(), GameManager.resource_definitions_by_id, 14)
	_cost_label.text = "[center]%s[/center]" % cost_text if unlockable or tech_node.level > 0 else "[center]Locked[/center]"

	if current_tier == "locked_gray":
		_name_label.add_theme_color_override("font_color", Color(0.65, 0.70, 0.80, 1.0))
		_cost_label.add_theme_color_override("default_color", Color(0.55, 0.60, 0.70, 1.0))
	else:
		_name_label.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0, 1.0))
		var can_buy: bool = GameManager.can_afford_tech(tech_node, 1)
		_cost_label.add_theme_color_override(
			"default_color",
			Color(0.98, 0.85, 0.35, 1.0) if can_buy else Color(0.85, 0.88, 0.94, 0.85)
		)
	queue_redraw()


func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 4)
	_panel.add_child(vbox)

	_name_label = Label.new()
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name_label.add_theme_font_size_override("font_size", 15)
	vbox.add_child(_name_label)

	_level_label = Label.new()
	_level_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level_label.add_theme_font_size_override("font_size", 14)
	_level_label.add_theme_color_override("font_color", Color(0.90, 0.96, 1.0, 0.95))
	vbox.add_child(_level_label)

	_cost_label = RichTextLabel.new()
	_cost_label.bbcode_enabled = true
	_cost_label.fit_content = true
	_cost_label.scroll_active = false
	_cost_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_cost_label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_cost_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cost_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cost_label.add_theme_font_size_override("normal_font_size", 12)
	vbox.add_child(_cost_label)


static func _get_style_for_tier(tier_name: String) -> StyleBoxFlat:
	if _tier_styles.has(tier_name):
		return _tier_styles[tier_name] as StyleBoxFlat

	var colors: Dictionary = TechNode.get_tier_style_colors(tier_name)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = colors["bg"] as Color
	sb.border_color = colors["border"] as Color
	var bw: int = int(colors["border_width"])
	sb.border_width_left = bw
	sb.border_width_top = bw
	sb.border_width_right = bw
	sb.border_width_bottom = bw
	sb.corner_radius_top_left = 10
	sb.corner_radius_top_right = 10
	sb.corner_radius_bottom_right = 10
	sb.corner_radius_bottom_left = 10
	sb.content_margin_left = 8
	sb.content_margin_top = 6
	sb.content_margin_right = 8
	sb.content_margin_bottom = 6
	_tier_styles[tier_name] = sb
	return sb
