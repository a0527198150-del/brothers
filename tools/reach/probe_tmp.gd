extends SceneTree
func _initialize() -> void:
	_go.call_deferred()
func _go() -> void:
	await process_frame
	var n: Node = (load("res://tools/reach/probe_tmp_node.gd") as GDScript).new()
	root.add_child(n)
