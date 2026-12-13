extends Node3D
## Player test arena (stage 1): ground, walls and boxes for cover, a low fence to climb, two suspects
## (one flees, one surrenders), one boy, a lit sky and the prompts HUD.
## Screenshots: run with user args "-- --shot=1" (officer and suspect), "-- --shot=2" (cuffing) or
## "-- --shot=3" (close line-up: officer, partners Rafi and Meir, a cadet),
## optional "--out=/path.png". The scene stages itself, waits, saves the PNG and quits.

const SHOT_WAIT_FRAMES: int = 45
const CUFF_STAGE_FRAMES: int = 20
const ARENA_SIZE_M: float = 70.0
const SUN_ENERGY: float = 1.0

var player: PlayerController
var flee_suspect: TestSuspect
var surrender_suspect: TestSuspect
var boy: TestSuspect
var hud: PromptsHud

var _shot: int = 0
var _out_path: String = ""
var _frames: int = 0
var _cuffing: bool = false


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			_shot = int(arg.get_slice("=", 1))
		elif arg.begins_with("--out="):
			_out_path = arg.get_slice("=", 1)
	_build_environment()
	_build_arena()
	_spawn_people()
	if _shot > 0:
		_stage_shot()


func _build_environment() -> void:
	var sky_material: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.32, 0.52, 0.82)
	sky_material.sky_horizon_color = Color(0.72, 0.8, 0.9)
	sky_material.ground_horizon_color = Color(0.6, 0.62, 0.64)
	sky_material.ground_bottom_color = Color(0.28, 0.28, 0.3)
	var sky: Sky = Sky.new()
	sky.sky_material = sky_material
	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.6, 0.64, 0.7)
	environment.ambient_light_energy = 0.55
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_environment: WorldEnvironment = WorldEnvironment.new()
	world_environment.environment = environment
	add_child(world_environment)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.light_energy = SUN_ENERGY
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	sun.rotation_degrees = Vector3(-48.0, -35.0, 0.0)
	add_child(sun)


func _build_arena() -> void:
	var ground_material: StandardMaterial3D = StandardMaterial3D.new()
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.frequency = 0.08
	var noise_texture: NoiseTexture2D = NoiseTexture2D.new()
	noise_texture.width = 256
	noise_texture.height = 256
	noise_texture.seamless = true
	noise_texture.noise = noise
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, Color(0.2, 0.2, 0.21))
	gradient.set_color(1, Color(0.29, 0.29, 0.3))
	noise_texture.color_ramp = gradient
	ground_material.albedo_texture = noise_texture
	ground_material.uv1_scale = Vector3(18.0, 18.0, 1.0)
	ground_material.roughness = 0.95
	_add_static_box(Vector3(0.0, -0.25, 0.0), Vector3(ARENA_SIZE_M, 0.5, ARENA_SIZE_M), ground_material)
	var concrete: StandardMaterial3D = _flat_material(Color(0.52, 0.51, 0.48))
	var brick: StandardMaterial3D = _flat_material(Color(0.62, 0.42, 0.33))
	var wood: StandardMaterial3D = _flat_material(Color(0.55, 0.4, 0.24))
	var fence: StandardMaterial3D = _flat_material(Color(0.35, 0.45, 0.38))
	var curb: StandardMaterial3D = _flat_material(Color(0.6, 0.6, 0.58))
	# Sidewalk strip and a building wall along one side.
	_add_static_box(Vector3(0.0, 0.08, -9.0), Vector3(40.0, 0.16, 3.0), curb)
	_add_static_box(Vector3(0.0, 2.5, -11.0), Vector3(40.0, 5.0, 1.0), brick)
	# Cover: a concrete wall (high), a low wall, crates.
	_add_static_box(Vector3(-6.0, 1.1, 2.0), Vector3(4.0, 2.2, 0.4), concrete)
	_add_static_box(Vector3(5.0, 0.5, 3.0), Vector3(3.0, 1.0, 0.5), concrete)
	_add_static_box(Vector3(-2.5, 0.45, -4.0), Vector3(0.9, 0.9, 0.9), wood)
	_add_static_box(Vector3(-1.4, 0.45, -4.3), Vector3(0.9, 0.9, 0.9), wood)
	_add_static_box(Vector3(-2.0, 1.25, -4.15), Vector3(0.8, 0.7, 0.8), wood)
	_add_static_box(Vector3(9.0, 0.6, -3.0), Vector3(1.2, 1.2, 1.2), wood)
	# A low fence to climb (Space).
	_add_static_box(Vector3(0.0, 0.55, 9.0), Vector3(8.0, 1.1, 0.08), fence)


func _spawn_people() -> void:
	player = (load("res://actors/player/player.tscn") as PackedScene).instantiate() as PlayerController
	player.position = Vector3(0.0, 0.0, 6.0)
	player.capture_mouse = _shot == 0
	player.input_enabled = _shot == 0
	add_child(player)
	var suspect_scene: PackedScene = load("res://actors/common/test_suspect.tscn") as PackedScene
	flee_suspect = suspect_scene.instantiate() as TestSuspect
	flee_suspect.surrender_chance = 0.0
	flee_suspect.look_seed = 7
	flee_suspect.position = Vector3(-3.0, 0.0, -1.0)
	add_child(flee_suspect)
	surrender_suspect = suspect_scene.instantiate() as TestSuspect
	surrender_suspect.surrender_chance = 1.0
	surrender_suspect.may_flee_on_approach = false
	surrender_suspect.look_seed = 21
	surrender_suspect.position = Vector3(2.5, 0.0, 0.0)
	add_child(surrender_suspect)
	boy = (load("res://actors/common/test_boy.tscn") as PackedScene).instantiate() as TestSuspect
	boy.look_seed = 5
	boy.position = Vector3(6.0, 0.0, 6.0)
	boy.rotation.y = deg_to_rad(-60.0)
	add_child(boy)
	var canvas: CanvasLayer = CanvasLayer.new()
	add_child(canvas)
	hud = (load("res://ui/hud/prompts_hud.tscn") as PackedScene).instantiate() as PromptsHud
	canvas.add_child(hud)
	hud.attach_player(player)
	if _shot == 0:
		var help: Label = Label.new()
		help.text = tr("PLAYER_TEST_HELP")
		help.add_theme_font_size_override(&"font_size", Constants.UI_FONT_SIZE_SMALL)
		help.position = Vector2(16.0, 12.0)
		canvas.add_child(help)


func _stage_shot() -> void:
	if _shot == 1:
		# Officer in front, the suspect behind him with his hands up, the boy to the side.
		player.position = Vector3(1.2, 0.0, 3.2)
		surrender_suspect.position = Vector3(2.2, 0.0, 0.2)
		surrender_suspect.arrestable.force_state(ArrestableComponent.State.SURRENDERED)
		boy.position = Vector3(-1.6, 0.0, 1.4)
		player.set_facing_yaw.call_deferred(deg_to_rad(160.0))
		player.set_view.call_deferred(deg_to_rad(-20.0), deg_to_rad(-8.0))
	elif _shot == 2:
		surrender_suspect.position = Vector3(1.0, 0.0, 0.0)
		surrender_suspect.rotation.y = 0.0
		surrender_suspect.arrestable.force_state(ArrestableComponent.State.KNEELING)
		player.position = Vector3(1.0, 0.0, 0.95)
		flee_suspect.position = Vector3(-4.0, 0.0, -6.0)
		boy.position = Vector3(5.0, 0.0, -2.0)
		player.set_view.call_deferred(deg_to_rad(-62.0), deg_to_rad(-16.0))
	elif _shot == 3:
		player.position = Vector3(0.0, 0.0, 3.0)
		flee_suspect.position = Vector3(-12.0, 0.0, -6.0)
		surrender_suspect.position = Vector3(12.0, 0.0, -6.0)
		boy.position = Vector3(12.0, 0.0, 6.0)
		var boy_rng: RandomNumberGenerator = RandomNumberGenerator.new()
		boy_rng.seed = 5
		var looks: Array[HumanLook] = [HumanLook.partner_rafi(), HumanLook.partner_meir(), HumanLook.cadet(),
				HumanLook.random_boy(boy_rng)]
		var offsets: Array[float] = [-0.8, 0.85, -1.75, 1.75]
		for i: int in looks.size():
			var partner: HumanModel = HumanModel.new()
			partner.look = looks[i]
			partner.position = Vector3(offsets[i], 0.0, 3.1 + absf(offsets[i]) * 0.1)
			partner.rotation.y = PI
			add_child(partner)
		player.set_facing_yaw.call_deferred(PI)
		player.set_view.call_deferred(0.0, deg_to_rad(-4.0))


func _physics_process(_delta: float) -> void:
	if _shot == 0:
		return
	_frames += 1
	if _shot == 2:
		if _frames == CUFF_STAGE_FRAMES:
			_cuffing = player.press_takedown()
		elif _cuffing and _frames > CUFF_STAGE_FRAMES and player.mode == PlayerController.Mode.CUFFING:
			# Hold until about 60 % of the cuff time, then keep the ring there for the picture.
			if surrender_suspect.arrestable.get_cuff_ratio() < 0.6:
				player.hold_takedown(1.0 / float(Engine.physics_ticks_per_second))
	if _frames == SHOT_WAIT_FRAMES + CUFF_STAGE_FRAMES:
		RenderingServer.frame_post_draw.connect(_save_shot, CONNECT_ONE_SHOT)


func _save_shot() -> void:
	var image: Image = get_viewport().get_texture().get_image()
	var path: String = _out_path if not _out_path.is_empty() else "user://player_%d.png" % _shot
	var error: Error = image.save_png(path)
	print("screenshot %s -> %s (%s)" % [_shot, path, error_string(error)])
	get_tree().quit(0)


func _add_static_box(center: Vector3, size: Vector3, material: Material) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = Constants.PHYSICS_LAYER_WORLD
	body.position = center
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	body.add_child(instance)
	add_child(body)


func _flat_material(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	return material
