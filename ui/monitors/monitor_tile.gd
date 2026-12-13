class_name MonitorTile
extends PanelContainer
## One screen of the monitor wall (CLAUDE.md §7.11, partF §13): a bezel with the camera picture through
## shaders/security_cam.gdshader, the camera name ("South 2 – Shaul's grocery, Street 3"), a running clock,
## a status LED, and "live" when it is the one live screen. Its own small SubViewport holds the last still
## (UPDATE_DISABLED; the wall asks for UPDATE_ONCE in turns, never two camera renders in one frame).
## A broken camera keeps its last picture under white noise, "no signal" and a red frame.

signal pressed(slot_index: int)

enum Kind { EMPTY_POINT, WORKING, BROKEN, PIN_SLOT }

const SHADER_PATH: String = "res://shaders/security_cam.gdshader"
## Still pictures are rendered smaller than the live one (CLAUDE.md §7.11: a small SubViewport per screen).
const STILL_SIZE: Vector2i = Vector2i(192, 108)
const CAMERA_NEAR_M: float = 0.2
const BEZEL_COLOR: Color = Color(0.085, 0.095, 0.11)
const BEZEL_BORDER: Color = Color(0.2, 0.22, 0.26)
const SELECTED_BORDER: Color = Color(0.96, 0.97, 0.98)
const BROKEN_BORDER: Color = Color(0.78, 0.12, 0.14)
const ALERT_BORDER: Color = Color(1.0, 0.22, 0.2)
const SCREEN_OFF_COLOR: Color = Color(0.03, 0.035, 0.04)
const LED_OK: Color = Color(0.25, 0.85, 0.35)
const LED_BROKEN: Color = Color(0.9, 0.15, 0.15)
const LED_OFF: Color = Color(0.3, 0.32, 0.35)
const TEXT_COLOR: Color = Color(0.95, 0.97, 0.95)
const DIM_TEXT: Color = Color(0.62, 0.66, 0.7)
const LIVE_COLOR: Color = Color(0.86, 0.1, 0.16)
const BORDER_PX: int = 3
const SELECTED_BORDER_PX: int = 4
const LABEL_FONT_SIZE: int = 15
const STATUS_FONT_SIZE: int = 26
const HINT_FONT_SIZE: int = 14
const OUTLINE_PX: int = 4
const MARGIN_PX: int = 6
const LED_SIZE_PX: float = 9.0
const ALERT_BLINK_HZ: float = 3.0
const ALERT_SECONDS: float = 6.0
## White noise over a broken or empty screen (inline shader, CanvasItem only).
const NOISE_SHADER_CODE: String = """
shader_type canvas_item;
uniform float amount : hint_range(0.0, 1.0) = 0.6;
uniform float dim : hint_range(0.0, 1.0) = 0.55;
float rnd(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	float n = rnd(floor(UV * vec2(160.0, 90.0)) + vec2(floor(TIME * 24.0) * 0.37, floor(TIME * 24.0) * 0.11));
	COLOR = vec4(vec3(n), amount * (0.35 + 0.65 * n));
	COLOR.rgb *= dim + (1.0 - dim) * n;
}
"""

var slot_index: int = 0
var camera_id: StringName = &""
var kind: Kind = Kind.EMPTY_POINT
var selected: bool = false
var pinned_mark: bool = false

var sub_viewport: SubViewport = null
var camera: Camera3D = null
var picture: TextureRect = null
var still_renders: int = 0

var _screen: Panel = null
var _noise: ColorRect = null
var _name_label: Label = null
var _clock_label: Label = null
var _live_label: Label = null
var _status_label: Label = null
var _hint_label: Label = null
var _led: ColorRect = null
var _pin_label: Label = null
var _style: StyleBoxFlat = null
var _alert_left_s: float = 0.0
var _blink: float = 0.0
var _has_still: bool = false


func _init() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_RTL
	mouse_filter = Control.MOUSE_FILTER_STOP
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL


func _ready() -> void:
	_style = StyleBoxFlat.new()
	_style.bg_color = BEZEL_COLOR
	_style.set_corner_radius_all(6)
	_style.set_content_margin_all(BORDER_PX + 4)
	_style.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	_style.shadow_size = 6
	add_theme_stylebox_override(&"panel", _style)
	_build_viewport()
	_build_screen()
	_refresh_style()


func _process(delta: float) -> void:
	if _alert_left_s > 0.0:
		_alert_left_s -= delta
		_blink += delta
		_refresh_style()


func _gui_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		pressed.emit(slot_index)
		accept_event()


## Shows [param new_camera_id] as [param new_kind] (working, broken, an empty point or a pin place).
func setup(new_camera_id: StringName, new_kind: Kind, is_pinned: bool) -> void:
	if new_camera_id != camera_id:
		_has_still = false
	camera_id = new_camera_id
	kind = new_kind
	pinned_mark = is_pinned
	if not is_node_ready():
		return
	_name_label.text = CameraSystem.get_screen_name(camera_id) if camera_id != &"" else ""

	_pin_label.visible = is_pinned
	_status_label.visible = kind != Kind.WORKING
	_hint_label.visible = kind == Kind.EMPTY_POINT
	_noise.visible = kind != Kind.WORKING
	picture.visible = kind == Kind.WORKING or (kind == Kind.BROKEN and _has_still)
	match kind:
		Kind.BROKEN:
			_status_label.text = tr("CAM_WALL_NO_SIGNAL")
			(_noise.material as ShaderMaterial).set_shader_parameter(&"amount", 0.55)
		Kind.EMPTY_POINT:
			_status_label.text = tr("CAM_WALL_NO_CAMERA")
			_hint_label.text = tr("CAM_WALL_INSTALL_HINT").format({"price": MonitorWall.isolate_ltr(MonitorWall.format_money(CameraSystem.get_install_price()))})
			(_noise.material as ShaderMaterial).set_shader_parameter(&"amount", 0.12)
		Kind.PIN_SLOT:
			_status_label.text = tr("CAM_WALL_PIN_SLOT")
			(_noise.material as ShaderMaterial).set_shader_parameter(&"amount", 0.08)
		_:
			pass
	_name_label.modulate = TEXT_COLOR if kind != Kind.PIN_SLOT else DIM_TEXT
	_clock_label.visible = kind == Kind.WORKING or kind == Kind.BROKEN
	if camera_id != &"" and kind != Kind.PIN_SLOT:
		camera.global_transform = CameraSystem.get_point_transform(camera_id)
	_refresh_style()


## Marks this screen as the selected (live) one: white frame, "live", and the live texture in the picture.
func set_selected(value: bool, live_texture: Texture2D) -> void:
	selected = value
	if picture != null:
		picture.texture = live_texture if (value and live_texture != null) else sub_viewport.get_texture()
	if _live_label != null:
		_live_label.visible = value and kind == Kind.WORKING
	_refresh_style()


## True when this screen shows a working camera that may get a still render.
func wants_still() -> bool:
	return kind == Kind.WORKING and camera_id != &""


## Asks the small SubViewport for one frame (the caller holds the render-per-frame guard).
func request_still_render() -> void:
	camera.global_transform = CameraSystem.get_point_transform(camera_id)
	sub_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	still_renders += 1
	_has_still = true


## Updates the running clock text ("day 1 · 12:03:40").
func set_clock_text(text: String) -> void:
	if _clock_label != null:
		_clock_label.text = text


## Flashes the frame red for a few seconds (a camera saw a crime).
func flash_alert() -> void:
	_alert_left_s = ALERT_SECONDS
	_blink = 0.0


func _refresh_style() -> void:
	if _style == null:
		return
	var border: Color = BEZEL_BORDER
	var width: int = BORDER_PX
	if kind == Kind.BROKEN:
		border = BROKEN_BORDER
	if selected:
		border = SELECTED_BORDER
		width = SELECTED_BORDER_PX
	if _alert_left_s > 0.0 and fmod(_blink * ALERT_BLINK_HZ, 1.0) < 0.5:
		border = ALERT_BORDER
		width = SELECTED_BORDER_PX
	_style.border_color = border
	_style.set_border_width_all(width)
	if _led != null:
		_led.color = LED_OK if kind == Kind.WORKING else (LED_BROKEN if kind == Kind.BROKEN else LED_OFF)


func _build_viewport() -> void:
	sub_viewport = SubViewport.new()
	sub_viewport.size = STILL_SIZE
	sub_viewport.own_world_3d = false
	sub_viewport.positional_shadow_atlas_size = 0
	sub_viewport.msaa_3d = Viewport.MSAA_DISABLED
	sub_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	sub_viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	sub_viewport.audio_listener_enable_3d = false
	camera = Camera3D.new()
	camera.far = Constants.CAMERA_FAR_M
	camera.near = CAMERA_NEAR_M
	camera.fov = 62.0
	camera.cull_mask = Constants.SECURITY_CAMERA_CULL_MASK
	camera.current = true
	sub_viewport.add_child(camera)
	add_child(sub_viewport)


func _build_screen() -> void:
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override(&"separation", 4)
	add_child(column)
	_screen = Panel.new()
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_screen.clip_contents = true
	var screen_style: StyleBoxFlat = StyleBoxFlat.new()
	screen_style.bg_color = SCREEN_OFF_COLOR
	screen_style.set_corner_radius_all(3)
	_screen.add_theme_stylebox_override(&"panel", screen_style)
	column.add_child(_screen)
	picture = TextureRect.new()
	picture.texture = sub_viewport.get_texture()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shader: Shader = load(SHADER_PATH) as Shader
	if shader != null:
		var shader_material: ShaderMaterial = ShaderMaterial.new()
		shader_material.shader = shader
		picture.material = shader_material
	_screen.add_child(picture)
	_noise = ColorRect.new()
	_noise.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_noise.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var noise_shader: Shader = Shader.new()
	noise_shader.code = NOISE_SHADER_CODE
	var noise_material: ShaderMaterial = ShaderMaterial.new()
	noise_material.shader = noise_shader
	_noise.material = noise_material
	_screen.add_child(_noise)
	var overlay: MarginContainer = MarginContainer.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		overlay.add_theme_constant_override(side, MARGIN_PX)
	_screen.add_child(overlay)
	var layer: VBoxContainer = VBoxContainer.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(layer)
	var top_row: HBoxContainer = HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(top_row)
	_name_label = _make_label(LABEL_FONT_SIZE, &"ui_bold")
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top_row.add_child(_name_label)
	_live_label = _make_label(LABEL_FONT_SIZE, &"ui_black")
	_live_label.text = "● " + tr("CAM_WALL_LIVE")
	_live_label.add_theme_color_override(&"font_color", LIVE_COLOR.lightened(0.25))
	_live_label.visible = false
	top_row.add_child(_live_label)
	var middle: CenterContainer = CenterContainer.new()
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layer.add_child(middle)
	var status_column: VBoxContainer = VBoxContainer.new()
	status_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	middle.add_child(status_column)
	_status_label = _make_label(STATUS_FONT_SIZE, &"ui_black")
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_column.add_child(_status_label)
	_hint_label = _make_label(HINT_FONT_SIZE, &"ui")
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.modulate = DIM_TEXT
	status_column.add_child(_hint_label)
	_clock_label = _make_label(LABEL_FONT_SIZE, &"ui_bold")
	layer.add_child(_clock_label)
	var bottom: HBoxContainer = HBoxContainer.new()
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_theme_constant_override(&"separation", 8)
	column.add_child(bottom)
	_led = ColorRect.new()
	_led.custom_minimum_size = Vector2(LED_SIZE_PX, LED_SIZE_PX)
	_led.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_led.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(_led)
	var number_label: Label = _make_label(HINT_FONT_SIZE, &"ui_bold")
	number_label.text = str(slot_index + 1)
	number_label.modulate = DIM_TEXT
	bottom.add_child(number_label)
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(spacer)
	_pin_label = _make_label(HINT_FONT_SIZE, &"ui")
	_pin_label.text = tr("CAM_WALL_PINNED")
	_pin_label.modulate = DIM_TEXT
	_pin_label.visible = false
	bottom.add_child(_pin_label)
	setup(camera_id, kind, pinned_mark)


func _make_label(font_size: int, font_kind: StringName) -> Label:
	var label: Label = Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override(&"font", UIManager.get_font(font_kind))
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", TEXT_COLOR)
	label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	label.add_theme_constant_override(&"outline_size", OUTLINE_PX)
	return label
