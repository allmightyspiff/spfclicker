extends SpfTestCase
## Integration smoke tests instantiating main_menu.tscn and game_scene.tscn headlessly.

const MAIN_MENU_SCENE_PATH: String = "res://scenes/main_menu.tscn"
const GAME_SCENE_PATH: String = "res://scenes/game_scene.tscn"
const USER_SAVE_PATH: String = "user://savegame.json"


func before_each() -> void:
	_remove_user_save()
	GameManager.reset_score()
	GameManager.player_name = "Player"
	GameManager.volume = 1.0


func after_each() -> void:
	_remove_user_save()
	GameManager.reset_score()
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


## Smoke-tests game_scene.tscn instantiation, upgrade cards, clicker interaction, and shop modal.
func test_game_scene_smoke() -> void:
	var packed: PackedScene = load(GAME_SCENE_PATH) as PackedScene
	assert_not_null(packed, "game_scene.tscn must load")

	var scene: Node2D = packed.instantiate() as Node2D
	assert_not_null(scene, "game_scene.tscn must instantiate as Node2D")
	add_child(scene)
	await get_tree().process_frame

	var score_label: Label = scene.get_node_or_null("%ScoreLabel") as Label
	var cps_label: Label = scene.get_node_or_null("%CpsLabel") as Label
	var player_label: Label = scene.get_node_or_null("%PlayerNameLabel") as Label
	var clicker: ClickerSource = scene.get_node_or_null("%RedButton") as ClickerSource
	var fx_container: Control = scene.get_node_or_null("%FXContainer") as Control
	var clickers_panel: PanelContainer = scene.get_node_or_null("%ClickersPanel") as PanelContainer
	var upgrades_container: VBoxContainer = scene.get_node_or_null("%UpgradesContainer") as VBoxContainer

	assert_not_null(score_label)
	assert_not_null(cps_label)
	assert_not_null(player_label)
	assert_not_null(clicker)
	assert_not_null(fx_container)
	assert_not_null(clickers_panel)
	assert_not_null(upgrades_container)

	assert_false(clickers_panel.visible, "clickers panel hidden by default")
	assert_eq(upgrades_container.get_child_count(), GameManager.upgrades.size(), "one card per upgrade")

	clicker.click()
	assert_eq(GameManager.score, 1)
	assert_eq(score_label.text, "Clicks: 1")

	scene.call("_on_clickers_button_pressed")
	assert_true(clickers_panel.visible, "clickers panel opens")
	scene.call("_on_clickers_close_pressed")
	assert_false(clickers_panel.visible, "clickers panel closes")

	for child: Node in fx_container.get_children():
		fx_container.remove_child(child)
		child.free()

	var bong_player: AudioStreamPlayer = scene.get_node_or_null("%BongPlayer") as AudioStreamPlayer
	if bong_player != null:
		bong_player.stop()

	remove_child(scene)
	scene.free()


func _remove_user_save() -> void:
	if FileAccess.file_exists(USER_SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(USER_SAVE_PATH))
