extends SceneTree
## Dev tool (VISUALS): renders procedural people (and the procedural cars) close up to check the meshes.
## xvfb-run -a godot --path . --rendering-driver opengl3 -s res://actors/common/test/human_gallery.gd -- --out=/tmp/x.png
##   [--shot=lineup|faces|officer|back|cars|cars_back|cars_police|cars_far] [--frames=20] [--noshadow]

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
	if shot == "cars_far":
		# A street of traffic cars from 8 m to ~120 m: triangles drawn with mesh LODs and without them.
		plane.size = Vector2(60.0, 300.0)
		_add_car_street(world)
		cam.position = Vector3(0.0, 1.7, 4.0)
		cam.look_at(Vector3(0.0, 1.2, -60.0))
		cam.current = true
		for f: int in 10:
			await process_frame
		var with_lods: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		root.mesh_lod_threshold = 0.0
		for f: int in 10:
			await process_frame
		var without: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		var draws: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		print("CARS_FAR primitives_with_lods=%d primitives_lod0=%d draw_calls=%d" % [with_lods, without, draws])
		root.mesh_lod_threshold = 1.0
		await _save()
		return
	if shot.begins_with("cars"):
		_add_cars(world, shot != "cars")
		cam.position = Vector3(5.5, 2.2, 9.5) if shot == "cars" else Vector3(-5.5, 2.2, -9.5)
		cam.look_at(Vector3(0.0, 0.7, 0.0))
		if shot == "cars_police":
			# Behind the police car, like the chase camera.
			cam.position = Vector3(-10.6, 2.3, -5.2)
			cam.look_at(Vector3(-8.2, 0.9, 1.4))
		cam.fov = 50.0
		cam.current = true
		await _save()
		return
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


## Sixteen traffic cars parked along both sides of a straight street, 8 m to ~120 m from the camera.
func _add_car_street(world: Node3D) -> void:
	var car_scene: PackedScene = load("res://vehicles/traffic_car.tscn") as PackedScene
	for i: int in 16:
		var car: TrafficCar = car_scene.instantiate() as TrafficCar
		car.paint_color = TrafficCar.SEDAN_COLORS[i % TrafficCar.SEDAN_COLORS.size()]
		car.body_type = [TrafficCar.Variant.SEDAN, TrafficCar.Variant.HATCHBACK, TrafficCar.Variant.VAN,
				TrafficCar.Variant.PICKUP][i % 4]
		world.add_child(car)
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var far_offset: float = String(_args.get("far_offset", "0")).to_float()
		car.position = Vector3(side * 3.2, 0.0, -8.0 - float(i / 2) * 15.0 - far_offset)


## Five traffic bodies in a row (sedan, hatchback, van, pickup, taxi), angled to the camera.
func _add_cars(world: Node3D, _from_back: bool) -> void:
	var bodies: Array[int] = [TrafficCar.Variant.SEDAN, TrafficCar.Variant.HATCHBACK, TrafficCar.Variant.VAN,
			TrafficCar.Variant.PICKUP, TrafficCar.Variant.TAXI]
	var colors: Array[Color] = [TrafficCar.SEDAN_COLORS[0], TrafficCar.SEDAN_COLORS[1], TrafficCar.SEDAN_COLORS[5],
			TrafficCar.SEDAN_COLORS[3], TrafficCar.TAXI_COLOR]
	var car_scene: PackedScene = load("res://vehicles/traffic_car.tscn") as PackedScene
	for i: int in bodies.size():
		var car: TrafficCar = car_scene.instantiate() as TrafficCar
		car.paint_color = colors[i]
		if bodies[i] == TrafficCar.Variant.TAXI:
			car.variant = TrafficCar.Variant.TAXI
		else:
			car.body_type = bodies[i]
		world.add_child(car)
		car.position = Vector3((float(i) - 2.0) * 2.6, 0.0, float(i) * -0.6)
		car.rotation.y = deg_to_rad(18.0)
	# The police car's look without its physics body (autoloads are not available to a -s script).
	var police: Node3D = Node3D.new()
	world.add_child(police)
	police.position = Vector3(-8.2, 0.0, 1.4)
	police.rotation.y = deg_to_rad(18.0)
	var mats: Dictionary[StringName, StandardMaterial3D] = PoliceCarBuilder.make_materials()
	var ids: Array[StringName] = []
	var body: MeshInstance3D = MeshInstance3D.new()
	body.mesh = PoliceCarBuilder.get_body_mesh(ids)
	PoliceCarBuilder.apply_materials(body, ids, mats)
	police.add_child(body)
	var wheel_mesh: ArrayMesh = PoliceCarBuilder.get_wheel_mesh()
	for z: float in [PoliceCarBuilder.WHEEL_FRONT_Z, PoliceCarBuilder.WHEEL_REAR_Z]:
		for side: float in [1.0, -1.0]:
			var wheel: MeshInstance3D = MeshInstance3D.new()
			wheel.mesh = wheel_mesh
			wheel.set_surface_override_material(0, mats[&"trim"])
			wheel.set_surface_override_material(1, mats[&"chrome"])
			wheel.position = Vector3(PoliceCarBuilder.WHEEL_X * side, PoliceCarBuilder.WHEEL_REST_Y, z)
			police.add_child(wheel)
