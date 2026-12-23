class_name PlanetOrbitNode
extends Control
## Procedural cel-shaded planet orbiting the black hole at a far distance across 7 construction stages.

const INK_COLOR: Color = Color(0.03, 0.04, 0.08, 0.96)
const GOLDEN_ANGLE_RAD: float = 2.39996
const BASE_ORBIT_SPEED: float = 0.18
const MIN_ORBIT_RADIUS: float = 220.0
const CANVAS_SIDE: float = 112.0

var planet_index: int = 0
var stage: int = 1
var black_hole_center: Vector2 = Vector2.ZERO
var playfield_size: Vector2 = Vector2(1080.0, 1920.0)

var _orbit_angle: float = 0.0
var _elapsed: float = 0.0
var _upgrade_flash: float = 0.0
var _bounce_tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(CANVAS_SIDE, CANVAS_SIDE)
	custom_minimum_size = size
	pivot_offset = size * 0.5
	_update_orbit_position()
	queue_redraw()


func _process(delta: float) -> void:
	_elapsed += delta
	var speed: float = BASE_ORBIT_SPEED + float(planet_index % 3) * 0.025
	_orbit_angle += speed * delta
	if _upgrade_flash > 0.0:
		_upgrade_flash = maxf(0.0, _upgrade_flash - delta * 2.5)
	_update_orbit_position()
	queue_redraw()


func _draw() -> void:
	var center: Vector2 = size * 0.5
	var to_bh: Vector2 = black_hole_center - get_center_position()
	var light_dir: Vector2 = to_bh.normalized() if to_bh.length_squared() > 0.001 else Vector2(-0.7, -0.7).normalized()
	var radius: float = _get_planet_radius()

	match stage:
		1:
			_draw_stage_seed(center, radius, light_dir)
		2:
			_draw_stage_core(center, radius, light_dir)
		3:
			_draw_stage_plasma_shell(center, radius, light_dir)
		4:
			_draw_stage_crust(center, radius, light_dir)
		5:
			_draw_stage_water(center, radius, light_dir)
		6:
			_draw_stage_atmosphere(center, radius, light_dir)
		_:
			_draw_stage_inhabitants(center, radius, light_dir)

	if _upgrade_flash > 0.0:
		var flash_col: Color = Color(1.0, 0.98, 0.88, _upgrade_flash * 0.72)
		draw_circle(center, radius + 3.0 + (1.0 - _upgrade_flash) * 14.0, Color(0.13, 0.83, 0.93, _upgrade_flash * 0.35))
		draw_circle(center, radius, flash_col)


## Configures the planet's index, stage, and initial orbital anchor.
func configure(
	p_planet_index: int,
	p_stage: int,
	p_bh_center: Vector2,
	p_playfield_size: Vector2
) -> void:
	planet_index = maxi(0, p_planet_index)
	stage = clampi(p_stage, 1, 7)
	black_hole_center = p_bh_center
	playfield_size = p_playfield_size
	_orbit_angle = float(planet_index) * GOLDEN_ANGLE_RAD - 0.85
	size = Vector2(CANVAS_SIDE, CANVAS_SIDE)
	custom_minimum_size = size
	pivot_offset = size * 0.5
	_update_orbit_position()
	queue_redraw()


## Updates the visual stage of this planet, optionally playing a growth bounce tween.
func set_stage(new_stage: int, animate: bool = true) -> void:
	stage = clampi(new_stage, 1, 7)
	if animate:
		_upgrade_flash = 1.0
		_play_upgrade_bounce()
	queue_redraw()


## Updates the live black hole center and playfield bounds.
func update_anchor(p_bh_center: Vector2, p_playfield_size: Vector2) -> void:
	black_hole_center = p_bh_center
	playfield_size = p_playfield_size
	_update_orbit_position()


## Computes the far-distance orbital radii (guaranteed outside Infrastructure orbits).
func get_orbit_radii() -> Vector2:
	var stagger: float = float((planet_index % 3) - 1) * 16.0
	var base_rx: float = clampf(playfield_size.x * 0.5 - 64.0, 230.0, 420.0)
	var base_ry: float = clampf(playfield_size.y * 0.5 - 60.0, 225.0, 420.0)
	var max_rx: float = maxf(MIN_ORBIT_RADIUS, playfield_size.x * 0.5 - 48.0)
	var max_ry: float = maxf(MIN_ORBIT_RADIUS, playfield_size.y * 0.5 - 48.0)
	var rx: float = clampf(base_rx + stagger, MIN_ORBIT_RADIUS, max_rx)
	var ry: float = clampf(base_ry + stagger * 0.65, MIN_ORBIT_RADIUS, max_ry)
	return Vector2(rx, ry)


## Returns the planet's current center position in parent Control coordinates.
func get_center_position() -> Vector2:
	return position + size * 0.5


## Returns the planet's current orbit angle in radians.
func get_orbit_angle() -> float:
	return _orbit_angle


func _update_orbit_position() -> void:
	var radii: Vector2 = get_orbit_radii()
	var orbit_offset: Vector2 = Vector2(cos(_orbit_angle) * radii.x, sin(_orbit_angle) * radii.y)
	var center_pos: Vector2 = black_hole_center + orbit_offset
	position = center_pos - size * 0.5


func _get_planet_radius() -> float:
	match stage:
		1:
			return 14.0
		2:
			return 18.0
		3:
			return 22.0
		4:
			return 25.0
		5:
			return 27.0
		6:
			return 29.0
		_:
			return 31.0


func _play_upgrade_bounce() -> void:
	if _bounce_tween != null and _bounce_tween.is_valid():
		_bounce_tween.kill()
	pivot_offset = size * 0.5
	scale = Vector2(1.38, 1.38)
	_bounce_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_bounce_tween.tween_property(self, "scale", Vector2.ONE, 0.35)


func _draw_cel_sphere(
	center: Vector2,
	radius: float,
	light_dir: Vector2,
	dark_col: Color,
	mid_col: Color,
	bright_col: Color
) -> void:
	draw_circle(center, radius + 2.5, INK_COLOR)
	draw_circle(center, radius, dark_col)
	draw_circle(center + light_dir * (radius * 0.16), radius * 0.84, mid_col)
	draw_circle(center + light_dir * (radius * 0.34), radius * 0.42, bright_col)


func _draw_stage_seed(center: Vector2, radius: float, light_dir: Vector2) -> void:
	# Faint accretion ring
	draw_arc(center, radius + 8.0, 0.0, TAU, 28, Color(0.13, 0.83, 0.93, 0.45), 1.5, true)
	_draw_cel_sphere(
		center,
		radius,
		light_dir,
		Color(0.24, 0.28, 0.36, 1.0),
		Color(0.45, 0.52, 0.62, 1.0),
		Color(0.75, 0.84, 0.94, 1.0)
	)
	for i: int in range(3):
		var a: float = _elapsed * 1.9 + float(i) * (TAU / 3.0)
		var spark_pos: Vector2 = center + Vector2.from_angle(a) * (radius + 8.0)
		draw_circle(spark_pos, 2.2, Color(0.13, 0.83, 0.93, 0.9))


func _draw_stage_core(center: Vector2, radius: float, light_dir: Vector2) -> void:
	draw_circle(center, radius + 5.0, Color(0.98, 0.45, 0.09, 0.28))
	_draw_cel_sphere(
		center,
		radius,
		light_dir,
		Color(0.55, 0.12, 0.06, 1.0),
		Color(0.95, 0.36, 0.08, 1.0),
		Color(1.0, 0.84, 0.24, 1.0)
	)
	# Glowing magma seams
	for i: int in range(3):
		var a: float = _elapsed * 0.35 + float(i) * 2.1
		var p1: Vector2 = center + Vector2.from_angle(a) * (radius * 0.15)
		var p2: Vector2 = center + Vector2.from_angle(a + 0.45) * (radius * 0.78)
		draw_line(p1, p2, Color(1.0, 0.92, 0.45, 0.9), 2.0, true)


func _draw_stage_plasma_shell(center: Vector2, radius: float, light_dir: Vector2) -> void:
	var pulse: float = 0.85 + 0.15 * sin(_elapsed * 4.5)
	draw_circle(center, radius + 9.0 * pulse, Color(0.91, 0.47, 0.98, 0.22))
	_draw_cel_sphere(
		center,
		radius,
		light_dir,
		Color(0.45, 0.10, 0.58, 1.0),
		Color(0.86, 0.31, 0.86, 1.0),
		Color(1.0, 0.72, 0.95, 1.0)
	)
	# Animated plasma corona arcs
	for i: int in range(3):
		var start_a: float = _elapsed * (1.1 + float(i) * 0.25) + float(i) * 2.09
		var col: Color = Color(0.98, 0.65, 0.22, 0.85) if i % 2 == 0 else Color(0.96, 0.52, 1.0, 0.88)
		draw_arc(center, radius + 5.5, start_a, start_a + 1.15, 14, col, 2.5, true)


func _draw_stage_crust(center: Vector2, radius: float, light_dir: Vector2) -> void:
	_draw_cel_sphere(
		center,
		radius,
		light_dir,
		Color(0.20, 0.22, 0.27, 1.0),
		Color(0.42, 0.45, 0.52, 1.0),
		Color(0.68, 0.72, 0.79, 1.0)
	)
	# Volcanic tectonic fissures
	draw_line(center + Vector2(-9.0, -5.0), center + Vector2(3.0, 4.0), Color(0.98, 0.45, 0.12, 0.85), 2.0, true)
	draw_line(center + Vector2(3.0, 4.0), center + Vector2(12.0, -4.0), Color(0.98, 0.45, 0.12, 0.85), 1.8, true)
	# Impact craters
	draw_circle(center + Vector2(-8.0, 9.0), 4.0, Color(0.14, 0.16, 0.21, 0.9))
	draw_circle(center + Vector2(10.0, 8.0), 3.2, Color(0.14, 0.16, 0.21, 0.85))
	draw_circle(center + Vector2(-4.0, -12.0), 2.8, Color(0.14, 0.16, 0.21, 0.85))


func _draw_stage_water(center: Vector2, radius: float, light_dir: Vector2) -> void:
	_draw_cel_sphere(
		center,
		radius,
		light_dir,
		Color(0.05, 0.22, 0.48, 1.0),
		Color(0.09, 0.50, 0.85, 1.0),
		Color(0.44, 0.86, 1.0, 1.0)
	)
	# Rocky islands
	var drift: float = sin(_elapsed * 0.4 + float(planet_index)) * 4.0
	draw_circle(center + Vector2(-8.0 + drift, -6.0), 6.0, Color(0.46, 0.43, 0.39, 0.95))
	draw_circle(center + Vector2(7.0 + drift * 0.6, 8.0), 5.0, Color(0.40, 0.38, 0.34, 0.92))
	draw_circle(center + Vector2(8.0 + drift * 0.4, -10.0), 3.5, Color(0.50, 0.47, 0.42, 0.9))


func _draw_stage_atmosphere(center: Vector2, radius: float, light_dir: Vector2) -> void:
	# Glowing atmospheric halo
	draw_circle(center, radius + 7.5, Color(0.13, 0.83, 0.93, 0.20))
	draw_arc(center, radius + 4.0, 0.0, TAU, 36, Color(0.35, 0.92, 1.0, 0.55), 2.5, true)
	_draw_cel_sphere(
		center,
		radius,
		light_dir,
		Color(0.05, 0.26, 0.52, 1.0),
		Color(0.08, 0.58, 0.88, 1.0),
		Color(0.45, 0.90, 1.0, 1.0)
	)
	# Greening continents
	var drift: float = sin(_elapsed * 0.35 + float(planet_index)) * 4.5
	draw_circle(center + Vector2(-9.0 + drift, -4.0), 6.8, Color(0.16, 0.68, 0.46, 0.95))
	draw_circle(center + Vector2(8.0 + drift * 0.7, 7.0), 6.0, Color(0.20, 0.74, 0.48, 0.95))
	# Drifting white cloud bands
	var c1: Vector2 = center + Vector2(-7.0 - drift * 0.8, -11.0)
	var c2: Vector2 = center + Vector2(6.0 - drift * 0.6, 2.0)
	draw_line(c1 - Vector2(8.0, 0.0), c1 + Vector2(8.0, 0.0), Color(0.95, 0.98, 1.0, 0.82), 3.2, true)
	draw_line(c2 - Vector2(9.0, 0.0), c2 + Vector2(9.0, 0.0), Color(0.95, 0.98, 1.0, 0.78), 3.0, true)


func _draw_stage_inhabitants(center: Vector2, radius: float, light_dir: Vector2) -> void:
	# Radiant civilization atmosphere halo
	var shimmer: float = 0.88 + 0.12 * sin(_elapsed * 3.0)
	draw_circle(center, radius + 10.0 * shimmer, Color(0.20, 0.88, 0.75, 0.22))
	draw_arc(center, radius + 4.5, 0.0, TAU, 40, Color(0.34, 0.95, 0.82, 0.72), 2.5, true)

	# Back orbital ring
	draw_arc(center, radius + 13.0, PI, TAU, 28, Color(0.98, 0.82, 0.30, 0.55), 2.0, true)

	_draw_cel_sphere(
		center,
		radius,
		light_dir,
		Color(0.05, 0.24, 0.48, 1.0),
		Color(0.08, 0.56, 0.86, 1.0),
		Color(0.45, 0.92, 1.0, 1.0)
	)

	# Lush emerald continents
	var drift: float = sin(_elapsed * 0.32 + float(planet_index)) * 4.5
	draw_circle(center + Vector2(-9.0 + drift, -5.0), 8.0, Color(0.14, 0.74, 0.44, 0.96))
	draw_circle(center + Vector2(8.0 + drift * 0.7, 7.0), 7.0, Color(0.18, 0.80, 0.48, 0.96))
	draw_circle(center + Vector2(10.0 + drift * 0.5, -10.0), 4.5, Color(0.22, 0.78, 0.50, 0.94))

	# Cloud wisps
	var c1: Vector2 = center + Vector2(-5.0 - drift * 0.8, -13.0)
	var c2: Vector2 = center + Vector2(4.0 - drift * 0.5, 1.0)
	draw_line(c1 - Vector2(9.0, 0.0), c1 + Vector2(9.0, 0.0), Color(0.96, 0.99, 1.0, 0.78), 2.8, true)
	draw_line(c2 - Vector2(8.0, 0.0), c2 + Vector2(8.0, 0.0), Color(0.96, 0.99, 1.0, 0.72), 2.5, true)

	# Twinkling night-side civilization city lights
	var night_dir: Vector2 = -light_dir
	var tangent: Vector2 = Vector2(-night_dir.y, night_dir.x)
	for i: int in range(5):
		var twinkle: float = 0.55 + 0.45 * sin(_elapsed * 4.5 + float(i) * 1.4)
		var dot_pos: Vector2 = center + night_dir * (radius * (0.45 + 0.1 * float(i % 3))) + tangent * (float(i - 2) * 5.2)
		var dot_col: Color = Color(0.99, 0.84, 0.28, twinkle) if i % 2 == 0 else Color(0.22, 0.95, 0.98, twinkle)
		draw_circle(dot_pos, 2.0, dot_col)

	# Front orbital ring & miniature orbiting beacon satellite
	draw_arc(center, radius + 13.0, 0.0, PI, 28, Color(0.98, 0.82, 0.30, 0.78), 2.2, true)
	var sat_angle: float = _elapsed * 1.8 + float(planet_index)
	var sat_pos: Vector2 = center + Vector2.from_angle(sat_angle) * (radius + 13.0)
	draw_circle(sat_pos, 3.6, INK_COLOR)
	draw_circle(sat_pos, 2.3, Color(0.99, 0.88, 0.36, 1.0))
