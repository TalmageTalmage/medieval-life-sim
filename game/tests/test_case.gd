class_name TestCase
extends RefCounted
## Base for unit tests. Each method whose name starts with "test_" is one test,
## run on a fresh instance by tests/run_tests.gd. A test fails if any check
## fails, if it makes no checks at all, or if the engine logs an error while it runs.

var failures := PackedStringArray()
var checks := 0


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)


func assert_true(condition: bool, message: String = "") -> void:
	check(condition, "expected true. %s" % message)


func assert_false(condition: bool, message: String = "") -> void:
	check(not condition, "expected false. %s" % message)


func assert_eq(actual: Variant, expected: Variant, message: String = "") -> void:
	check(_same(actual, expected), "expected %s, got %s. %s" % [_show(expected), _show(actual), message])


func assert_ne(actual: Variant, unexpected: Variant, message: String = "") -> void:
	check(not _same(actual, unexpected), "expected anything but %s. %s" % [_show(unexpected), message])


func assert_near(actual: float, expected: float, tolerance: float, message: String = "") -> void:
	check(absf(actual - expected) <= tolerance, "expected %s within %s, got %s. %s" % [expected, tolerance, actual, message])


func assert_vec_near(actual: Vector2, expected: Vector2, tolerance: float, message: String = "") -> void:
	check(actual.distance_to(expected) <= tolerance, "expected %s within %s, got %s. %s" % [expected, tolerance, actual, message])


static func _same(a: Variant, b: Variant) -> bool:
	var ta := typeof(a)
	var tb := typeof(b)
	var numeric := [TYPE_INT, TYPE_FLOAT]
	if ta != tb and not (ta in numeric and tb in numeric):
		return false
	return a == b


static func _show(value: Variant) -> String:
	var text := var_to_str(value)
	if text.length() > 200:
		text = text.substr(0, 200) + "..."
	return text
