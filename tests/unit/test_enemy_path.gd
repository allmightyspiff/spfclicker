extends SpfTestCase
## Unit tests for EnemyPath straight/complex trajectories and human-clickable evasion bounds.


## Verifies straight path has constant speed, exact endpoints, and collinear midpoint.
func test_straight_path_constant_speed_and_collinear() -> void:
	var path: EnemyPath = EnemyPath.new()
	var start: Vector2 = Vector2(200.0, -50.0)
	var end: Vector2 = Vector2(540.0, 860.0)
	path.configure("straight", start, end, 0.0, "none", 0.0, 0.0, 0.0, 80.0)

	assert_approx(path.sample_position(0.0, 0.0).distance_to(start), 0.0, 0.01)
	assert_approx(path.sample_position(1.0, 2.0).distance_to(end), 0.0, 0.01)
	var mid: Vector2 = path.sample_position(0.5, 1.5)
	assert_approx(mid.distance_to(start.lerp(end, 0.5)), 0.0, 0.01)
	assert_eq(path.sample_evasion_offset(1.25, 0.5), Vector2.ZERO)
	assert_approx(path.get_effective_speed(0.0), 80.0, 0.001)
	assert_approx(path.get_effective_speed(3.5), 80.0, 0.001)


## Verifies complex routes (curved_arc, slalom, spiral_orbit) preserve endpoints and deviate mid-route.
func test_complex_paths_deviate_mid_route_and_hit_endpoints() -> void:
	var start: Vector2 = Vector2(540.0, 0.0)
	var end: Vector2 = Vector2(540.0, 800.0)
	var straight_mid: Vector2 = start.lerp(end, 0.5)

	for p_type: String in ["curved_arc", "slalom", "spiral_orbit"]:
		var path: EnemyPath = EnemyPath.new()
		path.configure(p_type, start, end, 140.0, "none", 0.0, 0.0, 0.0, 90.0)
		assert_approx(path.sample_base_position(0.0).distance_to(start), 0.0, 0.05, "%s start" % p_type)
		assert_approx(path.sample_base_position(1.0).distance_to(end), 0.0, 0.05, "%s end" % p_type)

		var check_t: float = 0.25 if p_type != "curved_arc" else 0.5
		var ref_pt: Vector2 = start.lerp(end, check_t) if p_type != "curved_arc" else straight_mid
		assert_gt(path.sample_base_position(check_t).distance_to(ref_pt), 20.0, "%s bends away from line" % p_type)


## Verifies advanced evasion maneuvers stay within human-clickable amplitude and speed caps.
func test_evasion_maneuvers_stay_bounded_for_humans() -> void:
	var path: EnemyPath = EnemyPath.new()
	var start: Vector2 = Vector2(300.0, 0.0)
	var end: Vector2 = Vector2(300.0, 900.0)
	# Pass exaggerated values to verify clamping to human-clickable bounds
	path.configure("curved_arc", start, end, 90.0, "dash_burst", 999.0, 99.0, 9.0, 180.0)

	assert_eq(path.sample_evasion_offset(0.5, 0.0), Vector2.ZERO, "zero evasion at start")
	assert_eq(path.sample_evasion_offset(0.5, 1.0), Vector2.ZERO, "zero evasion at end")

	for step: int in range(1, 20):
		var elapsed: float = float(step) * 0.13
		var t: float = float(step) / 20.0
		var offset: Vector2 = path.sample_evasion_offset(elapsed, t)
		assert_true(offset.length() <= EnemyPath.MAX_EVASION_AMPLITUDE + 0.01, "evasion amplitude clamped")
		var spd: float = path.get_effective_speed(elapsed)
		assert_true(spd <= EnemyPath.MAX_EFFECTIVE_SPEED + 0.01, "effective speed clamped")
		assert_gt(spd, 0.0, "effective speed positive")
