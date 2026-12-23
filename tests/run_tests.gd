extends Node
## Headless test runner (run_tests.tscn), the same idea as Cryptide's. From the project folder:
##
##   godot --headless --path . --import
##   godot --headless --fixed-fps 60 --path . res://tests/run_tests.tscn
##
## or tools/run_tests.sh, which does both. Runs every test_* method of every script in UNIT_DIR and
## exits with 1 when anything fails. Any engine error or warning during a test also fails it, and so
## does a test script that fails to load, or a run where no test ran.
## --fixed-fps 60 makes every frame last exactly 1/60 s, so animations take the same frames always.

const UNIT_DIR: String = "res://tests/unit/"
## A test still running after this many frames (a minute of game time) is stuck, waiting for
## something that never comes. Without a limit the run would hang and name no culprit.
const MAX_FRAMES: int = 3600


## Collects the engine's errors (script errors, push_error…).
class ErrorCollector:
	extends Logger
	var _mutex: Mutex = Mutex.new()
	var _errors: Array[String] = []

	func _log_error(
		_function: String,
		file: String,
		line: int,
		code: String,
		rationale: String,
		_editor_notify: bool,
		_error_type: int,
		_script_backtraces: Array[ScriptBacktrace]
	) -> void:
		_mutex.lock()
		_errors.append("%s (%s:%d)" % [rationale if rationale != "" else code, file, line])
		_mutex.unlock()

	## The errors since the last call.
	func take() -> Array[String]:
		_mutex.lock()
		var taken: Array[String] = _errors.duplicate()
		_errors.clear()
		_mutex.unlock()

		return taken


var _errors: ErrorCollector = ErrorCollector.new()
var _count: int = 0
## The test being run, and for how many frames.
var _current: String = ""
var _frames: int = 0


func _ready() -> void:
	_run.call_deferred()


func _process(_delta: float) -> void:
	_frames += 1
	if _frames > MAX_FRAMES:
		printerr("FAIL %s: still running after %d frames" % [_current, MAX_FRAMES])
		get_tree().quit(1)


func _run() -> void:
	OS.add_logger(_errors)
	var failures: Array[String] = []
	var files: PackedStringArray = DirAccess.get_files_at(UNIT_DIR)
	files.sort()
	for file: String in files:
		if file.ends_with(".gd"):
			failures.append_array(await _run_file(file))
	if _count == 0:
		failures.append("no test ran (is %s empty?)" % UNIT_DIR)
	OS.remove_logger(_errors)

	for failure: String in failures:
		printerr("FAIL ", failure)
	print("%d tests, %d failure(s)" % [_count, failures.size()])
	get_tree().quit(0 if failures.is_empty() else 1)


func _run_file(file: String) -> Array[String]:
	# A script that doesn't compile must fail the run, not abort it: calling new() on it would stop
	# this function silently.
	var script: GDScript = load(UNIT_DIR + file) as GDScript
	if script == null or not script.can_instantiate():
		return ["%s: the test script failed to load. %s" % [file, "; ".join(_errors.take())]]
	var test: TestCase = script.new() as TestCase
	if test == null:
		return ["%s: does not extend TestCase" % file]

	test.tree = get_tree()
	for method: Dictionary in script.get_script_method_list():
		var method_name: String = method["name"]
		if not method_name.begins_with("test_"):
			continue
		test.current_test = "%s:%s" % [file, method_name]
		_current = test.current_test
		_frames = 0
		await test.before_each()
		await test.call(method_name)
		# A test that ended on a signal is still inside it, and can't free who sent it yet.
		await get_tree().process_frame
		await test.after_each()
		for error: String in _errors.take():
			test.failures.append("%s: engine error: %s" % [test.current_test, error])
		_count += 1

	return test.failures
