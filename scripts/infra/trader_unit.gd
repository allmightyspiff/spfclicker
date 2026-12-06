class_name TraderUnit
extends InfraUnit
## Boxy freighter that patrols from the black hole to the screen edge, sleeps 10s, and returns with Credits.

signal trade_completed(unit: TraderUnit, clicks_equivalent: float, center_pos: Vector2)

enum PatrolState {
	OUTBOUND,
	SLEEPING,
	RETURNING,
}

var patrol_state: PatrolState = PatrolState.OUTBOUND
var sleep_timer: float = 0.0
var home_anchor: Vector2 = Vector2.ZERO
var edge_waypoint: Vector2 = Vector2.ZERO

var _heading_angle: float = 0.0


func configure(
	data: InfraData,
	p_slot_index: int,
	p_bh_center: Vector2,
	p_playfield_size: Vector2
) -> void:
	super.configure(data, p_slot_index, p_bh_center, p_playfield_size)
	patrol_state = PatrolState.OUTBOUND
	sleep_timer = 0.0
	_pick_new_route(true)


func _process(delta: float) -> void:
	super._process(delta)
	if is_destroyed:
		return

	var speed: float = maxf(25.0, infra_data.patrol_speed)
	match patrol_state:
		PatrolState.OUTBOUND:
			var cur: Vector2 = get_center_position()
			var next_pos: Vector2 = cur.move_toward(edge_waypoint, speed * delta)
			var dir: Vector2 = edge_waypoint - cur
			if dir.length_squared() > 0.01:
				_heading_angle = dir.angle()
			set_center_position(next_pos)
			if next_pos.distance_squared_to(edge_waypoint) <= 4.0:
				patrol_state = PatrolState.SLEEPING
				sleep_timer = maxf(0.0, infra_data.sleep_duration)
		PatrolState.SLEEPING:
			sleep_timer = maxf(0.0, sleep_timer - delta)
			if sleep_timer <= 0.0:
				patrol_state = PatrolState.RETURNING
		PatrolState.RETURNING:
			var cur_ret: Vector2 = get_center_position()
			var next_ret: Vector2 = cur_ret.move_toward(home_anchor, speed * delta)
			var dir_ret: Vector2 = home_anchor - cur_ret
			if dir_ret.length_squared() > 0.01:
				_heading_angle = dir_ret.angle()
			set_center_position(next_ret)
			if next_ret.distance_squared_to(home_anchor) <= 4.0:
				trade_completed.emit(self, infra_data.credit_clicks_equivalent, get_center_position())
				patrol_state = PatrolState.OUTBOUND
				_pick_new_route(false)

	queue_redraw()


func _pick_new_route(place_at_home: bool) -> void:
	var lane_angle: float = float(slot_index) * 1.15 - 0.8
	var safe_radius: float = maxf(130.0, infra_data.orbit_radius)
	var dir: Vector2 = Vector2.from_angle(lane_angle)
	home_anchor = black_hole_center + dir * safe_radius

	var margin: float = 56.0
	var max_w: float = maxf(margin * 2.0, playfield_size.x)
	var max_h: float = maxf(margin * 2.0, playfield_size.y)
	# Project ray to screen edge margin
	var candidates: Array[Vector2] = [
		Vector2(margin, clampf(black_hole_center.y + dir.y * 280.0, margin, max_h - margin)),
		Vector2(max_w - margin, clampf(black_hole_center.y + dir.y * 280.0, margin, max_h - margin)),
		Vector2(clampf(black_hole_center.x + dir.x * 260.0, margin, max_w - margin), margin + 40.0),
		Vector2(clampf(black_hole_center.x + dir.x * 260.0, margin, max_w - margin), max_h - margin),
	]
	edge_waypoint = candidates[slot_index % candidates.size()]
	if place_at_home:
		set_center_position(home_anchor)
	_heading_angle = (edge_waypoint - home_anchor).angle()


func _draw() -> void:
	var center: Vector2 = size * 0.5
	var fwd: Vector2 = Vector2.from_angle(_heading_angle)
	var right: Vector2 = Vector2(-fwd.y, fwd.x)

	# Small boxy freighter geometry (cel-shaded rectangular cargo hull + outline)
	var half_len: float = 16.0
	var half_wid: float = 10.0
	var outline_pts: PackedVector2Array = PackedVector2Array([
		center + fwd * (half_len + 2.5) - right * (half_wid + 2.5),
		center + fwd * (half_len + 2.5) + right * (half_wid + 2.5),
		center - fwd * (half_len + 2.5) + right * (half_wid + 2.5),
		center - fwd * (half_len + 2.5) - right * (half_wid + 2.5),
	])
	var hull_pts: PackedVector2Array = PackedVector2Array([
		center + fwd * half_len - right * half_wid,
		center + fwd * half_len + right * half_wid,
		center - fwd * half_len + right * half_wid,
		center - fwd * half_len - right * half_wid,
	])
	draw_colored_polygon(outline_pts, Color(0.05, 0.07, 0.12, 0.95))
	draw_colored_polygon(hull_pts, _get_flash_tint(Color(0.24, 0.30, 0.42, 1.0)))

	# Two boxy cargo containers on the freighter deck
	var cargo1: PackedVector2Array = PackedVector2Array([
		center + fwd * 4.0 - right * 7.0,
		center + fwd * 4.0 + right * 7.0,
		center - fwd * 4.0 + right * 7.0,
		center - fwd * 4.0 - right * 7.0,
	])
	var cargo2: PackedVector2Array = PackedVector2Array([
		center - fwd * 6.0 - right * 7.0,
		center - fwd * 6.0 + right * 7.0,
		center - fwd * 13.0 + right * 7.0,
		center - fwd * 13.0 - right * 7.0,
	])
	draw_colored_polygon(cargo1, _get_flash_tint(infra_data.accent_color))
	draw_colored_polygon(cargo2, _get_flash_tint(Color(0.95, 0.55, 0.15, 1.0)))

	# Cockpit visor at nose
	draw_line(
		center + fwd * 10.0 - right * 5.0,
		center + fwd * 10.0 + right * 5.0,
		Color(0.22, 0.90, 0.98, 1.0),
		3.0,
		true
	)

	# Sleep progress arc at screen edge
	if patrol_state == PatrolState.SLEEPING and infra_data.sleep_duration > 0.0:
		var ratio: float = clampf(1.0 - (sleep_timer / infra_data.sleep_duration), 0.0, 1.0)
		draw_arc(center, 22.0, -PI * 0.5, -PI * 0.5 + TAU * ratio, 24, Color(0.98, 0.75, 0.14, 0.9), 2.5, true)
	else:
		# Engine glow when moving
		draw_circle(center - fwd * (half_len + 2.0) - right * 4.0, 2.8, Color(0.22, 0.83, 0.93, 0.95))
		draw_circle(center - fwd * (half_len + 2.0) + right * 4.0, 2.8, Color(0.22, 0.83, 0.93, 0.95))
