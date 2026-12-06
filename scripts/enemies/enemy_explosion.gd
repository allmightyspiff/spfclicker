class_name EnemyExplosion
extends Control
## Procedural cel-shaded explosion animation played when an enemy is destroyed.

signal finished()

const DURATION: float = 0.45
const SHARD_COUNT: int = 10

var _elapsed: float = 0.0
var _playing: bool = false
var _radius: float = 72.0
var _accent_color: Color = Color(1.0, 0.55, 0.15, 1.0)
var _shard_angles: PackedFloat32Array = PackedFloat32Array()
var _shard_speeds: PackedFloat32Array = PackedFloat32Array()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_init_shards()


func _process(delta: float) -> void:
	if not _playing:
		return
	_elapsed += delta
	queue_redraw()
	if _elapsed >= DURATION:
		_playing = false
		finished.emit()
		queue_free()


func _draw() -> void:
	if not _playing and _elapsed <= 0.0:
		return

	var t: float = clampf(_elapsed / DURATION, 0.0, 1.0)
	var ease_out: float = 1.0 - pow(1.0 - t, 3.0)
	var fade: float = clampf(1.0 - pow(t, 1.6), 0.0, 1.0)
	var center: Vector2 = size * 0.5

	# Outer shockwave ring with dark cel outline
	var outer_r: float = maxf(4.0, _radius * (0.25 + 0.85 * ease_out))
	var ring_w: float = maxf(2.0, 8.0 * (1.0 - t))
	var ring_col: Color = _accent_color
	ring_col.a = fade * 0.9
	draw_arc(center, outer_r, 0.0, TAU, 36, Color(0.05, 0.07, 0.12, fade * 0.85), ring_w + 4.0, true)
	draw_arc(center, outer_r, 0.0, TAU, 36, ring_col, ring_w, true)

	# Inner amber ring
	var inner_r: float = maxf(2.0, _radius * (0.15 + 0.55 * ease_out))
	var inner_col: Color = Color(0.98, 0.75, 0.14, fade * 0.95)
	draw_arc(center, inner_r, 0.0, TAU, 28, inner_col, maxf(1.5, 5.0 * (1.0 - t)), true)

	# Central flash core (quantized cel circles)
	if t < 0.55:
		var core_t: float = 1.0 - (t / 0.55)
		var core_r: float = _radius * 0.42 * core_t
		draw_circle(center, core_r + 3.0, Color(0.08, 0.06, 0.10, core_t * 0.8))
		draw_circle(center, core_r, Color(1.0, 0.96, 0.85, core_t))

	# Radial debris & sparks
	if _shard_angles.size() == SHARD_COUNT:
		for i: int in range(SHARD_COUNT):
			var angle: float = _shard_angles[i]
			var speed_mul: float = _shard_speeds[i]
			var dist: float = _radius * (0.18 + 0.95 * ease_out) * speed_mul
			var pos: Vector2 = center + Vector2.from_angle(angle) * dist
			var shard_r: float = maxf(2.0, 9.0 * (1.0 - t * 0.85))
			var shard_col: Color = _accent_color if i % 2 == 0 else Color(0.98, 0.75, 0.14, 1.0)
			shard_col.a = fade
			draw_circle(pos, shard_r + 2.0, Color(0.05, 0.06, 0.10, fade * 0.9))
			draw_circle(pos, shard_r, shard_col)


## Starts the explosion centered at `center_pos` inside its parent Control.
func play(center_pos: Vector2, radius: float = 72.0, accent: Color = Color(1.0, 0.55, 0.15, 1.0)) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radius = maxf(24.0, radius)
	_accent_color = accent
	var box_side: float = _radius * 2.6
	size = Vector2(box_side, box_side)
	position = center_pos - size * 0.5
	_elapsed = 0.0
	_playing = true
	if _shard_angles.is_empty():
		_init_shards()
	queue_redraw()


func _init_shards() -> void:
	_shard_angles.clear()
	_shard_speeds.clear()
	for i: int in range(SHARD_COUNT):
		var base_angle: float = (TAU / float(SHARD_COUNT)) * float(i)
		_shard_angles.append(base_angle + randf_range(-0.18, 0.18))
		_shard_speeds.append(randf_range(0.75, 1.15))
