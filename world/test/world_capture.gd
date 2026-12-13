extends SceneTree
## Debug tool for the world scenes: loads a scene, puts a camera on one of its capture shots,
## waits some frames, saves a PNG and prints draw calls / primitives / objects of the frame.
## Usage (real rendering under xvfb):
##   godot --path . --rendering-driver opengl3 --audio-driver Dummy -s res://world/test/world_capture.gd -- \
##       --scene=res://world/test/stage0_street.tscn --shot=street_day --out=/tmp/world/shot.png [--frames=90]
## --shot=all saves every shot of the scene (out path gets the shot name appended).
## --shadows=0 turns the sun shadows off (scene.set_shadows(false)) to measure the frame without them.
## --quality=low|medium|high applies that GameState quality preset first (3D scale, MSAA, shadows...).
## --label=1 burns a small label into the bottom-left corner: graphics level, the renderer that really
##   runs, quality preset and window size (level and preset names come from tr()). The label is
##   the only thing added to the picture; it is drawn after the 3D frame, at full window resolution.

const DEFAULT_FRAMES: int = 90
const CAPTURE_FAR_M: float = 700.0
const LABEL_FONT_SIZE: int = 18
const LABEL_MARGIN_PX: float = 12.0
const LABEL_BG: Color = Color(0.0, 0.0, 0.0, 0.55)
const LABEL_SEPARATOR: String = " · "
const LRI: String = "\u2066"
const PDI: String = "\u2069"

var _args: Dictionary = {}
var _label: Label = null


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
	var gs: Node = root.get_node_or_null(^"GameState")
	var quality_id: String = _args.get("quality", "")
	var quality_level: int = -1
	if not quality_id.is_empty():
		quality_level = Constants.QUALITY_IDS.find(StringName(quality_id))
		if quality_level >= 0 and gs != null:
			gs.call(&"apply_quality_level", quality_level)
	if quality_level < 0 and gs != null:
		var current: int = gs.get(&"quality_level")
		quality_level = current
	var path: String = _args.get("scene", "res://world/test/stage0_street.tscn")
	var packed: PackedScene = load(path)
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	var shots: Array[Dictionary] = []
	if scene.has_method(&"get_capture_shots"):
		shots = scene.call(&"get_capture_shots")
	if _args.has("cam_from"):
		# A custom eye-level shot from the command line (for scenes whose own shots are not eye level).
		var cam_name: String = _args.get("cam_name", "custom")
		var from_text: String = _args.get("cam_from", "0,1.7,0")
		var to_text: String = _args.get("cam_to", "0,1.7,-10")
		var fov_text: String = _args.get("cam_fov", "62")
		var night_text: String = _args.get("cam_night", "0")
		var rain_text: String = _args.get("cam_rain", "0")
		var wet_text: String = _args.get("cam_wet", "0")
		shots = [{
			"name": cam_name,
			"from": _parse_vec3(from_text),
			"to": _parse_vec3(to_text),
			"fov": fov_text.to_float(),
			"night": night_text == "1",
			"rain": rain_text == "1",
			"wet": wet_text.to_float(),
		}]
	var wanted: String = _args.get("shot", "all")
	if _args.has("cam_from"):
		wanted = _args.get("cam_name", "custom")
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
	if _args.get("glow_test", "0") == "1":
		_glow_test(scene)
	if _args.get("label", "0") == "1":
		_add_label(quality_level)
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
		_print_info(name)
		var img: Image = root.get_viewport().get_texture().get_image()
		var file: String = out if wanted != "all" else out.get_basename() + "_" + name + ".png"
		if img != null and not img.is_empty():
			DirAccess.make_dir_recursive_absolute(file.get_base_dir())
			img.save_png(file)
		print("CAPTURE %s -> %s" % [name, file])
	quit(0)


func _parse_vec3(text: String) -> Vector3:
	var p: PackedStringArray = text.split(",")
	if p.size() != 3:
		return Vector3.ZERO
	return Vector3(p[0].to_float(), p[1].to_float(), p[2].to_float())


## Text of the burned-in label: level, the renderer that really runs, quality preset, window size.
func build_label_text(quality_level: int) -> String:
	var method: String = GraphicsLevel.get_running_method()
	var level: int = GraphicsLevel.method_to_level(method)
	var size: Vector2i = root.get_visible_rect().size
	var parts: PackedStringArray = PackedStringArray()
	parts.append(TranslationServer.translate(GraphicsLevel.LEVEL_NAME_KEYS[level]))
	parts.append(GraphicsLevel.get_method_display_name(method))
	if quality_level >= 0 and quality_level < Constants.QUALITY_LEVEL_COUNT:
		parts.append(TranslationServer.translate(Constants.QUALITY_NAME_KEYS[quality_level]))
	# Left-to-right isolate so the size is not reversed inside the right-to-left label.
	parts.append(LRI + "%d×%d" % [size.x, size.y] + PDI)
	return LABEL_SEPARATOR.join(parts)


func _add_label(quality_level: int) -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 100
	root.add_child(layer)
	var panel: PanelContainer = PanelContainer.new()
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = LABEL_BG
	box.set_content_margin_all(6.0)
	box.set_corner_radius_all(4)
	panel.add_theme_stylebox_override(&"panel", box)
	panel.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_label = Label.new()
	_label.text = build_label_text(quality_level)
	_label.add_theme_font_size_override(&"font_size", LABEL_FONT_SIZE)
	_label.add_theme_color_override(&"font_color", Color(0.95, 0.95, 0.95))
	panel.add_child(_label)
	layer.add_child(panel)
	panel.position = Vector2(LABEL_MARGIN_PX, root.get_visible_rect().size.y - LABEL_MARGIN_PX - 36.0)
	print("LABEL %s" % _label.text)


## Debug: exaggerated glow, to see whether glow renders at all with the running renderer.
func _glow_test(scene: Node) -> void:
	for node: Node in scene.find_children("*", "WorldEnvironment", true, false):
		var we: WorldEnvironment = node as WorldEnvironment
		var mode_text: String = _args.get("glow_mode", "1")
		var intensity_text: String = _args.get("glow_i", "1.0")
		var threshold_text: String = _args.get("glow_t", "0.8")
		var bloom_text: String = _args.get("glow_b", "0.0")
		we.environment.glow_blend_mode = mode_text.to_int() as Environment.GlowBlendMode
		we.environment.glow_intensity = intensity_text.to_float()
		we.environment.glow_hdr_threshold = threshold_text.to_float()
		we.environment.glow_bloom = bloom_text.to_float()
		print("GLOW_TEST on %s mode=%s i=%s t=%s b=%s" % [we.get_path(), mode_text, intensity_text, threshold_text, bloom_text])


func _print_info(name: String) -> void:
	var draws: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var prims: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var objs: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
	var vmem: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
	print("RENDER_INFO shot=%s draw_calls=%d primitives=%d objects=%d video_mem_mb=%.1f fps=%.1f static_mem_mb=%.1f renderer=%s" % [
		name, draws, prims, objs, float(vmem) / 1048576.0, Engine.get_frames_per_second(),
		float(OS.get_static_memory_usage()) / 1048576.0, GraphicsLevel.get_running_method()])
