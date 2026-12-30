class_name ReplayStage
extends SubViewport
## The picture of a recording: a small world of its own with the camera's bubble, the light of that hour and the cars
## and people the recorder remembers. One camera picture like every other: the owner asks render() only after
## CameraSystem.claim_render_frame().

const NEAR_M: float = 0.2
const SUN_DAY: Color = Color(1.0, 0.96, 0.88)
const SUN_LOW: Color = Color(1.0, 0.66, 0.42)
const SKY_DAY: Color = Color(0.55, 0.66, 0.78)
const SKY_NIGHT: Color = Color(0.02, 0.028, 0.05)
const AMBIENT_NIGHT: Color = Color(0.13, 0.16, 0.24)
const MOON: Color = Color(0.5, 0.62, 0.9)

var camera_id: StringName = &""
var camera: Camera3D = null
var bubble: CameraBubble = null
var puppets: CameraPuppets = null
var shown_h: float = -1.0
var entities: Array[Dictionary] = []

var _sun: DirectionalLight3D = null
var _environment: Environment = null


func _init() -> void:
	size = Constants.CAMERA_LIVE_SIZE
	own_world_3d = true
	positional_shadow_atlas_size = 0
	msaa_3d = Viewport.MSAA_DISABLED
	audio_listener_enable_3d = false
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	_environment = Environment.new()
	_environment.background_mode = Environment.BG_COLOR
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var holder: WorldEnvironment = WorldEnvironment.new()
	holder.environment = _environment
	add_child(holder)
	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = false
	add_child(_sun)
	camera = Camera3D.new()
	camera.near = NEAR_M
	camera.far = Constants.CAMERA_FAR_M
	camera.current = true
	add_child(camera)
	puppets = CameraPuppets.new()
	add_child(puppets)


## Builds the street of [param new_camera_id].
func set_camera(new_camera_id: StringName) -> void:
	if new_camera_id == camera_id:
		return
	camera_id = new_camera_id
	puppets.clear()
	if bubble != null:
		bubble.queue_free()
		bubble = null
	if camera_id == &"":
		return
	bubble = CameraBubble.new()
	bubble.setup(CameraSystem.get_point(camera_id), true)
	add_child(bubble)
	bubble.add_lamp_lights()
	set_pose(CameraSystem.get_point_transform(camera_id), get_base_fov(camera_id))


static func get_base_fov(id: StringName) -> float:
	var pose: Dictionary = CameraSites.find_pose(id)
	if not pose.is_empty() and float(pose["fov"]) > 0.0:
		return float(pose["fov"])
	var point: CameraPoint = CameraSystem.get_point(id)
	return point.fov_deg if point != null else 62.0


func set_pose(pose: Transform3D, fov: float) -> void:
	camera.transform = pose
	camera.fov = fov


## Puts the street in the state of [param at_h] (absolute game hours). [param rows] = the frames of a clip instead of
## the recorder's memory.
func show_moment(at_h: float, run: bool = true, rows: Array = []) -> void:
	shown_h = at_h
	if rows.is_empty():
		entities = CameraSystem.recorder.get_entities(camera_id, at_h)
	else:
		entities.clear()
		for row: Variant in rows:
			entities.append(CameraRecorder.read_row(StationData.list(row)))
	puppets.show_entities(entities, run)
	_set_light(fposmod(at_h, 24.0))


func _set_light(hour: float) -> void:
	var height: float = sin((hour - 6.0) / 12.0 * PI)
	var day: float = smoothstep(-0.12, 0.25, height)
	_environment.background_color = SKY_NIGHT.lerp(SKY_DAY, day)
	_environment.ambient_light_color = AMBIENT_NIGHT.lerp(Color(0.72, 0.78, 0.86), day)
	_environment.ambient_light_energy = lerpf(1.5, 0.55, day)
	_sun.light_color = MOON.lerp(SUN_LOW.lerp(SUN_DAY, smoothstep(0.1, 0.5, height)), day)
	_sun.light_energy = lerpf(0.2, 0.95, day)
	_sun.rotation = Vector3(-deg_to_rad(lerpf(28.0, 62.0, clampf(height, 0.0, 1.0))), (hour - 12.0) / 12.0 * PI, 0.0)
	for lamp: Node in bubble.get_children() if bubble != null else []:
		if lamp is OmniLight3D:
			(lamp as OmniLight3D).visible = day < 0.4


## One picture (the caller holds the one-render-per-frame guard).
func render() -> void:
	render_target_update_mode = SubViewport.UPDATE_ONCE
