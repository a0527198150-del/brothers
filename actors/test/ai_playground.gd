class_name AIPlayground
extends Node3D
## Test ground for the AI (dev only): flat ground, crates for cover, the player, Rafi and Meir, three
## suspects (a thief, a gang member, an armed guard), a police car and a gang kid. Tests use the
## static builders; run the scene to watch the AI. With "-- --shot=<name> --out=<png>" it plays one
## real situation with the ordinary player camera and saves a screenshot:
## surrender, kneeling, tackle, partner_cover.

const GROUND_SIZE_M: float = 90.0
const SHOT_SETTLE_FRAMES: int = 20

@export var interactive: bool = true
@export var with_actors: bool = true

var player: PlayerController = null
var rafi: Partner = null
var meir: Partner = null
var suspects: Array[Suspect] = []
var kid: KidBrain = null
var police_car: Node3D = null

var _shot: String = ""
var _out: String = ""


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			_shot = arg.substr(7)
		elif arg.begins_with("--out="):
			_out = arg.substr(6)
	build_environment(self)
	make_ground(self, GROUND_SIZE_M)
	for spot: Vector3 in [Vector3(-3.5, 0.0, -5.0), Vector3(3.5, 0.0, -5.5), Vector3(-9.0, 0.0, -14.0), Vector3(8.0, 0.0, -16.0)]:
		make_box(self, spot, Vector3(1.6, 1.2, 1.0))
	make_box(self, Vector3(0.0, 0.0, -24.0), Vector3(14.0, 3.0, 0.6))
	if not with_actors:
		return
	player = make_player(self, Vector3.ZERO, interactive and _shot.is_empty())
	police_car = (load("res://vehicles/police_car.tscn") as PackedScene).instantiate() as Node3D
	police_car.position = Vector3(-7.0, 0.6, 3.0)
	add_child(police_car)
	ActorFactory.register_police_car(police_car)
	if _shot.is_empty():
		spawn_default_cast()
	else:
		_run_shot.call_deferred()


## The default cast: partners behind the player, three suspects ahead, a kid at the side.
func spawn_default_cast() -> void:
	rafi = ActorFactory.spawn_partner(PartnerProfile.RAFI, self, Vector3(-1.6, 0.0, 2.2))
	meir = ActorFactory.spawn_partner(PartnerProfile.MEIR, self, Vector3(1.6, 0.0, 2.2))
	suspects.append(ActorFactory.spawn_suspect({"archetype": &"thief", "position": Vector3(0.0, 0.0, -8.0), "look_seed": 5}, self))
	suspects.append(ActorFactory.spawn_suspect({"archetype": &"gang_member", "position": Vector3(-6.0, 0.0, -12.0), "look_seed": 8}, self))
	suspects.append(ActorFactory.spawn_suspect({"archetype": &"boss_guard", "armed": true, "position": Vector3(6.0, 0.0, -18.0),
			"look_seed": 13}, self))
	kid = ActorFactory.spawn_gang_kid(self, Vector3(14.0, 0.0, -6.0), -1, Vector3(30.0, 0.0, -6.0))
	kid.hour_override = 12.0


# --- builders (tests use these too) ------------------------------------------------------------

## Sun, sky colour and ambient light like a clear afternoon.
static func build_environment(parent: Node) -> void:
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-50.0), deg_to_rad(-35.0), 0.0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	parent.add_child(sun)
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.62, 0.74, 0.86)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.72, 0.78)
	env.ambient_light_energy = 0.6
	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.environment = env
	parent.add_child(world_env)


## A flat square of ground (world layer) centred on the origin.
static func make_ground(parent: Node, size_m: float) -> StaticBody3D:
	var ground: StaticBody3D = StaticBody3D.new()
	ground.name = "Ground"
	ground.collision_layer = Constants.PHYSICS_LAYER_WORLD
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(size_m, 1.0, size_m)
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	collision.position = Vector3(0.0, -0.5, 0.0)
	ground.add_child(collision)
	var mesh: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(size_m, size_m)
	mesh.mesh = plane
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = Color(0.36, 0.37, 0.38)
	material.roughness = 0.95
	mesh.material_override = material
	ground.add_child(mesh)
	parent.add_child(ground)
	return ground


## A crate / wall (world layer) standing on the ground at [param at].
static func make_box(parent: Node, at: Vector3, size: Vector3) -> StaticBody3D:
	var box: StaticBody3D = StaticBody3D.new()
	box.collision_layer = Constants.PHYSICS_LAYER_WORLD
	box.position = at + Vector3(0.0, size.y * 0.5, 0.0)
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	box.add_child(collision)
	var mesh: MeshInstance3D = MeshInstance3D.new()
	var cube: BoxMesh = BoxMesh.new()
	cube.size = size
	mesh.mesh = cube
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = Color(0.52, 0.42, 0.3)
	mesh.material_override = material
	box.add_child(mesh)
	parent.add_child(box)
	return box


## A cheap police car stand-in for tests: a box on the vehicles layer in the police car group (+Z = front).
static func make_police_car_stub(parent: Node, at: Vector3, yaw: float = 0.0) -> StaticBody3D:
	var car: StaticBody3D = StaticBody3D.new()
	car.name = "PoliceCarStub"
	car.collision_layer = Constants.PHYSICS_LAYER_VEHICLES
	car.position = at
	car.rotation.y = yaw
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(1.8, 1.4, 4.4)
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	collision.position = Vector3(0.0, 0.7, 0.0)
	car.add_child(collision)
	parent.add_child(car)
	ActorFactory.register_police_car(car)
	return car


## The real player (PlayerController) in the AI's player group. Not interactive = no input, no mouse
## capture, camera not made current (tests).
static func make_player(parent: Node, at: Vector3, is_interactive: bool) -> PlayerController:
	var new_player: PlayerController = (load("res://actors/player/player.tscn") as PackedScene).instantiate() as PlayerController
	new_player.input_enabled = is_interactive
	new_player.capture_mouse = is_interactive
	new_player.make_camera_current = true if is_interactive else parent.get_viewport() != null and DisplayServer.get_name() != "headless"
	new_player.position = at
	parent.add_child(new_player)
	new_player.set_facing_yaw(0.0)
	ActorFactory.register_player(new_player)
	return new_player


# --- screenshots ---------------------------------------------------------------------------------

func _run_shot() -> void:
	for i: int in 3:
		await get_tree().physics_frame
	match _shot:
		"surrender", "kneeling":
			rafi = ActorFactory.spawn_partner(PartnerProfile.RAFI, self, Vector3(-1.6, 0.0, 2.2))
			meir = ActorFactory.spawn_partner(PartnerProfile.MEIR, self, Vector3(1.6, 0.0, 2.2))
			var thief: Suspect = ActorFactory.spawn_suspect({"archetype": &"thief", "position": Vector3(0.6, 0.0, -6.5),
					"yaw": PI, "look_seed": 5}, self)
			suspects.append(thief)
			player.set_view(0.25, -0.12)
			await _wait_s(0.6)
			player.try_shout()
			if _shot == "kneeling":
				await _wait_s(player.arrest_tuning.shout_cooldown_s + 0.2)
				player.try_shout()
			await _wait_s(1.4)
		"tackle":
			var runner: Suspect = ActorFactory.spawn_suspect({"archetype": &"gang_member", "position": Vector3(0.2, 0.0, -1.9),
					"yaw": PI, "courage": 0.1, "preferred_flight": &"foot", "severe_crime": true, "look_seed": 8}, self)
			suspects.append(runner)
			player.set_view(0.55, -0.22)
			await _wait_s(0.4)
			player.try_shout()
			player.rng.seed = 1
			player.press_takedown()
			await _wait_s(0.8)
		"partner_cover":
			rafi = ActorFactory.spawn_partner(PartnerProfile.RAFI, self, Vector3(-2.2, 0.0, -2.0))
			meir = ActorFactory.spawn_partner(PartnerProfile.MEIR, self, Vector3(2.4, 0.0, -2.2))
			var guard: Suspect = ActorFactory.spawn_suspect({"archetype": &"boss_guard", "armed": true, "may_shoot": true,
					"position": Vector3(0.0, 0.0, -17.0), "yaw": PI, "look_seed": 13}, self)
			suspects.append(guard)
			player.set_view(0.0, -0.2)
			await _wait_s(0.5)
			player.try_shout()
			rafi.handle_command(Partner.ORDER_COVER_ME, -1)
			meir.handle_command(Partner.ORDER_COVER_ME, -1)
			await _wait_s(1.3)
	for i: int in SHOT_SETTLE_FRAMES:
		await get_tree().process_frame
	var image: Image = get_viewport().get_texture().get_image()
	if not _out.is_empty():
		image.save_png(_out)
		print("AIPlayground: saved ", _out, " shot=", _shot)
	get_tree().quit()


func _wait_s(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, true).timeout
