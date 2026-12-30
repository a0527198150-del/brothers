extends SceneTree
## Starts the simulated fire-fights of combat_scenarios.gd (loaded late, after the autoloads exist):
##   godot --headless --fixed-fps 30 --path . -s res://tests/play/run_combat.gd -- [name] [--runs=3] [--log]


func _initialize() -> void:
	_start.call_deferred()


func _start() -> void:
	await process_frame
	var node: Node = (load("res://tests/play/combat_scenarios.gd") as GDScript).new() as Node
	root.add_child(node)
	node.connect(&"finished", _end.bind(node))
	node.call(&"run")


func _end(problems: int, node: Node) -> void:
	node.queue_free()
	for i: int in 10:
		await process_frame
	quit(1 if problems > 0 else 0)
