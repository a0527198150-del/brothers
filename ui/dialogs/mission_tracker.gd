class_name MissionTracker
extends CanvasLayer
## Mission text on the HUD (partF: right side, under the rank): mission title, the current objective line
## with progress, short toasts (objective done, checkpoint), the result banner (score, grade, XP, money)
## and the failure menu (retry from checkpoint / restart / leave, partC).

const TRACKER_WIDTH: float = 460.0
const MARGIN: float = 24.0
const TOAST_SECONDS: float = 3.0
const RESULT_SECONDS: float = 8.0
const COLOR_TITLE: Color = Color(0.98, 0.86, 0.55)
const COLOR_TOAST: Color = Color(0.55, 0.9, 0.6)

var title_label: Label = null
var hint_label: Label = null
var toast_label: Label = null
var result_panel: PanelContainer = null
var result_label: RichTextLabel = null
var fail_panel: PanelContainer = null
var fail_reason: Label = null

var _toast_left_s: float = 0.0
var _result_left_s: float = 0.0


func _ready() -> void:
	layer = 19
	var box: VBoxContainer = VBoxContainer.new()
	box.anchor_left = 0.0
	box.anchor_right = 0.0
	box.offset_left = MARGIN
	box.offset_right = MARGIN + TRACKER_WIDTH
	box.offset_top = 110.0
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	title_label = _label(Constants.UI_FONT_SIZE_SMALL, &"ui_bold", COLOR_TITLE)
	hint_label = _label(22, &"ui_bold", Constants.UI_COLOR_TEXT)
	toast_label = _label(Constants.UI_FONT_SIZE_SMALL, &"ui_bold", COLOR_TOAST)
	box.add_child(title_label)
	box.add_child(hint_label)
	box.add_child(toast_label)
	result_panel = _center_panel()
	result_label = RichTextLabel.new()
	result_label.bbcode_enabled = true
	result_label.fit_content = true
	result_label.scroll_active = false
	result_label.custom_minimum_size = Vector2(560.0, 0.0)
	result_label.text_direction = Control.TEXT_DIRECTION_RTL
	result_label.add_theme_font_size_override(&"normal_font_size", Constants.UI_FONT_SIZE_DEFAULT)
	result_label.add_theme_font_size_override(&"bold_font_size", Constants.UI_FONT_SIZE_LARGE)
	result_label.add_theme_font_override(&"bold_font", UIManager.get_font(&"title"))
	result_panel.add_child(result_label)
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
	MissionManager.mission_started.connect(_on_mission_started)
	MissionManager.hint_changed.connect(_on_hint_changed)
	MissionManager.objective_completed.connect(_on_objective_completed)
	MissionManager.objective_failed.connect(_on_objective_failed)
	MissionManager.checkpoint_saved.connect(_on_checkpoint)
	MissionManager.mission_result_ready.connect(_on_result)
	MissionManager.mission_failed.connect(_on_failed)


func _process(delta: float) -> void:
	if _toast_left_s > 0.0:
		_toast_left_s -= delta
		toast_label.visible = _toast_left_s > 0.0
	if _result_left_s > 0.0:
		_result_left_s -= delta
		result_panel.visible = _result_left_s > 0.0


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
	title_label.text = tr("MISSION_BRIEFING_FILE").format({"number": data.number_text, "title": tr(data.title_key)})
	fail_panel.visible = false
	result_panel.visible = false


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
	var lines: Array[String] = [
		"[b]%s[/b]" % tr("MISSION_COMPLETE_TITLE"),
		tr("MISSION_RESULT_LINE").format({"score": result["score"], "grade": tr(str(result["grade_key"]))}),
	]
	if bool(result["replay"]):
		lines.append(tr("MISSION_RESULT_REPLAY"))
	else:
		lines.append(tr("MISSION_RESULT_REWARD").format({"xp": result["xp"], "money": result["money"]}))
	if bool(result["clean"]):
		lines.append(tr("MISSION_RESULT_CLEAN"))
	result_label.text = "\n".join(lines)
	result_panel.visible = true
	_result_left_s = RESULT_SECONDS
	title_label.text = ""
	hint_label.text = ""


func _on_failed(_mission_id: StringName, reason_key: String) -> void:
	fail_reason.text = tr(reason_key)
	fail_panel.visible = true


func _on_retry() -> void:
	fail_panel.visible = false
	MissionManager.retry_from_checkpoint()


func _on_restart() -> void:
	fail_panel.visible = false
	MissionManager.restart_mission()


func _on_abandon() -> void:
	fail_panel.visible = false
	MissionManager.abandon_mission()
