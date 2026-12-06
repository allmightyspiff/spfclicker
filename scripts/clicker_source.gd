class_name ClickerSource
extends TextureButton

const UpgradeSource = preload("res://scripts/upgrade_source.gd")

signal clicked(amount: int)

@export var bong_player_node: AudioStreamPlayer
@export var fx_container_node: Control

var upgrades: Array = []
var click_power: int = 1

var _button_tween: Tween
var _base_rotation_speed: float = 0.75
var _extra_spin: float = 0.0

func _ready() -> void:
	# Texture setup
	if texture_normal == null:
		if ResourceLoader.exists("res://textures/black_hole.tres"):
			texture_normal = load("res://textures/black_hole.tres")
		elif FileAccess.file_exists("res://textures/black_hole.png"):
			var img = Image.load_from_file("res://textures/black_hole.png")
			if img:
				texture_normal = ImageTexture.create_from_image(img)
				
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ignore_texture_size = true
	stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_NONE
	
	# Set center pivot for rotation and scaling
	if custom_minimum_size != Vector2.ZERO:
		pivot_offset = custom_minimum_size / 2.0
	else:
		pivot_offset = size / 2.0
		
	# Find node references if not explicitly assigned
	if bong_player_node == null and has_node("%BongPlayer"):
		bong_player_node = get_node("%BongPlayer")
	if fx_container_node == null and has_node("%FXContainer"):
		fx_container_node = get_node("%FXContainer")
		
	pressed.connect(_on_pressed)

func _process(delta: float) -> void:
	# Continuous rotation of the clicker object
	rotation += (_base_rotation_speed + _extra_spin) * delta
	_extra_spin = lerpf(_extra_spin, 0.0, delta * 3.5)

func _on_pressed() -> void:
	click()

func click() -> void:
	GameManager.add_click(click_power)
	_extra_spin += 3.0
	play_click_sound()
	animate_bounce()
	spawn_floating_text("+%d" % click_power)
	clicked.emit(click_power)

func play_click_sound() -> void:
	if bong_player_node:
		bong_player_node.pitch_scale = randf_range(0.96, 1.04)
		bong_player_node.play()

func animate_bounce() -> void:
	if _button_tween and _button_tween.is_valid():
		_button_tween.kill()
		
	pivot_offset = (custom_minimum_size if custom_minimum_size != Vector2.ZERO else size) / 2.0
	scale = Vector2(0.88, 0.88)
	
	_button_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_button_tween.tween_property(self, "scale", Vector2(1.0, 1.0), 0.22)

func spawn_floating_text(text: String = "+1") -> void:
	var container = fx_container_node
	if container == null:
		return
		
	var label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 28)
	label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.3, 1.0))
	label.add_theme_color_override("font_outline_color", Color(0.2, 0.05, 0.05, 0.9))
	label.add_theme_constant_override("outline_size", 6)
	
	var mouse_pos = container.get_local_mouse_position()
	var random_offset = Vector2(randf_range(-25, 25), randf_range(-10, 10))
	label.position = mouse_pos + random_offset - Vector2(15, 20)
	
	container.add_child(label)
	
	var tween = create_tween().set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y - 70.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(label.queue_free)

# ---------------------------------------------------------
# Upgrades Management
# ---------------------------------------------------------

func add_upgrade(upgrade: RefCounted) -> void:
	if not upgrades.has(upgrade):
		upgrades.append(upgrade)

func get_upgrade(id: String) -> RefCounted:
	for u in upgrades:
		if u.id == id:
			return u
	return null

func get_total_cps() -> int:
	var total = 0
	for u in upgrades:
		total += u.get_total_cps()
	return total

func reset_upgrades() -> void:
	for u in upgrades:
		u.reset()
