class_name MonitorZoomView
extends Control
## The enlarged screen of the monitor wall (partF §13 "enlarged screen"): the live 320×180 picture shown big
## through the security-camera shader, with the camera name, clock, live / paused state, zoom, the
## rotation gauge, T marks as blue diamonds (A / B / C), a crosshair, the plate rectangle drawn with the
## mouse on a paused picture, and short result lines. All state comes from MonitorWall; this view draws
## and reports the rectangle (in 320×180 picture pixels).

signal rect_drawn(picture_rect: Rect2)

const SHADER_PATH: String = "res://shaders/security_cam.gdshader"
const PICTURE_ASPECT: float = 16.0 / 9.0
const MARGIN_PX: float = 8.0
const BOTTOM_RESERVED_PX: float = 40.0
const TEXT_COLOR: Color = Color(0.95, 0.97, 0.95)
const DIM_TEXT: Color = Color(0.7, 0.74, 0.78)
const LIVE_COLOR: Color = Color(0.9, 0.16, 0.2)
const PAUSE_COLOR: Color = Color(1.0, 0.8, 0.25)
const MARK_COLOR: Color = Color(0.25, 0.55, 1.0)
const MARK_OUTLINE: Color = Color(0.9, 0.95, 1.0)
const RECT_COLOR: Color = Color(1.0, 0.85, 0.2)
const CROSS_COLOR: Color = Color(1.0, 1.0, 1.0, 0.55)
const GAUGE_COLOR: Color = Color(0.85, 0.88, 0.92, 0.85)
const FRAME_COLOR: Color = Color(0.22, 0.24, 0.28)
const FONT_SIZE: int = 22
const BIG_FONT_SIZE: int = 26
const SMALL_FONT_SIZE: int = 17
const OUTLINE_PX: int = 5
const MARK_SIZE_PX: float = 16.0
const CROSS_SIZE_PX: float = 14.0
const GAUGE_WIDTH_PX: float = 220.0
const MESSAGE_SECONDS: float = 4.0

var picture: TextureRect = null
## Draws marks, crosshair, the plate rectangle and the rotation gauge above the picture.
var overlay: Control = null
var picture_rect: Rect2 = Rect2()
## Marks to draw: {"letter": String, "pos": Vector2 (picture pixels)}.
var marks: Array[Dictionary] = []
var paused: bool = false
var yaw_deg: float = 0.0
var pitch_deg: float = 0.0
var zoom: float = 1.0
var show_rec: bool = false

var _name_label: Label = null
var _clock_label: Label = null
var _state_label: Label = null
var _zoom_label: Label = null
var _message_label: Label = null
var _legend_label: Label = null
var _rec_label: Label = null
var _dragging: bool = false
var _drag_from: Vector2 = Vector2.ZERO
var _drag_to: Vector2 = Vector2.ZERO
var _message_left_s: float = 0.0
var _frame_back_s: float = 0.0


func _init() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	picture = TextureRect.new()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader: Shader = load(SHADER_PATH) as Shader
	if shader != null:
		var shader_material: ShaderMaterial = ShaderMaterial.new()
		shader_material.shader = shader
		picture.material = shader_material
	add_child(picture)
	overlay = Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.draw.connect(_draw_overlay)
	add_child(overlay)
	_name_label = _make_label(BIG_FONT_SIZE, &"ui_black", HORIZONTAL_ALIGNMENT_RIGHT)
	_clock_label = _make_label(FONT_SIZE, &"ui_bold", HORIZONTAL_ALIGNMENT_RIGHT)
	_state_label = _make_label(FONT_SIZE, &"ui_black", HORIZONTAL_ALIGNMENT_LEFT)
	_zoom_label = _make_label(FONT_SIZE, &"ui_bold", HORIZONTAL_ALIGNMENT_LEFT)
	_rec_label = _make_label(FONT_SIZE, &"ui_black", HORIZONTAL_ALIGNMENT_LEFT)
	_rec_label.text = "● " + tr("CAM_WALL_REC")
	_rec_label.add_theme_color_override(&"font_color", LIVE_COLOR)
	_message_label = _make_label(FONT_SIZE, &"ui_bold", HORIZONTAL_ALIGNMENT_CENTER)
	_message_label.add_theme_color_override(&"font_color", PAUSE_COLOR)
	_legend_label = _make_label(SMALL_FONT_SIZE, &"ui", HORIZONTAL_ALIGNMENT_CENTER)
	_legend_label.modulate = DIM_TEXT
	_legend_label.visible = false
	resized.connect(_layout)
	_layout()


func _process(delta: float) -> void:
	if _message_left_s > 0.0:
		_message_left_s -= delta
		if _message_left_s <= 0.0:
			_message_label.text = ""


## Sets the live texture shown big.
func set_texture(texture: Texture2D) -> void:
	picture.texture = texture


## Name, clock and legend texts.
func set_texts(camera_name: String, clock_text: String, legend_text: String) -> void:
	_name_label.text = camera_name
	_clock_label.text = clock_text
	_legend_label.text = legend_text


## Live / paused state, how far back the paused frame is, zoom and rotation for the gauge.
func set_view_state(is_paused: bool, frame_back_s: float, new_zoom: float, new_yaw: float, new_pitch: float, rec: bool) -> void:
	paused = is_paused
	_frame_back_s = frame_back_s
	zoom = new_zoom
	yaw_deg = new_yaw
	pitch_deg = new_pitch
	show_rec = rec
	if paused:
		_state_label.text = "❚❚ " + tr("CAM_WALL_PAUSED")
		if frame_back_s > 0.0:
			_state_label.text += "  ·  " + tr("CAM_WALL_FRAME_BACK").format({"seconds": "%.1f" % frame_back_s})
		_state_label.add_theme_color_override(&"font_color", PAUSE_COLOR)
	else:
		_state_label.text = "● " + tr("CAM_WALL_LIVE")
		_state_label.add_theme_color_override(&"font_color", LIVE_COLOR.lightened(0.2))
	_zoom_label.text = tr("CAM_WALL_ZOOM").format({"zoom": "%.1f" % zoom})
	_rec_label.visible = rec
	if not paused:
		_dragging = false
	_redraw()


## The picture is a recording, not the street now: [param text] says how long ago it was.
func set_playback(text: String, is_paused: bool) -> void:
	_state_label.text = ("❚❚ " if is_paused else "► ") + text
	_state_label.add_theme_color_override(&"font_color", PAUSE_COLOR)


## Shows a short result line (plate read, clip saved, mark placed) for a few seconds.
func show_message(text: String) -> void:
	_message_label.text = text
	_message_left_s = MESSAGE_SECONDS


## Converts a position in this control to picture pixels (320×180).
func to_picture(local_position: Vector2) -> Vector2:
	if picture_rect.size.x <= 0.0:
		return Vector2.ZERO
	return (local_position - picture_rect.position) / picture_rect.size * Vector2(Constants.CAMERA_LIVE_SIZE)


## Converts picture pixels (320×180) to a position in this control.
func from_picture(picture_position: Vector2) -> Vector2:
	return picture_rect.position + picture_position / Vector2(Constants.CAMERA_LIVE_SIZE) * picture_rect.size


func _gui_input(event: InputEvent) -> void:
	if not paused:
		return
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed and picture_rect.has_point(button.position):
			_dragging = true
			_drag_from = button.position
			_drag_to = button.position
		elif not button.pressed and _dragging:
			_dragging = false
			var rect: Rect2 = Rect2(to_picture(_drag_from), Vector2.ZERO).expand(to_picture(_drag_to))
			rect_drawn.emit(rect)
		_redraw()
		accept_event()
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null and _dragging:
		_drag_to = motion.position.clamp(picture_rect.position, picture_rect.end)
		_redraw()
		accept_event()


func _draw() -> void:
	draw_rect(picture_rect.grow(6.0), FRAME_COLOR, false, 6.0)


func _draw_overlay() -> void:
	var o: Control = overlay
	var center: Vector2 = picture_rect.get_center()
	o.draw_line(center - Vector2(CROSS_SIZE_PX, 0.0), center - Vector2(4.0, 0.0), CROSS_COLOR, 2.0)
	o.draw_line(center + Vector2(4.0, 0.0), center + Vector2(CROSS_SIZE_PX, 0.0), CROSS_COLOR, 2.0)
	o.draw_line(center - Vector2(0.0, CROSS_SIZE_PX), center - Vector2(0.0, 4.0), CROSS_COLOR, 2.0)
	o.draw_line(center + Vector2(0.0, 4.0), center + Vector2(0.0, CROSS_SIZE_PX), CROSS_COLOR, 2.0)
	var font: Font = UIManager.get_font(&"ui_black")
	for mark: Dictionary in marks:
		var p: Vector2 = from_picture(mark["pos"] as Vector2)
		if not picture_rect.has_point(p):
			continue
		var diamond: PackedVector2Array = PackedVector2Array([
			p + Vector2(0.0, -MARK_SIZE_PX), p + Vector2(MARK_SIZE_PX, 0.0),
			p + Vector2(0.0, MARK_SIZE_PX), p + Vector2(-MARK_SIZE_PX, 0.0)])
		o.draw_colored_polygon(diamond, MARK_COLOR)
		var outline: PackedVector2Array = diamond.duplicate()
		outline.append(diamond[0])
		o.draw_polyline(outline, MARK_OUTLINE, 2.0)
		o.draw_string(font, p + Vector2(-6.0, 7.0), str(mark["letter"]), HORIZONTAL_ALIGNMENT_CENTER, -1.0, 18, Color.WHITE)
	if _dragging:
		var rect: Rect2 = Rect2(_drag_from, Vector2.ZERO).expand(_drag_to)
		o.draw_rect(rect, Color(RECT_COLOR, 0.15), true)
		o.draw_rect(rect, RECT_COLOR, false, 2.0)
	var gauge_y: float = picture_rect.end.y + 22.0
	var gauge_left: float = center.x - GAUGE_WIDTH_PX * 0.5
	o.draw_line(Vector2(gauge_left, gauge_y), Vector2(gauge_left + GAUGE_WIDTH_PX, gauge_y), GAUGE_COLOR, 2.0)
	for tick: int in 5:
		var tx: float = gauge_left + GAUGE_WIDTH_PX * float(tick) / 4.0
		o.draw_line(Vector2(tx, gauge_y - 5.0), Vector2(tx, gauge_y + 5.0), GAUGE_COLOR, 2.0)
	var yaw_fraction: float = 0.5 + yaw_deg / (Constants.CAMERA_MAX_YAW_DEG * 2.0)
	var knob: Vector2 = Vector2(gauge_left + GAUGE_WIDTH_PX * clampf(yaw_fraction, 0.0, 1.0), gauge_y)
	o.draw_circle(knob, 7.0, MARK_COLOR)


func _redraw() -> void:
	queue_redraw()
	if overlay != null:
		overlay.queue_redraw()


func _layout() -> void:
	var available: Vector2 = size - Vector2(MARGIN_PX * 2.0, MARGIN_PX + BOTTOM_RESERVED_PX)
	var width: float = minf(available.x, available.y * PICTURE_ASPECT)
	var picture_size: Vector2 = Vector2(width, width / PICTURE_ASPECT)
	picture_rect = Rect2(Vector2((size.x - picture_size.x) * 0.5, MARGIN_PX), picture_size)
	picture.position = picture_rect.position
	picture.size = picture_rect.size
	var pad: float = 14.0
	_place(_name_label, Vector2(picture_rect.position.x + pad, picture_rect.position.y + pad), picture_rect.size.x - pad * 2.0)
	_place(_clock_label, Vector2(picture_rect.position.x + pad, picture_rect.end.y - 44.0), picture_rect.size.x - pad * 2.0)
	_place(_state_label, Vector2(picture_rect.position.x + pad, picture_rect.position.y + pad), picture_rect.size.x * 0.6)
	_place(_zoom_label, Vector2(picture_rect.position.x + pad, picture_rect.end.y - 44.0), picture_rect.size.x * 0.4)
	_place(_rec_label, Vector2(picture_rect.position.x + pad, picture_rect.position.y + 48.0), 160.0)
	_place(_message_label, Vector2(picture_rect.position.x, picture_rect.end.y - 92.0), picture_rect.size.x)
	_place(_legend_label, Vector2(0.0, picture_rect.end.y + 36.0), size.x)
	_redraw()


func _place(label: Label, at: Vector2, width: float) -> void:
	label.position = at
	label.size = Vector2(width, label.get_combined_minimum_size().y)


func _make_label(font_size: int, font_kind: StringName, alignment: HorizontalAlignment) -> Label:
	var label: Label = Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = alignment
	label.add_theme_font_override(&"font", UIManager.get_font(font_kind))
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", TEXT_COLOR)
	label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	label.add_theme_constant_override(&"outline_size", OUTLINE_PX)
	add_child(label)
	return label
