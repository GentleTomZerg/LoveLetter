extends "res://tests/test_case.gd"

## A failing assertion must be recorded (not ignored), so the runner can fail
## the process loudly. This checks the base class's public assertion surface.

const TestCaseScript = preload("res://tests/test_case.gd")

func test_passing_assertions_record_no_failures() -> void:
	var case = TestCaseScript.new()
	case.begin_test("demo")
	case.assert_true(true)
	case.assert_false(false)
	case.assert_eq(1, 1)
	case.assert_ne("a", "b")
	assert_eq(case.failures.size(), 0)
	assert_eq(case.assertions, 4)

func test_failing_assertions_record_one_failure_each() -> void:
	var case = TestCaseScript.new()
	case.begin_test("demo")
	case.assert_true(false, "boom")
	assert_eq(case.failures.size(), 1)
	assert_contains(case.failures[0], "expected true (boom)")
	case.assert_eq(1, 2)
	assert_eq(case.failures.size(), 2)
	case.assert_ne("a", "a")
	assert_eq(case.failures.size(), 3)
	case.fail("explicit")
	assert_eq(case.failures.size(), 4)
	assert_contains(case.failures[3], "explicit")

func test_begin_test_starts_a_clean_record() -> void:
	var case = TestCaseScript.new()
	case.begin_test("first")
	case.fail("stale")
	case.begin_test("second")
	assert_eq(case.failures.size(), 0)
	assert_eq(case.assertions, 0)
