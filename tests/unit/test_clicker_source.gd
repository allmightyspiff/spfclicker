extends SpfTestCase
## Unit tests for ClickerSource black hole click behavior, HD filtering, and pooled floating FX.

const ClickerSourceScript = preload("res://scripts/clicker_source.gd")
const TechNode = preload("res://scripts/tech/tech_node.gd")

var _fx_container: Control
var _clicker: ClickerSource


func before_each() -> void:
	GameManager.reset_game()
	_fx_container = Control.new()
	_fx_container.size = Vector2(1080.0, 1920.0)
	add_child(_fx_container)

	_clicker = ClickerSourceScript.new()
	_clicker.custom_minimum_size = Vector2(200.0, 200.0)
	_clicker.fx_container_node = _fx_container
	add_child(_clicker)


func after_each() -> void:
	for child: Node in _fx_container.get_children():
		_fx_container.remove_child(child)
		child.free()
	if is_instance_valid(_clicker):
		remove_child(_clicker)
		_clicker.free()
		_clicker = null
	if is_instance_valid(_fx_container):
		remove_child(_fx_container)
		_fx_container.free()
		_fx_container = null
	GameManager.reset_game()


## Verifies click() grants Matter via GameManager, emits clicked(result), boosts spin, and uses pooled Labels.
func test_click_increments_matter_emits_signal_and_spawns_pooled_fx() -> void:
	var cp_node: TechNode = GameManager.get_tech_node("click_power")
	assert_not_null(cp_node)
	cp_node.level = 200 # +200% => Click Power = 3.0

	var emitted_results: Array[Dictionary] = []
	_clicker.clicked.connect(func(result: Dictionary) -> void:
		emitted_results.append(result)
	)

	var spin_before: float = _clicker._extra_spin
	_clicker.click()

	assert_approx(GameManager.get_resource("matter"), 3.0, 0.001, "Matter increases by Click Power")
	assert_eq(emitted_results.size(), 1)
	assert_approx(float(emitted_results[0]["matter"]), 3.0, 0.001)
	assert_gt(_clicker._extra_spin, spin_before, "_extra_spin increases on click")
	assert_eq(_clicker.texture_filter, CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, "uses HD mipmap filter")

	# Verify pooled FX labels in _fx_container
	assert_eq(_fx_container.get_child_count(), ClickerSourceScript.FX_POOL_SIZE)
	var visible_labels: Array[RichTextLabel] = []
	for child: Node in _fx_container.get_children():
		if child is RichTextLabel and (child as RichTextLabel).visible:
			visible_labels.append(child as RichTextLabel)
	assert_gte(float(visible_labels.size()), 1.0, "at least one pooled FX label visible")
	assert_true(visible_labels[0].text.contains("+3"), "floating text shows Matter gain amount")
	assert_true(visible_labels[0].text.contains("matter_crate.png"), "floating text shows Matter crate icon")
	assert_false(visible_labels[0].text.contains("+3 M"), "floating text must not abbreviate Matter as M")
	assert_false(_clicker.has_method("play_click_sound"), "black hole should not have click sound method")
