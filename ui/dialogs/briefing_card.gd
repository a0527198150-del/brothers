class_name BriefingCard
extends Control
## The mission briefing card on the tablet (partC, the 1.2 example): file line (number,
## title, district, time, weather), source, suspects, mandatory objectives (squares), optional objectives
## (circles), recommended gear, team, dispatcher note, reward and what opens. Start = E / A, later = Esc / B.

signal start_requested(mission_id: StringName)
signal closed(mission_id: StringName)
## Wait at the station until the mission may start, then start it.
signal wait_requested(mission_id: StringName)

const ICON_SCRIPT: GDScript = preload("res://ui/dialogs/objective_icon.gd")
const CARD_SIZE: Vector2 = Vector2(1000.0, 640.0)
const COLOR_FILE_STRIP: Color = Color(0.36, 0.6, 0.98)
const COLOR_LABEL: Color = Color(0.62, 0.76, 0.98)
const COLOR_NOTE: Color = Color(0.98, 0.86, 0.55)
const ROW_FONT_SIZE: int = 19

const COLOR_BLOCKED: Color = Color(0.98, 0.66, 0.42)
const NUMBER_KEYS: Dictionary[StringName, String] = {
	&"side": "STAGE_NUMBER_SIDE",
	&"spy": "STAGE_NUMBER_SPY",
	&"partner": "STAGE_NUMBER_PARTNER",
}

## What E does: &"start", &"wait" or &"" (nothing, only "later").
var main_action: StringName = &""
var mission_id: StringName = &""

var _card: PanelContainer = null
var _rows: VBoxContainer = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.0, 0.02, 0.06, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	_card = PanelContainer.new()
	_card.anchor_left = 0.5
	_card.anchor_right = 0.5
	_card.anchor_top = 0.5
	_card.anchor_bottom = 0.5
	_card.offset_left = -CARD_SIZE.x * 0.5
	_card.offset_right = CARD_SIZE.x * 0.5
	_card.offset_top = -CARD_SIZE.y * 0.5
	_card.offset_bottom = CARD_SIZE.y * 0.5
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card.grow_vertical = Control.GROW_DIRECTION_BOTH
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.085, 0.14, 0.97)
	style.set_corner_radius_all(Constants.UI_CORNER_RADIUS)
	style.border_color = COLOR_FILE_STRIP
	style.border_width_right = 6
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.border_width_left = 1
	style.content_margin_left = 28.0
	style.content_margin_right = 30.0
	style.content_margin_top = 20.0
	style.content_margin_bottom = 20.0
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.5)
	style.shadow_size = 12
	_card.add_theme_stylebox_override(&"panel", style)
	add_child(_card)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override(&"separation", 7)
	_card.add_child(_rows)


## Fills the card from the mission data and shows it.
func show_mission(data: MissionData) -> void:
	mission_id = data.id
	for child: Node in _rows.get_children():
		child.queue_free()
	var header: Label = _label(tr("MISSION_BRIEFING_HEADER"), Constants.UI_FONT_SIZE_SMALL, &"ui_bold", COLOR_LABEL)
	_rows.add_child(header)
	var file_line: Label = _label(make_file_line(data), Constants.UI_FONT_SIZE_LARGE, &"title", Constants.UI_COLOR_TEXT)
	_rows.add_child(file_line)
	var meta: Array[String] = []
	for key: String in [data.district_key, data.time_key, data.weather_key]:
		if _has_text(key):
			meta.append(tr(key))
	if data.time_window == &"night":
		meta.append(tr("MISSION_BRIEFING_TIME_NIGHT"))
	_rows.add_child(_label(" | ".join(meta), Constants.UI_FONT_SIZE_SMALL, &"ui", Constants.UI_COLOR_TEXT_DIM))
	_rows.add_child(HSeparator.new())
	_add_field("MISSION_BRIEFING_PLACE", data.place_key)
	_add_field("MISSION_BRIEFING_SOURCE", data.source_key)
	_add_field("MISSION_BRIEFING_SUSPECTS", data.suspects_key)
	_add_objectives(data)
	_add_field("MISSION_BRIEFING_GEAR", data.gear_key)
	_add_field("MISSION_BRIEFING_TEAM", data.team_key)
	if _has_text(data.dispatcher_note_key):
		_rows.add_child(_label("%s %s" % [tr("MISSION_BRIEFING_NOTE"), tr(data.dispatcher_note_key)], ROW_FONT_SIZE, &"ui_bold", COLOR_NOTE))
	_rows.add_child(HSeparator.new())
	var reward: String = tr("MISSION_BRIEFING_REWARD_VALUE").format({"xp": data.xp_reward, "money": data.station_reward})
	_rows.add_child(_rich_field(tr("MISSION_BRIEFING_REWARD"), reward))
	_add_field("MISSION_BRIEFING_UNLOCKS", data.unlock_text_key)
	var main_text: String = _choose_action(data)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.add_theme_constant_override(&"separation", 16)
	_rows.add_child(buttons)
	var main_button: Button = Button.new()
	main_button.text = main_text
	main_button.visible = main_action != &""
	main_button.pressed.connect(_on_main)
	buttons.add_child(main_button)
	var later_button: Button = Button.new()
	later_button.text = tr("MISSION_BRIEFING_LATER").format({"key": GameState.get_action_prompt(&"pause")})
	later_button.pressed.connect(_on_later)
	buttons.add_child(later_button)
	visible = true
	(main_button if main_action != &"" else later_button).call_deferred(&"grab_focus")


## "File 1.2 – title"; side, spy and partner missions carry their kind instead of a chapter.
static func make_file_line(data: MissionData) -> String:
	var number: String = data.number_text
	if NUMBER_KEYS.has(data.xp_source):
		number = "%s %s" % [TranslationServer.translate(NUMBER_KEYS[data.xp_source]), number]
	return String(TranslationServer.translate("MISSION_BRIEFING_FILE")).format({"number": number, "title": TranslationServer.translate(data.title_key)})


## Decides what E does and adds the line that explains it. Returns the text of the button.
func _choose_action(data: MissionData) -> String:
	var key: String = GameState.get_action_prompt(&"interact")
	main_action = &"start"
	if MissionManager.is_completed(data.id):
		var best: int = int(MissionManager.best_scores.get(data.id, 0))
		_rows.add_child(_label(tr("STAGE_BRIEFING_BEST").format({"score": best}), ROW_FONT_SIZE, &"ui_bold", COLOR_LABEL))
		return tr("STAGE_BRIEFING_REPLAY").format({"key": key})
	var reason: String = MissionManager.get_block_text(data.id)
	if reason.is_empty():
		return tr("MISSION_BRIEFING_START").format({"key": key})
	_rows.add_child(_label(reason, ROW_FONT_SIZE, &"ui_bold", COLOR_BLOCKED))
	var reason_key: String = MissionManager.get_block_reason(data.id)
	if reason_key in ["MISSION_BLOCKED_REST", "MISSION_BLOCKED_WEEKDAY", "MISSION_BLOCKED_NIGHT_ONLY", "MISSION_BLOCKED_DAY_ONLY", "MISSION_BLOCKED_HOURS"] \
			and MissionManager.is_gate_open(data.id):
		main_action = &"wait"
		var until: Vector2 = MissionSchedule.moment_after(TimeWeather.hour, MissionManager.get_hours_until_open(data.id))
		var days: int = int(until.x)
		var day_text: String = tr("STAGE_TODAY") if days == 0 else tr("STAGE_TOMORROW") if days == 1 \
				else tr(MissionSchedule.WEEKDAY_KEYS[MissionSchedule.weekday_of(TimeWeather.day + days)])
		return tr("STAGE_BRIEFING_WAIT").format({"key": key, "day": day_text, "hour": MissionSchedule.format_hour(until.y)})
	main_action = &""
	return ""


static func _has_text(key: String) -> bool:
	return not key.is_empty() and String(TranslationServer.translate(key)) != key


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"interact"):
		_on_main()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"pause"):
		_on_later()
		get_viewport().set_input_as_handled()


func _on_main() -> void:
	match main_action:
		&"start":
			_on_start()
		&"wait":
			visible = false
			wait_requested.emit(mission_id)


func _on_start() -> void:
	visible = false
	start_requested.emit(mission_id)


func _on_later() -> void:
	visible = false
	closed.emit(mission_id)


func _add_field(label_key: String, value_key: String) -> void:
	if not _has_text(value_key):
		return
	_rows.add_child(_rich_field(tr(label_key), tr(value_key)))


func _rich_field(label_text: String, value: String) -> RichTextLabel:
	var rich: RichTextLabel = RichTextLabel.new()
	rich.bbcode_enabled = true
	rich.fit_content = true
	rich.scroll_active = false
	rich.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rich.text_direction = Control.TEXT_DIRECTION_RTL
	rich.add_theme_font_size_override(&"normal_font_size", ROW_FONT_SIZE)
	rich.add_theme_font_size_override(&"bold_font_size", ROW_FONT_SIZE)
	rich.add_theme_font_override(&"bold_font", UIManager.get_font(&"ui_bold"))
	rich.text = "[b][color=#%s]%s[/color][/b] %s" % [COLOR_LABEL.to_html(false), label_text, value.replace("[", "[lb]")]
	return rich


func _add_objectives(data: MissionData) -> void:
	var columns: HBoxContainer = HBoxContainer.new()
	columns.add_theme_constant_override(&"separation", 30)
	_rows.add_child(columns)
	var mandatory: VBoxContainer = _objective_column(tr("MISSION_BRIEFING_MANDATORY"))
	var optional: VBoxContainer = _objective_column(tr("MISSION_BRIEFING_OPTIONAL"))
	columns.add_child(mandatory)
	columns.add_child(optional)
	for objective: MissionObjective in data.objectives:
		if objective.hidden:
			continue
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 8)
		var icon: Control = ICON_SCRIPT.new() as Control
		icon.set("mandatory", objective.mandatory)
		row.add_child(icon)
		var text: Label = _label(tr(objective.text_key), ROW_FONT_SIZE - 1, &"ui", Constants.UI_COLOR_TEXT)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		(mandatory if objective.mandatory else optional).add_child(row)


func _objective_column(title: String) -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override(&"separation", 3)
	column.add_child(_label(title, ROW_FONT_SIZE, &"ui_bold", COLOR_LABEL))
	return column


func _label(text: String, font_size: int, font_kind: StringName, color: Color) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override(&"font", UIManager.get_font(font_kind))
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	return label
