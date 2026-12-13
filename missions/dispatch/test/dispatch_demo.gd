extends Node3D
## Dispatch demo (run dispatch_demo.tscn): two South Quarter chunks around the station, the fake world,
## RadioHud and the dispatch director with its call card. Keys: 1-9 a call of another type, 0 a street
## crime, Y / N answer (RadioHud), P go to the place, K cuff everyone there, V car on / off, S drive
## to the station, J radio log with the calls list.
## Screenshots: godot --path . res://missions/dispatch/test/dispatch_demo.tscn -- --shots <folder>
## takes dispatch_*.png of the offered call, the camera call, en route, on scene, the result and the
## calls list, then quits.

const CHUNK_PATHS: Array[String] = ["res://world/chunks/chunk_3_3.tscn", "res://world/chunks/chunk_2_3.tscn"]
const DIRECTOR_SCENE: PackedScene = preload("res://missions/dispatch/dispatch_director.tscn")
const DEMO_TYPES: Array[StringName] = [&"shoplifting", &"street_fight", &"car_theft", &"burglary", &"illegal_weapon", &"counterfeit_sale", &"smuggling_handoff", &"graffiti_kid", &"store_robbery"]
const SHOTS_ARG: String = "--shots"
const DEMO_HOUR: float = 10.5
## XP that reaches rank 3 (armed calls).
const DEMO_XP: int = 2600
const EYE_HEIGHT_M: float = 2.4
const VIEW_DISTANCE_M: float = 85.0
const CLOSE_VIEW_M: float = 11.0
const SEED: int = 7031

var world: DispatchFakeWorld = null
var director: DispatchDirector = null
var radio_hud: RadioHud = null
var camera: Camera3D = null
var help_layer: CanvasLayer = null
var _look_target: Vector3 = Vector3.ZERO


func _ready() -> void:
	_build_environment()
	world = DispatchFakeWorld.new()
	add_child(world)
	for path: String in CHUNK_PATHS:
		if ResourceLoader.exists(path):
			var chunk: Node3D = (load(path) as PackedScene).instantiate() as Node3D
			world.world_root.add_child(chunk)
	camera = Camera3D.new()
	camera.name = "DemoCamera"
	camera.fov = 62.0
	camera.far = 900.0
	add_child(camera)
	camera.make_current()
	radio_hud = RadioHud.new()
	radio_hud.name = "RadioHud"
	world.hud_root.add_child(radio_hud)
	GameState.set_flag(&"unlock_dispatch_calls", true)
	if RankSystem.xp < DEMO_XP:
		RankSystem.add_xp(&"story", DEMO_XP - RankSystem.xp)
	TimeWeather.set_hour(DEMO_HOUR)
	TimeWeather.set_clock_paused(true)
	director = DIRECTOR_SCENE.instantiate() as DispatchDirector
	director.seed_value = SEED
	add_child(director)
	director.bind_world(world)
	director.enabled = false
	var start: Vector3 = director.layout.get_location(&"loc_station_door").get("position", Vector3(1599.0, 0.0, 1781.5)) as Vector3
	world.set_player_position(start + Vector3(0.0, 0.0, 9.0))
	_view_from(world.get_player_position() + Vector3(-30.0, 0.0, 0.0), start + Vector3(20.0, 0.0, 9.0))
	_build_help()
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var index: int = args.find(SHOTS_ARG)
	if index >= 0 and index + 1 < args.size():
		help_layer.visible = false
		_run_shots(args[index + 1])


func _build_environment() -> void:
	var sky_material: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.32, 0.5, 0.78)
	sky_material.sky_horizon_color = Color(0.72, 0.8, 0.88)
	sky_material.ground_horizon_color = Color(0.6, 0.62, 0.64)
	var sky: Sky = Sky.new()
	sky.sky_material = sky_material
	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.9
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_environment: WorldEnvironment = WorldEnvironment.new()
	world_environment.environment = environment
	add_child(world_environment)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -35.0, 0.0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	add_child(sun)


func _build_help() -> void:
	help_layer = CanvasLayer.new()
	help_layer.layer = 4
	add_child(help_layer)
	var box: VBoxContainer = VBoxContainer.new()
	box.position = Vector2(24.0, 18.0)
	help_layer.add_child(box)
	var title: Label = Label.new()
	title.text = tr("DISPATCH_DEMO_TITLE")
	title.add_theme_font_override(&"font", UIManager.get_font(&"title"))
	title.add_theme_font_size_override(&"font_size", Constants.UI_FONT_SIZE_DEFAULT)
	box.add_child(title)
	var help: Label = Label.new()
	help.text = tr("DISPATCH_DEMO_HELP")
	help.add_theme_font_size_override(&"font_size", Constants.UI_FONT_SIZE_SMALL)
	box.add_child(help)


func _process(_delta: float) -> void:
	if camera != null and _look_target != Vector3.ZERO and camera.global_position.distance_to(_look_target) > 0.5:
		camera.look_at(_look_target, Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	var code: Key = key.physical_keycode
	if code >= KEY_1 and code <= KEY_9:
		_demo_call(DEMO_TYPES[int(code - KEY_1)])
	elif code == KEY_0:
		var thief: Node3D = director.start_street_crime()
		if thief != null:
			_view_from(world.get_player_position(), thief.global_position + Vector3(0.0, 1.2, 0.0))
	elif code == KEY_P:
		_go_to_call()
	elif code == KEY_K:
		_cuff_all()
	elif code == KEY_V:
		if world.get_player_vehicle() == null:
			world.enter_vehicle()
			_load_arrested()
		else:
			world.exit_vehicle()
	elif code == KEY_S:
		_drive_to_station()
	else:
		return
	get_viewport().set_input_as_handled()


## Offers a call of [param type_id] near the player and looks down the street at its place.
func _demo_call(type_id: StringName) -> DispatchCall:
	if director.offered_call != null or director.active_call != null:
		director.cancel_all()
	RadioSystem.skip_all()
	var dispatch_call: DispatchCall = director.force_call(type_id)
	if dispatch_call != null:
		_view_down_street(dispatch_call, VIEW_DISTANCE_M)
	return dispatch_call


## A call of [param type_id] at the front of [param lot_id], offered now.
func _offer_at_lot(type_id: StringName, lot_id: StringName) -> DispatchCall:
	var generator: DispatchGenerator = director.generator
	var lot: Dictionary = director.layout.get_lot(lot_id)
	if lot.is_empty():
		return null
	var front: Dictionary = generator.lot_front(lot)
	var place: Dictionary = {"place_id": lot_id, "position": front["position"], "yaw": front["yaw"]}
	place.merge(generator.describe_place(place["position"] as Vector3))
	var dispatch_call: DispatchCall = generator.make_call(generator.get_type(type_id), place, RankSystem.rank, CrimeSystem.get_district_index(director.layout.district_id))
	RadioSystem.skip_all()
	if not director.offer_call(dispatch_call):
		return null
	_view_down_street(dispatch_call, VIEW_DISTANCE_M)
	return dispatch_call


## The first building lot whose front is on [param street_id] between [param from_x] and [param to_x].
func _find_lot_on(street_id: StringName, from_x: float, to_x: float) -> StringName:
	for lot: Dictionary in director.layout.lots:
		if str(lot.get("kind", "")) != "building":
			continue
		var front: Vector3 = director.generator.lot_front(lot)["position"] as Vector3
		if front.x < from_x or front.x > to_x:
			continue
		if director.generator.describe_place(front).get("street_id", &"") == street_id:
			return lot.get("id", &"") as StringName
	return &""


## Puts the player on the call's street [param distance] metres from the place, looking at it.
func _view_down_street(dispatch_call: DispatchCall, distance: float) -> void:
	var street: Dictionary = director.layout.get_street(dispatch_call.street_id)
	var place: Vector3 = dispatch_call.position
	var eye: Vector3 = place + Vector3(-distance, 0.0, 0.0)
	if not street.is_empty():
		var coord: float = float(street.get("coord", 0.0))
		if int(street.get("axis", 0)) == DistrictLayout.AXIS_X:
			eye = Vector3(place.x - distance, 0.0, coord)
		else:
			eye = Vector3(coord, 0.0, place.z - distance)
	world.set_player_position(eye)
	_view_from(eye, place + Vector3(0.0, 6.0, 0.0))


func _view_from(eye: Vector3, target: Vector3) -> void:
	camera.global_position = eye + Vector3(0.0, EYE_HEIGHT_M, 0.0)
	_look_target = target
	camera.look_at(target, Vector3.UP)


func _go_to_call() -> void:
	var dispatch_call: DispatchCall = director.active_call
	if dispatch_call == null:
		return
	var side: Vector3 = Vector3(cos(dispatch_call.yaw), 0.0, -sin(dispatch_call.yaw))
	var ahead: Vector3 = Vector3(sin(dispatch_call.yaw), 0.0, cos(dispatch_call.yaw))
	var eye: Vector3 = dispatch_call.position + ahead * CLOSE_VIEW_M + side * 4.0
	world.set_player_position(eye)
	_view_from(eye, dispatch_call.position + Vector3(0.0, 1.1, 0.0))


func _cuff_all() -> void:
	for suspect: Node3D in director.get_active_suspects():
		var arrestable: ArrestableComponent = suspect.get("arrestable") as ArrestableComponent
		if suspect is KidBrain:
			(suspect as KidBrain).talk(null)
			continue
		if suspect.get("is_child") == true:
			if suspect.has_signal(&"talked"):
				suspect.emit_signal(&"talked", suspect)
			continue
		if arrestable == null or arrestable.is_arrested():
			continue
		arrestable.force_state(ArrestableComponent.State.KNEELING)
		if arrestable.begin_cuff():
			arrestable.advance_cuff(10.0)


## The demo's "E at the rear door": every cuffed AI suspect of the call into the player's car.
func _load_arrested() -> void:
	var car: Node3D = world.get_player_vehicle()
	if car == null:
		return
	for suspect: Node3D in director.get_active_suspects():
		var ai: Suspect = suspect as Suspect
		if ai != null and ai.arrestable.is_arrested() and ai.mode != Suspect.Mode.IN_VEHICLE:
			ai.load_into(car)


func _drive_to_station() -> void:
	if world.get_player_vehicle() == null:
		world.enter_vehicle()
	_load_arrested()
	var garage: Vector3 = world.get_location(&"loc_station_garage").origin
	world.set_player_position(garage)
	_view_from(garage + Vector3(-18.0, 0.0, 22.0), garage + Vector3(0.0, 4.0, 0.0))


# --- Screenshots -------------------------------------------------------------------------------------------------

func _run_shots(folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	await _wait(1.0)
	var lot_id: StringName = _find_lot_on(&"street_4", 1700.0, 1780.0)
	var dispatch_call: DispatchCall = _offer_at_lot(&"protection_money", lot_id)
	if dispatch_call == null:
		push_error("dispatch demo: no call for the screenshots")
		get_tree().quit(1)
		return
	await _wait(1.6)
	await _shot(folder, "dispatch_call_offer")
	RadioSystem.answer_request(true)
	RadioSystem.skip_all()
	await _wait(1.2)
	await _shot(folder, "dispatch_call_en_route")
	_go_to_call()
	await _wait(0.4)
	RadioSystem.skip_all()
	await _wait(1.4)
	await _shot(folder, "dispatch_call_on_scene")
	_cuff_all()
	await _wait(0.4)
	world.enter_vehicle()
	_load_arrested()
	await _wait(0.4)
	_drive_to_station()
	await _wait(0.4)
	RadioSystem.skip_all()
	await _wait(1.2)
	await _shot(folder, "dispatch_call_result")
	# Let the radio feed fade (8 s) so the camera call stands alone.
	RadioSystem.skip_all()
	await _wait(9.0)
	CameraSystem.grant_cameras([&"south_grocery_corner"])
	var camera_call: DispatchCall = _offer_at_lot(&"shoplifting", &"lot_grocery")
	if camera_call != null:
		await _wait(1.6)
		await _shot(folder, "dispatch_call_camera")
		RadioSystem.answer_request(false)
	RadioSystem.skip_all()
	# Again let the feed fade, so only the log shows.
	await _wait(9.0)
	radio_hud.toggle_log()
	await _wait(0.8)
	await _shot(folder, "dispatch_calls_log")
	radio_hud.toggle_log()
	RadioSystem.skip_all()
	await _wait(9.0)
	world.exit_vehicle()
	var start: Vector3 = director.layout.get_location(&"loc_station_door").get("position", Vector3.ZERO) as Vector3
	world.set_player_position(start + Vector3(0.0, 0.0, 9.0))
	var thief: Node3D = director.start_street_crime()
	if thief != null:
		var toward_player: Vector3 = world.get_player_position() - thief.global_position
		toward_player.y = 0.0
		_view_from(thief.global_position + toward_player.normalized() * 9.0 + Vector3(2.0, -thief.global_position.y, 0.0), thief.global_position + Vector3(0.0, 1.0, 0.0))
		await _wait(1.0)
		await _shot(folder, "dispatch_street_crime")
	get_tree().quit()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(folder: String, file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var path: String = folder.path_join(file_name + ".png")
	var error: Error = image.save_png(path)
	print("dispatch demo: %s -> %s" % [file_name, error_string(error)])
