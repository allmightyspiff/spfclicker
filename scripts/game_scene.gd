extends Node2D

const ClickerSource = preload("res://scripts/clicker_source.gd")
const UpgradeSource = preload("res://scripts/upgrade_source.gd")

@onready var background_rect: TextureRect = $CanvasLayer/Background
@onready var player_name_label: Label = %PlayerNameLabel
@onready var score_label: Label = %ScoreLabel
@onready var cps_label: Label = %CpsLabel
@onready var save_button: Button = %SaveButton
@onready var menu_button: Button = %MenuButton
@onready var clicker_source: TextureButton = %RedButton
@onready var fx_container: Control = %FXContainer
@onready var bong_player: AudioStreamPlayer = %BongPlayer

# Clickers UI
@onready var clickers_button: Button = %ClickersButton
@onready var clickers_panel: PanelContainer = %ClickersPanel
@onready var clickers_close_button: Button = %ClickersCloseButton
@onready var passive_rate_label: Label = %PassiveRateLabel
@onready var upgrades_container: VBoxContainer = %UpgradesContainer

# Styles for dynamically created upgrade cards
var card_stylebox: StyleBoxFlat
var buy_btn_norm_style: StyleBoxFlat
var buy_btn_hover_style: StyleBoxFlat

var _upgrade_card_views: Dictionary = {}

func _ready() -> void:
	# Hide clickers panel by default
	clickers_panel.visible = false
	
	if background_rect and background_rect.texture == null:
		if ResourceLoader.exists("res://textures/milky_way_bg.tres"):
			background_rect.texture = load("res://textures/milky_way_bg.tres")
		elif FileAccess.file_exists("res://textures/milky_way_bg.png"):
			var img = Image.load_from_file("res://textures/milky_way_bg.png")
			if img:
				background_rect.texture = ImageTexture.create_from_image(img)
	
	_init_styles()
	
	# Connect ClickerSource with GameManager upgrades
	if clicker_source:
		clicker_source.bong_player_node = bong_player
		clicker_source.fx_container_node = fx_container
		for up in GameManager.upgrades:
			clicker_source.add_upgrade(up)
	
	# Build dynamic upgrade cards from GameManager.upgrades
	_build_upgrade_cards()
	
	# Initialize UI from GameManager
	_update_player_name(GameManager.player_name)
	_update_score(GameManager.score)
	_update_clickers_ui()
	
	# Connect signals
	GameManager.score_changed.connect(_update_score)
	GameManager.player_name_changed.connect(_update_player_name)
	GameManager.clickers_changed.connect(_update_clickers_ui)
	
	save_button.pressed.connect(_on_save_button_pressed)
	menu_button.pressed.connect(_on_menu_button_pressed)
	clickers_button.pressed.connect(_on_clickers_button_pressed)
	clickers_close_button.pressed.connect(_on_clickers_close_pressed)

func _init_styles() -> void:
	card_stylebox = StyleBoxFlat.new()
	card_stylebox.bg_color = Color(0.14, 0.15, 0.21, 1.0)
	card_stylebox.border_width_left = 1
	card_stylebox.border_width_top = 1
	card_stylebox.border_width_right = 1
	card_stylebox.border_width_bottom = 1
	card_stylebox.border_color = Color(0.24, 0.26, 0.35, 1.0)
	card_stylebox.corner_radius_top_left = 8
	card_stylebox.corner_radius_top_right = 8
	card_stylebox.corner_radius_bottom_right = 8
	card_stylebox.corner_radius_bottom_left = 8
	card_stylebox.content_margin_left = 14
	card_stylebox.content_margin_top = 12
	card_stylebox.content_margin_right = 14
	card_stylebox.content_margin_bottom = 12

	buy_btn_norm_style = StyleBoxFlat.new()
	buy_btn_norm_style.bg_color = Color(0.117647, 0.337255, 0.219608, 1.0)
	buy_btn_norm_style.border_width_left = 1
	buy_btn_norm_style.border_width_top = 1
	buy_btn_norm_style.border_width_right = 1
	buy_btn_norm_style.border_width_bottom = 1
	buy_btn_norm_style.border_color = Color(0.25098, 0.65098, 0.4, 1.0)
	buy_btn_norm_style.corner_radius_top_left = 6
	buy_btn_norm_style.corner_radius_top_right = 6
	buy_btn_norm_style.corner_radius_bottom_right = 6
	buy_btn_norm_style.corner_radius_bottom_left = 6
	buy_btn_norm_style.content_margin_left = 12
	buy_btn_norm_style.content_margin_top = 6
	buy_btn_norm_style.content_margin_right = 12
	buy_btn_norm_style.content_margin_bottom = 6

	buy_btn_hover_style = StyleBoxFlat.new()
	buy_btn_hover_style.bg_color = Color(0.176471, 0.478431, 0.301961, 1.0)
	buy_btn_hover_style.border_width_left = 1
	buy_btn_hover_style.border_width_top = 1
	buy_btn_hover_style.border_width_right = 1
	buy_btn_hover_style.border_width_bottom = 1
	buy_btn_hover_style.border_color = Color(0.4, 0.85098, 0.54902, 1.0)
	buy_btn_hover_style.corner_radius_top_left = 6
	buy_btn_hover_style.corner_radius_top_right = 6
	buy_btn_hover_style.corner_radius_bottom_right = 6
	buy_btn_hover_style.corner_radius_bottom_left = 6
	buy_btn_hover_style.content_margin_left = 12
	buy_btn_hover_style.content_margin_top = 6
	buy_btn_hover_style.content_margin_right = 12
	buy_btn_hover_style.content_margin_bottom = 6

func _build_upgrade_cards() -> void:
	if upgrades_container == null:
		return
		
	for child in upgrades_container.get_children():
		child.queue_free()
	_upgrade_card_views.clear()
	
	for up in GameManager.upgrades:
		var card = PanelContainer.new()
		card.add_theme_stylebox_override("panel", card_stylebox)
		
		var hbox = HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 12)
		card.add_child(hbox)
		
		var info_vbox = VBoxContainer.new()
		info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vbox.add_theme_constant_override("separation", 3)
		hbox.add_child(info_vbox)
		
		var title = Label.new()
		title.text = up.name
		title.add_theme_font_size_override("font_size", 16)
		title.add_theme_color_override("font_color", Color(0.95, 0.95, 0.98, 1))
		info_vbox.add_child(title)
		
		var desc = Label.new()
		desc.text = up.description
		desc.add_theme_font_size_override("font_size", 12)
		desc.add_theme_color_override("font_color", Color(0.55, 0.6, 0.7, 1))
		info_vbox.add_child(desc)
		
		var owned = Label.new()
		owned.text = "Owned: %d" % up.count
		owned.add_theme_font_size_override("font_size", 13)
		owned.add_theme_color_override("font_color", Color(0.3, 0.8, 0.95, 1))
		info_vbox.add_child(owned)
		
		var buy_btn = Button.new()
		buy_btn.custom_minimum_size = Vector2(130, 42)
		buy_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		buy_btn.focus_mode = Control.FOCUS_ALL
		buy_btn.add_theme_font_size_override("font_size", 14)
		buy_btn.add_theme_color_override("font_color", Color(0.85, 1, 0.9, 1))
		buy_btn.add_theme_stylebox_override("normal", buy_btn_norm_style)
		buy_btn.add_theme_stylebox_override("hover", buy_btn_hover_style)
		buy_btn.text = "Buy (%s)" % _format_number(up.get_current_cost())
		
		var target_up = up
		buy_btn.pressed.connect(func(): _on_upgrade_buy_pressed(target_up))
		hbox.add_child(buy_btn)
		
		upgrades_container.add_child(card)
		_upgrade_card_views[up.id] = {
			"owned_label": owned,
			"buy_button": buy_btn,
			"upgrade": up
		}

func _update_player_name(new_name: String) -> void:
	player_name_label.text = "Player: %s" % new_name

func _update_score(new_score: int) -> void:
	score_label.text = "Clicks: %s" % _format_number(new_score)
	_update_buy_buttons_affordability()

func _update_clickers_ui() -> void:
	var total_cps = clicker_source.get_total_cps() if clicker_source else GameManager.get_total_cps()
	passive_rate_label.text = "Passive Income: %d clicks / sec" % total_cps
	
	if total_cps > 0:
		cps_label.text = "(+%d/s)" % total_cps
		cps_label.visible = true
	else:
		cps_label.visible = false
		
	_update_buy_buttons_affordability()

func _update_buy_buttons_affordability() -> void:
	for up_id in _upgrade_card_views:
		var entry = _upgrade_card_views[up_id]
		var up: UpgradeSource = entry["upgrade"]
		var owned_lbl: Label = entry["owned_label"]
		var buy_btn: Button = entry["buy_button"]
		
		owned_lbl.text = "Owned: %d" % up.count
		buy_btn.text = "Buy (%s)" % _format_number(up.get_current_cost())
		buy_btn.disabled = not GameManager.can_afford_upgrade(up)

func _on_upgrade_buy_pressed(up: UpgradeSource) -> void:
	if GameManager.buy_upgrade(up):
		_update_clickers_ui()

func _on_save_button_pressed() -> void:
	if GameManager.save_game():
		_spawn_save_notification()

func _spawn_save_notification() -> void:
	var label = Label.new()
	label.text = "💾 Game Saved!"
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", Color(0.35, 0.95, 0.65, 1.0))
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.15, 0.08, 0.9))
	label.add_theme_constant_override("outline_size", 5)
	
	var save_pos = save_button.global_position
	label.position = save_pos + Vector2(-20, 42)
	
	fx_container.add_child(label)
	
	var tween = create_tween().set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y + 25.0, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(label.queue_free)

func _on_clickers_button_pressed() -> void:
	clickers_panel.visible = true
	_update_clickers_ui()

func _on_clickers_close_pressed() -> void:
	clickers_panel.visible = false

func _on_menu_button_pressed() -> void:
	GameManager.save_game()
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

func _format_number(n: int) -> String:
	var s = str(n)
	var res = ""
	var count = 0
	for i in range(s.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			res = "," + res
		res = s[i] + res
		count += 1
	return res
