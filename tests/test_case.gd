class_name TestCase
extends Node
## Base class for unit tests (no addons). Put tests in res://tests/unit/test_*.gd, extend TestCase and
## write methods named test_*(). A test may await (it is a coroutine). Use the assert_* helpers;
## each failed check is recorded and the runner prints it. before_each() / after_each() are optional.
## Run all: godot --headless --path . -s res://tests/run_tests.gd   (filter: append -- name_part)

## Failures of the test that is running now.
var failures: Array[String] = []


## Called by the runner before every test.
func before_each() -> void:
	pass


## Called by the runner after every test (also after a failed one).
func after_each() -> void:
	pass


## Records a failure with [param message].
func fail(message: String) -> void:
	failures.append(message)


## Fails unless [param condition] is true.
func assert_true(condition: bool, message: String = "expected true") -> bool:
	if not condition:
		fail(message)
	return condition


## Fails unless [param condition] is false.
func assert_false(condition: bool, message: String = "expected false") -> bool:
	return assert_true(not condition, message)


## Fails unless [param actual] == [param expected].
func assert_eq(actual: Variant, expected: Variant, message: String = "") -> bool:
	if actual == expected:
		return true
	fail("%s expected <%s> got <%s>" % [message, str(expected), str(actual)])
	return false


## Fails unless the two floats differ by at most [param tolerance].
func assert_near(actual: float, expected: float, tolerance: float, message: String = "") -> bool:
	if absf(actual - expected) <= tolerance:
		return true
	fail("%s expected %f (+/- %f) got %f" % [message, expected, tolerance, actual])
	return false


## Fails if [param value] is null.
func assert_not_null(value: Variant, message: String = "expected a value, got null") -> bool:
	return assert_true(value != null, message)


## True when [param text] has at least one Hebrew letter (U+05D0..U+05EA).
static func has_hebrew_letter(text: String) -> bool:
	for i: int in text.length():
		var code: int = text.unicode_at(i)
		if code >= 0x05D0 and code <= 0x05EA:
			return true
	return false
