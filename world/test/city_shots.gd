extends SceneTree
## Pictures and draw-call numbers of any place in the city, several per run, without the game round it:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy \
##       --resolution 1280x720 -s res://world/test/city_shots.gd -- --quality=low --out=/tmp/shots \
##       --shot=name:1560,1.7,1800:1560,1.7,1700 --shot=roof:1500,60,1900:1600,0,1700:night:wet
## A shot = name : camera x,y,z : look-at x,y,z [: options night, rain, fog, wet, dusk, far=<m>, fov=<deg>, all].
## "all" loads the whole city (aerial views). Prints: draw calls, triangles, objects, video memory.

const SETTLE_FRAMES: int = 24

var _shots: Array[PackedStringArray] = []
var _out: String = "/tmp/city_shots"
var _quality: int = 0


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			_shots.append(a.trim_prefix("--shot=").split(":"))
		elif a.begins_with("--out="):
			_out = a.get_slice("=", 1)
		elif a.begins_with("--quality="):
			_quality = maxi(Constants.QUALITY_IDS.find(StringName(a.get_slice("=", 1))), 0)
	_run.call_deferred()


static func _vec(t: String) -> Vector3:
	var p: PackedStringArray = t.split(",")
	return Vector3(p[0].to_float(), p[1].to_float(), p[2].to_float())


func _run() -> void:
	await process_frame
	root.get_node(^"GameState").call(&"apply_quality_level", _quality)
	var world: Node3D = Node3D.new()
	root.add_child(world)
	# Loaded here and not named above: these scripts use the autoloads, which exist only now.
	world.add_child((load("res://world/generator/world_environment_rig.gd") as GDScript).new() as Node)
	var target: Node3D = Node3D.new()
	world.add_child(target)
	var cam: Camera3D = Camera3D.new()
	cam.cull_mask = Constants.PLAYER_CAMERA_CULL_MASK
	world.add_child(cam)
	var streamer: Node3D = (load("res://world/streaming/chunk_streamer.gd") as GDScript).new() as Node3D
	streamer.set(&"use_threads", false)
	world.add_child(streamer)
	for extra: String in ["res://world/water/water_surface.gd", "res://world/city_frame_runtime.gd"]:
		if ResourceLoader.exists(extra):
			var node: Node3D = (load(extra) as GDScript).new() as Node3D
			world.add_child(node)
	DirAccess.make_dir_recursive_absolute(_out)
	var tw: Node = root.get_node(^"TimeWeather")
	tw.call(&"set_clock_paused", true)
	for s: PackedStringArray in _shots:
		var opts: PackedStringArray = s.slice(3)
		var from: Vector3 = _vec(s[1])
		cam.global_position = from
		cam.look_at(_vec(s[2]), Vector3.UP)
		cam.far = 700.0
		cam.fov = 62.0
		for o: String in opts:
			if o.begins_with("far="):
				cam.far = o.trim_prefix("far=").to_float()
			elif o.begins_with("fov="):
				cam.fov = o.trim_prefix("fov=").to_float()
		cam.current = true
		target.global_position = Vector3(from.x, 0.0, from.z)
		streamer.set(&"target", target)
		if opts.has("all"):
			streamer.call(&"load_all_now")
		else:
			streamer.call(&"load_around_now", target.global_position)
		tw.call(&"set_hour", 22.0 if opts.has("night") else (19.0 if opts.has("dusk") else 12.0))
		tw.call(&"set_rain", opts.has("rain"), true)
		tw.call(&"set_fog", opts.has("fog"), true)
		tw.call(&"set_wetness_immediate", 1.0 if opts.has("wet") or opts.has("rain") else 0.0)
		for k: int in SETTLE_FRAMES:
			await process_frame
		streamer.call(&"update_lod")
		await process_frame
		await process_frame
		var img: Image = root.get_viewport().get_texture().get_image()
		img.save_png("%s/%s.png" % [_out, s[0]])
		print("%s: draw calls %d, triangles %d, objects %d, video %d MB, static %d MB" % [s[0],
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0),
				int(OS.get_static_memory_usage() / 1048576.0)])
	quit(0)
