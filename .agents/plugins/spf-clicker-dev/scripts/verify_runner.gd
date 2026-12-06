extends Node


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var failed: bool = false

	if args.is_empty():
		printerr("VERIFY_FAIL: No target paths supplied to verify_runner.gd")
		get_tree().quit(1)
		return

	for target: String in args:
		var res: Resource = ResourceLoader.load(target, "", ResourceLoader.CACHE_MODE_IGNORE)
		if res == null:
			printerr("VERIFY_FAIL: Failed to load resource: " + target)
			failed = true
			continue

		if res is GDScript:
			var gd: GDScript = res as GDScript
			if not gd.can_instantiate() and not gd.is_abstract():
				printerr("VERIFY_FAIL_COMPILE: GDScript cannot be instantiated: " + target)
				failed = true
				continue
		elif res is PackedScene:
			var packed: PackedScene = res as PackedScene
			if not packed.can_instantiate():
				printerr("VERIFY_FAIL_SCENE: PackedScene cannot be instantiated: " + target)
				failed = true
				continue
		elif res is Shader:
			var sh: Shader = res as Shader
			if sh.get_code().is_empty():
				printerr("VERIFY_FAIL_SHADER: Shader code is empty: " + target)
				failed = true
				continue

		print("VERIFY_OK: " + target)

	get_tree().quit(1 if failed else 0)
