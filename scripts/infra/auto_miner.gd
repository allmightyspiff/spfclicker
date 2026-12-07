class_name AutoMinerUnit
extends InfraUnit
## Cel-shaded orbital mining ship that orbits the black hole center and generates 1 click/second.

signal mining_click_triggered(unit: AutoMinerUnit, center_pos: Vector2)

const CEL_SHADER_PATH: String = "res://shaders/enemy_cel.gdshader"

static var _shared_shader: Shader = null

var _orbit_angle: float = 0.0
var _action_timer: float = 0.0
var _laser_flash: float = 0.0
var _sprite: TextureRect
var _shader_mat: ShaderMaterial


func _ready() -> void:
	super._ready()
	_build_ship_visuals()


func configure(
	data: InfraData,
	p_slot_index: int,
	p_bh_center: Vector2,
	p_playfield_size: Vector2
) -> void:
	super.configure(data, p_slot_index, p_bh_center, p_playfield_size)
	_orbit_angle = float(p_slot_index) * 2.39996
	_action_timer = 0.0
	_update_orbit_position()
	if is_inside_tree():
		_apply_ship_visuals()


func update_anchor(p_bh_center: Vector2, p_playfield_size: Vector2) -> void:
	super.update_anchor(p_bh_center, p_playfield_size)
	_update_orbit_position()


func _process(delta: float) -> void:
	super._process(delta)
	if is_destroyed:
		return

	var speed: float = infra_data.orbit_speed if infra_data.orbit_speed != 0.0 else 0.9
	_orbit_angle += speed * delta
	_update_orbit_position()
	_update_ship_orientation()

	if _laser_flash > 0.0:
		_laser_flash = maxf(0.0, _laser_flash - delta * 4.0)

	if _shader_mat != null:
		_shader_mat.set_shader_parameter("hit_flash", maxf(_hit_flash, _heal_flash * 0.65))

	var interval: float = maxf(0.1, infra_data.action_interval)
	_action_timer += delta
	while _action_timer >= interval:
		_action_timer -= interval
		_laser_flash = 1.0
		mining_click_triggered.emit(self, get_center_position())

	queue_redraw()


func _update_orbit_position() -> void:
	var ring_offset: float = float(slot_index % 3) * 22.0
	var radius: float = infra_data.orbit_radius + ring_offset
	var center: Vector2 = black_hole_center + Vector2.from_angle(_orbit_angle) * radius
	set_center_position(center)


func _update_ship_orientation() -> void:
	if _sprite == null:
		return
	var forward: Vector2 = Vector2(-sin(_orbit_angle), cos(_orbit_angle))
	_sprite.rotation = forward.angle() + PI * 0.5


func _build_ship_visuals() -> void:
	if _sprite == null:
		_sprite = TextureRect.new()
		_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		add_child(_sprite)
		# Keep HP bar rendered above ship sprite
		if _hp_bg != null:
			move_child(_hp_bg, get_child_count() - 1)
	_apply_ship_visuals()


func _apply_ship_visuals() -> void:
	if _sprite == null:
		return
	var ship_side: float = clampf(infra_data.sprite_size, 36.0, size.x)
	_sprite.size = Vector2(ship_side, ship_side)
	_sprite.position = (size - _sprite.size) * 0.5
	_sprite.pivot_offset = _sprite.size * 0.5

	var tex_path: String = infra_data.texture_path
	if not tex_path.is_empty() and ResourceLoader.exists(tex_path):
		_sprite.texture = load(tex_path) as Texture2D
		_sprite.visible = true
	elif not tex_path.is_empty() and FileAccess.file_exists(tex_path):
		var img: Image = Image.load_from_file(tex_path)
		if img:
			_sprite.texture = ImageTexture.create_from_image(img)
			_sprite.visible = true
	else:
		_sprite.texture = null
		_sprite.visible = false

	if _shared_shader == null and ResourceLoader.exists(CEL_SHADER_PATH):
		_shared_shader = load(CEL_SHADER_PATH) as Shader
	if _shared_shader != null and _sprite.visible:
		if _shader_mat == null:
			_shader_mat = ShaderMaterial.new()
			_shader_mat.shader = _shared_shader
		_shader_mat.set_shader_parameter("rim_color", infra_data.accent_color)
		_shader_mat.set_shader_parameter("rim_strength", 0.32)
		_shader_mat.set_shader_parameter("hit_flash", 0.0)
		_shader_mat.set_shader_parameter("stolen_glow", 0.0)
		_sprite.material = _shader_mat

	_update_ship_orientation()


func _draw() -> void:
	var center: Vector2 = size * 0.5

	# Mining beam pulse toward the black hole center
	if _laser_flash > 0.0:
		var local_bh: Vector2 = black_hole_center - position
		var beam_col: Color = Color(0.13, 0.83, 0.93, _laser_flash * 0.78)
		draw_line(center, local_bh, Color(0.05, 0.12, 0.22, _laser_flash * 0.55), 5.0, true)
		draw_line(center, local_bh, beam_col, 2.5, true)
		draw_circle(local_bh, 4.5 * _laser_flash, Color(0.55, 0.95, 1.0, _laser_flash * 0.8))

	# Fallback procedural multi-part mining ship if sprite texture is absent
	if _sprite == null or not _sprite.visible or _sprite.texture == null:
		var forward: Vector2 = Vector2(-sin(_orbit_angle), cos(_orbit_angle))
		var right: Vector2 = Vector2(-forward.y, forward.x)
		var outline_pts: PackedVector2Array = PackedVector2Array([
			center + forward * 18.0,
			center + forward * 6.0 + right * 14.0,
			center - forward * 14.0 + right * 14.0,
			center - forward * 16.0,
			center - forward * 14.0 - right * 14.0,
			center + forward * 6.0 - right * 14.0,
		])
		var hull_pts: PackedVector2Array = PackedVector2Array([
			center + forward * 15.0,
			center + forward * 5.0 + right * 11.0,
			center - forward * 11.0 + right * 11.0,
			center - forward * 13.0,
			center - forward * 11.0 - right * 11.0,
			center + forward * 5.0 - right * 11.0,
		])
		draw_colored_polygon(outline_pts, Color(0.05, 0.07, 0.12, 0.95))
		draw_colored_polygon(hull_pts, _get_flash_tint(Color(0.75, 0.82, 0.90, 1.0)))
		draw_circle(center + forward * 2.0, 4.0, _get_flash_tint(infra_data.accent_color))
		draw_circle(center - forward * 12.0 - right * 5.0, 3.0, Color(0.98, 0.75, 0.14, 0.9))
		draw_circle(center - forward * 12.0 + right * 5.0, 3.0, Color(0.98, 0.75, 0.14, 0.9))
