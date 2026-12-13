class_name SecurityCameraScreen
extends PanelContainer
## One live security camera screen (CLAUDE.md §7.11, stage-0 "camera screen" toggle): a 320×180 SubViewport
## that shares the game's World3D, rendered with UPDATE_ONCE every Constants.CAMERA_LIVE_INTERVAL_S
## (10 fps). At most one security-camera render is requested per frame for all screens together
## (Constants.CAMERA_MAX_RENDERS_PER_FRAME). No shadows atlas, far = Constants.CAMERA_FAR_M, no get_image().
## The picture goes through shaders/security_cam.gdshader; a name, a running clock and a REC dot sit on top.
## Place it with set_camera_transform(); turn it on and off with set_live(bool).

signal live_changed(live: bool)

const SHADER_PATH: String = "res://shaders/security_cam.gdshader"
const DISPLAY_SCALE: float = 1.25
const FRAME_BORDER_PX: int = 3
const FRAME_COLOR: Color = Color(0.36, 0.4, 0.46)
const FRAME_BACKGROUND: Color = Color(0.02, 0.03, 0.05, 1.0)
const LABEL_FONT_SIZE: int = 16
const LABEL_OUTLINE_PX: int = 4
const LABEL_MARGIN_PX: int = 8
const REC_COLOR: Color = Color(0.784, 0.063, 0.18)
const REC_DOT_SIZE_PX: float = 12.0
const REC_BLINK_HZ: float = 1.0
const CLOCK_UPDATE_INTERVAL_S: float = 0.25
const SECONDS_PER_MINUTE: float = 60.0
const CAMERA_NEAR_M: float = 0.2
const CAMERA_FOV_DEG: float = 62.0

## Frame number of the last security-camera render request (shared by every screen).
static var last_render_request_frame: int = -1

var live: bool = false
var camera_name_key: String = "TOOLS_CAMERA_NAME_STAGE0"

var sub_viewport: SubViewport = null
var camera: Camera3D = null
var picture: TextureRect = null
var render_requests: int = 0

var _name_label: Label = null
var _clock_label: Label = null
var _rec_dot: ColorRect = null
var _rec_label: Label = null
var _render_timer: float = 0.0
var _clock_timer: float = 0.0
var _blink_time: float = 0.0


func _init() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LTR


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame: StyleBoxFlat = StyleBoxFlat.new()
	frame.bg_color = FRAME_BACKGROUND
	frame.border_color = FRAME_COLOR
	frame.set_border_width_all(FRAME_BORDER_PX)
	frame.set_corner_radius_all(floori(Constants.UI_CORNER_RADIUS * 0.5))
	frame.set_content_margin_all(FRAME_BORDER_PX)
	add_theme_stylebox_override(&"panel", frame)
	_build_viewport()
	_build_picture()
	_build_labels()
	set_live(live)


func _process(delta: float) -> void:
	if not live:
		return
	_render_timer += delta
	if _render_timer >= Constants.CAMERA_LIVE_INTERVAL_S:
		if request_render():
			_render_timer = fmod(_render_timer, Constants.CAMERA_LIVE_INTERVAL_S)
	_clock_timer += delta
	if _clock_timer >= CLOCK_UPDATE_INTERVAL_S:
		_clock_timer = 0.0
		_update_clock()
	_blink_time += delta
	var rec_visible: bool = fmod(_blink_time * REC_BLINK_HZ, 1.0) < 0.5
	_rec_dot.visible = rec_visible


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_name_label.text = tr(camera_name_key)
		_rec_label.text = tr(&"TOOLS_CAMERA_REC")


## Asks the SubViewport for one frame, unless a security camera already asked during this frame.
## Returns true if the request was made.
func request_render() -> bool:
	var frame: int = Engine.get_process_frames()
	if frame == last_render_request_frame:
		return false
	last_render_request_frame = frame
	sub_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	render_requests += 1
	return true


## Turns the live picture on or off. Off = the SubViewport is never rendered.
func set_live(value: bool) -> void:
	live = value
	visible = value
	if sub_viewport != null:
		sub_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		if value:
			_render_timer = Constants.CAMERA_LIVE_INTERVAL_S
			_update_clock()
	live_changed.emit(value)


## Pins the screen to the physical top-left corner (it keeps its side in the right-to-left UI).
## Call after the screen is in the tree.
func place_top_left(margin_px: float) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, int(margin_px))


## Moves the camera (world transform, e.g. from street.get_security_camera_transform()).
func set_camera_transform(world_transform: Transform3D) -> void:
	camera.global_transform = world_transform


func _build_viewport() -> void:
	sub_viewport = SubViewport.new()
	sub_viewport.size = Constants.CAMERA_LIVE_SIZE
	sub_viewport.own_world_3d = false
	sub_viewport.disable_3d = false
	sub_viewport.positional_shadow_atlas_size = 0
	sub_viewport.msaa_3d = Viewport.MSAA_DISABLED
	sub_viewport.use_occlusion_culling = true
	sub_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	sub_viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	sub_viewport.audio_listener_enable_3d = false
	camera = Camera3D.new()
	camera.far = Constants.CAMERA_FAR_M
	camera.near = CAMERA_NEAR_M
	camera.fov = CAMERA_FOV_DEG
	camera.cull_mask = Constants.SECURITY_CAMERA_CULL_MASK
	camera.current = true
	sub_viewport.add_child(camera)
	add_child(sub_viewport)


func _build_picture() -> void:
	picture = TextureRect.new()
	picture.texture = sub_viewport.get_texture()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	picture.custom_minimum_size = Vector2(Constants.CAMERA_LIVE_SIZE) * DISPLAY_SCALE
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader: Shader = load(SHADER_PATH) as Shader
	if shader != null:
		var shader_material: ShaderMaterial = ShaderMaterial.new()
		shader_material.shader = shader
		picture.material = shader_material
	add_child(picture)


func _build_labels() -> void:
	var overlay: MarginContainer = MarginContainer.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		overlay.add_theme_constant_override(side, LABEL_MARGIN_PX)
	add_child(overlay)
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(column)
	var top_row: HBoxContainer = HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(top_row)
	_rec_dot = ColorRect.new()
	_rec_dot.color = REC_COLOR
	_rec_dot.custom_minimum_size = Vector2(REC_DOT_SIZE_PX, REC_DOT_SIZE_PX)
	_rec_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_row.add_child(_rec_dot)
	_rec_label = _make_label(tr(&"TOOLS_CAMERA_REC"), HORIZONTAL_ALIGNMENT_LEFT)
	_rec_label.add_theme_color_override(&"font_color", REC_COLOR.lightened(0.2))
	top_row.add_child(_rec_label)
	_name_label = _make_label(tr(camera_name_key), HORIZONTAL_ALIGNMENT_RIGHT)
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(_name_label)
	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(spacer)
	_clock_label = _make_label("", HORIZONTAL_ALIGNMENT_RIGHT)
	column.add_child(_clock_label)


func _make_label(text: String, alignment: HorizontalAlignment) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.horizontal_alignment = alignment
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override(&"font", UIManager.get_font(&"ui_bold"))
	label.add_theme_font_size_override(&"font_size", LABEL_FONT_SIZE)
	label.add_theme_color_override(&"font_color", Color(0.95, 0.97, 0.95))
	label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	label.add_theme_constant_override(&"outline_size", LABEL_OUTLINE_PX)
	return label


func _update_clock() -> void:
	if _clock_label == null:
		return
	var total_minutes: float = TimeWeather.hour * Constants.MINUTES_PER_HOUR
	var hours: int = int(TimeWeather.hour) % int(Constants.HOURS_PER_DAY)
	var minutes: int = int(total_minutes) % int(Constants.MINUTES_PER_HOUR)
	var seconds: int = int((total_minutes - floorf(total_minutes)) * SECONDS_PER_MINUTE)
	var time_text: String = "%02d:%02d:%02d" % [hours, minutes, seconds]
	_clock_label.text = tr(&"TOOLS_CAMERA_CLOCK").format({"day": TimeWeather.day, "time": time_text})
