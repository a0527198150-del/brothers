extends Node
## Pictures of landmarks in the real GameWorld (see world_shot.gd). Runs inside the tree, with the autoloads.

const WORLD: String = "res://world/game/game_world.tscn"
const SETTLE_FRAMES: int = 40


func _ready() -> void:
	var args: Dictionary = {}
	for a: String in OS.get_cmdline_user_args():
		args[a.trim_prefix("--").get_slice("=", 0)] = a.substr(a.find("=") + 1) if a.contains("=") else "1"
	run.call_deferred(args)


func run(args: Dictionary) -> void:
	TimeWeather.set_clock_paused(true)
	if args.has("quality"):
		GameState.apply_quality_level(int(args["quality"]))
	var world: Node = (load(WORLD) as PackedScene).instantiate()
	add_child(world)
	for q: int in 8:
		await get_tree().process_frame
	var player: Node3D = world.get(&"player")
	var manager: LandmarkManager = LandmarkManager.find(get_tree())
	manager.threaded = false
	TimeWeather.set_night(bool(args.has("night")))
	TimeWeather.push_shader_globals(true)
	var cam: Camera3D = Camera3D.new()
	cam.fov = float(args.get("fov", "70"))
	cam.far = 1200.0
	add_child(cam)
	(world.get(&"hud_root") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	var n: int = 0
	for shot: String in str(args.get("cam", "")).split(";", false):
		var v: PackedStringArray = shot.split(",")
		var from: Vector3 = Vector3(float(v[0]), float(v[1]), float(v[2]))
		var to: Vector3 = Vector3(float(v[3]), float(v[4]), float(v[5]))
		player.global_position = Vector3(from.x, 0.3 if from.y > 4.0 else maxf(from.y - 1.6, -4.0), from.z)
		player.set_physics_process(false)
		player.visible = false
		for q: int in SETTLE_FRAMES:
			await get_tree().process_frame
		cam.look_at_from_position(from, to)
		cam.make_current()
		for layer: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
			(layer as CanvasLayer).visible = false
		for q2: int in 4:
			await get_tree().process_frame
		var path: String = "%s_%d.png" % [str(args.get("out", "/tmp/world")), n]
		get_viewport().get_texture().get_image().save_png(path)
		print("WORLD_SHOT %s draws=%d prims=%d" % [path, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		if args.has("count"):
			_print_count(world, cam)
		n += 1
	get_tree().quit()


## Surfaces in view per part of the world (without the shadow pass): which building costs how many draw calls.
static func _print_count(world: Node, cam: Camera3D) -> void:
	var planes: Array[Plane] = cam.get_frustum()
	var by_part: Dictionary = {}
	for node: Node in world.find_children("*", "GeometryInstance3D", true, false):
		var gi: GeometryInstance3D = node as GeometryInstance3D
		if not gi.is_visible_in_tree():
			continue
		var box: AABB = gi.global_transform * gi.get_aabb()
		if gi.visibility_range_end > 0.0 and box.get_center().distance_to(cam.global_position) > gi.visibility_range_end:
			continue
		var out: bool = false
		for pl: Plane in planes:
			if pl.is_point_over(box.get_support(-pl.normal)):
				out = true
				break
		if out:
			continue
		var surfaces: int = 1
		if gi is MeshInstance3D and (gi as MeshInstance3D).mesh != null:
			surfaces = (gi as MeshInstance3D).mesh.get_surface_count()
		elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh != null and (gi as MultiMeshInstance3D).multimesh.mesh != null:
			surfaces = (gi as MultiMeshInstance3D).multimesh.mesh.get_surface_count()
		var tris: int = 0
		if gi is MeshInstance3D and (gi as MeshInstance3D).mesh != null:
			tris = (gi as MeshInstance3D).mesh.get_faces().size() / 3
		elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh != null and (gi as MultiMeshInstance3D).multimesh.mesh != null:
			tris = (gi as MultiMeshInstance3D).multimesh.mesh.get_faces().size() / 3 * (gi as MultiMeshInstance3D).multimesh.instance_count
		var path: PackedStringArray = String(world.get_path_to(gi)).split("/")
		var key: String = "/".join(path.slice(0, mini(4, path.size() - 1)))
		var sum: Vector2i = by_part.get(key, Vector2i.ZERO)
		by_part[key] = sum + Vector2i(surfaces, tris)
	var keys: Array = by_part.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return (by_part[a] as Vector2i).x > (by_part[b] as Vector2i).x)
	for k: String in keys.slice(0, 40):
		print("   %4d surfaces %7d triangles  %s" % [(by_part[k] as Vector2i).x, (by_part[k] as Vector2i).y, k])
