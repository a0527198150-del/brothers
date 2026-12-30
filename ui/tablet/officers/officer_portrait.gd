class_name OfficerPortrait
extends SubViewportContainer
## The face on an officer's card: his own 3D look (HumanLook by seed) rendered once into a small picture.
## One render when the officer changes, nothing per frame.

const VIEW_SIZE: Vector2i = Vector2i(168, 200)
const CAMERA_DISTANCE_M: float = 1.02
const CAMERA_FOV_DEG: float = 27.0
const HEAD_DROP_M: float = 0.2
const BACK_COLOR: Color = Color(0.16, 0.21, 0.31)
const RENDER_FRAMES: int = 3

var viewport: SubViewport = null
var model: HumanModel = null
var _camera: Camera3D = null
var _seed: int = -1
var _frames_left: int = 0


func _init() -> void:
	custom_minimum_size = Vector2(VIEW_SIZE)
	stretch = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	viewport = SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_2X
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)
	var environment: WorldEnvironment = WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = BACK_COLOR
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color(0.75, 0.8, 0.9)
	environment.environment.ambient_light_energy = 0.55
	viewport.add_child(environment)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-28.0, 212.0, 0.0)
	sun.light_energy = 1.25
	viewport.add_child(sun)
	_camera = Camera3D.new()
	_camera.fov = CAMERA_FOV_DEG
	viewport.add_child(_camera)


## Shows [param look] (rebuilds only when [param look_id] changed).
func show_look(look: HumanLook, look_id: int) -> void:
	if look_id == _seed and model != null:
		return
	_seed = look_id
	if model != null:
		model.queue_free()
	model = HumanModel.new()
	model.look = look
	viewport.add_child(model)
	var eye_y: float = look.height_m - HEAD_DROP_M
	# The model faces -Z: the camera stands in front of him, a little to the side.
	_camera.position = Vector3(0.16, eye_y + 0.04, -CAMERA_DISTANCE_M)
	_camera.look_at_from_position(_camera.position, Vector3(0.0, eye_y, 0.0), Vector3.UP)
	_frames_left = RENDER_FRAMES


func _process(_delta: float) -> void:
	if _frames_left > 0 and is_visible_in_tree():
		_frames_left -= 1
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
