extends Node
## The special vehicles inside the real game world with HUD, for pictures and for measuring. User args:
## --do=boat|heli|heli_cam|drone|thermal|freight|ship|metro|metro_ride|station --out=<png> --night --storm --frames=N --at=x,y,z --yaw=deg
## --station=<id> --skip=<seconds of the ride>.
## Prints draw calls, primitives and the time of a physics step.

var world: GameWorld = null
var link: SpecialVehiclesLink = null
var _do: String = "heli"
var _out: String = ""
var _frames: int = 90
var _at: Vector3 = Vector3.INF
var _yaw: float = 0.0
var _args: PackedStringArray = []


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		_args.append(arg)
		if arg.begins_with("--do="):
			_do = arg.get_slice("=", 1)
		elif arg.begins_with("--out="):
			_out = arg.get_slice("=", 1)
		elif arg.begins_with("--frames="):
			_frames = arg.get_slice("=", 1).to_int()
		elif arg.begins_with("--at="):
			var p: PackedStringArray = arg.get_slice("=", 1).split(",")
			_at = Vector3(p[0].to_float(), p[1].to_float(), p[2].to_float())
		elif arg.begins_with("--yaw="):
			_yaw = deg_to_rad(arg.get_slice("=", 1).to_float())
	TimeWeather.set_clock_paused(true)
	TimeWeather.set_hour(22.0 if _args.has("--night") else 10.5)
	if _args.has("--storm"):
		SpecialWeather.force_state(SpecialWeather.STORM)
		TimeWeather.set_rain(true, true)
	world = (load(GameWorld.SCENE_PATH) as PackedScene).instantiate() as GameWorld
	world.show_briefing = false
	world.enable_autosave = false
	world.record_world_state = false
	world.restore_saved_state = false
	world.capture_mouse = false
	add_child(world)
	await get_tree().process_frame
	link = SpecialVehiclesLink.find(get_tree())
	await _stage()
	for i: int in _frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	print("draw calls ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			" primitives ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			" physics ms ", snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, 0.1))
	if not _out.is_empty():
		get_viewport().get_texture().get_image().save_png(_out)
	get_tree().quit()


func _move_player(at: Vector3, yaw: float) -> void:
	world.player.global_position = at
	world.player.velocity = Vector3.ZERO
	world.player.set_view(yaw, -0.12)
	world.player.set_facing_yaw(yaw)
	world.streamer.update_now()


func _stage() -> void:
	match _do:
		"heli", "heli_cam":
			var at: Vector3 = _at if _at.is_finite() else Vector3(1560.0, 46.0, 1930.0)
			var h: Helicopter = link.spawn_helicopter(Helicopter.KIND_POLICE, at, _yaw, &"test_heli")
			_move_player(at - Vector3.UP * 45.0, 0.0)
			link.enter(h)
			h.set_flying(at, _yaw)
			h.set_siren(true)
			h._air = Basis(Vector3.UP, _yaw) * Vector3(0.0, 0.0, 22.0)
			HelicopterPilot.attach(h)
			if _args.has("--night"):
				h.searchlight.set_on(true)
			if _do == "heli_cam":
				h.track(world.car)
				h.zoom = 0.4
				h._set_view(Helicopter.View.BELLY)
		"drone", "thermal":
			_move_player(_at if _at.is_finite() else Vector3(1565.0, 0.1, 1795.0), _yaw)
			link.launch_drone(true)
			for i: int in 40:
				await get_tree().physics_frame
			link.drone.global_position += Vector3(0.0, 12.0, 0.0)
			link.drone.set_heading(_yaw + PI)
			link.drone._gimbal = -0.5
			link.drone.battery_s *= 0.62
			if _do == "thermal":
				link.drone.set_thermal(true)
		"boat":
			var at: Vector3 = _at if _at.is_finite() else Vector3(-200.0, 0.0, 900.0)
			var b: Boat = link.spawn_boat(BoatCatalog.POLICE, at, _yaw, &"test_boat")
			if not WaterProbe.has_surface():
				var water: TestWater = TestWater.new()
				world.world_root.add_child(water)
				water.global_position = Vector3(at.x, water.global_position.y, at.z)
			link.enter(b)
			b.set_siren(true)
			b.set_speed_kmh(48.0)
			Input.action_press(&"throttle")
		"freight":
			var f: FreightLine = link.freight
			_move_player(_at if _at.is_finite() else Vector3(1569.0, 0.1, 1334.0), _yaw)
			f.controlled = true
			f.head_s = f.track.closest(Vector3(1546.0, 0.4, 1350.0))
			f.speed = 9.0
		"ship":
			_move_player(_at if _at.is_finite() else Vector3(190.0, 9.2, 1530.0), _yaw)
			link.ships.call_ship(true)
		"metro":
			_move_player(_at if _at.is_finite() else Vector3(1312.5, 0.1, 1812.0), _yaw)
			var run: MetroRun = link.metro.call_train(MetroPlan.STREET_4, 1, 1.5)
			link.metro.show_run(run)
		"station", "metro_ride":
			var station: StringName = MetroPlan.STREET_4
			var skip_s: float = 0.0
			for arg: String in _args:
				if arg.begins_with("--station="):
					station = StringName(arg.get_slice("=", 1))
				elif arg.begins_with("--skip="):
					skip_s = arg.get_slice("=", 1).to_float()
			var p: Transform3D = MetroPlan.get_platform(station, 1)
			_move_player(p * Vector3(-2.2, 0.1, 10.0), _yaw)
			for i: int in 60:
				await get_tree().process_frame
			var run: MetroRun = link.metro.call_train(station, 1, 0.5)
			var train: MetroTrain = link.metro.show_run(run)
			if _do == "station":
				_move_player(p * Vector3(-2.2, 0.1, 10.0), _yaw)
			else:
				for i: int in 130:
					await get_tree().physics_frame
				_move_player(train.get_inside(2, -2.0), _yaw)
				train.crowd = 9
				for i: int in 20:
					await get_tree().physics_frame
				if skip_s > 0.0:
					run.t += skip_s
					await get_tree().physics_frame
					_move_player(link.metro.show_run(run).get_inside(2, -2.0), _yaw)
