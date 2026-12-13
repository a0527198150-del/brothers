extends SceneTree
## Debug capture tool: opens a scene, waits some frames and saves a PNG of the window, then quits.
## xvfb-run ... godot --path . --rendering-driver opengl3 -s res://world/slice/slice_capture.gd --
##     --scene=res://ui/menus/new_game.tscn --out=/abs/path.png [--frames=30]

const DEFAULT_FRAMES: int = 30


func _initialize() -> void:
	var scene_path: String = ""
	var out_path: String = ""
	var frames: int = DEFAULT_FRAMES
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--scene="):
			scene_path = arg.get_slice("=", 1)
		elif arg.begins_with("--out="):
			out_path = arg.get_slice("=", 1)
		elif arg.begins_with("--frames="):
			frames = arg.get_slice("=", 1).to_int()
	_run(scene_path, out_path, frames)


func _run(scene_path: String, out_path: String, frames: int) -> void:
	await process_frame
	change_scene_to_file(scene_path)
	for i: int in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	print("SLICE_CAPTURE %s %d" % [out_path, image.save_png(out_path)])
	quit(0)
