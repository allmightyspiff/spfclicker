class_name TechTreeView
extends Control
## Top-to-bottom scrollable DAG canvas rendering TechNodeCard widgets and parent->child connectors.

signal node_selected(node: TechNode)
signal node_quick_buy(node: TechNode)

const TechNode = preload("res://scripts/tech/tech_node.gd")
const TechNodeCard = preload("res://scripts/ui/tech_node_card.gd")

const CARD_SIZE: Vector2 = Vector2(180.0, 96.0)
const COL_SPACING: float = 204.0
const ROW_SPACING: float = 152.0
const TOP_PADDING: float = 26.0
const SIDE_PADDING: float = 36.0

var selected_node: TechNode = null
var _cards_by_id: Dictionary = {}
var _canvas_size: Vector2 = Vector2(820.0, 820.0)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	rebuild()


func _draw() -> void:
	for node: TechNode in GameManager.tech_nodes:
		var child_card: TechNodeCard = _cards_by_id.get(node.id, null) as TechNodeCard
		if child_card == null:
			continue
		var child_top: Vector2 = child_card.position + Vector2(child_card.size.x * 0.5, 0.0)
		var req_met: bool = GameManager.is_tech_unlockable(node)
		for pid: String in node.parent_ids:
			var parent_card: TechNodeCard = _cards_by_id.get(pid, null) as TechNodeCard
			if parent_card == null:
				continue
			var parent_bot: Vector2 = parent_card.position + Vector2(parent_card.size.x * 0.5, parent_card.size.y)
			var parent_node: TechNode = GameManager.get_tech_node(pid)
			var req_lvl: int = node.get_required_level_for_parent(pid)
			var link_active: bool = parent_node != null and parent_node.level >= req_lvl

			var line_col: Color = Color(0.29, 0.87, 0.50, 0.9) if link_active else Color(0.35, 0.41, 0.52, 0.75)
			if req_met and node.level > 0:
				line_col = Color(0.13, 0.83, 0.93, 0.95)

			var mid_y: float = (parent_bot.y + child_top.y) * 0.5
			draw_line(parent_bot, Vector2(parent_bot.x, mid_y), line_col, 3.0, true)
			draw_line(Vector2(parent_bot.x, mid_y), Vector2(child_top.x, mid_y), line_col, 3.0, true)
			draw_line(Vector2(child_top.x, mid_y), child_top, line_col, 3.0, true)

			# Small downward arrowhead at child entry
			var arrow_l: Vector2 = child_top + Vector2(-6.0, -8.0)
			var arrow_r: Vector2 = child_top + Vector2(6.0, -8.0)
			draw_colored_polygon(PackedVector2Array([child_top, arrow_l, arrow_r]), line_col)


## Rebuilds all TechNodeCard instances from `GameManager.tech_nodes`.
func rebuild() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_cards_by_id.clear()

	if GameManager.tech_nodes.is_empty():
		return

	var min_col: float = 0.0
	var max_col: float = 0.0
	var max_tier: int = 0
	for node: TechNode in GameManager.tech_nodes:
		min_col = minf(min_col, node.column)
		max_col = maxf(max_col, node.column)
		max_tier = maxi(max_tier, node.tier)

	var col_span: float = maxf(1.0, max_col - min_col)
	var needed_w: float = maxf(760.0, col_span * COL_SPACING + CARD_SIZE.x + SIDE_PADDING * 2.0)
	var needed_h: float = float(max_tier + 1) * ROW_SPACING + TOP_PADDING * 2.0
	_canvas_size = Vector2(needed_w, needed_h)
	custom_minimum_size = _canvas_size
	size = _canvas_size

	var center_col: float = (min_col + max_col) * 0.5
	var center_x: float = needed_w * 0.5

	if selected_node == null or GameManager.get_tech_node(selected_node.id) == null:
		selected_node = GameManager.tech_nodes[0]

	for node: TechNode in GameManager.tech_nodes:
		var card: TechNodeCard = TechNodeCard.new()
		var pos_x: float = center_x + (node.column - center_col) * COL_SPACING - CARD_SIZE.x * 0.5
		var pos_y: float = TOP_PADDING + float(node.tier) * ROW_SPACING
		card.position = Vector2(pos_x, pos_y)
		card.size = CARD_SIZE
		card.bind(node, node == selected_node)
		card.node_selected.connect(_on_card_selected)
		card.node_quick_buy.connect(_on_card_quick_buy)
		add_child(card)
		_cards_by_id[node.id] = card

	queue_redraw()


## Refreshes all existing TechNodeCard colors, levels, and connector lines.
func refresh() -> void:
	for node_id: Variant in _cards_by_id.keys():
		var card: TechNodeCard = _cards_by_id[node_id] as TechNodeCard
		if card != null:
			card.set_selected(card.tech_node == selected_node)
			card.refresh()
	queue_redraw()


func _on_card_selected(node: TechNode) -> void:
	selected_node = node
	refresh()
	node_selected.emit(node)


func _on_card_quick_buy(node: TechNode) -> void:
	selected_node = node
	node_quick_buy.emit(node)
