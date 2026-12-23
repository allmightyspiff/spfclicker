extends Node2D
## Main gameplay scene wiring the black hole clicker, resource HUD, Tech Tree, Infrastructure, Market, and Enemies.

const ClickerSource = preload("res://scripts/clicker_source.gd")
const NumberFormatter = preload("res://scripts/number_formatter.gd")
const ResourceDef = preload("res://scripts/resources/resource_def.gd")
const TechNode = preload("res://scripts/tech/tech_node.gd")
const InfraData = preload("res://scripts/infra/infra_data.gd")
const InfraUnit = preload("res://scripts/infra/infra_unit.gd")
const InfraManager = preload("res://scripts/infra/infra_manager.gd")
const AutoMinerUnit = preload("res://scripts/infra/auto_miner.gd")
const TraderUnit = preload("res://scripts/infra/trader_unit.gd")
const TechTreeView = preload("res://scripts/ui/tech_tree_view.gd")
const Enemy = preload("res://scripts/enemies/enemy.gd")
const EnemySpawner = preload("res://scripts/enemies/enemy_spawner.gd")
const EnemyExplosion = preload("res://scripts/enemies/enemy_explosion.gd")
const PlanetStageData = preload("res://scripts/projects/planet_stage_data.gd")
const PlanetOrbitNode = preload("res://scripts/projects/planet_orbit_node.gd")
const PlanetManager = preload("res://scripts/projects/planet_manager.gd")
const PlanetFireworks = preload("res://scripts/projects/planet_fireworks.gd")
const MATTER_CRATE_TEXTURE: Texture2D = preload("res://textures/icons/matter_crate.png")

@onready var background_rect: TextureRect = $CanvasLayer/Background
@onready var player_name_label: Label = %PlayerNameLabel
@onready var matter_icon: TextureRect = %MatterIcon
@onready var matter_label: Label = %MatterLabel
@onready var cps_label: Label = %CpsLabel
@onready var upkeep_label: RichTextLabel = %UpkeepLabel
@onready var anti_matter_label: Label = %AntiMatterLabel
@onready var credits_label: Label = %CreditsLabel
@onready var rare_resources_bar: HBoxContainer = %RareResourcesBar

@onready var save_button: Button = %SaveButton
@onready var tech_tree_button: Button = %TechTreeButton
@onready var infra_button: Button = %InfraButton
@onready var market_button: Button = %MarketButton
@onready var special_projects_button: Button = %SpecialProjectsButton
@onready var menu_button: Button = %MenuButton

@onready var clicker_source: ClickerSource = %RedButton
@onready var planet_layer: Control = %PlanetLayer
@onready var planet_manager: PlanetManager = %PlanetManager
@onready var infra_layer: Control = %InfraLayer
@onready var infra_manager: InfraManager = %InfraManager
@onready var enemy_layer: Control = %EnemyLayer
@onready var enemy_spawner: EnemySpawner = %EnemySpawner
@onready var fx_container: Control = %FXContainer
@onready var explosion_player: AudioStreamPlayer = %ExplosionPlayer
@onready var fanfare_player: AudioStreamPlayer = %FanfarePlayer

# Tech Tree Modal
@onready var tech_tree_panel: PanelContainer = %TechTreePanel
@onready var tech_stats_label: Label = %TechStatsLabel
@onready var tech_tree_view: TechTreeView = %TechTreeView
@onready var tech_selected_name: Label = %TechSelectedName
@onready var tech_selected_desc: Label = %TechSelectedDesc
@onready var tech_selected_req: Label = %TechSelectedReq
@onready var tech_selected_cost: RichTextLabel = %TechSelectedCost
@onready var tech_buy_1_button: Button = %TechBuy1Button
@onready var tech_buy_10_button: Button = %TechBuy10Button
@onready var tech_tree_close_button: Button = %TechTreeCloseButton

# Infrastructure Modal
@onready var infra_panel: PanelContainer = %InfraPanel
@onready var infra_container: VBoxContainer = %InfraContainer
@onready var infra_close_button: Button = %InfraCloseButton

# Market Modal
@onready var market_panel: PanelContainer = %MarketPanel
@onready var market_container: VBoxContainer = %MarketContainer
@onready var market_close_button: Button = %MarketCloseButton

# Special Projects Modal
@onready var special_projects_panel: PanelContainer = %SpecialProjectsPanel
@onready var special_projects_summary_label: RichTextLabel = %SpecialProjectsSummaryLabel
@onready var special_projects_container: VBoxContainer = %SpecialProjectsContainer
@onready var special_projects_close_button: Button = %SpecialProjectsCloseButton

# Game Over Modal
@onready var game_over_panel: PanelContainer = %GameOverPanel
@onready var game_over_reason_label: Label = %GameOverReasonLabel
@onready var game_over_stats_label: Label = %GameOverStatsLabel
@onready var game_over_restart_button: Button = %GameOverRestartButton
@onready var game_over_menu_button: Button = %GameOverMenuButton

var _card_stylebox: StyleBoxFlat
var _card_done_stylebox: StyleBoxFlat
var _buy_btn_norm_style: StyleBoxFlat
var _buy_btn_hover_style: StyleBoxFlat
var _sell_btn_norm_style: StyleBoxFlat
var _sell_btn_hover_style: StyleBoxFlat

var _rare_labels_by_id: Dictionary = {}
var _infra_card_views: Dictionary = {}
var _market_row_views: Dictionary = {}
var _planet_stage_views: Array[Dictionary] = []
var _new_planet_row: PanelContainer = null
var _new_planet_button: Button = null
var _new_planet_button_label: RichTextLabel = null


func _ready() -> void:
	GameManager.simulation_paused = false
	GameManager.upkeep_paused = false

	tech_tree_panel.visible = false
	infra_panel.visible = false
	market_panel.visible = false
	special_projects_panel.visible = false
	game_over_panel.visible = false

	if background_rect and background_rect.texture == null:
		if ResourceLoader.exists("res://textures/milky_way_bg.png"):
			background_rect.texture = load("res://textures/milky_way_bg.png") as Texture2D
		elif FileAccess.file_exists("res://textures/milky_way_bg.png"):
			var img: Image = Image.load_from_file("res://textures/milky_way_bg.png")
			if img:
				background_rect.texture = ImageTexture.create_from_image(img)

	_init_styles()

	if clicker_source != null:
		clicker_source.fx_container_node = fx_container

	if planet_manager != null:
		planet_manager.planet_layer = planet_layer
		planet_manager.black_hole_node = clicker_source
		planet_manager.sync_from_game_manager()

	if infra_manager != null:
		infra_manager.infra_layer = infra_layer
		infra_manager.black_hole_node = clicker_source
		infra_manager.enemy_spawner = enemy_spawner
		infra_manager.unit_healed.connect(_on_infra_unit_healed)
		infra_manager.unit_destroyed.connect(_on_infra_unit_destroyed)
		infra_manager.trader_returned.connect(_on_trader_returned)
		infra_manager.auto_miner_clicked.connect(_on_auto_miner_clicked)
		infra_manager.sync_from_game_manager()

	if enemy_spawner != null:
		enemy_spawner.enemy_layer = enemy_layer
		enemy_spawner.black_hole_node = clicker_source
		enemy_spawner.infra_manager = infra_manager
		enemy_spawner.enemy_stole_resource.connect(_on_enemy_stole_resource)
		enemy_spawner.enemy_attacked_infra.connect(_on_enemy_attacked_infra)
		enemy_spawner.enemy_destroyed.connect(_on_enemy_destroyed)

	_build_rare_resource_chips()
	_build_infra_cards()
	_build_market_rows()
	_build_special_project_cards()

	_update_player_name(GameManager.player_name)
	_refresh_all_ui()

	# Autoload signals
	GameManager.resources_changed.connect(_on_resources_changed)
	GameManager.tech_tree_changed.connect(_on_tech_tree_changed)
	GameManager.infra_changed.connect(_on_infra_changed)
	GameManager.special_projects_changed.connect(_on_special_projects_changed)
	GameManager.planet_stage_upgraded.connect(_on_planet_stage_upgraded)
	GameManager.planet_completed.connect(_on_planet_completed)
	GameManager.game_over.connect(_on_game_over)
	GameManager.player_name_changed.connect(_update_player_name)
	GameManager.game_loaded.connect(_on_game_loaded)

	# UI signals
	save_button.pressed.connect(_on_save_button_pressed)
	tech_tree_button.pressed.connect(_on_tech_tree_button_pressed)
	infra_button.pressed.connect(_on_infra_button_pressed)
	market_button.pressed.connect(_on_market_button_pressed)
	special_projects_button.pressed.connect(_on_special_projects_button_pressed)
	menu_button.pressed.connect(_on_menu_button_pressed)

	tech_tree_close_button.pressed.connect(_on_tech_tree_close_pressed)
	infra_close_button.pressed.connect(_on_infra_close_pressed)
	market_close_button.pressed.connect(_on_market_close_pressed)
	special_projects_close_button.pressed.connect(_on_special_projects_close_pressed)

	game_over_restart_button.pressed.connect(_on_game_over_restart_pressed)
	game_over_menu_button.pressed.connect(_on_game_over_menu_pressed)

	tech_buy_1_button.pressed.connect(_on_tech_buy_1_pressed)
	tech_buy_10_button.pressed.connect(_on_tech_buy_10_pressed)
	if tech_tree_view != null:
		tech_tree_view.node_selected.connect(_on_tech_node_selected)
		tech_tree_view.node_quick_buy.connect(_on_tech_node_quick_buy)


func _exit_tree() -> void:
	GameManager.upkeep_paused = false
	if GameManager.resources_changed.is_connected(_on_resources_changed):
		GameManager.resources_changed.disconnect(_on_resources_changed)
	if GameManager.tech_tree_changed.is_connected(_on_tech_tree_changed):
		GameManager.tech_tree_changed.disconnect(_on_tech_tree_changed)
	if GameManager.infra_changed.is_connected(_on_infra_changed):
		GameManager.infra_changed.disconnect(_on_infra_changed)
	if GameManager.special_projects_changed.is_connected(_on_special_projects_changed):
		GameManager.special_projects_changed.disconnect(_on_special_projects_changed)
	if GameManager.planet_stage_upgraded.is_connected(_on_planet_stage_upgraded):
		GameManager.planet_stage_upgraded.disconnect(_on_planet_stage_upgraded)
	if GameManager.planet_completed.is_connected(_on_planet_completed):
		GameManager.planet_completed.disconnect(_on_planet_completed)
	if GameManager.game_over.is_connected(_on_game_over):
		GameManager.game_over.disconnect(_on_game_over)
	if GameManager.player_name_changed.is_connected(_update_player_name):
		GameManager.player_name_changed.disconnect(_update_player_name)
	if GameManager.game_loaded.is_connected(_on_game_loaded):
		GameManager.game_loaded.disconnect(_on_game_loaded)

	if infra_manager != null:
		if infra_manager.unit_healed.is_connected(_on_infra_unit_healed):
			infra_manager.unit_healed.disconnect(_on_infra_unit_healed)
		if infra_manager.unit_destroyed.is_connected(_on_infra_unit_destroyed):
			infra_manager.unit_destroyed.disconnect(_on_infra_unit_destroyed)
		if infra_manager.trader_returned.is_connected(_on_trader_returned):
			infra_manager.trader_returned.disconnect(_on_trader_returned)
		if infra_manager.auto_miner_clicked.is_connected(_on_auto_miner_clicked):
			infra_manager.auto_miner_clicked.disconnect(_on_auto_miner_clicked)

	if enemy_spawner != null:
		if enemy_spawner.enemy_stole_resource.is_connected(_on_enemy_stole_resource):
			enemy_spawner.enemy_stole_resource.disconnect(_on_enemy_stole_resource)
		if enemy_spawner.enemy_attacked_infra.is_connected(_on_enemy_attacked_infra):
			enemy_spawner.enemy_attacked_infra.disconnect(_on_enemy_attacked_infra)
		if enemy_spawner.enemy_destroyed.is_connected(_on_enemy_destroyed):
			enemy_spawner.enemy_destroyed.disconnect(_on_enemy_destroyed)


func _init_styles() -> void:
	_card_stylebox = StyleBoxFlat.new()
	_card_stylebox.bg_color = Color(0.086, 0.129, 0.227, 1.0)
	_card_stylebox.border_width_left = 1
	_card_stylebox.border_width_top = 1
	_card_stylebox.border_width_right = 1
	_card_stylebox.border_width_bottom = 1
	_card_stylebox.border_color = Color(0.20, 0.32, 0.48, 1.0)
	_card_stylebox.corner_radius_top_left = 8
	_card_stylebox.corner_radius_top_right = 8
	_card_stylebox.corner_radius_bottom_right = 8
	_card_stylebox.corner_radius_bottom_left = 8
	_card_stylebox.content_margin_left = 14
	_card_stylebox.content_margin_top = 10
	_card_stylebox.content_margin_right = 14
	_card_stylebox.content_margin_bottom = 10

	_card_done_stylebox = _card_stylebox.duplicate() as StyleBoxFlat
	_card_done_stylebox.bg_color = Color(0.063, 0.165, 0.149, 1.0)
	_card_done_stylebox.border_color = Color(0.204, 0.827, 0.600, 0.85)

	_buy_btn_norm_style = StyleBoxFlat.new()
	_buy_btn_norm_style.bg_color = Color(0.078, 0.325, 0.224, 1.0)
	_buy_btn_norm_style.border_width_left = 1
	_buy_btn_norm_style.border_width_top = 1
	_buy_btn_norm_style.border_width_right = 1
	_buy_btn_norm_style.border_width_bottom = 1
	_buy_btn_norm_style.border_color = Color(0.204, 0.827, 0.600, 1.0)
	_buy_btn_norm_style.corner_radius_top_left = 6
	_buy_btn_norm_style.corner_radius_top_right = 6
	_buy_btn_norm_style.corner_radius_bottom_right = 6
	_buy_btn_norm_style.corner_radius_bottom_left = 6
	_buy_btn_norm_style.content_margin_left = 10
	_buy_btn_norm_style.content_margin_top = 6
	_buy_btn_norm_style.content_margin_right = 10
	_buy_btn_norm_style.content_margin_bottom = 6

	_buy_btn_hover_style = StyleBoxFlat.new()
	_buy_btn_hover_style.bg_color = Color(0.118, 0.467, 0.322, 1.0)
	_buy_btn_hover_style.border_width_left = 1
	_buy_btn_hover_style.border_width_top = 1
	_buy_btn_hover_style.border_width_right = 1
	_buy_btn_hover_style.border_width_bottom = 1
	_buy_btn_hover_style.border_color = Color(0.40, 0.90, 0.65, 1.0)
	_buy_btn_hover_style.corner_radius_top_left = 6
	_buy_btn_hover_style.corner_radius_top_right = 6
	_buy_btn_hover_style.corner_radius_bottom_right = 6
	_buy_btn_hover_style.corner_radius_bottom_left = 6
	_buy_btn_hover_style.content_margin_left = 10
	_buy_btn_hover_style.content_margin_top = 6
	_buy_btn_hover_style.content_margin_right = 10
	_buy_btn_hover_style.content_margin_bottom = 6

	_sell_btn_norm_style = StyleBoxFlat.new()
	_sell_btn_norm_style.bg_color = Color(0.349, 0.231, 0.059, 1.0)
	_sell_btn_norm_style.border_width_left = 1
	_sell_btn_norm_style.border_width_top = 1
	_sell_btn_norm_style.border_width_right = 1
	_sell_btn_norm_style.border_width_bottom = 1
	_sell_btn_norm_style.border_color = Color(0.984, 0.749, 0.141, 1.0)
	_sell_btn_norm_style.corner_radius_top_left = 6
	_sell_btn_norm_style.corner_radius_top_right = 6
	_sell_btn_norm_style.corner_radius_bottom_right = 6
	_sell_btn_norm_style.corner_radius_bottom_left = 6
	_sell_btn_norm_style.content_margin_left = 10
	_sell_btn_norm_style.content_margin_top = 6
	_sell_btn_norm_style.content_margin_right = 10
	_sell_btn_norm_style.content_margin_bottom = 6

	_sell_btn_hover_style = StyleBoxFlat.new()
	_sell_btn_hover_style.bg_color = Color(0.490, 0.325, 0.086, 1.0)
	_sell_btn_hover_style.border_width_left = 1
	_sell_btn_hover_style.border_width_top = 1
	_sell_btn_hover_style.border_width_right = 1
	_sell_btn_hover_style.border_width_bottom = 1
	_sell_btn_hover_style.border_color = Color(0.992, 0.851, 0.322, 1.0)
	_sell_btn_hover_style.corner_radius_top_left = 6
	_sell_btn_hover_style.corner_radius_top_right = 6
	_sell_btn_hover_style.corner_radius_bottom_right = 6
	_sell_btn_hover_style.corner_radius_bottom_left = 6
	_sell_btn_hover_style.content_margin_left = 10
	_sell_btn_hover_style.content_margin_top = 6
	_sell_btn_hover_style.content_margin_right = 10
	_sell_btn_hover_style.content_margin_bottom = 6


func _build_rare_resource_chips() -> void:
	if rare_resources_bar == null:
		return
	for child: Node in rare_resources_bar.get_children():
		child.queue_free()
	_rare_labels_by_id.clear()

	for def: ResourceDef in GameManager.resource_definitions:
		if def.id == "matter" or def.id == "anti_matter" or def.id == "credits":
			continue
		var lbl: Label = Label.new()
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", def.color)
		lbl.text = "%s: 0" % def.short_label
		lbl.visible = false
		rare_resources_bar.add_child(lbl)
		_rare_labels_by_id[def.id] = lbl


func _build_infra_cards() -> void:
	if infra_container == null:
		return
	for child: Node in infra_container.get_children():
		child.queue_free()
	_infra_card_views.clear()

	for def: InfraData in GameManager.infra_definitions:
		var card: PanelContainer = PanelContainer.new()
		card.add_theme_stylebox_override("panel", _card_stylebox)

		var hbox: HBoxContainer = HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 12)
		card.add_child(hbox)

		var info_vbox: VBoxContainer = VBoxContainer.new()
		info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vbox.add_theme_constant_override("separation", 3)
		hbox.add_child(info_vbox)

		var title: Label = Label.new()
		title.text = def.name
		title.add_theme_font_size_override("font_size", 16)
		title.add_theme_color_override("font_color", def.accent_color)
		info_vbox.add_child(title)

		var desc: Label = Label.new()
		desc.text = def.description
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 12)
		desc.add_theme_color_override("font_color", Color(0.70, 0.78, 0.90, 1.0))
		info_vbox.add_child(desc)

		var active_lbl: Label = Label.new()
		active_lbl.text = "Active: 0 | HP: %d" % def.max_hp
		active_lbl.add_theme_font_size_override("font_size", 13)
		active_lbl.add_theme_color_override("font_color", Color(0.29, 0.87, 0.50, 1.0))
		info_vbox.add_child(active_lbl)

		var buy_btn: Button = Button.new()
		buy_btn.custom_minimum_size = Vector2(185.0, 48.0)
		buy_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		buy_btn.add_theme_stylebox_override("normal", _buy_btn_norm_style)
		buy_btn.add_theme_stylebox_override("hover", _buy_btn_hover_style)
		var buy_btn_lbl: RichTextLabel = _attach_bbcode_label_to_button(buy_btn, 13)
		var target_id: String = def.id
		buy_btn.pressed.connect(func() -> void: _on_buy_infra_pressed(target_id))
		hbox.add_child(buy_btn)

		infra_container.add_child(card)
		_infra_card_views[def.id] = {
			"active_label": active_lbl,
			"buy_button": buy_btn,
			"buy_button_label": buy_btn_lbl,
			"def": def,
		}


func _build_market_rows() -> void:
	if market_container == null:
		return
	for child: Node in market_container.get_children():
		child.queue_free()
	_market_row_views.clear()

	for def: ResourceDef in GameManager.resource_definitions:
		if def.sell_value <= 0.0:
			continue
		var card: PanelContainer = PanelContainer.new()
		card.add_theme_stylebox_override("panel", _card_stylebox)

		var hbox: HBoxContainer = HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 10)
		card.add_child(hbox)

		var info_vbox: VBoxContainer = VBoxContainer.new()
		info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vbox.add_theme_constant_override("separation", 2)
		hbox.add_child(info_vbox)

		if not def.icon_path.is_empty():
			var title_row: HBoxContainer = HBoxContainer.new()
			title_row.add_theme_constant_override("separation", 6)
			var icon_rect: TextureRect = TextureRect.new()
			icon_rect.custom_minimum_size = Vector2(16.0, 16.0)
			icon_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon_rect.texture = load(def.icon_path) as Texture2D if ResourceLoader.exists(def.icon_path) else MATTER_CRATE_TEXTURE
			title_row.add_child(icon_rect)

			var title: Label = Label.new()
			title.text = def.display_name
			title.add_theme_font_size_override("font_size", 15)
			title.add_theme_color_override("font_color", def.color)
			title_row.add_child(title)
			info_vbox.add_child(title_row)
		else:
			var title: Label = Label.new()
			title.text = "%s (%s)" % [def.display_name, def.short_label]
			title.add_theme_font_size_override("font_size", 15)
			title.add_theme_color_override("font_color", def.color)
			info_vbox.add_child(title)

		var stats: Label = Label.new()
		stats.text = "Owned: 0 | Rate: %s CR each" % NumberFormatter.format(def.sell_value)
		stats.add_theme_font_size_override("font_size", 12)
		stats.add_theme_color_override("font_color", Color(0.75, 0.82, 0.92, 1.0))
		info_vbox.add_child(stats)

		var sell_25_btn: Button = Button.new()
		sell_25_btn.custom_minimum_size = Vector2(90.0, 44.0)
		sell_25_btn.text = "Sell 25%"
		sell_25_btn.add_theme_font_size_override("font_size", 12)
		sell_25_btn.add_theme_stylebox_override("normal", _sell_btn_norm_style)
		sell_25_btn.add_theme_stylebox_override("hover", _sell_btn_hover_style)
		var res_id: String = def.id
		sell_25_btn.pressed.connect(func() -> void: _on_sell_fraction_pressed(res_id, 0.25))
		hbox.add_child(sell_25_btn)

		var sell_all_btn: Button = Button.new()
		sell_all_btn.custom_minimum_size = Vector2(90.0, 44.0)
		sell_all_btn.text = "Sell All"
		sell_all_btn.add_theme_font_size_override("font_size", 12)
		sell_all_btn.add_theme_stylebox_override("normal", _sell_btn_norm_style)
		sell_all_btn.add_theme_stylebox_override("hover", _sell_btn_hover_style)
		sell_all_btn.pressed.connect(func() -> void: _on_sell_fraction_pressed(res_id, 1.0))
		hbox.add_child(sell_all_btn)

		market_container.add_child(card)
		_market_row_views[def.id] = {
			"card": card,
			"stats_label": stats,
			"sell_25_button": sell_25_btn,
			"sell_all_button": sell_all_btn,
			"def": def,
		}


func _build_special_project_cards() -> void:
	if special_projects_container == null:
		return
	for child: Node in special_projects_container.get_children():
		child.queue_free()
	_planet_stage_views.clear()
	_new_planet_row = null
	_new_planet_button = null
	_new_planet_button_label = null

	var matter_icon_sm: String = NumberFormatter.format_matter_icon(13)
	var matter_icon_btn: String = NumberFormatter.format_matter_icon(14)

	for def: PlanetStageData in GameManager.planet_stage_definitions:
		var card: PanelContainer = PanelContainer.new()
		card.add_theme_stylebox_override("panel", _card_stylebox)

		var hbox: HBoxContainer = HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 12)
		card.add_child(hbox)

		var info_vbox: VBoxContainer = VBoxContainer.new()
		info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vbox.add_theme_constant_override("separation", 2)
		hbox.add_child(info_vbox)

		var title: Label = Label.new()
		title.text = "%d. %s" % [def.stage, def.name]
		title.add_theme_font_size_override("font_size", 16)
		title.add_theme_color_override("font_color", def.accent_color)
		info_vbox.add_child(title)

		var desc: Label = Label.new()
		desc.text = def.description
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 12)
		desc.add_theme_color_override("font_color", Color(0.72, 0.80, 0.90, 1.0))
		info_vbox.add_child(desc)

		var meta: RichTextLabel = RichTextLabel.new()
		meta.bbcode_enabled = true
		meta.fit_content = true
		meta.scroll_active = false
		meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		meta.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		meta.mouse_filter = Control.MOUSE_FILTER_IGNORE
		meta.add_theme_font_size_override("normal_font_size", 12)
		meta.add_theme_color_override("default_color", Color(0.98, 0.62, 0.68, 0.95))
		var upkeep_str: String = "%s %s/s upkeep" % [NumberFormatter.format(def.upkeep_delta), matter_icon_sm] if def.stage == 1 else "+%s %s/s upkeep" % [NumberFormatter.format(def.upkeep_delta), matter_icon_sm]
		var cum_upkeep: float = GameManager.get_stage_cumulative_upkeep(def.stage)
		meta.text = "Cost: %s %s | %s (Total: %s %s/s)" % [
			NumberFormatter.format(def.cost_matter),
			matter_icon_sm,
			upkeep_str,
			NumberFormatter.format(cum_upkeep),
			matter_icon_sm,
		]
		info_vbox.add_child(meta)

		var status_label: Label = Label.new()
		status_label.custom_minimum_size = Vector2(140.0, 42.0)
		status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		status_label.add_theme_font_size_override("font_size", 13)
		hbox.add_child(status_label)

		var build_btn: Button = Button.new()
		build_btn.custom_minimum_size = Vector2(140.0, 46.0)
		build_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		build_btn.add_theme_stylebox_override("normal", _buy_btn_norm_style)
		build_btn.add_theme_stylebox_override("hover", _buy_btn_hover_style)
		var build_btn_lbl: RichTextLabel = _attach_bbcode_label_to_button(build_btn, 13)
		_set_button_bbcode(
			build_btn,
			build_btn_lbl,
			"Build (%s %s)" % [NumberFormatter.format(def.cost_matter), matter_icon_btn],
			true
		)
		build_btn.pressed.connect(_on_buy_planet_stage_pressed)
		hbox.add_child(build_btn)

		special_projects_container.add_child(card)
		_planet_stage_views.append({
			"card": card,
			"status_label": status_label,
			"build_button": build_btn,
			"build_button_label": build_btn_lbl,
			"def": def,
		})

	var seed_def: PlanetStageData = GameManager.get_planet_stage_definition(1)
	if seed_def != null:
		_new_planet_row = PanelContainer.new()
		_new_planet_row.add_theme_stylebox_override("panel", _card_done_stylebox)
		_new_planet_row.visible = false

		var new_hbox: HBoxContainer = HBoxContainer.new()
		new_hbox.add_theme_constant_override("separation", 12)
		_new_planet_row.add_child(new_hbox)

		var new_lbl: Label = Label.new()
		new_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		new_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		new_lbl.text = "Planet complete! You can start constructing an additional planet."
		new_lbl.add_theme_font_size_override("font_size", 13)
		new_lbl.add_theme_color_override("font_color", Color(0.34, 0.95, 0.72, 1.0))
		new_hbox.add_child(new_lbl)

		_new_planet_button = Button.new()
		_new_planet_button.custom_minimum_size = Vector2(204.0, 46.0)
		_new_planet_button.add_theme_stylebox_override("normal", _buy_btn_norm_style)
		_new_planet_button.add_theme_stylebox_override("hover", _buy_btn_hover_style)
		_new_planet_button_label = _attach_bbcode_label_to_button(_new_planet_button, 12)
		_set_button_bbcode(
			_new_planet_button,
			_new_planet_button_label,
			"Start New Planet (%s %s)" % [NumberFormatter.format(seed_def.cost_matter), matter_icon_btn],
			true
		)
		_new_planet_button.pressed.connect(_on_buy_planet_stage_pressed)
		new_hbox.add_child(_new_planet_button)

		special_projects_container.add_child(_new_planet_row)


func _refresh_all_ui() -> void:
	_refresh_resources_ui()
	_refresh_tech_tree_ui()
	_refresh_infra_ui()
	_refresh_market_ui()
	_refresh_special_projects_ui()


func _refresh_resources_ui() -> void:
	var matter_val: float = GameManager.get_resource("matter")
	var am_val: float = GameManager.get_resource("anti_matter")
	var credits_val: float = GameManager.get_resource("credits")

	matter_label.text = "Matter: %s" % NumberFormatter.format(matter_val)
	anti_matter_label.text = "AM: %s" % NumberFormatter.format(am_val)
	credits_label.text = "CR: %s" % NumberFormatter.format(credits_val)

	var total_cps: float = GameManager.get_total_cps()
	if total_cps > 0.0:
		cps_label.text = "(+%s/s)" % NumberFormatter.format(total_cps)
		cps_label.visible = true
	else:
		cps_label.visible = false

	var upkeep: float = GameManager.get_total_matter_upkeep()
	if upkeep > 0.0:
		upkeep_label.text = "(-%s %s/s)" % [NumberFormatter.format(upkeep), NumberFormatter.format_matter_icon(14)]
		upkeep_label.visible = true
	else:
		upkeep_label.visible = false

	if matter_val < 0.0:
		matter_label.add_theme_color_override("font_color", Color(0.96, 0.25, 0.37, 1.0))
	elif upkeep > 0.0 and matter_val < upkeep * 5.0:
		matter_label.add_theme_color_override("font_color", Color(0.98, 0.75, 0.14, 1.0))
	else:
		matter_label.add_theme_color_override("font_color", Color(0.133333, 0.827451, 0.933333, 1.0))

	var any_rare_visible: bool = false
	for res_id: Variant in _rare_labels_by_id.keys():
		var id_str: String = str(res_id)
		var lbl: Label = _rare_labels_by_id[id_str] as Label
		var def: ResourceDef = GameManager.get_resource_definition(id_str)
		if lbl == null or def == null:
			continue
		var unlocked: bool = GameManager.is_resource_unlocked(id_str)
		lbl.visible = unlocked
		if unlocked:
			any_rare_visible = true
			lbl.text = "%s: %s" % [def.short_label, NumberFormatter.format(GameManager.get_resource(id_str))]
	if rare_resources_bar != null:
		rare_resources_bar.visible = any_rare_visible


func _refresh_tech_tree_ui() -> void:
	if tech_stats_label != null:
		var cp: float = GameManager.get_click_power()
		var crit_pct: float = GameManager.get_crit_chance() * 100.0
		var crit_dmg: float = GameManager.get_crit_damage()
		var am_pct: float = GameManager.get_anti_matter_chance() * 100.0
		tech_stats_label.text = "Power: %.2f | Crit: %.0f%% (x%.2f) | AM: %.4f%% | Auto: %s/s" % [
			cp,
			crit_pct,
			crit_dmg,
			am_pct,
			NumberFormatter.format(GameManager.get_total_cps()),
		]

	if tech_tree_view != null:
		tech_tree_view.refresh()
		_update_tech_inspector(tech_tree_view.selected_node)


func _update_tech_inspector(node: TechNode) -> void:
	if node == null:
		return
	var unlockable: bool = GameManager.is_tech_unlockable(node)
	var tier_name: String = TechNode.get_color_tier(node.level, unlockable).to_upper()
	tech_selected_name.text = "%s (Lv %d — %s)" % [node.name, node.level, tier_name]
	tech_selected_desc.text = node.description

	if node.id == "guaranteed_crit":
		var gc_info: Dictionary = GameManager.get_guaranteed_crit_info()
		var per_click: int = int(gc_info["guaranteed_per_click"])
		var interval: int = int(gc_info["interval"])
		if node.level <= 0:
			tech_selected_desc.text = "%s (Inactive)" % node.description
		elif interval > 0:
			tech_selected_desc.text = "%s [Base: %dx/click, +1x every %d clicks]" % [node.description, per_click, interval]
		else:
			tech_selected_desc.text = "%s [Base: %dx guaranteed every click]" % [node.description, per_click]

	if node.parent_ids.is_empty():
		tech_selected_req.text = "Root Node — Always Unlockable"
		tech_selected_req.add_theme_color_override("font_color", Color(0.29, 0.87, 0.50, 1.0))
	elif unlockable:
		tech_selected_req.text = "Requirements Met — Ready to Upgrade"
		tech_selected_req.add_theme_color_override("font_color", Color(0.13, 0.83, 0.93, 1.0))
	else:
		var missing_parts: Array[String] = []
		for pid: String in node.parent_ids:
			var p_node: TechNode = GameManager.get_tech_node(pid)
			var req_lvl: int = node.get_required_level_for_parent(pid)
			var p_name: String = p_node.name if p_node != null else pid
			var p_lvl: int = p_node.level if p_node != null else 0
			missing_parts.append("%s Lv %d/%d" % [p_name, p_lvl, req_lvl])
		tech_selected_req.text = "Requires: " + ", ".join(missing_parts)
		tech_selected_req.add_theme_color_override("font_color", Color(0.98, 0.65, 0.20, 1.0))

	var cost_1: Dictionary = node.get_current_costs()
	var cost_10: Dictionary = node.get_bulk_costs(10)
	tech_selected_cost.text = "[center]1x: %s | 10x: %s[/center]" % [
		NumberFormatter.format_costs_bbcode(cost_1, GameManager.resource_definitions_by_id, 14),
		NumberFormatter.format_costs_bbcode(cost_10, GameManager.resource_definitions_by_id, 14),
	]
	tech_buy_1_button.disabled = not GameManager.can_afford_tech(node, 1)
	tech_buy_10_button.disabled = not GameManager.can_afford_tech(node, 10)


func _refresh_infra_ui() -> void:
	for infra_id: Variant in _infra_card_views.keys():
		var id_str: String = str(infra_id)
		var entry: Dictionary = _infra_card_views[id_str] as Dictionary
		var def: InfraData = entry["def"] as InfraData
		var active_lbl: Label = entry["active_label"] as Label
		var buy_btn: Button = entry["buy_button"] as Button
		var buy_btn_lbl: RichTextLabel = entry["buy_button_label"] as RichTextLabel

		var active_count: int = GameManager.get_active_infra_count(id_str)
		var next_cost: Dictionary = GameManager.get_infra_cost(id_str)
		active_lbl.text = "Active: %d | Unit HP: %d" % [active_count, def.max_hp]
		_set_button_bbcode(
			buy_btn,
			buy_btn_lbl,
			"Deploy (%s)" % NumberFormatter.format_costs_bbcode(next_cost, GameManager.resource_definitions_by_id, 14),
			GameManager.can_afford_infra(id_str)
		)


func _refresh_market_ui() -> void:
	for res_id: Variant in _market_row_views.keys():
		var id_str: String = str(res_id)
		var entry: Dictionary = _market_row_views[id_str] as Dictionary
		var def: ResourceDef = entry["def"] as ResourceDef
		var card: PanelContainer = entry["card"] as PanelContainer
		var stats_lbl: Label = entry["stats_label"] as Label
		var sell_25_btn: Button = entry["sell_25_button"] as Button
		var sell_all_btn: Button = entry["sell_all_button"] as Button

		var unlocked: bool = GameManager.is_resource_unlocked(id_str)
		card.visible = unlocked
		var owned: float = GameManager.get_resource(id_str)
		stats_lbl.text = "Owned: %s | Rate: %s CR each" % [
			NumberFormatter.format(owned),
			NumberFormatter.format(def.sell_value),
		]
		var can_sell: bool = unlocked and owned > 0.0
		sell_25_btn.disabled = not can_sell
		sell_all_btn.disabled = not can_sell


func _refresh_special_projects_ui() -> void:
	if special_projects_summary_label != null:
		var completed: int = GameManager.get_completed_planet_count()
		var total_upkeep: float = GameManager.get_total_matter_upkeep()
		var planet_cps: float = GameManager.get_planet_click_rate()
		special_projects_summary_label.text = "[center]Completed Planets: %d | Planet CPS: +%s/s | Total Upkeep: -%s %s/s (negative Matter loses!)[/center]" % [
			completed,
			NumberFormatter.format(planet_cps),
			NumberFormatter.format(total_upkeep),
			NumberFormatter.format_matter_icon(14),
		]

	var current_stage: int = GameManager.get_current_planet_stage()
	var can_buy_next: bool = GameManager.can_afford_next_planet_stage()
	var all_complete: bool = GameManager.is_latest_planet_completed()
	var matter_icon_btn: String = NumberFormatter.format_matter_icon(14)

	for entry: Dictionary in _planet_stage_views:
		var def: PlanetStageData = entry["def"] as PlanetStageData
		var card: PanelContainer = entry["card"] as PanelContainer
		var status_lbl: Label = entry["status_label"] as Label
		var build_btn: Button = entry["build_button"] as Button
		var build_btn_lbl: RichTextLabel = entry["build_button_label"] as RichTextLabel

		if def.stage <= current_stage:
			card.add_theme_stylebox_override("panel", _card_done_stylebox)
			status_lbl.visible = true
			status_lbl.text = "COMPLETE"
			status_lbl.add_theme_color_override("font_color", Color(0.20, 0.87, 0.58, 1.0))
			build_btn.visible = false
		elif def.stage == current_stage + 1:
			card.add_theme_stylebox_override("panel", _card_stylebox)
			status_lbl.visible = false
			build_btn.visible = true
			_set_button_bbcode(
				build_btn,
				build_btn_lbl,
				"Build (%s %s)" % [NumberFormatter.format(def.cost_matter), matter_icon_btn],
				can_buy_next
			)
		else:
			card.add_theme_stylebox_override("panel", _card_stylebox)
			status_lbl.visible = true
			status_lbl.text = "Locked"
			status_lbl.add_theme_color_override("font_color", Color(0.55, 0.62, 0.72, 1.0))
			build_btn.visible = false

	if _new_planet_row != null and _new_planet_button != null and _new_planet_button_label != null:
		_new_planet_row.visible = all_complete
		var seed_def: PlanetStageData = GameManager.get_planet_stage_definition(1)
		var seed_cost: float = seed_def.cost_matter if seed_def != null else 3000.0
		_set_button_bbcode(
			_new_planet_button,
			_new_planet_button_label,
			"Start New Planet (%s %s)" % [NumberFormatter.format(seed_cost), matter_icon_btn],
			can_buy_next
		)


func _update_player_name(new_name: String) -> void:
	player_name_label.text = "Player: %s" % new_name


func _on_resources_changed() -> void:
	_refresh_resources_ui()
	if tech_tree_panel.visible:
		_refresh_tech_tree_ui()
	if infra_panel.visible:
		_refresh_infra_ui()
	if market_panel.visible:
		_refresh_market_ui()
	if special_projects_panel.visible:
		_refresh_special_projects_ui()


func _on_tech_tree_changed() -> void:
	_refresh_all_ui()


func _on_infra_changed() -> void:
	if infra_manager != null:
		infra_manager.sync_from_game_manager()
	_refresh_resources_ui()
	_refresh_infra_ui()


func _on_special_projects_changed() -> void:
	if planet_manager != null:
		planet_manager.sync_from_game_manager()
	_refresh_resources_ui()
	_refresh_special_projects_ui()


func _on_planet_stage_upgraded(planet_index: int, new_stage: int, stage_data: PlanetStageData) -> void:
	var planet_node: PlanetOrbitNode = null
	if planet_manager != null:
		planet_node = planet_manager.upgrade_planet_visual(planet_index, new_stage)
	if planet_node != null and fx_container != null and new_stage < GameManager.get_planet_stage_count():
		var fx_pos: Vector2 = planet_node.get_center_position() + (planet_layer.position if planet_layer != null else Vector2.ZERO)
		_spawn_floating_feedback("%s Built!" % stage_data.name, fx_pos, stage_data.accent_color)
	_refresh_all_ui()


func _on_planet_completed(planet_index: int, _stage_data: PlanetStageData) -> void:
	_close_all_modals()
	if fanfare_player != null:
		fanfare_player.stop()
		fanfare_player.play()

	var planet_node: PlanetOrbitNode = planet_manager.get_planet_node(planet_index) if planet_manager != null else null
	var fallback_pos: Vector2 = Vector2(540.0, 420.0)
	if planet_node != null:
		fallback_pos = planet_node.get_center_position() + (planet_layer.position if planet_layer != null else Vector2.ZERO)
	if fx_container != null:
		var fireworks: PlanetFireworks = PlanetFireworks.new()
		fx_container.add_child(fireworks)
		fireworks.play(planet_node, fallback_pos, PlanetFireworks.DURATION)
		_spawn_floating_feedback("PLANET COMPLETE! +666 clicks/s!", fallback_pos, Color(0.984, 0.749, 0.141, 1.0))


func _on_game_over(reason: String) -> void:
	_close_all_modals()
	if fanfare_player != null:
		fanfare_player.stop()
	if enemy_spawner != null:
		enemy_spawner.spawning_paused = true
	GameManager.upkeep_paused = true
	_set_gameplay_controls_enabled(false)

	game_over_reason_label.text = reason
	game_over_stats_label.text = "Planets Built: %d | Total Clicks: %s | Enemies Destroyed: %d" % [
		GameManager.get_completed_planet_count(),
		NumberFormatter.format(float(GameManager.total_clicks)),
		GameManager.enemies_destroyed,
	]
	game_over_panel.visible = true


func _set_gameplay_controls_enabled(enabled: bool) -> void:
	if clicker_source != null:
		clicker_source.disabled = not enabled
	save_button.disabled = not enabled
	tech_tree_button.disabled = not enabled
	infra_button.disabled = not enabled
	market_button.disabled = not enabled
	special_projects_button.disabled = not enabled


func _on_game_loaded() -> void:
	if planet_manager != null:
		planet_manager.clear_planets()
		planet_manager.sync_from_game_manager()
	if infra_manager != null:
		infra_manager.clear_units()
		infra_manager.sync_from_game_manager()
	game_over_panel.visible = false
	_set_gameplay_controls_enabled(true)
	_refresh_all_ui()


func _on_tech_node_selected(node: TechNode) -> void:
	_update_tech_inspector(node)


func _on_tech_node_quick_buy(node: TechNode) -> void:
	if GameManager.buy_tech(node, 1):
		_refresh_all_ui()


func _on_tech_buy_1_pressed() -> void:
	if tech_tree_view != null and tech_tree_view.selected_node != null:
		if GameManager.buy_tech(tech_tree_view.selected_node, 1):
			_refresh_all_ui()


func _on_tech_buy_10_pressed() -> void:
	if tech_tree_view != null and tech_tree_view.selected_node != null:
		if GameManager.buy_tech(tech_tree_view.selected_node, 10):
			_refresh_all_ui()


func _on_buy_infra_pressed(infra_id: String) -> void:
	if GameManager.buy_infra(infra_id):
		_refresh_all_ui()


func _on_buy_planet_stage_pressed() -> void:
	if GameManager.buy_next_planet_stage():
		_refresh_all_ui()


func _on_sell_fraction_pressed(resource_id: String, fraction: float) -> void:
	var owned: float = GameManager.get_resource(resource_id)
	if owned <= 0.0:
		return
	var sell_amt: float = owned if fraction >= 0.999 else maxf(1.0, floor(owned * fraction))
	sell_amt = minf(owned, sell_amt)
	var earned: float = GameManager.sell_resource(resource_id, sell_amt)
	if earned > 0.0:
		_refresh_all_ui()


func _on_save_button_pressed() -> void:
	if GameManager.save_game():
		_spawn_save_notification()


func _spawn_save_notification() -> void:
	var save_pos: Vector2 = save_button.global_position
	_spawn_floating_feedback("Game Saved!", save_pos + Vector2(20.0, 46.0), Color(0.35, 0.95, 0.65, 1.0))


func _open_modal(panel: PanelContainer) -> void:
	if GameManager.is_game_over:
		return
	tech_tree_panel.visible = panel == tech_tree_panel
	infra_panel.visible = panel == infra_panel
	market_panel.visible = panel == market_panel
	special_projects_panel.visible = panel == special_projects_panel
	if enemy_spawner != null:
		enemy_spawner.spawning_paused = true
	GameManager.upkeep_paused = true
	_refresh_all_ui()


func _close_all_modals() -> void:
	tech_tree_panel.visible = false
	infra_panel.visible = false
	market_panel.visible = false
	special_projects_panel.visible = false
	if enemy_spawner != null:
		enemy_spawner.spawning_paused = false
	GameManager.upkeep_paused = false


func _on_tech_tree_button_pressed() -> void:
	_open_modal(tech_tree_panel)


func _on_tech_tree_close_pressed() -> void:
	_close_all_modals()


func _on_infra_button_pressed() -> void:
	_open_modal(infra_panel)


func _on_infra_close_pressed() -> void:
	_close_all_modals()


func _on_market_button_pressed() -> void:
	_open_modal(market_panel)


func _on_market_close_pressed() -> void:
	_close_all_modals()


func _on_special_projects_button_pressed() -> void:
	_open_modal(special_projects_panel)


func _on_special_projects_close_pressed() -> void:
	_close_all_modals()


func _on_game_over_restart_pressed() -> void:
	if fanfare_player != null:
		fanfare_player.stop()
	if fx_container != null:
		for child: Node in fx_container.get_children():
			if child is PlanetFireworks:
				fx_container.remove_child(child)
				child.free()
	if enemy_spawner != null:
		enemy_spawner.clear_enemies()
		enemy_spawner.spawning_paused = false
	if infra_manager != null:
		infra_manager.clear_units()
	if planet_manager != null:
		planet_manager.clear_planets()
	GameManager.reset_game()
	game_over_panel.visible = false
	_set_gameplay_controls_enabled(true)
	_refresh_all_ui()


func _on_game_over_menu_pressed() -> void:
	if fanfare_player != null:
		fanfare_player.stop()
	GameManager.reset_game()
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _on_auto_miner_clicked(_unit: AutoMinerUnit, result: Dictionary, center_pos: Vector2) -> void:
	if fx_container == null:
		return
	var fx_pos: Vector2 = center_pos + (infra_layer.position if infra_layer != null else Vector2.ZERO)
	var gain: float = float(result.get("matter", 1.0))
	_spawn_floating_feedback("+%s %s" % [NumberFormatter.format(gain), NumberFormatter.format_matter_icon(18)], fx_pos, Color(0.13, 0.83, 0.93, 0.9))


func _on_trader_returned(_unit: TraderUnit, credits_earned: float, center_pos: Vector2) -> void:
	if fx_container == null or credits_earned <= 0.0:
		return
	var fx_pos: Vector2 = center_pos + (infra_layer.position if infra_layer != null else Vector2.ZERO)
	_spawn_floating_feedback("+%s CR Trade!" % NumberFormatter.format(credits_earned), fx_pos, Color(0.98, 0.75, 0.14, 1.0))


func _on_infra_unit_healed(_unit: InfraUnit, amount: int, center_pos: Vector2) -> void:
	if fx_container == null or amount <= 0:
		return
	var fx_pos: Vector2 = center_pos + (infra_layer.position if infra_layer != null else Vector2.ZERO)
	_spawn_floating_feedback("+%d HP" % amount, fx_pos, Color(0.29, 0.87, 0.50, 1.0))


func _on_infra_unit_destroyed(unit: InfraUnit, center_pos: Vector2) -> void:
	if fx_container == null:
		return
	var fx_pos: Vector2 = center_pos + (infra_layer.position if infra_layer != null else Vector2.ZERO)
	var explosion: EnemyExplosion = EnemyExplosion.new()
	fx_container.add_child(explosion)
	var accent: Color = unit.infra_data.accent_color if unit != null and unit.infra_data != null else Color(0.96, 0.25, 0.37, 1.0)
	explosion.play(fx_pos, 52.0, accent)
	_spawn_floating_feedback("Infra Destroyed!", fx_pos, Color(0.96, 0.25, 0.37, 1.0))


func _on_enemy_stole_resource(_enemy: Enemy, resource_id: String, amount: float, center_pos: Vector2) -> void:
	if amount <= 0.0 or fx_container == null:
		return
	var res_tag: String = NumberFormatter.format_resource_tag_bbcode(resource_id, GameManager.resource_definitions_by_id, 18)
	var fx_pos: Vector2 = center_pos + (enemy_layer.position if enemy_layer != null else Vector2.ZERO)
	_spawn_floating_feedback("-%s %s stolen!" % [NumberFormatter.format(amount), res_tag], fx_pos, Color(0.96, 0.25, 0.37, 1.0))


func _on_enemy_attacked_infra(_enemy: Enemy, _target_infra: InfraUnit, damage: int, center_pos: Vector2) -> void:
	if damage <= 0 or fx_container == null:
		return
	var fx_pos: Vector2 = center_pos + (infra_layer.position if infra_layer != null else Vector2.ZERO)
	_spawn_floating_feedback("-%d HP!" % damage, fx_pos, Color(0.98, 0.45, 0.25, 1.0))


func _on_enemy_destroyed(
	enemy: Enemy,
	bounty_resource_id: String,
	bounty: float,
	returned_resource_id: String,
	returned_amount: float,
	center_pos: Vector2
) -> void:
	if explosion_player != null:
		explosion_player.pitch_scale = randf_range(0.92, 1.08)
		explosion_player.play()

	if fx_container != null:
		var fx_pos: Vector2 = center_pos + (enemy_layer.position if enemy_layer != null else Vector2.ZERO)
		var explosion: EnemyExplosion = EnemyExplosion.new()
		fx_container.add_child(explosion)
		var accent: Color = enemy.enemy_data.accent_color if enemy != null and enemy.enemy_data != null else Color(1.0, 0.55, 0.15, 1.0)
		var radius: float = maxf(68.0, enemy.size.x * 0.65) if enemy != null else 72.0
		explosion.play(fx_pos, radius, accent)

		var b_lbl: String = NumberFormatter.format_resource_tag_bbcode(bounty_resource_id, GameManager.resource_definitions_by_id, 18)
		var label_text: String = "+%s %s Bounty!" % [NumberFormatter.format(bounty), b_lbl]
		var label_color: Color = Color(0.98, 0.75, 0.14, 1.0)
		if returned_amount > 0.0:
			var r_lbl: String = NumberFormatter.format_resource_tag_bbcode(returned_resource_id, GameManager.resource_definitions_by_id, 18)
			label_text = "+%s %s, +%s %s returned!" % [
				NumberFormatter.format(bounty),
				b_lbl,
				NumberFormatter.format(returned_amount),
				r_lbl,
			]
			label_color = Color(0.13, 0.83, 0.93, 1.0)
		_spawn_floating_feedback(label_text, fx_pos, label_color)


func _spawn_floating_feedback(text: String, fx_pos: Vector2, text_color: Color) -> void:
	if fx_container == null:
		return
	var label: RichTextLabel = RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = text
	label.add_theme_font_size_override("normal_font_size", 18)
	label.add_theme_color_override("default_color", text_color)
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.12, 0.95))
	label.add_theme_constant_override("outline_size", 5)
	label.position = fx_pos - Vector2(60.0, 20.0)
	fx_container.add_child(label)

	var tween: Tween = create_tween().set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y - 55.0, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(label.queue_free)


func _attach_bbcode_label_to_button(btn: Button, font_size: int = 13) -> RichTextLabel:
	btn.text = ""
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(center)

	var rtl: RichTextLabel = RichTextLabel.new()
	rtl.bbcode_enabled = true
	rtl.fit_content = true
	rtl.scroll_active = false
	rtl.autowrap_mode = TextServer.AUTOWRAP_OFF
	rtl.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rtl.add_theme_font_size_override("normal_font_size", font_size)
	rtl.add_theme_color_override("default_color", Color(0.95, 0.98, 1.0, 1.0))
	center.add_child(rtl)
	return rtl


func _set_button_bbcode(btn: Button, lbl: RichTextLabel, bbcode: String, enabled: bool) -> void:
	btn.disabled = not enabled
	lbl.text = bbcode
	lbl.modulate.a = 1.0 if enabled else 0.52


func _on_menu_button_pressed() -> void:
	GameManager.save_game()
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
