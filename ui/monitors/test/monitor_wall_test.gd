extends Node
## Test scene for the monitor wall: the stage-0 street with the four mission-0.4 cameras placed along it,
## traffic cars fed to CameraSystem (positions 5 times a second, made-up plates), one camera broken, one
## crime in view, and the wall open. Keys work as at the station (1–9, click, A / D, T, Q, Z, Space, Esc).
## Arguments after "--": --shot=wall|zoom (take a screenshot and quit), --out=<png>, --frames=<n>,
## --fast (stills every frame for screenshots), --night, --rain.

const STREET_SCENE_PATH: String = "res://world/test/stage0_street.tscn"
const FEED_INTERVAL_S: float = 0.2
const DEFAULT_FRAMES: int = 60
const BREAK_AFTER_FRAMES: int = 24
const CRIME_AFTER_FRAMES: int = 30
const ZOOM_AT_FRAMES: int = 40
const TEST_POSES: Dictionary = {
	&"south_grocery_corner": [Vector3(-72.0, 6.5, -9.5), Vector3(-30.0, 0.0, 1.5)],
	&"south_basketball_court": [Vector3(58.0, 7.0, 9.5), Vector3(12.0, 0.0, -1.0)],
	&"south_street_9": [Vector3(-9.5, 7.0, 72.0), Vector3(1.5, 0.0, 26.0)],
}
const FREE_CAMERAS: Array[StringName] = [&"south_station_entrance", &"south_grocery_corner", &"south_basketball_court", &"south_street_9"]

var street: Node3D = null
var wall: MonitorWall = null
var shot: String = ""
var out_path: String = "user://monitor_wall.png"
var frames_to_wait: int = DEFAULT_FRAMES
var _frame: int = 0
var _feed_left_s: float = 0.0
var _plates: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _fast: bool = false


func _ready() -> void:
	_read_args()
	_rng.seed = 4
	var scene: PackedScene = load(STREET_SCENE_PATH) as PackedScene
	street = scene.instantiate() as Node3D
	add_child(street)
	CameraSystem.reset_state()
	_place_test_cameras()
	CameraSystem.grant_cameras(FREE_CAMERAS)
	CameraSystem.set_unit_position(&"rafi", Vector3(-40.0, 0.0, 5.0))
	CameraSystem.set_unit_position(&"meir", Vector3(30.0, 0.0, -40.0))
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	wall = (load("res://ui/monitors/monitor_wall.tscn") as PackedScene).instantiate() as MonitorWall
	layer.add_child(wall)
	if _fast:
		wall.snapshot_interval_s = 0.0
	wall.stood_up.connect(_on_stood_up)
	_feed_vehicles()
	wall.open()


func _process(delta: float) -> void:
	_frame += 1
	_feed_left_s -= delta
	if _feed_left_s <= 0.0:
		_feed_left_s = FEED_INTERVAL_S
		_feed_vehicles()
	if _frame == BREAK_AFTER_FRAMES:
		CameraSystem.break_camera(&"south_street_9")
	if _frame == CRIME_AFTER_FRAMES:
		var spot: Vector3 = CameraSystem.get_point_position(&"south_basketball_court") + Vector3(-12.0, -7.0, -6.0)
		CameraSystem.report_crime(&"test_car_break_in", spot, 0, "CAM_WHAT_CAR_BREAK_IN")
	if shot == "zoom" and _frame == ZOOM_AT_FRAMES:
		_set_up_zoom_shot()
	if shot == "zoom" and _frame == ZOOM_AT_FRAMES + 6:
		_mark_second_car()
	if shot != "" and _frame >= frames_to_wait:
		_capture()


func _place_test_cameras() -> void:
	if street.has_method(&"get_security_camera_transform"):
		CameraSystem.set_point_transform(&"south_station_entrance", street.call(&"get_security_camera_transform") as Transform3D)
	for camera_id: Variant in TEST_POSES.keys():
		var pose: Array = TEST_POSES[camera_id] as Array
		var eye: Vector3 = pose[0] as Vector3
		var look: Transform3D = Transform3D(Basis.IDENTITY, eye).looking_at(pose[1] as Vector3, Vector3.UP)
		CameraSystem.set_point_transform(camera_id as StringName, look)


func _feed_vehicles() -> void:
	var traffic: Variant = street.get(&"traffic")
	if not traffic is TrafficManager:
		return
	var index: int = 0
	for car: TrafficManager.Car in (traffic as TrafficManager).cars:
		var vehicle_id: StringName = StringName("test_car_%d" % index)
		if not _plates.has(vehicle_id):
			_plates[vehicle_id] = "%02d-%03d-%02d" % [_rng.randi_range(10, 99), _rng.randi_range(100, 999), _rng.randi_range(10, 99)]
		CameraSystem.update_vehicle(vehicle_id, str(_plates[vehicle_id]), car.node.global_position + Vector3(0.0, 0.6, 0.0))
		index += 1


func _set_up_zoom_shot() -> void:
	wall.select_slot(0)
	wall.enlarge()
	wall.set_zoom(1.5)
	wall.rotate_view(6.0, -2.0)
	wall.mark_at_crosshair()


func _mark_second_car() -> void:
	var eye: Transform3D = wall.get_live_transform()
	var screen: Vector2 = Vector2(Constants.CAMERA_LIVE_SIZE)
	for vehicle_id: Variant in CameraSystem.vehicles.keys():
		var p: Vector3 = (CameraSystem.vehicles[vehicle_id] as Dictionary)["position"] as Vector3
		var at: Vector2 = CameraSystem.project_point(eye, wall.get_live_fov(), screen, p)
		if at.x > 20.0 and at.x < screen.x - 20.0 and at.y > 20.0 and at.y < screen.y - 20.0 and not RadioSystem.is_target_marked(vehicle_id as StringName):
			RadioSystem.place_mark(p, vehicle_id as StringName, &"vehicle")
			wall.set_paused(true)
			wall.read_plate(Rect2(at - Vector2(12.0, 8.0), Vector2(24.0, 16.0)))
			return
	wall.set_paused(true)


func _capture() -> void:
	shot = ""
	var image: Image = get_viewport().get_texture().get_image()
	var error: Error = image.save_png(out_path)
	print("monitor_wall_test: saved %s (%s) live=%d stills=%d calls=%d" % [out_path, error_string(error), wall.live_renders, wall.still_renders, CameraSystem.calls.size()])
	get_tree().quit()


func _on_stood_up() -> void:
	get_tree().quit()


func _read_args() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			shot = arg.trim_prefix("--shot=")
		elif arg.begins_with("--out="):
			out_path = arg.trim_prefix("--out=")
		elif arg.begins_with("--frames="):
			frames_to_wait = int(arg.trim_prefix("--frames="))
		elif arg == "--fast":
			_fast = true
		elif arg == "--night":
			TimeWeather.set_night(true)
		elif arg == "--rain":
			TimeWeather.set_rain(true, true)
