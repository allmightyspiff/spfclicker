extends SpfTestCase
## Integration smoke tests instantiating main_menu.tscn and game_scene.tscn headlessly.

const MAIN_MENU_SCENE_PATH: String = "res://scenes/main_menu.tscn"
const GAME_SCENE_PATH: String = "res://scenes/game_scene.tscn"
const USER_SAVE_PATH: String = "user://savegame.json"
const ClickerSource = preload("res://scripts/clicker_source.gd")
const InfraManager = preload("res://scripts/infra/infra_manager.gd")
const TechTreeView = preload("res://scripts/ui/tech_tree_view.gd")


func before_each() -> void:
	_remove_user_save()
	GameManager.reset_game()
	GameManager.player_name = "Player"
	GameManager.volume = 1.0


func after_each() -> void:
	_remove_user_save()
	GameManager.reset_game()
	GameManager.player_name = "Player"
	GameManager.volume = 1.0


## Smoke-tests main_menu.tscn instantiation, unique node wiring, and settings modal toggle.
func test_main_menu_smoke() -> void:
	var packed: PackedScene = load(MAIN_MENU_SCENE_PATH) as PackedScene
	assert_not_null(packed, "main_menu.tscn must load")

	var menu: Control = packed.instantiate() as Control
	assert_not_null(menu, "main_menu.tscn must instantiate as Control")
	add_child(menu)
	await get_tree().process_frame

	assert_not_null(menu.get_node_or_null("%ContinueButton"))
	assert_not_null(menu.get_node_or_null("%NewGameButton"))
	assert_not_null(menu.get_node_or_null("%SettingsButton"))
	assert_not_null(menu.get_node_or_null("%ExitButton"))

	var settings_panel: PanelContainer = menu.get_node_or_null("%SettingsPanel") as PanelContainer
	assert_not_null(settings_panel)
	assert_false(settings_panel.visible, "settings panel hidden by default")

	menu.call("_on_settings_pressed")
	assert_true(settings_panel.visible, "settings panel opens")

	menu.call("_on_settings_close_pressed")
	assert_false(settings_panel.visible, "settings panel closes")

	remove_child(menu)
	menu.free()


## Smoke-tests game_scene.tscn instantiation, HUD labels, Tech Tree / Infra / Market modals, and clicker flow.
func test_game_scene_smoke() -> void:
	var packed: PackedScene = load(GAME_SCENE_PATH) as PackedScene
	assert_not_null(packed, "game_scene.tscn must load")

	var scene: Node2D = packed.instantiate() as Node2D
	assert_not_null(scene, "game_scene.tscn must instantiate as Node2D")
	add_child(scene)
	await get_tree().process_frame

	var matter_icon: TextureRect = scene.get_node_or_null("%MatterIcon") as TextureRect
	var matter_label: Label = scene.get_node_or_null("%MatterLabel") as Label
	var credits_label: Label = scene.get_node_or_null("%CreditsLabel") as Label
	var am_label: Label = scene.get_node_or_null("%AntiMatterLabel") as Label
	var cps_label: Label = scene.get_node_or_null("%CpsLabel") as Label
	var player_label: Label = scene.get_node_or_null("%PlayerNameLabel") as Label
	var clicker: ClickerSource = scene.get_node_or_null("%RedButton") as ClickerSource
	var bg_rect: TextureRect = scene.get_node_or_null("CanvasLayer/Background") as TextureRect
	var fx_container: Control = scene.get_node_or_null("%FXContainer") as Control
	var infra_layer: Control = scene.get_node_or_null("%InfraLayer") as Control
	var infra_manager: InfraManager = scene.get_node_or_null("%InfraManager") as InfraManager
	var tech_panel: PanelContainer = scene.get_node_or_null("%TechTreePanel") as PanelContainer
	var tech_view: TechTreeView = scene.get_node_or_null("%TechTreeView") as TechTreeView
	var infra_panel: PanelContainer = scene.get_node_or_null("%InfraPanel") as PanelContainer
	var market_panel: PanelContainer = scene.get_node_or_null("%MarketPanel") as PanelContainer
	var planet_layer: Control = scene.get_node_or_null("%PlanetLayer") as Control
	var planet_manager: Node = scene.get_node_or_null("%PlanetManager")
	var fanfare_player: AudioStreamPlayer = scene.get_node_or_null("%FanfarePlayer") as AudioStreamPlayer
	var upkeep_label: RichTextLabel = scene.get_node_or_null("%UpkeepLabel") as RichTextLabel
	var projects_btn: Button = scene.get_node_or_null("%SpecialProjectsButton") as Button
	var projects_panel: PanelContainer = scene.get_node_or_null("%SpecialProjectsPanel") as PanelContainer
	var game_over_panel: PanelContainer = scene.get_node_or_null("%GameOverPanel") as PanelContainer

	assert_not_null(matter_icon)
	assert_not_null(matter_icon.texture, "Matter crate icon texture must load")
	assert_not_null(matter_label)
	assert_not_null(credits_label)
	assert_not_null(am_label)
	assert_not_null(cps_label)
	assert_not_null(player_label)
	assert_not_null(clicker)
	assert_not_null(bg_rect)
	assert_not_null(bg_rect.texture, "Background texture must load")
	assert_not_null(clicker.texture_normal, "Black hole texture must load")
	assert_eq(clicker.custom_minimum_size, Vector2(130.0, 130.0), "Black hole is 1/2 size (130x130)")
	assert_eq(clicker.pivot_offset, Vector2(65.0, 65.0), "Black hole pivot centered at 65x65")
	assert_not_null(fx_container)
	assert_not_null(infra_layer)
	assert_not_null(infra_manager)
	assert_not_null(tech_panel)
	assert_not_null(tech_view)
	assert_not_null(infra_panel)
	assert_not_null(market_panel)
	assert_not_null(planet_layer)
	assert_not_null(planet_manager)
	assert_not_null(fanfare_player)
	assert_not_null(fanfare_player.stream, "Fanfare audio stream must be wired")
	assert_not_null(upkeep_label)
	assert_not_null(projects_btn)
	assert_not_null(projects_panel)
	assert_not_null(game_over_panel)

	assert_false(tech_panel.visible, "tech tree panel hidden by default")
	assert_false(infra_panel.visible, "infra panel hidden by default")
	assert_false(market_panel.visible, "market panel hidden by default")
	assert_false(projects_panel.visible, "special projects panel hidden by default")
	assert_false(game_over_panel.visible, "game over panel hidden by default")
	assert_eq(tech_view.get_child_count(), GameManager.tech_nodes.size(), "one card per tech tree node")

	clicker.click()
	assert_approx(GameManager.get_resource("matter"), 1.0, 0.001)
	assert_eq(matter_label.text, "Matter: 1")

	scene.call("_on_tech_tree_button_pressed")
	assert_true(tech_panel.visible, "tech tree panel opens")
	scene.call("_on_tech_tree_close_pressed")
	assert_false(tech_panel.visible, "tech tree panel closes")

	scene.call("_on_infra_button_pressed")
	assert_true(infra_panel.visible, "infra panel opens")
	scene.call("_on_infra_close_pressed")
	assert_false(infra_panel.visible, "infra panel closes")

	scene.call("_on_market_button_pressed")
	assert_true(market_panel.visible, "market panel opens")
	scene.call("_on_market_close_pressed")
	assert_false(market_panel.visible, "market panel closes")

	scene.call("_on_special_projects_button_pressed")
	assert_true(projects_panel.visible, "special projects panel opens")
	assert_true(GameManager.upkeep_paused, "upkeep pauses while modal open")
	scene.call("_on_special_projects_close_pressed")
	assert_false(projects_panel.visible, "special projects panel closes")
	assert_false(GameManager.upkeep_paused, "upkeep resumes when modal closes")

	GameManager.set_resource("matter", 5000.0)
	assert_true(GameManager.buy_next_planet_stage(), "buy Planet Seed to display upkeep")
	assert_true(upkeep_label.visible, "upkeep label visible with active planet")
	assert_true(upkeep_label.text.contains("matter_crate.png"), "upkeep label renders Matter crate icon")
	assert_false(upkeep_label.text.contains("M/s"), "upkeep label must not abbreviate Matter as M")

	GameManager.trigger_game_over("Test negative matter")
	assert_true(game_over_panel.visible, "game over modal opens on game_over signal")
	assert_true(clicker.disabled, "clicker disabled on game over")
	scene.call("_on_game_over_restart_pressed")
	assert_false(game_over_panel.visible, "game over modal closes on restart")
	assert_false(GameManager.is_game_over, "game over cleared on restart")
	assert_false(clicker.disabled, "clicker re-enabled on restart")

	for child: Node in fx_container.get_children():
		fx_container.remove_child(child)
		child.free()

	remove_child(scene)
	scene.free()


func _remove_user_save() -> void:
	if FileAccess.file_exists(USER_SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(USER_SAVE_PATH))
