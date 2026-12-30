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
		n += 1
	get_tree().quit()
