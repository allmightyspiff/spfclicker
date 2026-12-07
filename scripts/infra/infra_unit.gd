class_name InfraUnit
extends Control
## Base class for friendly Infrastructure units with a clickable healable health pool.

signal healed(unit: InfraUnit, amount: int, cur_hp: int, max_hp: int)
signal damaged(unit: InfraUnit, amount: int, cur_hp: int, max_hp: int)
signal destroyed(unit: InfraUnit, center_pos: Vector2)

const InfraData = preload("res://scripts/infra/infra_data.gd")

var infra_data: InfraData = InfraData.new()
var current_hp: int = 50
var max_hp: int = 50
var black_hole_center: Vector2 = Vector2.ZERO
var playfield_size: Vector2 = Vector2(1080.0, 1920.0)
var slot_index: int = 0
var is_destroyed: bool = false

var _elapsed: float = 0.0
var _hit_flash: float = 0.0
var _heal_flash: float = 0.0
var _bounce_tween: Tween
var _hp_bg: ColorRect
var _hp_fill: ColorRect


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_NONE

	size = Vector2(96.0, 96.0)
	custom_minimum_size = size
	pivot_offset = size * 0.5

	_build_hp_bar()
	_sync_hp_bar()


func _process(delta: float) -> void:
	if is_destroyed:
		return
	_elapsed += delta
	var need_redraw: bool = false
	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta * 6.0)
		need_redraw = true
	if _heal_flash > 0.0:
		_heal_flash = maxf(0.0, _heal_flash - delta * 5.0)
		need_redraw = true
	if need_redraw:
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if is_destroyed:
		return
	var clicked_input: bool = false
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			clicked_input = true
	elif event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		if touch.pressed:
			clicked_input = true

	if clicked_input:
		if current_hp < max_hp:
			heal(infra_data.heal_per_click)
		else:
			_play_bounce(1.08)
		accept_event()


## Configures unit data, placement parameters, and initial full HP.
func configure(
	data: InfraData,
	p_slot_index: int,
	p_bh_center: Vector2,
	p_playfield_size: Vector2
) -> void:
	infra_data = data if data != null else InfraData.new()
	slot_index = maxi(0, p_slot_index)
	black_hole_center = p_bh_center
	playfield_size = p_playfield_size
	max_hp = maxi(1, infra_data.max_hp)
	current_hp = max_hp
	is_destroyed = false
	size = Vector2(96.0, 96.0)
	custom_minimum_size = size
	pivot_offset = size * 0.5
	_sync_hp_bar()


## Returns the center position in parent Control coordinates.
func get_center_position() -> Vector2:
	return position + size * 0.5


## Sets the center position in parent Control coordinates.
func set_center_position(center: Vector2) -> void:
	position = center - size * 0.5


## Updates live black hole anchor and playfield bounds when layout or viewport changes.
func update_anchor(p_bh_center: Vector2, p_playfield_size: Vector2) -> void:
	black_hole_center = p_bh_center
	playfield_size = p_playfield_size


## Restores up to `amount` HP. Returns the actual HP healed.
func heal(amount: int) -> int:
	if is_destroyed or amount <= 0:
		return 0
	var prev_hp: int = current_hp
	current_hp = mini(max_hp, current_hp + amount)
	var actual: int = current_hp - prev_hp
	_heal_flash = 1.0
	_sync_hp_bar()
	_play_bounce(1.12)
	queue_redraw()
	if actual > 0:
		healed.emit(self, actual, current_hp, max_hp)
	return actual


## Applies damage from an enemy attack. Returns true if destroyed.
func take_damage(amount: int) -> bool:
	if is_destroyed or amount <= 0:
		return false
	current_hp = maxi(0, current_hp - amount)
	_hit_flash = 1.0
	_sync_hp_bar()
	_play_bounce(0.86)
	queue_redraw()
	damaged.emit(self, amount, current_hp, max_hp)

	if current_hp <= 0:
		is_destroyed = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		destroyed.emit(self, get_center_position())
		queue_free()
		return true
	return false


func _build_hp_bar() -> void:
	if _hp_bg == null:
		_hp_bg = ColorRect.new()
		_hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hp_bg.color = Color(0.06, 0.09, 0.16, 0.9)
		_hp_bg.size = Vector2(54.0, 6.0)
		_hp_bg.position = Vector2((size.x - 54.0) * 0.5, 4.0)
		add_child(_hp_bg)

	if _hp_fill == null:
		_hp_fill = ColorRect.new()
		_hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hp_fill.color = Color(0.13, 0.87, 0.50, 1.0)
		_hp_bg.add_child(_hp_fill)


func _sync_hp_bar() -> void:
	if _hp_bg == null or _hp_fill == null:
		return
	var ratio: float = clampf(float(current_hp) / float(maxi(1, max_hp)), 0.0, 1.0)
	_hp_bg.visible = current_hp < max_hp
	_hp_fill.position = Vector2(1.0, 1.0)
	_hp_fill.size = Vector2(maxf(0.0, (_hp_bg.size.x - 2.0) * ratio), maxf(1.0, _hp_bg.size.y - 2.0))
	if ratio > 0.5:
		_hp_fill.color = Color(0.13, 0.87, 0.50, 1.0)
	elif ratio > 0.25:
		_hp_fill.color = Color(0.98, 0.75, 0.14, 1.0)
	else:
		_hp_fill.color = Color(0.96, 0.25, 0.37, 1.0)


func _play_bounce(start_scale: float) -> void:
	if _bounce_tween != null and _bounce_tween.is_valid():
		_bounce_tween.kill()
	pivot_offset = size * 0.5
	scale = Vector2(start_scale, start_scale)
	_bounce_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_bounce_tween.tween_property(self, "scale", Vector2.ONE, 0.18)


func _get_flash_tint(base_color: Color) -> Color:
	var c: Color = base_color
	if _heal_flash > 0.0:
		c = c.lerp(Color(0.30, 1.0, 0.55, 1.0), _heal_flash * 0.7)
	if _hit_flash > 0.0:
		c = c.lerp(Color(1.0, 0.35, 0.35, 1.0), _hit_flash * 0.8)
	return c
