extends SceneTree
## Runs every test file in res://tests/unit (named test_*.gd), headless.
## Usage: Godot_console.exe --headless --path game -s res://tests/run_tests.gd [-- --filter=text]
## Exits with code 1 if any test fails.

const TEST_DIR := "res://tests/unit"


## Catches engine and script errors (SCRIPT ERROR, push_error) while a test runs,
## so a test that crashes halfway counts as failed instead of silently passing.
class ErrorCounter extends Logger:
	var count := 0
	var messages := PackedStringArray()
	var _mutex := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		_mutex.lock()
		count += 1
		var text := rationale if rationale != "" else code
		messages.append("%s (%s:%d in %s)" % [text, file, line, function])
		_mutex.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass


func _initialize() -> void:
	var args := CmdArgs.parse(OS.get_cmdline_user_args())
	var filter := str(args.get("filter", ""))
	var errors := ErrorCounter.new()
	OS.add_logger(errors)

	var total := 0
	var failed := 0
	var started := Time.get_ticks_msec()
	for path in _test_files():
		var script: GDScript = load(path)
		if script == null or not script.can_instantiate():
			print("FAIL  %s does not load" % path)
			failed += 1
			total += 1
			continue
		var names := PackedStringArray()
		for method in script.get_script_method_list():
			var method_name: String = method["name"]
			if method_name.begins_with("test_") and not names.has(method_name):
				names.append(method_name)
		names.sort()
		for method_name in names:
			var label := "%s :: %s" % [path.get_file().get_basename(), method_name]
			if filter != "" and not label.contains(filter):
				continue
			total += 1
			var errors_before := errors.count
			var test: TestCase = script.new()
			test.call(method_name)
			var new_errors := errors.messages.slice(errors_before)
			if test.failures.is_empty() and new_errors.is_empty() and test.checks > 0:
				print("ok    %s" % label)
				continue
			failed += 1
			print("FAIL  %s" % label)
			for failure in test.failures:
				print("        %s" % failure)
			for message in new_errors:
				print("        engine error: %s" % message)
			if test.checks == 0 and new_errors.is_empty():
				print("        the test made no checks")

	OS.remove_logger(errors)
	var seconds := (Time.get_ticks_msec() - started) / 1000.0
	print("")
	if failed == 0:
		print("All %d tests passed (%.1f s)." % [total, seconds])
	else:
		print("%d of %d tests FAILED (%.1f s)." % [failed, total, seconds])
	quit(1 if failed > 0 or total == 0 else 0)


func _test_files() -> PackedStringArray:
	var out := PackedStringArray()
	var dir := DirAccess.open(TEST_DIR)
	if dir == null:
		print("No test directory at %s" % TEST_DIR)
		return out
	for file in dir.get_files():
		if file.begins_with("test_") and file.ends_with(".gd"):
			out.append(TEST_DIR.path_join(file))
	out.sort()
	return out
