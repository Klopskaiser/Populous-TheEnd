extends SceneTree

## Runs ONE test file (path after --): godot --headless -s res://tests/diag_one_test.gd -- res://tests/test_x.gd
func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var path: String = args[0] if args.size() > 0 else "res://tests/test_boards.gd"
	var inst: Object = load(path).new()
	seed(TestBase.TEST_SEED)
	for m in inst.get_method_list():
		if String(m.name).begins_with("test_"):
			inst.call(m.name)
	print("passed %d failed %d" % [inst.passed, inst.failed])
	for e in inst.errors:
		print("  * ", e)
	quit(0)
