extends Node
## The work of reach_check.gd (a node, so the autoloads exist when this script is compiled).

var _args: Dictionary = {}


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--") and a.contains("="):
			var kv: PackedStringArray = a.substr(2).split("=", true, 1)
			_args[kv[0]] = kv[1]
	_run.call_deferred()


func _run() -> void:
	var paths: Array[String] = []
	if _args.has("landmark"):
		for p: String in str(_args["landmark"]).split(","):
			paths.append(p)
	if _args.has("all"):
		var dir: String = str(_args["all"])
		for f: String in DirAccess.get_files_at(dir):
			if f.ends_with(".gd"):
				paths.append(dir.path_join(f))
	var failed: int = 0
	for path: String in paths:
		var script: GDScript = load(path) as GDScript
		var node: Object = script.new()
		if not (node is Landmark):
			if node is Node:
				(node as Node).free()
			continue
		var lm: Landmark = node as Landmark
		var ground: StaticBody3D = ReachFlood.make_ground(script, script.call(&"get_size"))
		add_child(ground)
		add_child(lm)
		var open_states: Dictionary = script.call(&"get_open_states")
		for key: StringName in open_states.keys():
			lm.set_state(key, open_states[key])
		await get_tree().physics_frame
		await get_tree().physics_frame
		var r: Dictionary = ReachFlood.check_landmark(lm)
		print("REACH %s %s: %d cells, %d spots, %d ms%s" % ["ok  " if r["ok"] else "FAIL", path.get_file(), r["reached"], r["spots"], r["ms"],
				"" if r["ok"] else ", NOT reached: %s" % str(r["missing"])])
		if not bool(r["ok"]):
			failed += 1
		if _args.has("map"):
			_print_map(lm)
		remove_child(lm)
		lm.free()
		remove_child(ground)
		ground.free()
		await get_tree().physics_frame
	get_tree().quit(1 if failed > 0 else 0)


## Reached cells per storey as text ("." = reached, letters = spots).
func _print_map(lm: Landmark) -> void:
	var script: GDScript = lm.get_script() as GDScript
	var size: Vector2 = script.call(&"get_size")
	var spots: Dictionary = script.call(&"get_spots")
	var flood: ReachFlood = ReachFlood.new(lm.get_world_3d().direct_space_state, AABB(Vector3(-size.x * 0.5 - 6.0, 0.0, -size.y - 6.0), Vector3(size.x + 12.0, 0.0, size.y + 12.0)))
	for d: LandmarkDoor in lm.get_doors():
		for leaf: Node in d.get_children():
			if leaf is CollisionObject3D:
				flood.ignore.append((leaf as CollisionObject3D).get_rid())
	for link: Dictionary in lm.get_links():
		flood.add_link(link["from"], link["to"])
	flood.run(spots[&"door"])
	var floors: Dictionary = {}
	for index: int in lm.kit.runtime.storeys.keys():
		floors[index] = lm.kit.runtime.storeys[index]["y0"]
	for index2: int in floors.keys():
		var y: float = floors[index2]
		print("-- storey %d (y %.2f)" % [index2, y])
		for cz: int in range(floori((-size.y - 3.0) / ReachFlood.CELL), ceili(3.0 / ReachFlood.CELL)):
			var line: String = ""
			for cx: int in range(floori((-size.x * 0.5 - 3.0) / ReachFlood.CELL), ceili((size.x * 0.5 + 3.0) / ReachFlood.CELL)):
				var ch: String = " "
				for l: int in range(floori((y - 0.3) / ReachFlood.LEVEL_M), floori((y + 1.4) / ReachFlood.LEVEL_M) + 1):
					if flood.reached.has(Vector3i(cx, cz, l)) and absf(flood.reached[Vector3i(cx, cz, l)] - y) < 1.5:
						ch = "." if absf(flood.reached[Vector3i(cx, cz, l)] - y) < 0.3 else ":"
				for id: StringName in spots.keys():
					var s: Vector3 = spots[id]
					if roundi(s.x / ReachFlood.CELL) == cx and roundi(s.z / ReachFlood.CELL) == cz and absf(s.y - y) < 1.0:
						ch = String(id).left(1).to_upper()
				line += ch
			print(line)
