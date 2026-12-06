class_name Enemy
extends Control
## Base class for clickable enemy ships that fly toward the black hole, steal clicks, and escape.

signal damaged(enemy: Enemy, remaining_hp: int, max_hp: int)
signal steal_attempted(enemy: Enemy, requested_amount: int)
signal destroyed(enemy: Enemy, bounty: int, returned_clicks: int, center_pos: Vector2)
signal escaped(enemy: Enemy, stolen_clicks: int)

enum State {
	APPROACHING,
	STEALING,
	ESCAPING,
	DESTROYED,
}

enum SpawnEdge {
	TOP,
	BOTTOM,
}

const EnemyData = preload("res://scripts/enemies/enemy_data.gd")
const EnemyPath = preload("res://scripts/enemies/enemy_path.gd")
const CEL_SHADER_PATH: String = "res://shaders/enemy_cel.gdshader"

static var _shared_shader: Shader = null

var enemy_data: EnemyData = EnemyData.new()
var state: State = State.APPROACHING
var spawn_edge: SpawnEdge = SpawnEdge.TOP
var current_hp: int = 1
var stolen_clicks: int = 0
var path_progress: float = 0.0
var inbound_path: EnemyPath = EnemyPath.new()
var outbound_path: EnemyPath = EnemyPath.new()
var black_hole_center: Vector2 = Vector2.ZERO

var _elapsed: float = 0.0
var _steal_timer: float = 0.0
var _hit_flash: float = 0.0
var _sprite: TextureRect
var _shader_mat: ShaderMaterial
var _hp_bg: ColorRect
var _hp_fill: ColorRect
var _cargo_label: Label
var _bounce_tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_NONE

	var target_side: float = maxf(96.0, enemy_data.sprite_size)
	size = Vector2(target_side, target_side)
	custom_minimum_size = size
	pivot_offset = size * 0.5

	_build_visuals()
	_sync_hp_bar()
	_sync_cargo_label()


func _process(delta: float) -> void:
	if state == State.DESTROYED:
		return

	_elapsed += delta
	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta * 8.0)
		if _shader_mat != null:
			_shader_mat.set_shader_parameter("hit_flash", _hit_flash)

	match state:
		State.APPROACHING:
			var prev_center: Vector2 = get_center_position()
			var speed_px: float = inbound_path.get_effective_speed(_elapsed)
			path_progress = minf(1.0, path_progress + (speed_px * delta) / maxf(1.0, inbound_path.total_length))
			var next_center: Vector2 = inbound_path.sample_position(path_progress, _elapsed)
			set_center_position(next_center)
			var vel: Vector2 = next_center - prev_center
			if vel.length_squared() <= 0.0001:
				vel = inbound_path.sample_tangent(path_progress)
			_update_visual_orientation(vel, delta)
			if path_progress >= 1.0:
				state = State.STEALING
				_steal_timer = 0.0
				steal_attempted.emit(self, enemy_data.steal_amount)
				queue_redraw()
		State.STEALING:
			_steal_timer += delta
			_update_visual_orientation(black_hole_center - get_center_position(), delta)
			queue_redraw()
			if _steal_timer >= enemy_data.steal_duration:
				state = State.ESCAPING
				path_progress = 0.0
				queue_redraw()
		State.ESCAPING:
			var prev_center_out: Vector2 = get_center_position()
			var speed_out: float = outbound_path.get_effective_speed(_elapsed)
			path_progress = minf(1.0, path_progress + (speed_out * delta) / maxf(1.0, outbound_path.total_length))
			var next_center_out: Vector2 = outbound_path.sample_position(path_progress, _elapsed)
			set_center_position(next_center_out)
			var vel_out: Vector2 = next_center_out - prev_center_out
			if vel_out.length_squared() <= 0.0001:
				vel_out = outbound_path.sample_tangent(path_progress)
			_update_visual_orientation(vel_out, delta)
			if path_progress >= 1.0:
				escaped.emit(self, stolen_clicks)
				queue_free()


func _draw() -> void:
	if state != State.STEALING:
		return
	var local_center: Vector2 = size * 0.5
	var local_bh: Vector2 = black_hole_center - position
	var pulse: float = 0.55 + 0.45 * sin(_elapsed * 18.0)
	var beam_col: Color = enemy_data.accent_color
	beam_col.a = 0.75 * pulse
	draw_line(local_center, local_bh, Color(0.05, 0.08, 0.14, 0.7 * pulse), 7.0, true)
	draw_line(local_center, local_bh, beam_col, 3.5, true)
	draw_circle(local_bh, 8.0 + 4.0 * pulse, Color(0.98, 0.75, 0.14, 0.7 * pulse))


func _gui_input(event: InputEvent) -> void:
	if state == State.DESTROYED:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			apply_click_damage(1)
			accept_event()
	elif event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		if touch.pressed:
			apply_click_damage(1)
			accept_event()


## Configures stats, spawn edge, inbound/outbound routes, and initial placement.
func configure(
	data: EnemyData,
	p_spawn_edge: SpawnEdge,
	spawn_pos: Vector2,
	target_pos: Vector2,
	exit_pos: Vector2,
	p_black_hole_center: Vector2
) -> void:
	enemy_data = data if data != null else EnemyData.new()
	spawn_edge = p_spawn_edge
	state = State.APPROACHING
	current_hp = maxi(1, enemy_data.max_hp)
	stolen_clicks = 0
	path_progress = 0.0
	_elapsed = 0.0
	_steal_timer = 0.0
	black_hole_center = p_black_hole_center

	var target_side: float = maxf(96.0, enemy_data.sprite_size)
	size = Vector2(target_side, target_side)
	custom_minimum_size = size
	pivot_offset = size * 0.5

	inbound_path.configure(
		enemy_data.path_type,
		spawn_pos,
		target_pos,
		enemy_data.curve_offset,
		enemy_data.evasion_type,
		enemy_data.evasion_amplitude,
		enemy_data.evasion_frequency,
		enemy_data.speed_variance,
		enemy_data.speed
	)
	outbound_path.configure(
		enemy_data.path_type,
		target_pos,
		exit_pos,
		-enemy_data.curve_offset,
		enemy_data.evasion_type,
		enemy_data.evasion_amplitude,
		enemy_data.evasion_frequency,
		enemy_data.speed_variance,
		enemy_data.speed
	)

	set_center_position(spawn_pos)
	if is_inside_tree():
		_apply_data_to_visuals()
		_sync_hp_bar()
		_sync_cargo_label()


## Returns the center position of this enemy in parent Control coordinates.
func get_center_position() -> Vector2:
	return position + size * 0.5


## Sets this enemy's center position in parent Control coordinates.
func set_center_position(center: Vector2) -> void:
	position = center - size * 0.5


## Records the actual number of clicks stolen from the player and updates visual indicators.
func confirm_stolen_clicks(actual_stolen: int) -> void:
	stolen_clicks = maxi(0, actual_stolen)
	_sync_cargo_label()
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("stolen_glow", 1.0 if stolen_clicks > 0 else 0.0)


## Applies click damage and triggers destruction if HP reaches zero. Returns true if destroyed.
func apply_click_damage(damage: int = 1) -> bool:
	if state == State.DESTROYED:
		return false

	var applied: int = maxi(1, damage)
	current_hp = maxi(0, current_hp - applied)
	_sync_hp_bar()
	_on_damaged(applied)
	damaged.emit(self, current_hp, enemy_data.max_hp)

	if current_hp <= 0:
		state = State.DESTROYED
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var center_pos: Vector2 = get_center_position()
		destroyed.emit(self, enemy_data.bounty, stolen_clicks, center_pos)
		queue_free()
		return true

	return false


func _build_visuals() -> void:
	if _sprite == null:
		_sprite = TextureRect.new()
		_sprite.set_anchors_preset(Control.PRESET_FULL_RECT)
		_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		add_child(_sprite)

	if _hp_bg == null:
		_hp_bg = ColorRect.new()
		_hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hp_bg.color = Color(0.06, 0.09, 0.16, 0.85)
		add_child(_hp_bg)

	if _hp_fill == null:
		_hp_fill = ColorRect.new()
		_hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hp_fill.color = Color(0.13, 0.83, 0.93, 1.0)
		_hp_bg.add_child(_hp_fill)

	if _cargo_label == null:
		_cargo_label = Label.new()
		_cargo_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cargo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_cargo_label.add_theme_font_size_override("font_size", 15)
		_cargo_label.add_theme_color_override("font_color", Color(0.98, 0.75, 0.14, 1.0))
		_cargo_label.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.12, 0.95))
		_cargo_label.add_theme_constant_override("outline_size", 4)
		add_child(_cargo_label)

	_apply_data_to_visuals()


func _apply_data_to_visuals() -> void:
	if _sprite == null:
		return

	_sprite.pivot_offset = size * 0.5
	if not enemy_data.texture_path.is_empty() and ResourceLoader.exists(enemy_data.texture_path):
		_sprite.texture = load(enemy_data.texture_path) as Texture2D

	if _shared_shader == null and ResourceLoader.exists(CEL_SHADER_PATH):
		_shared_shader = load(CEL_SHADER_PATH) as Shader

	if _shared_shader != null:
		if _shader_mat == null:
			_shader_mat = ShaderMaterial.new()
			_shader_mat.shader = _shared_shader
		_shader_mat.set_shader_parameter("rim_color", enemy_data.accent_color)
		_shader_mat.set_shader_parameter("hit_flash", _hit_flash)
		_shader_mat.set_shader_parameter("stolen_glow", 1.0 if stolen_clicks > 0 else 0.0)
		_sprite.material = _shader_mat

	var bar_w: float = clampf(size.x * 0.62, 52.0, 88.0)
	_hp_bg.size = Vector2(bar_w, 7.0)
	_hp_bg.position = Vector2((size.x - bar_w) * 0.5, -12.0)
	_hp_fill.color = enemy_data.accent_color

	_cargo_label.size = Vector2(size.x, 22.0)
	_cargo_label.position = Vector2(0.0, size.y + 2.0)


func _sync_hp_bar() -> void:
	if _hp_bg == null or _hp_fill == null:
		return
	_hp_bg.visible = enemy_data.max_hp > 1
	var ratio: float = clampf(float(current_hp) / float(maxi(1, enemy_data.max_hp)), 0.0, 1.0)
	_hp_fill.position = Vector2(1.0, 1.0)
	_hp_fill.size = Vector2(maxf(0.0, (_hp_bg.size.x - 2.0) * ratio), maxf(1.0, _hp_bg.size.y - 2.0))


func _sync_cargo_label() -> void:
	if _cargo_label == null:
		return
	_cargo_label.visible = stolen_clicks > 0
	if stolen_clicks > 0:
		_cargo_label.text = "-%d" % stolen_clicks


func _update_visual_orientation(velocity: Vector2, delta: float) -> void:
	if _sprite == null or velocity.length_squared() <= 0.0001:
		return
	var target_angle: float = velocity.angle() + PI * 0.5
	_sprite.rotation = lerp_angle(_sprite.rotation, target_angle, clampf(delta * 10.0, 0.0, 1.0))


func _on_damaged(_damage: int) -> void:
	_hit_flash = 1.0
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("hit_flash", _hit_flash)

	if _sprite == null:
		return
	if _bounce_tween != null and _bounce_tween.is_valid():
		_bounce_tween.kill()
	_sprite.pivot_offset = _sprite.size * 0.5
	_sprite.scale = Vector2(0.84, 0.84)
	_bounce_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_bounce_tween.tween_property(_sprite, "scale", Vector2.ONE, 0.16)
