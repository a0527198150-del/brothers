extends SceneTree
## Debug tool for the world scenes: loads a scene, puts a camera on one of its capture shots,
## waits some frames, saves a PNG and prints draw calls / primitives / objects of the frame.
## Usage (real rendering under xvfb):
##   godot --path . --rendering-driver opengl3 --audio-driver Dummy -s res://world/test/world_capture.gd -- \
##       --scene=res://world/test/stage0_street.tscn --shot=street_day --out=/tmp/world/shot.png [--frames=90]
## --shot=all saves every shot of the scene (out path gets the shot name appended).
## --shadows=0 turns the sun shadows off (scene.set_shadows(false)) to measure the frame without them.

const DEFAULT_FRAMES: int = 90
const CAPTURE_FAR_M: float = 700.0

var _args: Dictionary = {}


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--") and a.contains("="):
			var kv: PackedStringArray = a.substr(2).split("=", true, 1)
			_args[kv[0]] = kv[1]
		elif a.begins_with("--"):
			_args[a.substr(2)] = "1"
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var path: String = _args.get("scene", "res://world/test/stage0_street.tscn")
	var packed: PackedScene = load(path)
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	var shots: Array[Dictionary] = []
	if scene.has_method(&"get_capture_shots"):
		shots = scene.call(&"get_capture_shots")
	var wanted: String = _args.get("shot", "all")
	var frames_text: String = _args.get("frames", str(DEFAULT_FRAMES))
	var frames: int = frames_text.to_int()
	var out: String = _args.get("out", "/tmp/world/shot.png")
	var cam: Camera3D = Camera3D.new()
	cam.cull_mask = Constants.PLAYER_CAMERA_CULL_MASK
	cam.far = CAPTURE_FAR_M
	root.add_child(cam)
	var tw: Node = root.get_node_or_null(^"TimeWeather")
	if _args.get("shadows", "1") == "0" and scene.has_method(&"set_shadows"):
		scene.call(&"set_shadows", false)
	for shot: Dictionary in shots:
		var name: String = shot.get("name", "shot")
		if wanted != "all" and wanted != name:
			continue
		var night: bool = shot.get("night", false)
		var rain: bool = shot.get("rain", false)
		var fog: bool = shot.get("fog", false)
		var wet: float = shot.get("wet", 1.0 if rain else 0.0)
		if tw != null:
			tw.call(&"set_clock_paused", true)
			tw.call(&"set_night", night)
			tw.call(&"set_rain", rain, true)
			tw.call(&"set_fog", fog, true)
			tw.call(&"set_wetness_immediate", wet)
			tw.call(&"push_shader_globals", true)
		if scene.has_method(&"apply_capture_shot"):
			scene.call(&"apply_capture_shot", shot)
		var from_pos: Vector3 = shot["from"]
		var to_pos: Vector3 = shot["to"]
		var fov: float = shot.get("fov", 60.0)
		var cull_mask: int = shot.get("cull_mask", Constants.PLAYER_CAMERA_CULL_MASK)
		var far: float = shot.get("far", CAPTURE_FAR_M)
		cam.global_position = from_pos
		cam.look_at(to_pos, Vector3.UP)
		cam.fov = fov
		cam.cull_mask = cull_mask
		cam.far = far
		cam.current = true
		for k: int in frames:
			await process_frame
		var img: Image = root.get_viewport().get_texture().get_image()
		var file: String = out if wanted != "all" else out.get_basename() + "_" + name + ".png"
		if img != null and not img.is_empty():
			DirAccess.make_dir_recursive_absolute(file.get_base_dir())
			img.save_png(file)
		print("CAPTURE %s -> %s" % [name, file])
		_print_info(name)
	quit(0)


func _print_info(name: String) -> void:
	var draws: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var prims: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var objs: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
	var vmem: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
	print("RENDER_INFO shot=%s draw_calls=%d primitives=%d objects=%d video_mem_mb=%.1f fps=%.1f static_mem_mb=%.1f" % [
		name, draws, prims, objs, float(vmem) / 1048576.0, Engine.get_frames_per_second(),
		float(OS.get_static_memory_usage()) / 1048576.0])
