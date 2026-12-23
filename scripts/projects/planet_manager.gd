class_name PlanetManager
extends Node
## Spawns, tracks, and anchors orbiting Special Projects planets on the playfield.

const PlanetOrbitNode = preload("res://scripts/projects/planet_orbit_node.gd")

@export var planet_layer: Control
@export var black_hole_node: Control

var active_planets: Array[PlanetOrbitNode] = []

var _orbit_ring_overlay: Control = null


class _OrbitRingOverlay extends Control:
	var center: Vector2 = Vector2.ZERO
	var radii: Vector2 = Vector2(300.0, 300.0)
	var show_ring: bool = false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		if not show_ring:
			return
		var segments: int = 64
		var ring_col: Color = Color(0.133, 0.827, 0.933, 0.18)
		for i: int in range(0, segments, 2):
			var a0: float = (TAU / float(segments)) * float(i)
			var a1: float = (TAU / float(segments)) * float(i + 1)
			var p0: Vector2 = center + Vector2(cos(a0) * radii.x, sin(a0) * radii.y)
			var p1: Vector2 = center + Vector2(cos(a1) * radii.x, sin(a1) * radii.y)
			draw_line(p0, p1, ring_col, 2.0, true)


func _process(_delta: float) -> void:
	if active_planets.is_empty():
		return
	var live_size: Vector2 = _resolve_playfield_size()
	var live_center: Vector2 = resolve_black_hole_center()
	for planet: PlanetOrbitNode in active_planets:
		if is_instance_valid(planet):
			planet.update_anchor(live_center, live_size)
	_sync_orbit_ring(live_center)


## Computes the transform-invariant center of `black_hole_node` in `planet_layer` local coordinates.
func resolve_black_hole_center() -> Vector2:
	var playfield_size: Vector2 = _resolve_playfield_size()
	if black_hole_node != null and planet_layer != null and black_hole_node.is_inside_tree() and planet_layer.is_inside_tree():
		if black_hole_node.size.x > 0.0 and black_hole_node.size.y > 0.0:
			var parent_ctrl: Control = black_hole_node.get_parent() as Control
			var layout_ready: bool = (
				parent_ctrl == null
				or parent_ctrl.size == Vector2.ZERO
				or black_hole_node.position != Vector2.ZERO
				or parent_ctrl.size.is_equal_approx(black_hole_node.size)
			)
			if layout_ready:
				var world_center: Vector2 = black_hole_node.get_global_transform() * (black_hole_node.size * 0.5)
				return planet_layer.get_global_transform().affine_inverse() * world_center
	return playfield_size * 0.5


## Synchronizes spawned PlanetOrbitNode instances with `GameManager.planet_stages`.
func sync_from_game_manager() -> void:
	if planet_layer == null:
		return
	_ensure_orbit_ring_overlay()

	var desired_count: int = GameManager.planet_stages.size()
	while active_planets.size() > desired_count:
		var extra: PlanetOrbitNode = active_planets.pop_back() as PlanetOrbitNode
		if is_instance_valid(extra):
			if extra.get_parent() != null:
				extra.get_parent().remove_child(extra)
			extra.free()

	var live_size: Vector2 = _resolve_playfield_size()
	var live_center: Vector2 = resolve_black_hole_center()

	for i: int in range(desired_count):
		var target_stage: int = GameManager.planet_stages[i]
		if i < active_planets.size() and is_instance_valid(active_planets[i]):
			var existing: PlanetOrbitNode = active_planets[i]
			existing.update_anchor(live_center, live_size)
			if existing.stage != target_stage:
				existing.set_stage(target_stage, false)
		else:
			var planet: PlanetOrbitNode = PlanetOrbitNode.new()
			planet.configure(i, target_stage, live_center, live_size)
			planet_layer.add_child(planet)
			active_planets.append(planet)

	_sync_orbit_ring(live_center)


## Creates or updates the visual node for `planet_index` with a growth bounce animation.
func upgrade_planet_visual(planet_index: int, new_stage: int) -> PlanetOrbitNode:
	if planet_layer == null:
		return null
	_ensure_orbit_ring_overlay()

	var live_size: Vector2 = _resolve_playfield_size()
	var live_center: Vector2 = resolve_black_hole_center()

	while active_planets.size() <= planet_index:
		var idx: int = active_planets.size()
		var initial_stage: int = new_stage if idx == planet_index else GameManager.planet_stages[idx]
		var planet: PlanetOrbitNode = PlanetOrbitNode.new()
		planet.configure(idx, initial_stage, live_center, live_size)
		planet_layer.add_child(planet)
		active_planets.append(planet)
		if idx == planet_index:
			planet.set_stage(new_stage, true)
			_sync_orbit_ring(live_center)
			return planet

	var target: PlanetOrbitNode = active_planets[planet_index]
	if is_instance_valid(target):
		target.update_anchor(live_center, live_size)
		target.set_stage(new_stage, true)
	_sync_orbit_ring(live_center)
	return target


## Returns the PlanetOrbitNode at `planet_index`, or null if missing.
func get_planet_node(planet_index: int) -> PlanetOrbitNode:
	if planet_index < 0 or planet_index >= active_planets.size():
		return null
	var node: PlanetOrbitNode = active_planets[planet_index]
	return node if is_instance_valid(node) else null


## Removes and frees all active planet nodes.
func clear_planets() -> void:
	for planet: PlanetOrbitNode in active_planets:
		if is_instance_valid(planet):
			if planet.get_parent() != null:
				planet.get_parent().remove_child(planet)
			planet.free()
	active_planets.clear()
	_sync_orbit_ring(resolve_black_hole_center())


func _ensure_orbit_ring_overlay() -> void:
	if planet_layer == null:
		return
	if _orbit_ring_overlay == null or not is_instance_valid(_orbit_ring_overlay):
		_orbit_ring_overlay = _OrbitRingOverlay.new()
		planet_layer.add_child(_orbit_ring_overlay)
		planet_layer.move_child(_orbit_ring_overlay, 0)


func _sync_orbit_ring(live_center: Vector2) -> void:
	if _orbit_ring_overlay == null or not is_instance_valid(_orbit_ring_overlay):
		return
	var overlay: _OrbitRingOverlay = _orbit_ring_overlay as _OrbitRingOverlay
	overlay.center = live_center
	overlay.show_ring = not active_planets.is_empty()
	if not active_planets.is_empty() and is_instance_valid(active_planets[0]):
		overlay.radii = active_planets[0].get_orbit_radii()
	overlay.queue_redraw()


func _resolve_playfield_size() -> Vector2:
	if planet_layer != null and planet_layer.size.x >= 100.0 and planet_layer.size.y >= 100.0:
		return planet_layer.size
	return Vector2(1080.0, 1920.0)
