extends SceneTree
## See combat_pictures.gd.


func _initialize() -> void:
	_start.call_deferred()


func _start() -> void:
	await process_frame
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var node: Node = (load("res://tests/play/combat_pictures.gd") as GDScript).new() as Node
	root.add_child(node)
	node.connect(&"finished", func() -> void: quit(0))
	node.call(&"run", args[0].split(","), args[1] if args.size() > 1 else "/tmp")
