class_name MissionReport
extends Control
## The report at the end of a mission (partC): grade stamp, objectives with their marks, every score line, time, XP,
## money, a clean arrest and the bounty. Rows come in one after the other. E / A or Esc closes it; it also goes away by
## itself. It never stops the game: the player can already walk.

signal closed()

const ICON_SCRIPT: GDScript = preload("res://ui/dialogs/objective_icon.gd")
const PANEL_W: float = 640.0
const SHOW_S: float = 16.0
const ROW_DELAY_S: float = 0.09
const ROW_FADE_S: float = 0.22
const FONT_ROW: int = 19
const FONT_GRADE: int = 40
const COLOR_GRADES: Array[Color] = [Color(0.98, 0.82, 0.36), Color(0.62, 0.86, 0.98), Color(0.68, 0.9, 0.66), Color(0.82, 0.85, 0.9)]
const COLOR_PLUS: Color = Color(0.62, 0.9, 0.64)
const COLOR_MINUS: Color = Color(0.98, 0.66, 0.5)
const COLOR_HEAD: Color = Color(0.62, 0.76, 0.98)
const GRADE_ORDER: Array[StringName] = [&"excellent", &"very_good", &"good", &"pass"]

var rows: VBoxContainer = null

var _panel: PanelContainer = null
var _left_s: float = 0.0
var _shown: Array[Control] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_panel = PanelContainer.new()
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = -PANEL_W * 0.5
	_panel.offset_right = PANEL_W * 0.5
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.045, 0.065, 0.11, 0.93)
	style.set_corner_radius_all(Constants.UI_CORNER_RADIUS)
	style.border_color = COLOR_GRADES[0]
	style.border_width_top = 4
	style.content_margin_left = 30.0
	style.content_margin_right = 30.0
	style.content_margin_top = 18.0
	style.content_margin_bottom = 18.0
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.5)
	style.shadow_size = 14
	_panel.add_theme_stylebox_override(&"panel", style)
	add_child(_panel)
	rows = VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 4)
	_panel.add_child(rows)


## Fills and shows the report (MissionManager.mission_result_ready).
func show_result(result: Dictionary) -> void:
	for child: Node in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	_shown.clear()
	var data: MissionData = MissionManager.load_mission(result["mission_id"] as StringName)
	var grade_color: Color = COLOR_GRADES[clampi(GRADE_ORDER.find(StringName(str(result["grade"]))), 0, 3)]
	(_panel.get_theme_stylebox(&"panel") as StyleBoxFlat).border_color = grade_color
	_add(_label(tr("STAGE_REPORT_TITLE"), FONT_ROW, &"ui_bold", COLOR_HEAD))
	if data != null:
		_add(_label(BriefingCard.make_file_line(data), Constants.UI_FONT_SIZE_LARGE, &"title", Constants.UI_COLOR_TEXT))
	_add(_label(tr("STAGE_REPORT_SCORE").format({"score": result["score"], "grade": tr(str(result["grade_key"]))}), FONT_GRADE, &"title", grade_color))
	if bool(result["replay"]):
		_add(_label(tr("MISSION_RESULT_REPLAY"), FONT_ROW, &"ui", Constants.UI_COLOR_TEXT_DIM))
		if int(result.get("best_before", 0)) > 0:
			_add(_label(tr("STAGE_REPORT_BEST").format({"score": maxi(int(result["best_before"]), int(result["score"]))}), FONT_ROW, &"ui", Constants.UI_COLOR_TEXT_DIM))
	else:
		_add(_label(tr("MISSION_RESULT_REWARD").format({"xp": result["xp"], "money": result["money"]}), 24, &"ui_bold", Constants.UI_COLOR_TEXT))
	if bool(result["clean"]):
		_add(_label(tr("MISSION_RESULT_CLEAN"), FONT_ROW, &"ui_bold", COLOR_PLUS))
	elif bool(result.get("has_arrest", false)):
		_add(_label(tr("STAGE_REPORT_NOT_CLEAN"), FONT_ROW, &"ui", COLOR_MINUS))
	if int(result.get("bounty", 0)) > 0:
		_add(_label(tr("STAGE_REPORT_BOUNTY").format({"money": result["bounty"]}), FONT_ROW, &"ui_bold", COLOR_GRADES[0]))
	_add(HSeparator.new())
	for row: Dictionary in result.get("objectives", []):
		_add(_objective_row(row))
	var lines: Array = result.get("lines", []) as Array
	if not lines.is_empty():
		_add(HSeparator.new())
	for line: Dictionary in lines:
		_add(_score_row(tr(str(line["key"])), int(line["points"]), int(line.get("count", 1))))
	var time_s: int = int(result.get("time_s", 0.0))
	@warning_ignore("integer_division")
	var time_text: String = tr("STAGE_REPORT_TIME").format({"minutes": time_s / 60, "seconds": "%02d" % (time_s % 60)})
	_add(_label(time_text, FONT_ROW, &"ui", Constants.UI_COLOR_TEXT_DIM))
	_add(_label(tr("STAGE_REPORT_CLOSE").format({"key": GameState.get_action_prompt(&"interact")}), FONT_ROW, &"ui", Constants.UI_COLOR_TEXT_DIM))
	visible = true
	_left_s = SHOW_S
	for i: int in _shown.size():
		_shown[i].modulate.a = 0.0
		var tween: Tween = create_tween()
		tween.tween_interval(ROW_DELAY_S * float(i))
		tween.tween_property(_shown[i], ^"modulate:a", 1.0, ROW_FADE_S)


func close() -> void:
	if visible:
		visible = false
		closed.emit()


func _process(delta: float) -> void:
	if visible:
		_left_s -= delta
		if _left_s <= 0.0:
			close()


func _unhandled_input(event: InputEvent) -> void:
	if visible and _left_s < SHOW_S - 0.6 and (event.is_action_pressed(&"interact") or event.is_action_pressed(&"pause")):
		close()
		if event.is_action_pressed(&"pause"):
			get_viewport().set_input_as_handled()


func _add(control: Control) -> void:
	rows.add_child(control)
	_shown.append(control)


func _objective_row(row: Dictionary) -> Control:
	var box: HBoxContainer = _row_box()
	var icon: Control = ICON_SCRIPT.new() as Control
	icon.set("mandatory", bool(row["mandatory"]))
	icon.set("status", &"done" if bool(row["done"]) else &"failed")
	box.add_child(icon)
	var text: Label = _label(tr(str(row["text_key"])), FONT_ROW, &"ui", Constants.UI_COLOR_TEXT if bool(row["done"]) else Constants.UI_COLOR_TEXT_DIM)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(text)
	if bool(row["done"]) and int(row["points"]) > 0:
		box.add_child(_points(int(row["points"])))
	return box


func _score_row(text: String, points: int, count: int) -> Control:
	var box: HBoxContainer = _row_box()
	var label: Label = _label(text if count <= 1 else "%s ×%d" % [text, count], FONT_ROW, &"ui", Constants.UI_COLOR_TEXT)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(label)
	box.add_child(_points(points))
	return box


func _row_box() -> HBoxContainer:
	var box: HBoxContainer = HBoxContainer.new()
	box.add_theme_constant_override(&"separation", 10)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return box


func _points(points: int) -> Label:
	var label: Label = _label(("+%d" if points > 0 else "%d") % points, FONT_ROW, &"ui_bold", COLOR_PLUS if points > 0 else COLOR_MINUS)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.text_direction = Control.TEXT_DIRECTION_LTR
	return label


func _label(text: String, font_size: int, font_kind: StringName, color: Color) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override(&"font", UIManager.get_font(font_kind))
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	return label
