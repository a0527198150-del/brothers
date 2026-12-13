extends Node3D
## Stand-alone test ground for the police car: flat asphalt, cones, two ramps, parked traffic cars,
## day/night toggle (N), a small HUD. Drive with the vehicle actions (W/S/A/D, Space, F, R, H, C, E).
## Screenshot mode (xvfb): -- --capture=day|night [--out=/abs/path.png]

const POLICE_CAR_SCENE: PackedScene = preload("res://vehicles/police_car.tscn")
const TRAFFIC_CAR_SCENE: PackedScene = preload("res://vehicles/traffic_car.tscn")
const GROUND_SIZE_M: float = 240.0
const CONE_POSITIONS: Array[Vector3] = [
	Vector3(-3.0, 0.0, 18.0), Vector3(3.0, 0.0, 18.0), Vector3(-3.0, 0.0, 28.0), Vector3(3.0, 0.0, 28.0),
	Vector3(0.0, 0.0, 38.0), Vector3(-6.0, 0.0, 46.0), Vector3(6.0, 0.0, 46.0), Vector3(0.0, 0.0, 54.0)]
const RAMP_SPECS: Array[Dictionary] = [
	{"pos": Vector3(-14.0, 0.45, 40.0), "size": Vector3(5.0, 0.3, 8.0), "pitch_deg": -10.0},
	{"pos": Vector3(16.0, 0.8, 70.0), "size": Vector3(6.0, 0.3, 10.0), "pitch_deg": -14.0}]
const PARKED_CARS: Array[Dictionary] = [
	{"pos": Vector3(-7.5, 0.0, 4.0), "yaw_deg": 0.0, "variant": 1, "color": Color(0.98, 0.74, 0.04)},
	{"pos": Vector3(7.5, 0.0, 3.0), "yaw_deg": 180.0, "variant": 0, "color": Color(0.12, 0.2, 0.42)},
	{"pos": Vector3(7.5, 0.0, -4.0), "yaw_deg": 180.0, "variant": 0, "color": Color(0.55, 0.06, 0.06)}]
const SUN_DAY_ENERGY: float = 1.2
const SUN_NIGHT_ENERGY: float = 0.22
const AMBIENT_DAY: float = 0.8
const AMBIENT_NIGHT: float = 0.22
const CAPTURE_SETTLE_FRAMES: int = 45
const CAPTURE_CAMERA_POS: Vector3 = Vector3(4.4, 1.85, 6.0)
const CAPTURE_LOOK_AT: Vector3 = Vector3(0.0, 0.8, 0.0)
## Close-up of the driver-side door (badge and text) for --capture=door.
const DOOR_CAMERA_POS: Vector3 = Vector3(3.4, 0.95, 0.1)
const DOOR_LOOK_AT: Vector3 = Vector3(0.9, 0.66, 0.1)
const HUD_MARGIN: float = 16.0
## Sodium street lamps that light the test ground at night (positions, colour, energy, range).
const STREET_LAMPS: Array[Vector3] = [Vector3(-6.5, 6.0, 1.0), Vector3(6.5, 6.0, -6.0)]
const STREET_LAMP_COLOR: Color = Color(1.0, 0.72, 0.42)
const STREET_LAMP_ENERGY: float = 2.2
const STREET_LAMP_RANGE_M: float = 16.0
const NIGHT_KEY: Key = KEY_N

var car: PoliceCar = null
var sun: DirectionalLight3D = null
var environment: Environment = null
var hud_label: Label = null
var _capture_mode: String = ""
var _capture_out: String = ""
var _night_key_down: bool = false
var _lamps: Array[OmniLight3D] = []


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			_capture_mode = arg.get_slice("=", 1)
		elif arg.begins_with("--out="):
			_capture_out = arg.get_slice("=", 1)
	_build_environment()
	_build_ground()
	_build_props()
	car = POLICE_CAR_SCENE.instantiate() as PoliceCar
	car.position = Vector3(0.0, 0.1, 0.0)
	car.start_controlled = _capture_mode.is_empty()
	add_child(car)
	_build_hud()
	if not _capture_mode.is_empty():
		_run_capture.call_deferred()


func _process(_delta: float) -> void:
	if Input.is_physical_key_pressed(NIGHT_KEY) and not _night_key_down:
		_toggle_night()
	_night_key_down = Input.is_physical_key_pressed(NIGHT_KEY)
	_apply_daylight()
	if hud_label != null and car != null:
		var gear: int = car.get_gear()
		var gear_text: String = tr("CAR_GEAR_REVERSE") if gear < 0 else tr("CAR_GEAR_FORMAT").format({"gear": gear})
		var siren_text: String = tr(car.get_siren_tone_key()) if car.is_siren_on() else tr("CAR_SIREN_OFF")
		hud_label.text = "%s\n%s · %s · %s\n%s" % [
			tr("CAR_SPEED_FORMAT").format({"speed": roundi(absf(car.get_speed_kmh()))}),
			gear_text, siren_text, tr("CAR_TEST_NIGHT") if _is_night() else tr("CAR_TEST_DAY"),
			tr("CAR_TEST_HELP")]



func _toggle_night() -> void:
	TimeWeather.toggle_night()


func _is_night() -> bool:
	return TimeWeather.night_factor > 0.5


func _apply_daylight() -> void:
	var night: float = 1.0 if _is_night() else 0.0
	sun.light_energy = lerpf(SUN_DAY_ENERGY, SUN_NIGHT_ENERGY, night)
	sun.light_color = Color(1.0, 0.96, 0.9).lerp(Color(0.55, 0.65, 1.0), night)
	environment.ambient_light_energy = lerpf(AMBIENT_DAY, AMBIENT_NIGHT, night)
	environment.background_energy_multiplier = lerpf(1.0, 0.04, night)
	for lamp: OmniLight3D in _lamps:
		lamp.visible = night > 0.5


func _build_environment() -> void:
	var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.32, 0.5, 0.78)
	sky_mat.sky_horizon_color = Color(0.72, 0.78, 0.86)
	sky_mat.ground_horizon_color = Color(0.5, 0.5, 0.52)
	sky_mat.ground_bottom_color = Color(0.2, 0.2, 0.22)
	var sky: Sky = Sky.new()
	sky.sky_material = sky_mat
	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = AMBIENT_DAY
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.glow_enabled = true
	environment.glow_intensity = 0.9
	environment.glow_bloom = 0.05
	environment.glow_hdr_threshold = 1.0
	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.environment = environment
	add_child(world_env)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, -35.0, 0.0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)
	for pos: Vector3 in STREET_LAMPS:
		var lamp: OmniLight3D = OmniLight3D.new()
		lamp.position = pos
		lamp.light_color = STREET_LAMP_COLOR
		lamp.light_energy = STREET_LAMP_ENERGY
		lamp.omni_range = STREET_LAMP_RANGE_M
		lamp.visible = false
		add_child(lamp)
		_lamps.append(lamp)


func _build_ground() -> void:
	var ground: StaticBody3D = StaticBody3D.new()
	ground.name = "Ground"
	ground.collision_layer = Constants.PHYSICS_LAYER_WORLD
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(GROUND_SIZE_M, 1.0, GROUND_SIZE_M)
	shape.shape = box
	shape.position = Vector3(0.0, -0.5, 0.0)
	ground.add_child(shape)
	var kit: VehicleMeshKit = VehicleMeshKit.new()
	kit.add_box(&"asphalt", Vector3(GROUND_SIZE_M, 0.02, GROUND_SIZE_M), Transform3D(Basis.IDENTITY, Vector3(0.0, -0.01, 0.0)))
	for i: int in 24:
		var z: float = -60.0 + float(i) * 8.0
		kit.add_box(&"paint", Vector3(0.15, 0.005, 3.0), Transform3D(Basis.IDENTITY, Vector3(-2.2, 0.003, z)))
	for x: float in [-9.5, 9.5]:
		kit.add_box(&"paint", Vector3(0.15, 0.005, 200.0), Transform3D(Basis.IDENTITY, Vector3(x, 0.003, 20.0)))
	var asphalt: StandardMaterial3D = StandardMaterial3D.new()
	asphalt.albedo_color = Color(0.16, 0.165, 0.17)
	asphalt.roughness = 0.9
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.albedo_color = Color(0.85, 0.85, 0.8)
	paint.roughness = 0.8
	var ids: Array[StringName] = []
	var mesh_instance: MeshInstance3D = MeshInstance3D.new()
	mesh_instance.mesh = kit.build({&"asphalt": asphalt, &"paint": paint}, ids)
	ground.add_child(mesh_instance)
	add_child(ground)


func _build_props() -> void:
	var cone_mesh: CylinderMesh = CylinderMesh.new()
	cone_mesh.top_radius = 0.03
	cone_mesh.bottom_radius = 0.17
	cone_mesh.height = 0.55
	cone_mesh.radial_segments = 10
	var cone_mat: StandardMaterial3D = StandardMaterial3D.new()
	cone_mat.albedo_color = Color(1.0, 0.38, 0.02)
	cone_mesh.material = cone_mat
	for pos: Vector3 in CONE_POSITIONS:
		var cone: RigidBody3D = RigidBody3D.new()
		cone.mass = 3.0
		cone.collision_layer = Constants.PHYSICS_LAYER_WORLD
		cone.collision_mask = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES
		var shape: CollisionShape3D = CollisionShape3D.new()
		var cyl: CylinderShape3D = CylinderShape3D.new()
		cyl.radius = 0.15
		cyl.height = 0.55
		shape.shape = cyl
		cone.add_child(shape)
		var visual: MeshInstance3D = MeshInstance3D.new()
		visual.mesh = cone_mesh
		cone.add_child(visual)
		cone.position = pos + Vector3(0.0, 0.28, 0.0)
		add_child(cone)
	var ramp_mat: StandardMaterial3D = StandardMaterial3D.new()
	ramp_mat.albedo_color = Color(0.45, 0.42, 0.38)
	for spec: Dictionary in RAMP_SPECS:
		var ramp: StaticBody3D = StaticBody3D.new()
		ramp.collision_layer = Constants.PHYSICS_LAYER_WORLD
		var size: Vector3 = spec["size"]
		var pitch_deg: float = spec["pitch_deg"]
		var ramp_pos: Vector3 = spec["pos"]
		var shape: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = size
		shape.shape = box
		ramp.add_child(shape)
		var visual: MeshInstance3D = MeshInstance3D.new()
		var mesh: BoxMesh = BoxMesh.new()
		mesh.size = size
		mesh.material = ramp_mat
		visual.mesh = mesh
		ramp.add_child(visual)
		ramp.position = ramp_pos
		ramp.rotation_degrees = Vector3(pitch_deg, 0.0, 0.0)
		add_child(ramp)
	for spec: Dictionary in PARKED_CARS:
		var traffic: TrafficCar = TRAFFIC_CAR_SCENE.instantiate() as TrafficCar
		var car_variant: int = spec["variant"]
		var car_color: Color = spec["color"]
		var car_pos: Vector3 = spec["pos"]
		var car_yaw: float = spec["yaw_deg"]
		traffic.variant = car_variant
		traffic.paint_color = car_color
		traffic.position = car_pos
		traffic.rotation_degrees = Vector3(0.0, car_yaw, 0.0)
		add_child(traffic)


func _build_hud() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	add_child(layer)
	hud_label = Label.new()
	hud_label.position = Vector2(HUD_MARGIN, HUD_MARGIN)
	hud_label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	hud_label.add_theme_constant_override(&"outline_size", 6)
	hud_label.visible = _capture_mode.is_empty()
	layer.add_child(hud_label)


func _run_capture() -> void:
	TimeWeather.set_night(_capture_mode == "night")
	car.set_siren_tone(PoliceCar.SirenTone.YELP)
	car.set_siren(true)
	car.light_time_override = 0.05
	var cam: Camera3D = Camera3D.new()
	cam.fov = 46.0
	add_child(cam)
	if _capture_mode == "door":
		cam.look_at_from_position(DOOR_CAMERA_POS, DOOR_LOOK_AT)
	elif _capture_mode == "door_right":
		cam.look_at_from_position(DOOR_CAMERA_POS * Vector3(-1.0, 1.0, 1.0), DOOR_LOOK_AT * Vector3(-1.0, 1.0, 1.0))
	else:
		cam.look_at_from_position(CAPTURE_CAMERA_POS, CAPTURE_LOOK_AT)
	cam.make_current()
	for i: int in CAPTURE_SETTLE_FRAMES:
		await get_tree().process_frame
	var out: String = _capture_out
	if out.is_empty():
		out = "user://vehicle_%s.png" % _capture_mode
	var image: Image = get_viewport().get_texture().get_image()
	var err: Error = image.save_png(out)
	print("vehicle_test: saved %s (%s)" % [out, error_string(err)])
	get_tree().quit()
