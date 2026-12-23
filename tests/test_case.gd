class_name TestCase
extends RefCounted
## Base of every test script in res://tests/unit/. run_tests.gd calls each method whose name starts
## with "test_", between `before_each()` and `after_each()`. Failed checks are collected, not
## thrown, so one run lists every problem.

var failures: Array[String] = []
## Name of the test being run, for the failure messages.
var current_test: String = ""
## For tests that need the scene tree (frames, scenes).
var tree: SceneTree


func before_each() -> void:
	pass


func after_each() -> void:
	pass


## Waits `count` frames (1/60 s each with --fixed-fps 60).
func frames(count: int) -> void:
	for i: int in count:
		await tree.process_frame


func assert_true(condition: bool, message: String = "") -> void:
	if not condition:
		_fail("expected true. %s" % message)


func assert_false(condition: bool, message: String = "") -> void:
	if condition:
		_fail("expected false. %s" % message)


## Also compares types: 1 is not 1.0.
func assert_eq(actual: Variant, expected: Variant, message: String = "") -> void:
	if typeof(actual) != typeof(expected) or actual != expected:
		_fail("expected %s, got %s. %s" % [var_to_str(expected), var_to_str(actual), message])


func _fail(text: String) -> void:
	failures.append("%s: %s" % [current_test, text])
