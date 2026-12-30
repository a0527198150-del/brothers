extends SceneTree
## Launcher of the officers' play tests (the scenarios need the autoloads, so they are loaded after start):
##   godot --headless --fixed-fps 30 --path . -s res://tests/play/play_officers.gd -- [filter]


func _initialize() -> void:
	_start.call_deferred()


func _start() -> void:
	for i: int in 3:
		await process_frame
	var script: GDScript = load("res://tests/play/officers_scenarios.gd") as GDScript
	if script == null or not script.can_instantiate():
		quit(1)
		return
	root.add_child(script.new() as Node)
