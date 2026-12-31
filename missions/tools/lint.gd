extends SceneTree
## Author's tool: finds the mistakes of mission scripts without playing them (MissionLint).
##   godot --headless --path . -s res://missions/tools/lint.gd -- m_1_4 m_1_5        these (or: all)
##   ... -- all --no-world        only the script and the texts (2 seconds; without it the world is built too)
## Exit code 0 = nothing found.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var manager: Node = root.get_node(^"MissionManager")
	var lint: GDScript = load("res://missions/tools/mission_lint.gd") as GDScript
	var ids: Array[StringName] = []
	var with_world: bool = true
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--no-world":
			with_world = false
		elif arg == "all":
			for kind: StringName in [&"story", &"side", &"spy", &"partner"]:
				ids.append_array(manager.call(&"get_mission_ids_of", kind))
		else:
			ids.append(StringName(arg))
	var world: Node3D = null
	if with_world:
		world = (load("res://world/game/game_world.tscn") as PackedScene).instantiate() as Node3D
		world.set(&"show_briefing", false)
		world.set(&"capture_mouse", false)
		root.add_child(world)
		for i: int in 5:
			await physics_frame
	var count: int = 0
	for id: StringName in ids:
		var lines: Array[String] = lint.call(&"check", id)
		if world != null:
			# The buildings of the mission stand, so that people inside them have a floor.
			var places: Node = world.get_tree().get_first_node_in_group(&"landmark_manager")
			for landmark_id: StringName in lint.call(&"get_landmarks", id):
				if places != null and bool(places.call(&"has_landmark", landmark_id)):
					places.call(&"require", landmark_id, true)
			await physics_frame
			await physics_frame
			lines.append_array(lint.call(&"check_world", id, world))
		count += lines.size()
		for line: String in lines:
			print(line)
		if lines.is_empty():
			print("%s: fine" % id)
	print("== %d missions, %d findings ==" % [ids.size(), count])
	quit(0 if count == 0 else 1)
