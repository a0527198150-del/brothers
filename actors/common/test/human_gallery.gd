extends SceneTree
## Dev tool (VISUALS): renders procedural people close up to check the meshes.
## xvfb-run -a godot --path . --rendering-driver opengl3 -s res://actors/common/test/human_gallery.gd -- --out=/tmp/x.png
##   [--shot=lineup|faces|officer|back] [--frames=20] [--noshadow]

var _args: Dictionary = {}


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--") and a.contains("="):
			var kv: PackedStringArray = a.substr(2).split("=", true, 1)
			_args[kv[0]] = kv[1]
	_run.call_deferred()


func _run() -> void:
	var world: Node3D = Node3D.new()
	root.add_child(world)
	var env: WorldEnvironment = WorldEnvironment.new()
	var e: Environment = Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky: Sky = Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	world.add_child(env)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38.0, 35.0, 0.0)
	sun.shadow_enabled = OS.get_cmdline_user_args().find("--noshadow") < 0
	world.add_child(sun)
	var ground: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(40.0, 40.0)
	ground.mesh = plane
	var gm: StandardMaterial3D = StandardMaterial3D.new()
	gm.albedo_color = Color(0.42, 0.42, 0.44)
	ground.material_override = gm
	world.add_child(ground)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	var looks: Array[HumanLook] = [HumanLook.cadet(), HumanLook.partner_rafi(), HumanLook.police_officer(),
			HumanLook.partner_meir(), HumanLook.random_civilian(rng), HumanLook.random_suspect(rng),
			HumanLook.random_boy(rng)]
	var shot: String = _args.get("shot", "lineup")
	var cam: Camera3D = Camera3D.new()
	world.add_child(cam)
	var spacing: float = 0.75
	for i: int in looks.size():
		var model: HumanModel = HumanModel.new()
		model.look = looks[i]
		world.add_child(model)
		model.position = Vector3((float(i) - float(looks.size() - 1) * 0.5) * spacing, 0.0, 0.0)
		model.rotation.y = PI
		if shot == "back":
			model.rotation.y = 0.0
	match shot:
		"faces":
			cam.position = Vector3(0.0, 1.62, 1.6)
			cam.look_at(Vector3(0.0, 1.55, 0.0))
			cam.fov = 50.0
		"officer":
			cam.position = Vector3(0.25, 1.45, 1.25)
			cam.look_at(Vector3(0.0, 1.35, 0.0))
			cam.fov = 40.0
		_:
			cam.position = Vector3(0.0, 1.3, 4.6)
			cam.look_at(Vector3(0.0, 0.95, 0.0))
			cam.fov = 55.0
	cam.current = true
	await _save()


func _save() -> void:
	var frames: int = int(_args.get("frames", "20"))
	for f: int in frames:
		await process_frame
	var img: Image = root.get_viewport().get_texture().get_image()
	img.save_png(_args.get("out", "/tmp/human_gallery.png"))
	quit()
