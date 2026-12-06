class_name SpfTestCase
extends Node
## Base class for headless GDScript test suites in SPF Clicker.

var passed_tests: int = 0
var failed_tests: int = 0
var assertion_count: int = 0

var _current_test_failed: bool = false
var _current_test_name: String = ""


## Override to set up per-test state before each test method runs.
func before_each() -> void:
	pass


## Override to clean up per-test state and free temporary nodes after each test method.
func after_each() -> void:
	pass


## Discovers and executes all `test_*` methods on this instance in alphabetical order.
func run_suite(suite_label: String) -> bool:
	var test_names: Array[String] = []
	for method_info: Dictionary in get_method_list():
		var m_name: String = str(method_info.get("name", ""))
		if m_name.begins_with("test_"):
			test_names.append(m_name)
	test_names.sort()

	for method_name: String in test_names:
		_current_test_failed = false
		_current_test_name = "%s::%s" % [suite_label, method_name]
		await before_each()
		await call(method_name)
		await after_each()
		if _current_test_failed:
			failed_tests += 1
			printerr("[FAIL] %s" % _current_test_name)
		else:
			passed_tests += 1
			print("[PASS] %s" % _current_test_name)

	return failed_tests == 0 and passed_tests > 0


## Asserts that `condition` is true.
func assert_true(condition: bool, msg: String = "") -> void:
	assertion_count += 1
	if not condition:
		_fail_assertion("Expected true, got false", msg)


## Asserts that `condition` is false.
func assert_false(condition: bool, msg: String = "") -> void:
	assertion_count += 1
	if condition:
		_fail_assertion("Expected false, got true", msg)


## Asserts that `actual == expected`.
func assert_eq(actual: Variant, expected: Variant, msg: String = "") -> void:
	assertion_count += 1
	if actual != expected:
		_fail_assertion("Expected %s, got %s" % [str(expected), str(actual)], msg)


## Asserts that `actual != unexpected`.
func assert_ne(actual: Variant, unexpected: Variant, msg: String = "") -> void:
	assertion_count += 1
	if actual == unexpected:
		_fail_assertion("Expected value not equal to %s" % str(unexpected), msg)


## Asserts that `actual` is within `tolerance` of `expected`.
func assert_approx(actual: float, expected: float, tolerance: float = 0.001, msg: String = "") -> void:
	assertion_count += 1
	if absf(actual - expected) > tolerance:
		_fail_assertion("Expected %f (+/- %f), got %f" % [expected, tolerance, actual], msg)


## Asserts that `actual > threshold`.
func assert_gt(actual: float, threshold: float, msg: String = "") -> void:
	assertion_count += 1
	if not (actual > threshold):
		_fail_assertion("Expected > %f, got %f" % [threshold, actual], msg)


## Asserts that `actual >= threshold`.
func assert_gte(actual: float, threshold: float, msg: String = "") -> void:
	assertion_count += 1
	if not (actual >= threshold):
		_fail_assertion("Expected >= %f, got %f" % [threshold, actual], msg)


## Asserts that `value` is not null.
func assert_not_null(value: Variant, msg: String = "") -> void:
	assertion_count += 1
	if value == null:
		_fail_assertion("Expected non-null value, got null", msg)


## Asserts that `value` is null.
func assert_null(value: Variant, msg: String = "") -> void:
	assertion_count += 1
	if value != null:
		_fail_assertion("Expected null, got %s" % str(value), msg)


func _fail_assertion(detail: String, msg: String) -> void:
	_current_test_failed = true
	if msg.is_empty():
		printerr("  ASSERTION FAILED (%s): %s" % [_current_test_name, detail])
	else:
		printerr("  ASSERTION FAILED (%s): %s — %s" % [_current_test_name, msg, detail])
