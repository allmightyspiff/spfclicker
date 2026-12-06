class_name EnemyPath
extends RefCounted
## Deterministic route and human-clickable evasion math for enemy ships.

const MAX_EVASION_AMPLITUDE: float = 64.0
const MAX_EVASION_FREQUENCY: float = 2.2
const MAX_SPEED_VARIANCE: float = 0.45
const MAX_EFFECTIVE_SPEED: float = 240.0

var path_type: String = "straight"
var start_pos: Vector2 = Vector2.ZERO
var end_pos: Vector2 = Vector2.ZERO
var curve_offset: float = 0.0
var evasion_type: String = "none"
var evasion_amplitude: float = 0.0
var evasion_frequency: float = 0.0
var speed_variance: float = 0.0
var base_speed: float = 85.0
var total_length: float = 1.0

var _ctrl_a: Vector2 = Vector2.ZERO
var _ctrl_b: Vector2 = Vector2.ZERO
var _perp_dir: Vector2 = Vector2.RIGHT


## Configures path geometry, evasion bounds, and precomputed arc length.
func configure(
	p_path_type: String,
	p_start: Vector2,
	p_end: Vector2,
	p_curve_offset: float,
	p_evasion_type: String,
	p_evasion_amp: float,
	p_evasion_freq: float,
	p_speed_var: float,
	p_base_speed: float
) -> void:
	path_type = p_path_type
	start_pos = p_start
	end_pos = p_end
	curve_offset = p_curve_offset
	evasion_type = p_evasion_type
	evasion_amplitude = clampf(p_evasion_amp, 0.0, MAX_EVASION_AMPLITUDE)
	evasion_frequency = clampf(p_evasion_freq, 0.0, MAX_EVASION_FREQUENCY)
	speed_variance = clampf(p_speed_var, 0.0, MAX_SPEED_VARIANCE)
	base_speed = maxf(10.0, p_base_speed)

	var delta: Vector2 = end_pos - start_pos
	var dir: Vector2 = delta.normalized() if delta.length_squared() > 0.0001 else Vector2.DOWN
	_perp_dir = Vector2(-dir.y, dir.x)

	var mid: Vector2 = (start_pos + end_pos) * 0.5
	_ctrl_a = mid + _perp_dir * curve_offset
	if path_type == "slalom":
		_ctrl_a = start_pos.lerp(end_pos, 0.333) + _perp_dir * curve_offset
		_ctrl_b = start_pos.lerp(end_pos, 0.667) - _perp_dir * curve_offset
	else:
		_ctrl_b = _ctrl_a

	total_length = maxf(1.0, _estimate_length())


## Samples the underlying route position for normalized progress t in [0, 1].
func sample_base_position(t: float) -> Vector2:
	var u: float = clampf(t, 0.0, 1.0)
	match path_type:
		"curved_arc":
			var inv: float = 1.0 - u
			return inv * inv * start_pos + 2.0 * inv * u * _ctrl_a + u * u * end_pos
		"slalom":
			var inv_s: float = 1.0 - u
			var inv_2: float = inv_s * inv_s
			var u_2: float = u * u
			return (inv_2 * inv_s) * start_pos + (3.0 * inv_2 * u) * _ctrl_a + (3.0 * inv_s * u_2) * _ctrl_b + (u_2 * u) * end_pos
		"spiral_orbit":
			var base_pt: Vector2 = start_pos.lerp(end_pos, u)
			var swing: float = sin(u * PI * 2.0) * sin(u * PI) * curve_offset
			return base_pt + _perp_dir * swing
		_:
			return start_pos.lerp(end_pos, u)


## Samples the normalized tangent direction along the base route.
func sample_tangent(t: float) -> Vector2:
	var eps: float = 0.01
	var t0: float = clampf(t - eps, 0.0, 1.0)
	var t1: float = clampf(t + eps, 0.0, 1.0)
	var diff: Vector2 = sample_base_position(t1) - sample_base_position(t0)
	if diff.length_squared() <= 0.0001:
		var fallback: Vector2 = end_pos - start_pos
		return fallback.normalized() if fallback.length_squared() > 0.0001 else Vector2.DOWN
	return diff.normalized()


## Samples perpendicular evasive offset, tapering smoothly to zero at endpoints.
func sample_evasion_offset(elapsed: float, t: float) -> Vector2:
	if evasion_type == "none" or evasion_amplitude <= 0.0:
		return Vector2.ZERO

	var u: float = clampf(t, 0.0, 1.0)
	var envelope: float = sin(PI * u)
	if envelope <= 0.0001:
		return Vector2.ZERO

	var tangent: Vector2 = sample_tangent(u)
	var lateral: Vector2 = Vector2(-tangent.y, tangent.x)
	var clamped_amp: float = clampf(evasion_amplitude, 0.0, MAX_EVASION_AMPLITUDE)
	var clamped_freq: float = clampf(evasion_frequency, 0.0, MAX_EVASION_FREQUENCY)
	var wave: float = sin(elapsed * clamped_freq * TAU)
	return lateral * (wave * clamped_amp * envelope)


## Returns effective movement speed in px/sec at the given elapsed time.
func get_effective_speed(elapsed: float) -> float:
	if evasion_type == "none" or speed_variance <= 0.0:
		return base_speed

	var clamped_freq: float = clampf(evasion_frequency, 0.0, MAX_EVASION_FREQUENCY)
	var clamped_var: float = clampf(speed_variance, 0.0, MAX_SPEED_VARIANCE)
	var modulation: float = 1.0
	if evasion_type == "dash_burst":
		modulation = 1.0 + sin(elapsed * clamped_freq * TAU) * clamped_var
	else:
		modulation = 1.0 + sin(elapsed * clamped_freq * PI) * (clamped_var * 0.5)
	return minf(MAX_EFFECTIVE_SPEED, maxf(25.0, base_speed * modulation))


## Samples full position including route curve and evasive offset.
func sample_position(t: float, elapsed: float) -> Vector2:
	return sample_base_position(t) + sample_evasion_offset(elapsed, t)


func _estimate_length() -> float:
	if path_type == "straight":
		return start_pos.distance_to(end_pos)
	var samples: int = 16
	var length: float = 0.0
	var prev: Vector2 = sample_base_position(0.0)
	for i: int in range(1, samples + 1):
		var cur: Vector2 = sample_base_position(float(i) / float(samples))
		length += prev.distance_to(cur)
		prev = cur
	return length
