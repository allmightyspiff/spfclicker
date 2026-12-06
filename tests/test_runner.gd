extends Node
## Headless test suite runner for SPF Clicker.

const TEST_DIRS: Array[String] = [
	"res://tests/unit",
	"res://tests/integration",
]


func _ready() -> void:
	await _run_all()


func _run_all() -> void:
	var suite_paths: Array[String] = _resolve_suite_paths()
	if suite_paths.is_empty():
		printerr("TEST_SUITE_FAILED: No test files found")
		get_tree().quit(1)
		return

	var total_passed: int = 0
	var total_failed: int = 0
	var total_assertions: int = 0
	var suites_run: int = 0
	var any_suite_failed: bool = false

	for suite_path: String in suite_paths:
		var script_res: Resource = load(suite_path)
		if script_res == null or not (script_res is GDScript):
			printerr("TEST_SUITE_FAILED: Could not load GDScript: %s" % suite_path)
			any_suite_failed = true
			continue

		var gd_script: GDScript = script_res as GDScript
		var instance: Variant = gd_script.new()
		if not (instance is SpfTestCase):
			printerr("TEST_SUITE_FAILED: %s does not extend SpfTestCase" % suite_path)
			if instance is Node:
				(instance as Node).free()
			any_suite_failed = true
			continue

		var suite: SpfTestCase = instance as SpfTestCase
		suite.name = suite_path.get_file().get_basename()
		add_child(suite)
		var ok: bool = await suite.run_suite(suite_path)
		total_passed += suite.passed_tests
		total_failed += suite.failed_tests
		total_assertions += suite.assertion_count
		suites_run += 1
		if not ok:
			any_suite_failed = true

		remove_child(suite)
		suite.free()

	print("=== TEST SUMMARY: %d passed, %d failed, %d assertions across %d suites ===" % [
		total_passed,
		total_failed,
		total_assertions,
		suites_run,
	])

	if any_suite_failed or total_failed > 0 or total_passed == 0:
		printerr("TEST_SUITE_FAILED")
		get_tree().quit(1)
		return

	print("TEST_SUITE_PASSED")
	get_tree().quit(0)


func _resolve_suite_paths() -> Array[String]:
	var cli_args: PackedStringArray = OS.get_cmdline_user_args()
	var paths: Array[String] = []
	if not cli_args.is_empty():
		for arg: String in cli_args:
			if arg.ends_with(".gd"):
				paths.append(arg)
		paths.sort()
		return paths

	for dir_path: String in TEST_DIRS:
		var dir: DirAccess = DirAccess.open(dir_path)
		if dir == null:
			continue
		var entries: PackedStringArray = dir.get_files()
		var local_files: Array[String] = []
		for file_name: String in entries:
			if file_name.begins_with("test_") and file_name.ends_with(".gd"):
				local_files.append("%s/%s" % [dir_path, file_name])
		local_files.sort()
		paths.append_array(local_files)

	return paths
