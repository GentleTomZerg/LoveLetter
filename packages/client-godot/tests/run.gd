## Zero-addon headless test runner.
##
## Discovers `tests/test_*.gd` (excluding `test_case.gd`), runs every
## zero-argument `test_*` method on a fresh instance of the test script, and
## exits 0 only when every test passed with at least one assertion.
##
## Run: godot --headless --path packages/client-godot --script res://tests/run.gd
extends SceneTree

const TESTS_DIR := "res://tests"
const BASE_TEST := "res://tests/test_case.gd"
const TEST_PREFIX := "test_"

func _initialize() -> void:
	quit(_run_all())

func _run_all() -> int:
	if load(BASE_TEST) == null:
		printerr("runner: missing %s" % BASE_TEST)
		return 1

	var passed := 0
	var failed := 0
	var total_assertions := 0
	for path in _discover_test_files():
		var script := load(path) as Script
		if script == null:
			printerr("  FAIL  %s (could not load)" % path)
			failed += 1
			continue
		for method_name in _test_methods(script):
			var test_case = script.new()
			test_case.begin_test(method_name)
			test_case.call(method_name)
			total_assertions += test_case.assertions
			var case_failures: Array = test_case.failures
			var label := "%s::%s" % [path.get_file().get_basename(), method_name]
			if case_failures.is_empty() and test_case.assertions > 0:
				print("  PASS  %s" % label)
				passed += 1
			else:
				print("  FAIL  %s" % label)
				if case_failures.is_empty():
					print("        no assertions recorded")
				for failure in case_failures:
					print("        %s" % failure)
				failed += 1

	print("%d passed, %d failed, %d assertions" % [passed, failed, total_assertions])
	return 1 if failed > 0 else 0

func _discover_test_files() -> Array[String]:
	var files: Array[String] = []
	var dir := DirAccess.open(TESTS_DIR)
	if dir == null:
		printerr("runner: cannot open %s" % TESTS_DIR)
		return files
	for file_name in dir.get_files():
		if not file_name.begins_with(TEST_PREFIX):
			continue
		if not file_name.ends_with(".gd"):
			continue
		if file_name == BASE_TEST.get_file():
			continue
		files.append("%s/%s" % [TESTS_DIR, file_name])
	files.sort()
	return files

func _test_methods(script: Script) -> Array[String]:
	var names: Array[String] = []
	for info in script.get_script_method_list():
		var method_name: String = info["name"]
		if method_name.begins_with(TEST_PREFIX) and (info["args"] as Array).is_empty():
			names.append(method_name)
	names.sort()
	return names
