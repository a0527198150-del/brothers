extends SceneTree
## Minimal test runner (no addons). Loads every res://tests/unit/test_*.gd, runs its test_*() methods
## and quits with exit code 0 (all passed) or 1 (a failure or a script that did not load).
##   godot --headless --path . -s res://tests/run_tests.gd
##   godot --headless --path . -s res://tests/run_tests.gd -- input      (only files/tests containing "input")
## Run "godot --headless --path . --import" first on a fresh checkout.

const TEST_DIR: String = "res://tests/unit/"
const TEST_PREFIX: String = "test_"
const SCRIPT_EXTENSION: String = ".gd"
## Frames to wait before the first test, so every autoload has run _ready().
const WARMUP_FRAMES: int = 2
## "--shard=1/4" runs every fourth test file (see tools/ci/test_parallel.sh).
const SHARD_ARG: String = "--shard="
## "--dir=res://tests/play/cars/" runs the long simulations there instead (with --fixed-fps 60).
const DIR_ARG: String = "--dir="

var _passed: int = 0
var _failed: int = 0
var _shard_index: int = 0
var _shard_count: int = 1
var _failed_names: Array[String] = []
var _dir: String = TEST_DIR


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for i: int in WARMUP_FRAMES:
		await process_frame
	var name_filter: String = ""
	var user_args: PackedStringArray = OS.get_cmdline_user_args()
	for arg: String in user_args:
		if arg.begins_with(SHARD_ARG):
			var parts: PackedStringArray = arg.trim_prefix(SHARD_ARG).split("/")
			_shard_index = parts[0].to_int()
			_shard_count = maxi(1, parts[1].to_int())
		elif arg.begins_with(DIR_ARG):
			_dir = arg.trim_prefix(DIR_ARG)
		else:
			name_filter = arg
	print("== Tests (Godot %s) ==" % Engine.get_version_info()["string"])
	var files: Array[String] = _list_test_files()
	for i: int in files.size():
		if i % _shard_count != _shard_index:
			continue
		var file_name: String = files[i]
		await _run_file(_dir + file_name, name_filter)
	print("== %d passed, %d failed ==" % [_passed, _failed])
	for failed_name: String in _failed_names:
		print("   FAILED: %s" % failed_name)
	quit(1 if _failed > 0 else 0)


func _list_test_files() -> Array[String]:
	var files: Array[String] = []
	for file_name: String in DirAccess.get_files_at(_dir):
		if file_name.begins_with(TEST_PREFIX) and file_name.ends_with(SCRIPT_EXTENSION):
			files.append(file_name)
	files.sort()
	return files


func _run_file(path: String, name_filter: String) -> void:
	var script: GDScript = load(path) as GDScript
	if script == null or not script.can_instantiate():
		_record(path, ["script did not load or has errors"])
		return
	var instance: Object = script.new()
	var suite: TestCase = instance as TestCase
	if suite == null:
		_record(path, ["script does not extend TestCase"])
		return
	root.add_child(suite)
	for method: Dictionary in script.get_script_method_list():
		var method_name: String = method["name"]
		if not method_name.begins_with(TEST_PREFIX):
			continue
		var full_name: String = "%s::%s" % [path.get_file().get_basename(), method_name]
		if not name_filter.is_empty() and not full_name.contains(name_filter):
			continue
		suite.failures.clear()
		suite.before_each()
		await suite.call(method_name)
		suite.after_each()
		_record(full_name, suite.failures.duplicate())
	suite.queue_free()
	await process_frame


func _record(full_name: String, failures: Array) -> void:
	if failures.is_empty():
		_passed += 1
		print("  PASS  %s" % full_name)
		return
	_failed += 1
	_failed_names.append(full_name)
	print("  FAIL  %s" % full_name)
	for failure: Variant in failures:
		print("        - %s" % str(failure))
