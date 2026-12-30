extends Node
## The work of landmark_shot.gd (a node, so the autoloads exist when this script is compiled).

const SETTLE: int = 14

const COUNTER: GDScript = preload("res://world/landmarks/test/world_shot_runner.gd")

var _args: Dictionary = {}


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--") and a.contains("="):
			var kv: PackedStringArray = a.substr(2).split("=", true, 1)
			_args[kv[0]] = kv[1]
	_run.call_deferred()


func _run() -> void:
	await get_tree().process_frame
	var gs: Node = get_tree().root.get_node(^"GameState")
	gs.call(&"apply_quality_level", int(_args.get("quality", "1")))
	Engine.max_fps = 0
	var script: GDScript = load(str(_args.get("landmark", ""))) as GDScript
	var holder: Node3D = Node3D.new()
	get_tree().root.add_child(holder)
	holder.add_child(WorldEnvironmentRig.new())
	var size: Vector2 = script.call(&"get_size") if script.has_method(&"get_size") or _has_static(script, "get_size") else Vector2(30.0, 30.0)
	_street(holder, size, script)
	var t0: int = Time.get_ticks_usec()
	var lm: Node3D = script.new() as Node3D
	if lm is Landmark:
		(lm as Landmark).build()
	var t1: int = Time.get_ticks_usec()
	holder.add_child(lm)
	var t2: int = Time.get_ticks_usec()
	print("LANDMARK build %.1f ms, add %.1f ms, surfaces %d" % [float(t1 - t0) / 1000.0, float(t2 - t1) / 1000.0, (lm as Landmark).get_surface_count() if lm is Landmark else -1])
	for st: String in str(_args.get("state", "")).split(",", false):
		var at: int = st.rfind(":")
		(lm as Landmark).set_state(StringName(st.substr(0, at)), _value(st.substr(at + 1)))
	var cam: Camera3D = Camera3D.new()
	cam.cull_mask = Constants.PLAYER_CAMERA_CULL_MASK
	cam.far = 600.0
	get_tree().root.add_child(cam)
	cam.current = true
	var views: Dictionary = {}
	if _args.has("from"):
		views[&"custom"] = [_v(_args["from"]), _v(_args["to"])]
	elif _args.get("cut", "0") == "1":
		views = _cut_views(lm, size)
	elif lm.has_method(&"get_views"):
		var wanted: PackedStringArray = str(_args.get("view", "all")).split(",")
		var all: Dictionary = script.call(&"get_views")
		for id: StringName in all.keys():
			if wanted.has("all") or wanted.has(String(id)):
				views[id] = all[id]
	var out: String = str(_args.get("out", "/tmp/lm/shot"))
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	for id2: StringName in views.keys():
		var v: Array = views[id2]
		var o: Dictionary = v[2] if v.size() > 2 else {}
		_time(bool(o.get("night", _args.get("night", "0") == "1")))
		for key: Variant in (o.get("states", {}) as Dictionary).keys():
			(lm as Landmark).set_state(StringName(str(key)), o["states"][key])
		cam.fov = float(o.get("fov", 72.0))
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL if o.has("ortho") else Camera3D.PROJECTION_PERSPECTIVE
		if o.has("ortho"):
			cam.size = float(o["ortho"])
		cam.global_position = v[0]
		cam.look_at(v[1], Vector3.BACK if o.has("ortho") else Vector3.UP)
		if o.has("cut_storey"):
			_show_cut(lm as Landmark, int(o["cut_storey"]))
		for f: int in SETTLE:
			await get_tree().process_frame
		var img: Image = get_tree().root.get_viewport().get_texture().get_image()
		var w: int = int(_args.get("width", "960"))
		if img.get_width() > w:
			img.resize(w, w * img.get_height() / img.get_width(), Image.INTERPOLATE_LANCZOS)
		img.save_png("%s_%s.png" % [out, id2])
		print("SHOT %s_%s.png draws=%d prims=%d" % [out, id2, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		if _args.has("count"):
			COUNTER.call(&"_print_count", get_tree().root, cam)
	get_tree().quit(0)


func _has_static(script: GDScript, method: String) -> bool:
	for m: Dictionary in script.get_script_method_list():
		if m["name"] == method:
			return true
	return false


func _value(text: String) -> Variant:
	if text == "true" or text == "false":
		return text == "true"
	return text


func _v(text: Variant) -> Vector3:
	var p: PackedStringArray = str(text).split(",")
	return Vector3(p[0].to_float(), p[1].to_float(), p[2].to_float())


func _time(night: bool) -> void:
	var tw: Node = get_tree().root.get_node(^"TimeWeather")
	tw.call(&"set_clock_paused", true)
	tw.call(&"set_night", night)
	tw.call(&"push_shader_globals", true)


func _cut_views(lm: Node3D, size: Vector2) -> Dictionary:
	var out: Dictionary = {}
	if not (lm is Landmark):
		return out
	(lm as Landmark).set_roof_visible(false)
	var span: float = maxf(size.y, size.x * 0.5625) + 4.0
	for index: int in (lm as Landmark).kit.runtime.storeys.keys():
		out[StringName("plan_%d" % index)] = [Vector3(0.0, 60.0, -size.y * 0.5), Vector3(0.0, 0.0, -size.y * 0.5), {"ortho": span, "cut_storey": index}]
	return out


## Only one storey (and what is under it) stays visible.
func _show_cut(lm: Landmark, index: int) -> void:
	for k: InteriorKit in lm._kits:
		for i: int in k.runtime.storeys.keys():
			for node: Node3D in k.runtime.storeys[i]["nodes"] as Array:
				node.visible = i <= index and not String(node.name).begins_with("Ceiling")
				if node is GeometryInstance3D:
					(node as GeometryInstance3D).visibility_range_end = 0.0


func _street(holder: Node3D, size: Vector2, script: GDScript) -> void:
	var mb: WorldMeshBuilder = WorldMeshBuilder.new()
	var hw: float = maxf(size.x * 0.5 + 30.0, 40.0)
	var holes: Array[Rect2] = []
	if _has_static(script, "get_ground_holes"):
		holes = script.call(&"get_ground_holes")
	for piece: Rect2 in InteriorKit.cut_rect(Rect2(-hw, -size.y - 40.0, hw * 2.0, size.y + 40.0), holes):
		mb.add_quad_auto(&"ground", Vector3(piece.position.x, -0.02, piece.position.y), Vector3(piece.end.x, -0.02, piece.position.y),
				Vector3(piece.end.x, -0.02, piece.end.y), Vector3(piece.position.x, -0.02, piece.end.y), Vector3.UP)
	mb.add_box(&"sidewalk", Transform3D(Basis.IDENTITY, Vector3(0.0, 0.075, 2.0)), Vector3(hw * 2.0, 0.15, 4.0))
	mb.add_box(&"asphalt", Transform3D(Basis.IDENTITY, Vector3(0.0, -0.01, 11.0)), Vector3(hw * 2.0, 0.02, 14.0))
	mb.add_box(&"sidewalk", Transform3D(Basis.IDENTITY, Vector3(0.0, 0.075, 20.0)), Vector3(hw * 2.0, 0.15, 4.0))
	holder.add_child(mb.commit_instance("Street", false))
