class_name PlanetFireworks
extends Control
## Procedural cel-shaded fireworks display that tracks a completed orbiting planet for 15 seconds.

signal finished()

const DURATION: float = 15.0
const MAX_BURSTS: int = 12
const SPARKS_PER_BURST: int = 16
const BURST_LIFETIME: float = 1.35
const NORMAL_INTERVAL: float = 0.42
const FINALE_INTERVAL: float = 0.22
const FINALE_WINDOW: float = 2.5

const PALETTE: Array[Color] = [
	Color(0.984, 0.749, 0.141, 1.0), # Solar Amber
	Color(0.133, 0.827, 0.933, 1.0), # Cyan Energy
	Color(0.910, 0.475, 0.976, 1.0), # Nebula Magenta
	Color(0.204, 0.827, 0.600, 1.0), # Emerald Teal
	Color(0.984, 0.443, 0.522, 1.0), # Nova Rose
	Color(0.973, 0.980, 0.988, 1.0), # Starlight White
]

var _target_planet: Control = null
var _fallback_pos: Vector2 = Vector2.ZERO
var _duration: float = DURATION
var _elapsed: float = 0.0
var _spawn_timer: float = 0.0
var _playing: bool = false
var _bursts: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	if not _playing:
		return
	advance(delta)


func _draw() -> void:
	if _bursts.is_empty():
		return

	for burst: Dictionary in _bursts:
		var origin: Vector2 = burst["origin"] as Vector2
		var age: float = float(burst["age"])
		var life: float = float(burst["lifetime"])
		var col: Color = burst["color"] as Color
		var radius: float = float(burst["radius"])
		var angles: PackedFloat32Array = burst["angles"] as PackedFloat32Array
		var speeds: PackedFloat32Array = burst["speeds"] as PackedFloat32Array

		var t: float = clampf(age / life, 0.0, 1.0)
		var ease_out: float = 1.0 - pow(1.0 - t, 3.0)
		var fade: float = clampf(1.0 - pow(t, 1.5), 0.0, 1.0)

		# Expanding shock ring
		if t < 0.72:
			var ring_fade: float = (1.0 - t / 0.72) * 0.75
			var ring_col: Color = col
			ring_col.a = ring_fade
			draw_arc(origin, maxf(2.0, radius * 0.78 * ease_out), 0.0, TAU, 24, ring_col, 2.2, true)

		# Sparks with dark outline & tiny trailing streak
		for i: int in range(angles.size()):
			var angle: float = angles[i]
			var speed_mul: float = speeds[i]
			var dist: float = radius * ease_out * speed_mul
			var gravity_drop: float = 28.0 * t * t
			var dir: Vector2 = Vector2.from_angle(angle)
			var spark_pos: Vector2 = origin + dir * dist + Vector2(0.0, gravity_drop)
			var tail_pos: Vector2 = origin + dir * maxf(0.0, dist - 12.0 * (1.0 - t)) + Vector2(0.0, gravity_drop * 0.7)

			var spark_col: Color = col
			spark_col.a = fade
			var dot_r: float = maxf(1.6, 4.4 * (1.0 - t * 0.65))
			draw_line(tail_pos, spark_pos, spark_col, maxf(1.2, 2.6 * (1.0 - t * 0.5)), true)
			draw_circle(spark_pos, dot_r + 1.2, Color(0.03, 0.04, 0.08, fade * 0.85))
			draw_circle(spark_pos, dot_r, spark_col)


## Starts a 15-second fireworks celebration tracking `p_target_planet` (or `fallback_pos`).
func play(
	p_target_planet: Control = null,
	fallback_pos: Vector2 = Vector2(540.0, 540.0),
	duration_sec: float = DURATION
) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_target_planet = p_target_planet
	_fallback_pos = fallback_pos
	_duration = maxf(0.5, duration_sec)
	_elapsed = 0.0
	_spawn_timer = 0.0
	_playing = true
	_bursts.clear()
	_spawn_burst()
	queue_redraw()


## Advances the fireworks simulation deterministically by `delta` seconds.
func advance(delta: float) -> void:
	if not _playing:
		return
	_elapsed += delta

	# Age and prune active bursts
	var kept: Array[Dictionary] = []
	for burst: Dictionary in _bursts:
		var next_age: float = float(burst["age"]) + delta
		if next_age < float(burst["lifetime"]):
			burst["age"] = next_age
			kept.append(burst)
	_bursts = kept

	if _elapsed < _duration:
		_spawn_timer += delta
		var remaining: float = _duration - _elapsed
		var interval: float = FINALE_INTERVAL if remaining <= FINALE_WINDOW else NORMAL_INTERVAL
		if _spawn_timer >= interval:
			_spawn_timer -= interval
			_spawn_burst()
	elif _bursts.is_empty():
		_playing = false
		finished.emit()
		queue_free()
		return

	queue_redraw()


## Returns true while the celebration is still running.
func is_playing() -> bool:
	return _playing


## Returns the current number of active firework bursts.
func get_active_burst_count() -> int:
	return _bursts.size()


## Resolves the live planet center inside parent Control coordinates.
func resolve_origin_position() -> Vector2:
	var parent_ctrl: Control = get_parent() as Control
	if _target_planet != null and is_instance_valid(_target_planet) and not _target_planet.is_queued_for_deletion():
		if _target_planet.is_inside_tree() and parent_ctrl != null and parent_ctrl.is_inside_tree():
			var world_center: Vector2 = _target_planet.get_global_transform() * (_target_planet.size * 0.5)
			return parent_ctrl.get_global_transform().affine_inverse() * world_center
		return _target_planet.position + _target_planet.size * 0.5
	return _fallback_pos


func _spawn_burst() -> void:
	while _bursts.size() >= MAX_BURSTS:
		_bursts.remove_at(0)

	var base_origin: Vector2 = resolve_origin_position()
	var jitter: Vector2 = Vector2(randf_range(-56.0, 56.0), randf_range(-56.0, 56.0))
	var angles: PackedFloat32Array = PackedFloat32Array()
	var speeds: PackedFloat32Array = PackedFloat32Array()
	for i: int in range(SPARKS_PER_BURST):
		var a: float = (TAU / float(SPARKS_PER_BURST)) * float(i) + randf_range(-0.14, 0.14)
		angles.append(a)
		speeds.append(randf_range(0.68, 1.18))

	_bursts.append({
		"origin": base_origin + jitter,
		"age": 0.0,
		"lifetime": BURST_LIFETIME,
		"color": PALETTE[randi() % PALETTE.size()],
		"radius": randf_range(44.0, 78.0),
		"angles": angles,
		"speeds": speeds,
	})
