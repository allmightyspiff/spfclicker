class_name AutoMinerUnit
extends InfraUnit
## Tiny orbital ship that orbits the black hole and generates 1 click/second.

signal mining_click_triggered(unit: AutoMinerUnit, center_pos: Vector2)

var _orbit_angle: float = 0.0
var _action_timer: float = 0.0
var _laser_flash: float = 0.0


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


func _process(delta: float) -> void:
	super._process(delta)
	if is_destroyed:
		return

	var speed: float = infra_data.orbit_speed if infra_data.orbit_speed != 0.0 else 0.9
	_orbit_angle += speed * delta
	_update_orbit_position()

	if _laser_flash > 0.0:
		_laser_flash = maxf(0.0, _laser_flash - delta * 4.0)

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


func _draw() -> void:
	var center: Vector2 = size * 0.5
	var dir_to_bh: Vector2 = (black_hole_center - get_center_position()).normalized()
	if dir_to_bh.length_squared() <= 0.001:
		dir_to_bh = Vector2.UP

	# Mining beam pulse toward the black hole
	if _laser_flash > 0.0:
		var local_bh: Vector2 = black_hole_center - position
		var beam_col: Color = Color(0.13, 0.83, 0.93, _laser_flash * 0.75)
		draw_line(center, local_bh, beam_col, 2.5, true)

	var forward: Vector2 = Vector2(-sin(_orbit_angle), cos(_orbit_angle))
	var right: Vector2 = Vector2(forward.y, -forward.x)

	# Cel-shaded miniature mining drone hull
	var nose: Vector2 = center + forward * 15.0
	var left_wing: Vector2 = center - forward * 10.0 - right * 11.0
	var rear: Vector2 = center - forward * 6.0
	var right_wing: Vector2 = center - forward * 10.0 + right * 11.0
	var pts: PackedVector2Array = PackedVector2Array([nose, left_wing, rear, right_wing])

	var outline_pts: PackedVector2Array = PackedVector2Array([
		center + forward * 18.0,
		center - forward * 12.5 - right * 13.5,
		center - forward * 8.0,
		center - forward * 12.5 + right * 13.5,
	])
	draw_colored_polygon(outline_pts, Color(0.05, 0.07, 0.12, 0.95))
	draw_colored_polygon(pts, _get_flash_tint(infra_data.accent_color))

	# Thruster glow and cockpit highlight
	draw_circle(center - forward * 10.0, 3.5, Color(0.98, 0.75, 0.14, 0.9))
	draw_circle(center + forward * 4.0, 3.2, Color(0.88, 0.97, 1.0, 0.95))
