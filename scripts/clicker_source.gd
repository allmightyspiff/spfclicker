class_name ClickerSource
extends TextureButton
## Primary black hole click target with HD mipmap filtering, relativistic sway, bounce juice, and pooled floating FX.

signal clicked(result: Dictionary)

const NumberFormatter = preload("res://scripts/number_formatter.gd")
const FX_POOL_SIZE: int = 24
const BASE_TILT_RAD: float = -0.10

@export var fx_container_node: Control

var _button_tween: Tween
var _elapsed: float = 0.0
var _extra_spin: float = 0.0
var _fx_pool: Array[RichTextLabel] = []
var _fx_tweens: Dictionary = {}


func _ready() -> void:
	if texture_normal == null:
		if ResourceLoader.exists("res://textures/black_hole.png"):
			texture_normal = load("res://textures/black_hole.png") as Texture2D
		elif FileAccess.file_exists("res://textures/black_hole.png"):
			var img: Image = Image.load_from_file("res://textures/black_hole.png")
			if img:
				texture_normal = ImageTexture.create_from_image(img)

	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ignore_texture_size = true
	stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_NONE

	if custom_minimum_size != Vector2.ZERO:
		pivot_offset = custom_minimum_size / 2.0
	else:
		pivot_offset = size / 2.0

	if fx_container_node == null and has_node("%FXContainer"):
		fx_container_node = get_node("%FXContainer")

	rotation = BASE_TILT_RAD
	button_down.connect(_on_button_down)


func _process(delta: float) -> void:
	_elapsed += delta
	_extra_spin = lerpf(_extra_spin, 0.0, clampf(delta * 4.5, 0.0, 1.0))
	var harmonic_sway: float = sin(_elapsed * 1.4) * 0.04
	var click_impulse_tilt: float = sin(_elapsed * 14.0) * minf(0.14, _extra_spin * 0.025)
	rotation = BASE_TILT_RAD + harmonic_sway + click_impulse_tilt


func _on_button_down() -> void:
	click()


## Executes a manual black hole click via GameManager and spawns tactile visual feedback.
func click() -> Dictionary:
	var result: Dictionary = GameManager.perform_click(true)
	_extra_spin += 3.0
	animate_bounce()
	_spawn_click_feedback(result)
	clicked.emit(result)
	return result


## Plays a punchy squash-and-bounce tween on the black hole sprite.
func animate_bounce() -> void:
	if _button_tween and _button_tween.is_valid():
		_button_tween.kill()

	pivot_offset = (custom_minimum_size if custom_minimum_size != Vector2.ZERO else size) / 2.0
	scale = Vector2(0.88, 0.88)

	_button_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_button_tween.tween_property(self, "scale", Vector2(1.0, 1.0), 0.22)


## Spawns a pooled floating BBCode text label at the pointer or black hole center.
func spawn_floating_text(
	text: String = "",
	text_color: Color = Color(0.13, 0.83, 0.93, 1.0),
	font_size: int = 24,
	offset: Vector2 = Vector2.ZERO
) -> void:
	var container: Control = fx_container_node
	if container == null:
		return

	_ensure_fx_pool(container)
	var label: RichTextLabel = _acquire_fx_label(container)
	if label == null:
		return

	label.text = text if not text.is_empty() else "+1 %s" % NumberFormatter.format_matter_icon(20)
	label.add_theme_font_size_override("normal_font_size", font_size)
	label.add_theme_color_override("default_color", text_color)
	label.modulate = Color(1.0, 1.0, 1.0, 1.0)

	var base_pos: Vector2 = _resolve_fx_anchor(container)
	var random_offset: Vector2 = Vector2(randf_range(-24.0, 24.0), randf_range(-10.0, 10.0))
	label.position = base_pos + random_offset + offset - Vector2(28.0, 20.0)
	label.visible = true

	var old_tween: Tween = _fx_tweens.get(label, null) as Tween
	if old_tween != null and old_tween.is_valid():
		old_tween.kill()

	var tween: Tween = create_tween().set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y - 68.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(func() -> void:
		if is_instance_valid(label):
			label.visible = false
	)
	_fx_tweens[label] = tween


func _spawn_click_feedback(result: Dictionary) -> void:
	var matter_gain: float = float(result.get("matter", 1.0))
	var crit_count: int = int(result.get("crit_count", 0))
	var drops: Dictionary = result.get("drops", {}) as Dictionary

	var main_text: String = "+%s %s" % [NumberFormatter.format(matter_gain), NumberFormatter.format_matter_icon(20)]
	var main_color: Color = Color(0.13, 0.83, 0.93, 1.0)
	var main_size: int = 24

	if crit_count == 1:
		main_text = "CRIT! +%s %s" % [NumberFormatter.format(matter_gain), NumberFormatter.format_matter_icon(22)]
		main_color = Color(0.98, 0.75, 0.14, 1.0)
		main_size = 28
	elif crit_count > 1:
		main_text = "CRIT x%d! +%s %s" % [crit_count, NumberFormatter.format(matter_gain), NumberFormatter.format_matter_icon(24)]
		main_color = Color(0.96, 0.25, 0.62, 1.0)
		main_size = 30

	spawn_floating_text(main_text, main_color, main_size, Vector2.ZERO)

	var extra_y: float = -30.0
	for res_id: Variant in drops.keys():
		var id_str: String = str(res_id)
		if id_str == "matter":
			continue
		var amt: float = float(drops[res_id])
		if amt <= 0.0:
			continue
		var def: Variant = GameManager.get_resource_definition(id_str)
		var short_lbl: String = str(def.short_label) if def != null else id_str.to_upper()
		var col: Color = def.color if def != null else Color(0.91, 0.47, 0.98, 1.0)
		spawn_floating_text("+%s %s!" % [NumberFormatter.format(amt), short_lbl], col, 22, Vector2(0.0, extra_y))
		extra_y -= 26.0


func _resolve_fx_anchor(container: Control) -> Vector2:
	var mouse_pos: Vector2 = container.get_local_mouse_position()
	var rect: Rect2 = container.get_rect()
	if rect.size != Vector2.ZERO and Rect2(Vector2.ZERO, rect.size).has_point(mouse_pos):
		return mouse_pos
	var world_center: Vector2 = get_global_transform() * (size * 0.5)
	return container.get_global_transform().affine_inverse() * world_center


func _ensure_fx_pool(container: Control) -> void:
	var valid_pool: Array[RichTextLabel] = []
	for lbl: RichTextLabel in _fx_pool:
		if is_instance_valid(lbl) and lbl.get_parent() == container:
			valid_pool.append(lbl)
	_fx_pool = valid_pool

	while _fx_pool.size() < FX_POOL_SIZE:
		var label: RichTextLabel = RichTextLabel.new()
		label.bbcode_enabled = true
		label.fit_content = true
		label.scroll_active = false
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.visible = false
		label.add_theme_font_size_override("normal_font_size", 24)
		label.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.12, 0.95))
		label.add_theme_constant_override("outline_size", 5)
		container.add_child(label)
		_fx_pool.append(label)


func _acquire_fx_label(container: Control) -> RichTextLabel:
	for lbl: RichTextLabel in _fx_pool:
		if not lbl.visible:
			return lbl
	if not _fx_pool.is_empty():
		return _fx_pool[0]
	var fallback: RichTextLabel = RichTextLabel.new()
	fallback.bbcode_enabled = true
	fallback.fit_content = true
	fallback.scroll_active = false
	fallback.autowrap_mode = TextServer.AUTOWRAP_OFF
	fallback.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.add_child(fallback)
	_fx_pool.append(fallback)
	return fallback
