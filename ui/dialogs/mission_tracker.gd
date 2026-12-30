class_name MissionTracker
extends CanvasLayer
## Mission text on the HUD (partF: right side, under the rank): mission title, the current objective line
## with progress, short toasts (objective done, checkpoint), the report at the end (MissionReport) and the
## failure menu (retry from checkpoint with E / restart / leave, partC).

const TRACKER_WIDTH: float = 460.0
const MARGIN: float = 24.0
const TOAST_SECONDS: float = 3.0
const PLATE_PAD: float = 12.0
const PLATE_COLOR: Color = Color(0.03, 0.045, 0.08, 0.5)
const COLOR_TITLE: Color = Color(0.98, 0.86, 0.55)
const COLOR_TOAST: Color = Color(0.55, 0.9, 0.6)

var title_label: Label = null
var hint_label: Label = null
var toast_label: Label = null
var report: MissionReport = null
var fail_panel: PanelContainer = null
var fail_reason: Label = null

var _toast_left_s: float = 0.0
var _retry_button: Button = null


var _plate: PanelContainer = null


func _ready() -> void:
	layer = 19
	# A dark glass behind the lines: they have to be read over a sunny street too.
	_plate = PanelContainer.new()
	_plate.anchor_left = 0.0
	_plate.anchor_right = 0.0
	_plate.offset_left = MARGIN - PLATE_PAD
	_plate.offset_right = MARGIN + TRACKER_WIDTH + PLATE_PAD
	_plate.offset_top = 110.0 - PLATE_PAD
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glass: StyleBoxFlat = StyleBoxFlat.new()
	glass.bg_color = PLATE_COLOR
	glass.set_corner_radius_all(8)
	glass.set_content_margin_all(PLATE_PAD)
	_plate.add_theme_stylebox_override(&"panel", glass)
	_plate.visible = false
	add_child(_plate)
	var box: VBoxContainer = VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.add_child(box)
	title_label = _label(Constants.UI_FONT_SIZE_SMALL, &"ui_bold", COLOR_TITLE)
	hint_label = _label(22, &"ui_bold", Constants.UI_COLOR_TEXT)
	toast_label = _label(Constants.UI_FONT_SIZE_SMALL, &"ui_bold", COLOR_TOAST)
	box.add_child(title_label)
	box.add_child(hint_label)
	box.add_child(toast_label)
	report = MissionReport.new()
	report.name = "Report"
	add_child(report)
	fail_panel = _center_panel()
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 10)
	fail_panel.add_child(column)
	column.add_child(_label(Constants.UI_FONT_SIZE_LARGE, &"title", Color(0.98, 0.6, 0.5), "MISSION_FAILED_TITLE"))
	fail_reason = _label(Constants.UI_FONT_SIZE_DEFAULT, &"ui", Constants.UI_COLOR_TEXT)
	column.add_child(fail_reason)
	for pair: Array in [["MISSION_RETRY", _on_retry], ["MISSION_RESTART", _on_restart], ["MISSION_ABANDON", _on_abandon]]:
		var button: Button = Button.new()
		button.text = tr(str(pair[0]))
		button.pressed.connect(pair[1] as Callable)
		column.add_child(button)
		if _retry_button == null:
			_retry_button = button
	MissionManager.mission_started.connect(_on_mission_started)
	MissionManager.hint_changed.connect(_on_hint_changed)
	MissionManager.objective_completed.connect(_on_objective_completed)
	MissionManager.objective_failed.connect(_on_objective_failed)
	MissionManager.checkpoint_saved.connect(_on_checkpoint)
	MissionManager.mission_result_ready.connect(_on_result)
	MissionManager.mission_failed.connect(_on_failed)


func _process(delta: float) -> void:
	_plate.visible = not title_label.text.is_empty() or not hint_label.text.is_empty() or (toast_label.visible and not toast_label.text.is_empty())
	if _toast_left_s > 0.0:
		_toast_left_s -= delta
		toast_label.visible = _toast_left_s > 0.0


func _label(font_size: int, font_kind: StringName, color: Color, key: String = "") -> Label:
	var label: Label = Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override(&"font", UIManager.get_font(font_kind))
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_constant_override(&"outline_size", 4)
	label.add_theme_color_override(&"font_outline_color", Color(0.0, 0.0, 0.0, 0.8))
	if not key.is_empty():
		label.text = tr(key)
	return label


func _center_panel() -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.3
	panel.anchor_bottom = 0.3
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.visible = false
	add_child(panel)
	return panel


func _on_mission_started(mission_id: StringName) -> void:
	var data: MissionData = MissionManager.load_mission(mission_id)
	title_label.text = BriefingCard.make_file_line(data)
	fail_panel.visible = false
	report.close()


func _on_hint_changed(hint_text: String) -> void:
	hint_label.text = hint_text
	if hint_text.is_empty() and not MissionManager.has_active_mission():
		title_label.text = ""


func _objective_text(objective_id: StringName) -> String:
	var data: MissionData = MissionManager.active_data
	if data == null:
		return ""
	var objective: MissionObjective = data.get_objective(objective_id)
	return tr(objective.text_key) if objective != null else ""


func _toast(text: String) -> void:
	toast_label.text = text
	toast_label.visible = true
	_toast_left_s = TOAST_SECONDS


func _on_objective_completed(_mission_id: StringName, objective_id: StringName) -> void:
	_toast(tr("MISSION_OBJECTIVE_DONE").format({"objective": _objective_text(objective_id)}))


func _on_objective_failed(_mission_id: StringName, objective_id: StringName) -> void:
	_toast(tr("MISSION_OBJECTIVE_FAILED").format({"objective": _objective_text(objective_id)}))


func _on_checkpoint(_mission_id: StringName, _step_index: int) -> void:
	if not toast_label.visible:
		_toast(tr("MISSION_CHECKPOINT"))


func _on_result(result: Dictionary) -> void:
	report.show_result(result)
	title_label.text = ""
	hint_label.text = ""


func _on_failed(_mission_id: StringName, reason_key: String) -> void:
	fail_reason.text = tr(reason_key)
	_retry_button.text = tr("STAGE_FAIL_RETRY").format({"key": GameState.get_action_prompt(&"interact")})
	fail_panel.visible = true
	_retry_button.grab_focus.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if fail_panel.visible and event.is_action_pressed(&"interact"):
		_on_retry()
		get_viewport().set_input_as_handled()


func _on_retry() -> void:
	fail_panel.visible = false
	MissionManager.retry_from_checkpoint()


func _on_restart() -> void:
	fail_panel.visible = false
	MissionManager.restart_mission()


func _on_abandon() -> void:
	fail_panel.visible = false
	MissionManager.abandon_mission()
