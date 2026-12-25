## Base class for the zero-addon headless test suite.
##
## A test file extends this script and declares zero-argument methods named
## `test_*`. Assertions record failures instead of halting, so one test shows
## every problem it found. The runner (`tests/run.gd`) fails the process when
## any assertion fails or a test asserts nothing.
extends RefCounted

## Failure lines recorded so far (prefixed with the test name once begun).
var failures: Array[String] = []
## How many assertions the current test has made.
var assertions: int = 0

var _test_name: String = ""

## Called by the runner before each test method.
func begin_test(test_name: String) -> void:
	_test_name = test_name
	assertions = 0
	failures = []

## Records a failure without stopping the test.
func fail(message: String) -> void:
	assertions += 1
	_record(message)

func assert_true(condition: bool, message: String = "") -> void:
	assertions += 1
	if not condition:
		_record(_with_message("expected true", message))

func assert_false(condition: bool, message: String = "") -> void:
	assertions += 1
	if condition:
		_record(_with_message("expected false", message))

func assert_eq(actual: Variant, expected: Variant, message: String = "") -> void:
	assertions += 1
	if actual != expected:
		_record(_with_message("expected %s, got %s" % [_show(expected), _show(actual)], message))

func assert_ne(actual: Variant, unexpected: Variant, message: String = "") -> void:
	assertions += 1
	if actual == unexpected:
		_record(_with_message("expected not %s" % _show(unexpected), message))

func assert_contains(container: Variant, needle: Variant, message: String = "") -> void:
	assertions += 1
	var found := false
	if container is String:
		found = container.contains(str(needle))
	elif container is Array or container is Dictionary:
		found = container.has(needle)
	if not found:
		_record(_with_message("expected %s to contain %s" % [_show(container), _show(needle)], message))

func _record(message: String) -> void:
	var prefix := "%s: " % _test_name if _test_name != "" else ""
	failures.append(prefix + message)

func _with_message(base: String, message: String) -> String:
	return base if message == "" else "%s (%s)" % [base, message]

func _show(value: Variant) -> String:
	if value is String:
		return "\"%s\"" % value
	return str(value)
