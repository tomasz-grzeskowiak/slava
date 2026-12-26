extends SceneTree
## Minimal test runner (no add-ons needed).
## Run: godot --headless --path . -s res://tests/run_tests.gd
## One file only: add  -- --file=test_roads    One test only: --test=test_a_road_can_be_drawn
## Every tests/test_*.gd file extends tests/test_case.gd; every method whose
## name starts with "test_" is one test. Exit code 0 = all passed.
## A script error ends a test function early, before its checks, so any error that
## Godot reports while a test runs counts as a failure too.


class ErrorCatcher:
	extends Logger
	var errors: Array[String] = []
	var _lock := Mutex.new()

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		_lock.lock()
		errors.append("%s (%s:%d)" % [rationale if rationale != "" else code, file, line])
		_lock.unlock()


## The tests start with the first frame, when the tree is alive: connections need that.
func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var files: Array[String] = []
	var only := ""
	for f in DirAccess.get_files_at("res://tests"):
		if f.begins_with("test_") and f.ends_with(".gd"):
			files.append("res://tests/" + f)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--file="):
			files = files.filter(func(f): return f.get_file().get_basename() == arg.trim_prefix("--file="))
		elif arg.begins_with("--test="):
			only = arg.trim_prefix("--test=")
	files.sort()
	var catcher := ErrorCatcher.new()
	OS.add_logger(catcher)
	var passed := 0
	var failed := 0
	for path in files:
		catcher.errors.clear()
		var script: GDScript = load(path)
		if not catcher.errors.is_empty():  # a file that does not load has no tests to fail
			failed += 1
			print("  FAIL %s\n       - %s" % [path.get_file(), "\n       - ".join(catcher.errors)])
			continue
		for m in script.get_script_method_list():
			var method: String = m["name"]
			if not method.begins_with("test_") or (only != "" and method != only):
				continue
			var case = script.new()
			case.tree = self
			catcher.errors.clear()
			case.before_each()
			case.call(method)
			case.after_each()
			for error in catcher.errors:
				case.failures.append("script error: " + error)
			if case.failures.is_empty():
				passed += 1
				print("  ok   %s :: %s" % [path.get_file(), method])
			else:
				failed += 1
				print("  FAIL %s :: %s" % [path.get_file(), method])
				for msg in case.failures:
					print("       - " + msg)
	print("\n%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)
