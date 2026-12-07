class_name TurretUnit
extends InfraUnit
## Stationary orbital turret that auto-clicks the closest enemy at 1 click/second.

signal fired_at_enemy(unit: TurretUnit, enemy_node: Node, start_pos: Vector2, target_pos: Vector2)

var enemy_provider: Callable = Callable()

var _station_angle: float = 0.0
var _aim_angle: float = -PI * 0.5
var _fire_timer: float = 0.0
var _muzzle_flash: float = 0.0
var _last_shot_target: Vector2 = Vector2.ZERO


func configure(
	data: InfraData,
	p_slot_index: int,
	p_bh_center: Vector2,
	p_playfield_size: Vector2
) -> void:
	super.configure(data, p_slot_index, p_bh_center, p_playfield_size)
	_station_angle = float(p_slot_index) * 2.39996 + 0.5
	_update_station_position()
	_aim_angle = _station_angle
	_fire_timer = 0.0


func update_anchor(p_bh_center: Vector2, p_playfield_size: Vector2) -> void:
	var changed: bool = not black_hole_center.is_equal_approx(p_bh_center)
	super.update_anchor(p_bh_center, p_playfield_size)
	if changed:
		_update_station_position()


func _update_station_position() -> void:
	var radius: float = infra_data.orbit_radius + float(slot_index % 2) * 28.0
	set_center_position(black_hole_center + Vector2.from_angle(_station_angle) * radius)


func _process(delta: float) -> void:
	super._process(delta)
	if is_destroyed:
		return

	if _muzzle_flash > 0.0:
		_muzzle_flash = maxf(0.0, _muzzle_flash - delta * 6.0)

	var target_enemy: Node = find_closest_enemy()
	if target_enemy != null and is_instance_valid(target_enemy):
		var target_pos: Vector2 = _get_enemy_center(target_enemy)
		var dir: Vector2 = target_pos - get_center_position()
		if dir.length_squared() > 0.001:
			_aim_angle = lerp_angle(_aim_angle, dir.angle(), clampf(delta * 14.0, 0.0, 1.0))

	var interval: float = maxf(0.1, infra_data.action_interval)
	_fire_timer += delta
	while _fire_timer >= interval:
		_fire_timer -= interval
		var closest: Node = find_closest_enemy()
		if closest != null and is_instance_valid(closest):
			var shot_target: Vector2 = _get_enemy_center(closest)
			_aim_angle = (shot_target - get_center_position()).angle()
			_muzzle_flash = 1.0
			_last_shot_target = shot_target
			fired_at_enemy.emit(self, closest, get_center_position(), shot_target)
			if closest.has_method("apply_click_damage"):
				closest.call("apply_click_damage", 1)

	queue_redraw()


## Finds the closest non-destroyed enemy using `enemy_provider`.
func find_closest_enemy() -> Node:
	if not enemy_provider.is_valid():
		return null
	var candidates: Variant = enemy_provider.call()
	if typeof(candidates) != TYPE_ARRAY:
		return null

	var my_center: Vector2 = get_center_position()
	var best: Node = null
	var best_dist_sq: float = INF
	for item: Variant in (candidates as Array):
		if not (item is Node):
			continue
		var node: Node = item as Node
		if not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		if "state" in node and int(node.get("state")) == 3:
			continue
		var enemy_pos: Vector2 = _get_enemy_center(node)
		var d_sq: float = my_center.distance_squared_to(enemy_pos)
		if d_sq < best_dist_sq:
			best_dist_sq = d_sq
			best = node
	return best


func _get_enemy_center(node: Node) -> Vector2:
	if node.has_method("get_center_position"):
		return node.call("get_center_position") as Vector2
	if node is Control:
		var ctrl: Control = node as Control
		return ctrl.position + ctrl.size * 0.5
	return Vector2.ZERO


func _draw() -> void:
	var center: Vector2 = size * 0.5
	var barrel_dir: Vector2 = Vector2.from_angle(_aim_angle)
	var perp: Vector2 = Vector2(-barrel_dir.y, barrel_dir.x)

	# Laser tracer on shot
	if _muzzle_flash > 0.0:
		var local_target: Vector2 = _last_shot_target - position
		var muzzle: Vector2 = center + barrel_dir * 16.0
		draw_line(muzzle, local_target, Color(0.22, 0.83, 0.93, _muzzle_flash * 0.85), 3.0, true)
		draw_circle(muzzle, 5.5 * _muzzle_flash, Color(0.98, 0.75, 0.14, _muzzle_flash))

	# Stationary octagonal base with dark cel outline
	draw_circle(center, 15.0, Color(0.05, 0.07, 0.12, 0.95))
	draw_circle(center, 12.5, _get_flash_tint(Color(0.14, 0.21, 0.34, 1.0)))
	draw_circle(center, 8.5, _get_flash_tint(infra_data.accent_color))

	# Twin turret barrels
	var b1_start: Vector2 = center + perp * 3.5
	var b2_start: Vector2 = center - perp * 3.5
	draw_line(b1_start, b1_start + barrel_dir * 16.0, Color(0.05, 0.07, 0.12, 1.0), 4.5, true)
	draw_line(b2_start, b2_start + barrel_dir * 16.0, Color(0.05, 0.07, 0.12, 1.0), 4.5, true)
	draw_line(b1_start, b1_start + barrel_dir * 15.0, Color(0.88, 0.95, 1.0, 1.0), 2.2, true)
	draw_line(b2_start, b2_start + barrel_dir * 15.0, Color(0.88, 0.95, 1.0, 1.0), 2.2, true)
