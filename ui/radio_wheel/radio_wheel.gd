class_name RadioWheel
extends Control
## The radio wheel (partD, partF, CLAUDE.md §7.6): outer ring = who (all, partners, Rafi, Meir,
## dispatch, then units), inner ring = what (commands that fit the recipient, rank, context and flags).
## Mouse: the direction from the centre picks a segment, the distance picks the ring. Pad: the right stick;
## half way = inner ring, all the way = outer ring. RadioHud opens it on a long Q / LB and closes it on release.

## A command was chosen (release of Q over a command).
signal command_chosen(recipient_id: StringName, command_id: StringName)
## The wheel closed without a command.
signal cancelled

const INNER_RADIUS: float = 78.0
const RING_SPLIT_RADIUS: float = 205.0
const OUTER_RADIUS: float = 300.0
const RING_GAP: float = 8.0
const SEGMENT_GAP_RAD: float = 0.025
const ARC_POINTS: int = 24
const CENTER_DEAD_ZONE: float = 52.0
const PAD_INNER_MIN: float = 0.35
const PAD_OUTER_MIN: float = 0.85
const LABEL_SIZE: Vector2 = Vector2(150.0, 56.0)
const COLOR_RING: Color = Color(0.06, 0.09, 0.15, 0.86)
const COLOR_RING_OUTER: Color = Color(0.09, 0.13, 0.21, 0.9)
const COLOR_HOVER: Color = Color(0.36, 0.6, 0.98, 0.92)
const COLOR_SELECTED_OUTER: Color = Color(0.24, 0.4, 0.7, 0.95)
const COLOR_EDGE: Color = Color(0.82, 0.85, 0.89, 0.55)
const COLOR_DISABLED_TEXT: Color = Color(0.6, 0.64, 0.7)
const COLOR_BACKDROP: Color = Color(0.0, 0.02, 0.06, 0.45)
## Screen height kept free under the wheel for the subtitles.
const BOTTOM_RESERVE: float = 215.0
const BACKDROP_PAD: float = 26.0
const MIN_SCALE: float = 0.6
const HINT_GAP: float = 30.0
const CENTER_TITLE_FONT_SIZE: int = 19

## True while the wheel is shown.
var is_open: bool = false
## Outer ring entries { id, label_key }.
var recipients: Array[Dictionary] = []
## Inner ring entries (command dictionaries from RadioSystem).
var commands: Array[Dictionary] = []
## Selected outer index.
var recipient_index: int = 0
## Hovered inner index, -1 when none.
var command_index: int = -1

var _recipient_labels: Array[Label] = []
var _command_labels: Array[Label] = []
var _center_title: Label = null
var _center_sub: Label = null
var _hint_label: Label = null
var _pad_vector: Vector2 = Vector2.ZERO
## Size factor and centre of the wheel (it shrinks on small screens and stays above the subtitles).
var _k: float = 1.0
var _center: Vector2 = Vector2.ZERO


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	visible = false
	_center_title = _make_label(UIManager.get_font(&"ui_black") if is_instance_valid(UIManager) else null, CENTER_TITLE_FONT_SIZE)
	_center_title.autowrap_mode = TextServer.AUTOWRAP_OFF
	_center_sub = _make_label(UIManager.get_font(&"ui") if is_instance_valid(UIManager) else null, 17)
	_center_sub.modulate = Constants.UI_COLOR_TEXT_DIM
	_hint_label = _make_label(UIManager.get_font(&"ui") if is_instance_valid(UIManager) else null, Constants.UI_FONT_SIZE_SMALL)
	_hint_label.modulate = Constants.UI_COLOR_TEXT_DIM
	resized.connect(_layout_labels)


## Opens the wheel (keeps the last chosen recipient).
func open() -> void:
	recipients = RadioSystem.get_wheel_recipients()
	if recipient_index >= recipients.size():
		recipient_index = 0
	var last_recipient: StringName = RadioSystem.last_command.get("recipient_id", &"") as StringName
	for i: int in recipients.size():
		if recipients[i]["id"] == last_recipient:
			recipient_index = i
	# partD: aiming at an officer before opening the wheel chooses his unit.
	for i: int in recipients.size():
		if RadioSystem.aimed_unit != &"" and recipients[i]["id"] == RadioSystem.aimed_unit:
			recipient_index = i
	is_open = true
	visible = true
	command_index = -1
	_pad_vector = Vector2.ZERO
	_rebuild()


## Closes the wheel. send = true sends the hovered command (release of Q), else cancels.
func close(send: bool) -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	if send and command_index >= 0 and command_index < commands.size():
		command_chosen.emit(recipients[recipient_index]["id"] as StringName, commands[command_index]["id"] as StringName)
	else:
		cancelled.emit()


## Selects a recipient by index (tests and pad shortcuts).
func select_recipient(index: int) -> void:
	if recipients.is_empty():
		return
	recipient_index = clampi(index, 0, recipients.size() - 1)
	command_index = -1
	_rebuild()


## Hovers a command by index (tests).
func select_command(index: int) -> void:
	command_index = clampi(index, -1, commands.size() - 1)
	_refresh_labels()
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventMouseMotion:
		_pick_at((event as InputEventMouseMotion).position)
	elif event is InputEventJoypadMotion:
		var motion: InputEventJoypadMotion = event as InputEventJoypadMotion
		if motion.axis == JOY_AXIS_RIGHT_X:
			_pad_vector.x = motion.axis_value
		elif motion.axis == JOY_AXIS_RIGHT_Y:
			_pad_vector.y = motion.axis_value
		else:
			return
		_pick_with_pad()


func _pick_at(screen_position: Vector2) -> void:
	var offset: Vector2 = screen_position - (get_global_rect().position + _center)
	var distance: float = offset.length()
	if distance < CENTER_DEAD_ZONE * _k:
		if command_index != -1:
			command_index = -1
			_refresh_labels()
			queue_redraw()
		return
	_pick_direction(offset, distance > (RING_SPLIT_RADIUS + RING_GAP * 0.5) * _k)


func _pick_with_pad() -> void:
	var length: float = _pad_vector.length()
	if length < PAD_INNER_MIN:
		return
	_pick_direction(_pad_vector, length >= PAD_OUTER_MIN)


func _pick_direction(offset: Vector2, outer: bool) -> void:
	if outer:
		var index: int = _segment_at(offset, recipients.size())
		if index >= 0 and index != recipient_index:
			recipient_index = index
			command_index = -1
			_rebuild()
	else:
		var hovered: int = _segment_at(offset, commands.size())
		if hovered != command_index:
			command_index = hovered
			_refresh_labels()
			queue_redraw()


## Segment index for a direction: segment 0 is at the top, then clockwise.
func _segment_at(offset: Vector2, count: int) -> int:
	if count <= 0:
		return -1
	var angle: float = fposmod(atan2(offset.x, -offset.y), TAU)
	var step: float = TAU / float(count)
	return int(fposmod(angle + step * 0.5, TAU) / step) % count


func _segment_center_angle(index: int, count: int) -> float:
	return TAU / float(count) * float(index)


func _rebuild() -> void:
	commands = RadioSystem.get_commands_for(recipients[recipient_index]["id"] as StringName) if not recipients.is_empty() else []
	for label: Label in _recipient_labels:
		label.queue_free()
	for label: Label in _command_labels:
		label.queue_free()
	_recipient_labels.clear()
	_command_labels.clear()
	var bold: Font = UIManager.get_font(&"ui_bold") if is_instance_valid(UIManager) else null
	for entry: Dictionary in recipients:
		var label: Label = _make_label(bold, 19 if recipients.size() <= 8 else 16)
		label.text = _recipient_text(entry)
		if RadioSystem.FIELD_UNIT_KINDS.has(RadioSystem.get_speaker_kind(entry["id"] as StringName)):
			label.add_theme_color_override(&"font_color", RadioSystem.get_speaker_color(entry["id"] as StringName).lerp(Color.WHITE, 0.45))
		_recipient_labels.append(label)
	for entry: Dictionary in commands:
		var label: Label = _make_label(bold, 17)
		label.text = tr(str(entry["label_key"]))
		_command_labels.append(label)
	var is_pad: bool = is_instance_valid(GameState) and str(GameState.get("last_input_device")) == Constants.INPUT_DEVICE_PAD
	_hint_label.text = tr("RADIO_WHEEL_HINT_PAD" if is_pad else "RADIO_WHEEL_HINT_KB")
	_layout_labels()
	_refresh_labels()
	queue_redraw()


## Name of an outer segment; a unit shows its call sign and how far it is ("patrol 12 / 400 m").
func _recipient_text(entry: Dictionary) -> String:
	if not entry.has("label"):
		return tr(str(entry["label_key"]))
	var distance: float = float(entry.get("distance", -1.0))
	if distance < 0.0:
		return str(entry["label"])
	return "%s\n%s" % [entry["label"], tr("RADIO_WHEEL_DISTANCE").format({"m": roundi(distance / 10.0) * 10})]


func _make_label(font: Font, font_size: int) -> Label:
	var label: Label = Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text_direction = Control.TEXT_DIRECTION_RTL
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.size = LABEL_SIZE
	if font != null:
		label.add_theme_font_override(&"font", font)
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_constant_override(&"outline_size", 4)
	label.add_theme_color_override(&"font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	add_child(label)
	return label


func _update_geometry() -> void:
	var usable: float = maxf(size.y - BOTTOM_RESERVE, 1.0)
	_k = clampf(usable / (2.0 * (OUTER_RADIUS + BACKDROP_PAD)), MIN_SCALE, 1.0)
	_center = Vector2(size.x * 0.5, minf(size.y * 0.5, usable * 0.5))


func _layout_labels() -> void:
	_update_geometry()
	var center: Vector2 = _center
	var outer_mid: float = (RING_SPLIT_RADIUS + RING_GAP + OUTER_RADIUS) * 0.5 * _k
	var inner_mid: float = ((INNER_RADIUS + RING_SPLIT_RADIUS) * 0.5 + 4.0) * _k
	for i: int in _recipient_labels.size():
		var angle: float = _segment_center_angle(i, _recipient_labels.size())
		var direction: Vector2 = Vector2(sin(angle), -cos(angle))
		_recipient_labels[i].size = LABEL_SIZE * _k
		_recipient_labels[i].position = center + direction * outer_mid - _recipient_labels[i].size * 0.5
	for i: int in _command_labels.size():
		var angle: float = _segment_center_angle(i, _command_labels.size())
		var direction: Vector2 = Vector2(sin(angle), -cos(angle))
		_command_labels[i].size = Vector2(LABEL_SIZE.x * 0.78, LABEL_SIZE.y) * _k
		_command_labels[i].position = center + direction * inner_mid - _command_labels[i].size * 0.5
	_center_title.size = Vector2(INNER_RADIUS * 3.0 * _k, 40.0)
	_center_title.position = center - Vector2(_center_title.size.x * 0.5, 34.0)
	_center_sub.size = Vector2(INNER_RADIUS * 2.2 * _k, 40.0)
	_center_sub.position = center + Vector2(-_center_sub.size.x * 0.5, 2.0)
	_hint_label.size = Vector2(520.0, 30.0)
	_hint_label.position = center + Vector2(-_hint_label.size.x * 0.5, (OUTER_RADIUS + BACKDROP_PAD) * _k + HINT_GAP * 0.25)


func _refresh_labels() -> void:
	for i: int in _recipient_labels.size():
		_recipient_labels[i].modulate = Constants.UI_COLOR_TEXT if i == recipient_index else Constants.UI_COLOR_TEXT_DIM
	var has_any_mark: bool = not RadioSystem.marks.is_empty()
	for i: int in _command_labels.size():
		var needs_mark: bool = bool(commands[i]["needs_mark"]) and not has_any_mark
		_command_labels[i].modulate = Constants.UI_COLOR_TEXT if not needs_mark else COLOR_DISABLED_TEXT
	if recipients.is_empty():
		return
	var target: Dictionary = recipients[recipient_index]
	var target_text: String = str(target["label"]) if target.has("label") else tr(str(target["label_key"]))
	if commands.is_empty():
		_center_title.text = target_text
		_center_sub.text = tr("RADIO_WHEEL_NO_COMMANDS")
	elif command_index >= 0:
		_center_title.text = tr(str(commands[command_index]["label_key"]))
		var needs: bool = bool(commands[command_index]["needs_mark"]) and not has_any_mark
		_center_sub.text = target_text if not needs else tr("RADIO_WHEEL_NEEDS_MARK")
	else:
		_center_title.text = target_text
		_center_sub.text = tr("RADIO_WHEEL_WHAT")


func _draw() -> void:
	if not is_open:
		return
	var center: Vector2 = _center
	var r_inner: float = INNER_RADIUS * _k
	var r_split: float = RING_SPLIT_RADIUS * _k
	var r_gap: float = RING_GAP * _k
	var r_outer: float = OUTER_RADIUS * _k
	draw_circle(center, r_outer + BACKDROP_PAD * _k, COLOR_BACKDROP)
	var outer_count: int = recipients.size()
	for i: int in outer_count:
		var color: Color = COLOR_SELECTED_OUTER if i == recipient_index else COLOR_RING_OUTER
		var kind_color: Color = RadioSystem.get_speaker_color(recipients[i]["id"] as StringName)
		_draw_segment(center, r_split + r_gap, r_outer, i, outer_count, color)
		_draw_segment_edge(center, r_outer - 5.0, r_outer, i, outer_count, kind_color if recipients[i]["id"] in [&"rafi", &"meir", &"dispatch"] else Constants.UI_COLOR_SILVER)
	var inner_count: int = commands.size()
	if inner_count == 0:
		_draw_ring(center, r_inner, r_split, COLOR_RING)
	for i: int in inner_count:
		_draw_segment(center, r_inner, r_split, i, inner_count, COLOR_HOVER if i == command_index else COLOR_RING)
	draw_circle(center, r_inner - 6.0, Color(0.04, 0.06, 0.1, 0.95))
	draw_arc(center, r_inner - 6.0, 0.0, TAU, 48, Constants.UI_COLOR_ACCENT, 2.0, true)
	draw_arc(center, r_outer + 2.0, 0.0, TAU, 96, COLOR_EDGE, 1.5, true)


func _draw_segment(center: Vector2, r0: float, r1: float, index: int, count: int, color: Color) -> void:
	var step: float = TAU / float(count)
	var mid: float = _segment_center_angle(index, count)
	var a0: float = mid - step * 0.5 + SEGMENT_GAP_RAD
	var a1: float = mid + step * 0.5 - SEGMENT_GAP_RAD
	var points: PackedVector2Array = PackedVector2Array()
	for p: int in ARC_POINTS + 1:
		var a: float = lerpf(a0, a1, float(p) / float(ARC_POINTS))
		points.append(center + Vector2(sin(a), -cos(a)) * r1)
	for p: int in ARC_POINTS + 1:
		var a: float = lerpf(a1, a0, float(p) / float(ARC_POINTS))
		points.append(center + Vector2(sin(a), -cos(a)) * r0)
	draw_colored_polygon(points, color)
	var outline: PackedVector2Array = points.duplicate()
	outline.append(points[0])
	draw_polyline(outline, COLOR_EDGE, 1.2, true)


func _draw_segment_edge(center: Vector2, r0: float, r1: float, index: int, count: int, color: Color) -> void:
	_draw_segment(center, r0, r1, index, count, color)


func _draw_ring(center: Vector2, r0: float, r1: float, color: Color) -> void:
	draw_arc(center, (r0 + r1) * 0.5, 0.0, TAU, 96, color, r1 - r0, true)
