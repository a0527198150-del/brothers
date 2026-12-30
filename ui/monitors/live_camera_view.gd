class_name LiveCameraView
extends Control
## One live camera picture for any screen (the cameras tab of the tablet): a camera of the loaded street looks into the
## real world, a far one into its bubble with the traffic of the hour. Drag or the right stick turns it, the wheel
## zooms. Every picture asks CameraSystem.claim_render_frame() first, like the monitor wall.

signal turned

const PICTURE: Vector2 = Vector2(16.0, 9.0)
const DRAG_DEG_PER_PX: float = 0.2
const STICK_DEG_PER_S: float = 60.0
const STICK_DEAD: float = 0.2
const MARK_PX: float = 50.0

var camera_id: StringName = &""
var yaw_deg: float = 0.0
var pitch_deg: float = 0.0
var zoom: float = 1.0
var stage: ReplayStage = null
var renders: int = 0

var _view: SubViewport = null
var _camera: Camera3D = null
var _picture: TextureRect = null
var _name: Label = null
var _clock: Label = null
var _left_s: float = 0.0
var _dragging: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	layout_direction = Control.LAYOUT_DIRECTION_LTR


func _ready() -> void:
	_view = SubViewport.new()
	_view.size = Constants.CAMERA_LIVE_SIZE
	_view.positional_shadow_atlas_size = 0
	_view.audio_listener_enable_3d = false
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_camera = Camera3D.new()
	_camera.near = ReplayStage.NEAR_M
	_camera.far = Constants.CAMERA_FAR_M
	_camera.cull_mask = Constants.RENDER_LAYER_WORLD
	_camera.current = true
	_view.add_child(_camera)
	add_child(_view)
	stage = ReplayStage.new()
	add_child(stage)
	_picture = TextureRect.new()
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_SCALE
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	var material_: ShaderMaterial = ShaderMaterial.new()
	material_.shader = load(MonitorZoomView.SHADER_PATH) as Shader
	_picture.material = material_
	add_child(_picture)
	_name = _label(&"ui_black", 20, Control.PRESET_TOP_WIDE)
	_clock = _label(&"ui_bold", 17, Control.PRESET_BOTTOM_WIDE)
	show_camera(camera_id)


func _label(font: StringName, font_size: int, place: Control.LayoutPreset) -> Label:
	var label: Label = Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.add_theme_font_override(&"font", UIManager.get_font(font))
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	label.add_theme_constant_override(&"outline_size", 5)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	label.set_anchors_and_offsets_preset(place, Control.PRESET_MODE_MINSIZE, 10)
	return label


func show_camera(id: StringName) -> void:
	camera_id = id
	yaw_deg = 0.0
	pitch_deg = 0.0
	zoom = 1.0
	_left_s = 0.0
	if _name == null:
		return
	_name.text = CameraSystem.get_screen_name(id)
	_picture.visible = id != &""
	if id == &"":
		return
	var near: bool = is_near()
	stage.set_camera(&"" if near else id)
	_picture.texture = _view.get_texture() if near else stage.get_texture()


## True when the real street of the camera is in memory.
func is_near() -> bool:
	return CameraSystem.has_world_pose(camera_id)


func get_pose() -> Transform3D:
	var base: Transform3D = CameraSystem.get_point_transform(camera_id)
	return Transform3D((base.basis * Basis.from_euler(Vector3(deg_to_rad(pitch_deg), deg_to_rad(yaw_deg), 0.0), EULER_ORDER_YXZ)).orthonormalized(), base.origin)


func get_fov() -> float:
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(ReplayStage.get_base_fov(camera_id)) * 0.5) / zoom))


func rotate_view(yaw: float, pitch: float) -> void:
	yaw_deg = clampf(yaw_deg + yaw, -Constants.CAMERA_MAX_YAW_DEG, Constants.CAMERA_MAX_YAW_DEG)
	pitch_deg = clampf(pitch_deg + pitch, -CameraSystem.settings.max_pitch_deg, CameraSystem.settings.max_pitch_deg)
	turned.emit()


func set_zoom(value: float) -> void:
	zoom = clampf(value, 1.0, Constants.CAMERA_MAX_ZOOM)


func _process(delta: float) -> void:
	if camera_id == &"" or not is_visible_in_tree():
		return
	var real: float = TabletContext.real_delta(delta)
	var stick: Vector2 = Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down", STICK_DEAD)
	if stick != Vector2.ZERO:
		rotate_view(-stick.x * STICK_DEG_PER_S * real / zoom, -stick.y * STICK_DEG_PER_S * real / zoom)
	_left_s -= real
	if _left_s > 0.0 or not CameraSystem.claim_render_frame():
		return
	_left_s = Constants.CAMERA_LIVE_INTERVAL_S
	renders += 1
	_clock.text = StationData.moment_text(StationData.now_hours())
	if is_near():
		_camera.global_transform = get_pose()
		_camera.fov = get_fov()
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	else:
		stage.set_pose(get_pose(), get_fov())
		stage.show_moment(StationData.now_hours())
		stage.render()


func _gui_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null:
		if button.button_index == MOUSE_BUTTON_LEFT:
			_dragging = button.pressed
		elif button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_UP:
			set_zoom(zoom + CameraSystem.settings.zoom_step)
		elif button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			set_zoom(zoom - CameraSystem.settings.zoom_step)
		accept_event()
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null and _dragging:
		rotate_view(motion.relative.x * DRAG_DEG_PER_PX / zoom, motion.relative.y * DRAG_DEG_PER_PX / zoom)
		accept_event()


## Marks what is in the middle of the picture: a car, a man, else the ground. Returns the mark's letter ("" = none).
func mark_center() -> String:
	var eye: Transform3D = get_pose()
	var screen: Vector2 = Vector2(Constants.CAMERA_LIVE_SIZE)
	var best: Dictionary = {"px": MARK_PX}
	for source: Dictionary in [CameraSystem.vehicles, CameraSystem.people]:
		for id: Variant in source:
			var at: Vector3 = source[id]["position"]
			var px: Vector2 = CameraSystem.project_point(eye, get_fov(), screen, at)
			if px.x >= 0.0 and at.distance_to(eye.origin) < Constants.CAMERA_FAR_M and px.distance_to(screen * 0.5) < float(best["px"]):
				best = {"px": px.distance_to(screen * 0.5), "who": id, "at": at, "kind": &"vehicle" if source == CameraSystem.vehicles else &"suspect"}
	var slot: int = -1
	if best.has("who"):
		slot = RadioSystem.place_mark(best["at"], best["who"], best["kind"])
		CameraSystem.tracker.follow(best["who"], CameraRecorder.KIND_CAR if best["kind"] == &"vehicle" else CameraRecorder.KIND_PERSON, camera_id)
	elif -eye.basis.z.y < -0.01:
		slot = RadioSystem.place_mark(eye.origin - eye.basis.z * (-eye.origin.y / -eye.basis.z.y), &"", &"ground")
	return RadioSystem.MARK_LETTERS[slot] if slot >= 0 else ""


## The place the middle of the picture shows on the street.
func get_street_point() -> Vector3:
	return CameraSites.get_focus(get_pose())
