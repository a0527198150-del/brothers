extends Node3D
## Stage-0 free drive (CLAUDE.md §8.1): loads the test street (or the stand-in when the WORLD scene is
## missing), spawns the police car (or the stand-in) at the street's spawn point, adds a chase camera if
## the car brings none, the toggle overlay and the security camera screen. Esc / Menu = back to the menu.
## Works with any street / car that offers the agreed API; every call is guarded with has_method().

const POLICE_CAR_SCENE_PATH: String = "res://vehicles/police_car.tscn"
const SCREEN_NAME: StringName = &"stage0_main"
const CAMERA_SCREEN_MARGIN_PX: float = 16.0
const DEFAULT_SPAWN: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.0, 1.0, 0.0))
const DEFAULT_CAMERA_TRANSFORM: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.0, 8.0, 20.0))
const ARG_CAMERA_ON: String = "--camera-screen"
const ARG_PANEL_ON: String = "--panel"

var street: Node3D = null
var car: Node3D = null
var overlay: Stage0Overlay = null
var camera_screen: SecurityCameraScreen = null
var used_fallback_street: bool = false
var used_fallback_car: bool = false


func _ready() -> void:
	UIManager.push_screen(SCREEN_NAME)
	_load_street()
	_spawn_car()
	_build_ui()
	_apply_initial_state()


func _exit_tree() -> void:
	if UIManager.get_top_screen() == SCREEN_NAME:
		UIManager.pop_screen()


func _load_street() -> void:
	if ResourceLoader.exists(Constants.STAGE0_STREET_SCENE_PATH):
		var packed: PackedScene = load(Constants.STAGE0_STREET_SCENE_PATH) as PackedScene
		if packed != null:
			street = packed.instantiate() as Node3D
	if street == null:
		street = Stage0FallbackStreet.new()
		used_fallback_street = true
	street.name = "Street"
	add_child(street)


func _spawn_car() -> void:
	if ResourceLoader.exists(POLICE_CAR_SCENE_PATH):
		var packed: PackedScene = load(POLICE_CAR_SCENE_PATH) as PackedScene
		if packed != null:
			car = packed.instantiate() as Node3D
	if car == null:
		car = Stage0FallbackCar.new()
		used_fallback_car = true
	car.name = "PoliceCar"
	var spawn: Transform3D = DEFAULT_SPAWN
	if street.has_method(&"get_spawn_transform"):
		var spawn_value: Variant = street.call(&"get_spawn_transform")
		if spawn_value is Transform3D:
			spawn = spawn_value
	add_child(car)
	car.global_transform = spawn
	if car.has_method(&"set_controlled"):
		car.call(&"set_controlled", true)
	var cameras: Array[Node] = car.find_children("*", "Camera3D", true, false)
	if cameras.is_empty():
		var chase: Stage0ChaseCamera = Stage0ChaseCamera.new()
		chase.name = "ChaseCamera"
		chase.target = car
		add_child(chase)
		chase.make_current()
	else:
		(cameras[0] as Camera3D).make_current()


func _build_ui() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "Overlay"
	add_child(layer)
	camera_screen = SecurityCameraScreen.new()
	camera_screen.name = "CameraScreen"
	layer.add_child(camera_screen)
	camera_screen.place_top_left(CAMERA_SCREEN_MARGIN_PX)
	var camera_transform: Transform3D = DEFAULT_CAMERA_TRANSFORM
	if street.has_method(&"get_security_camera_transform"):
		var camera_value: Variant = street.call(&"get_security_camera_transform")
		if camera_value is Transform3D:
			camera_transform = camera_value
	camera_screen.set_camera_transform(camera_transform)
	overlay = Stage0Overlay.new()
	overlay.name = "Stage0Overlay"
	overlay.speed_source = car
	layer.add_child(overlay)
	overlay.toggle_changed.connect(_on_toggle_changed)
	overlay.scale_selected.connect(_on_scale_selected)
	overlay.back_requested.connect(_on_back_requested)


func _apply_initial_state() -> void:
	var night: bool = TimeWeather.night_factor > 0.5
	var states: Dictionary = {
		Stage0Overlay.TOGGLE_NIGHT: night,
		Stage0Overlay.TOGGLE_RAIN: false,
		Stage0Overlay.TOGGLE_FOG: false,
		Stage0Overlay.TOGGLE_SHADOWS: true,
		Stage0Overlay.TOGGLE_OCCLUSION: get_viewport().use_occlusion_culling,
		Stage0Overlay.TOGGLE_CAMERA: OS.get_cmdline_user_args().has(ARG_CAMERA_ON),
	}
	for toggle_id: StringName in states.keys():
		var enabled: bool = states[toggle_id]
		overlay.set_toggle_state(toggle_id, enabled)
		_on_toggle_changed(toggle_id, enabled)
	overlay.set_scale_state(GameState.render_scale)
	if OS.get_cmdline_user_args().has(ARG_PANEL_ON):
		overlay.set_panel_visible(true)


func _on_toggle_changed(toggle_id: StringName, enabled: bool) -> void:
	match toggle_id:
		Stage0Overlay.TOGGLE_NIGHT:
			TimeWeather.set_night(enabled)
			_call_street(&"set_night", enabled)
		Stage0Overlay.TOGGLE_RAIN:
			TimeWeather.set_rain(enabled)
			_call_street(&"set_rain", enabled)
		Stage0Overlay.TOGGLE_FOG:
			TimeWeather.set_fog(enabled)
			_call_street(&"set_fog", enabled)
		Stage0Overlay.TOGGLE_SHADOWS:
			_call_street(&"set_shadows", enabled)
		Stage0Overlay.TOGGLE_OCCLUSION:
			get_viewport().use_occlusion_culling = enabled
			_call_street(&"set_occlusion", enabled)
		Stage0Overlay.TOGGLE_CAMERA:
			camera_screen.set_live(enabled)


func _call_street(method: StringName, enabled: bool) -> void:
	if street != null and street.has_method(method):
		street.call(method, enabled)


func _on_scale_selected(render_scale: float) -> void:
	GameState.set_render_scale(render_scale)


func _on_back_requested() -> void:
	TimeWeather.set_rain(false, true)
	TimeWeather.set_fog(false, true)
	get_tree().change_scene_to_file(Constants.MAIN_MENU_SCENE_PATH)
