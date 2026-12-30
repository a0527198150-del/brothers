extends SceneTree
## Checks the ground under every traffic lane of the city: every few metres a ray looks for the collision of the road.
## A hole or a step here would let cars fall or jump. Takes some seconds.
##   godot --headless --path . -s res://tests/play/city_ground.gd
## Exit code 0 = every lane lies on its road.

const STEP_M: float = 3.0
const LOW_M: float = 0.12
const HIGH_M: float = 0.12


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	await process_frame
	var roads: GDScript = load("res://world/roads/city_roads.gd")
	var graph: Object = roads.call(&"get_graph")
	var target: Node3D = Node3D.new()
	root.add_child(target)
	var streamer: Node3D = (load("res://world/streaming/chunk_streamer.gd") as GDScript).new()
	streamer.set(&"use_threads", false)
	streamer.set(&"lamp_lights", 0)
	streamer.set(&"target", target)
	root.add_child(streamer)
	streamer.call(&"load_all_now")
	for c: Vector2i in streamer.call(&"get_loaded_coords"):
		(streamer.call(&"get_chunk", c) as Node).call(&"build_collision_now")
	var bridge: Node3D = (load("res://world/bridges/harbor_bridge.gd") as GDScript).new()
	root.add_child(bridge)
	await physics_frame
	await physics_frame
	var space: PhysicsDirectSpaceState3D = root.world_3d.direct_space_state
	var bad: Dictionary = {}
	var checked: int = 0
	for i: int in int(graph.call(&"get_lane_count")):
		var length: float = (graph.get(&"lane_length") as PackedFloat32Array)[i]
		var off: float = 0.11
		while off <= length - 0.1:
			var p: Vector3 = graph.call(&"sample", i, off)
			off += STEP_M
			checked += 1
			var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(p + Vector3.UP * 2.4, p + Vector3.DOWN * 3.0)
			var hit: Dictionary = space.intersect_ray(q)
			var dy: float = -99.0 if hit.is_empty() else (hit["position"] as Vector3).y - p.y
			if dy < -LOW_M or dy > HIGH_M:
				var link: int = (graph.get(&"lane_link") as PackedInt32Array)[i]
				var name_of: String = str(((graph.get(&"net") as Object).get(&"links") as Array)[link].road.id) if link >= 0 else "junction"
				if not bad.has(name_of):
					bad[name_of] = []
				(bad[name_of] as Array).append([p.round(), snappedf(dy, 0.01)])
	print("== Lane ground: %d points, %d bad ==" % [checked, bad.values().reduce(func(a: int, b: Array) -> int: return a + b.size(), 0)])
	for k: String in bad.keys():
		print("   ", k, ": ", (bad[k] as Array).size(), "  ", (bad[k] as Array).slice(0, 4))
	quit(1 if not bad.is_empty() else 0)
