class_name ScreenBriefing
extends StationScreen
## The briefing area: the mission board (what waits, what runs, what was done and how well) and the case archive -
## the closed files of the heads and of everybody the court decided about.

const PAGE_KEYS: Array[String] = ["BRIEFING_MISSIONS", "BRIEFING_ARCHIVE"]
const ARCHIVE_ROWS: int = 30

var page: int = 0
var _holder: VBoxContainer = null


func get_screen_id() -> StringName:
	return &"station_briefing"


func get_title_key() -> String:
	return "BRIEFING_TITLE"


func get_subtitle_key() -> String:
	return "BRIEFING_SUB"


func shows_money() -> bool:
	return false


func _build_body() -> void:
	var tabs: HBoxContainer = TabletKit.add_row(body, 8)
	var group: ButtonGroup = ButtonGroup.new()
	for index: int in PAGE_KEYS.size():
		var button: Button = TabletKit.add_button(tabs, tr(PAGE_KEYS[index]), TabletKit.TEXT_SIZE)
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = index == page
		button.pressed.connect(func() -> void:
			page = index
			refresh())
	_holder = TabletKit.add_scroll_column(body, 8)


func refresh() -> void:
	TabletKit.clear_children(_holder)
	if page == 0:
		_fill_missions()
	else:
		_fill_archive()


func _fill_missions() -> void:
	var lists: Dictionary = TabletModel.mission_lists()
	var active: StringName = lists["active"]
	if active != &"":
		TabletKit.add_header(_holder, tr("BRIEFING_NOW"), TabletKit.GOLD)
		_mission_card(active, false)
	var available: Array = lists["available"]
	if not available.is_empty():
		TabletKit.add_header(_holder, tr("BRIEFING_WAITING"))
		for mission_id: Variant in available:
			_mission_card(StringName(str(mission_id)), true)
	elif active == &"":
		TabletKit.add_paragraph(_holder, tr("BRIEFING_NONE"), TabletKit.TEXT_SIZE)
	var done: Array = lists["completed"]
	if not done.is_empty():
		TabletKit.add_header(_holder, tr("BRIEFING_DONE"))
		var flow: HFlowContainer = HFlowContainer.new()
		flow.add_theme_constant_override(&"h_separation", 8)
		flow.add_theme_constant_override(&"v_separation", 8)
		_holder.add_child(flow)
		for mission_id: Variant in done:
			var card: PanelContainer = TabletKit.add_card(flow, PAPER, 10)
			card.custom_minimum_size = Vector2(250.0, 0.0)
			var column: VBoxContainer = TabletKit.add_column(card, 0)
			_paper_line(column, _mission_title(StringName(str(mission_id))), 18, &"ui_bold")
			var grade: String = TabletModel.mission_grade_key(StringName(str(mission_id)))
			if grade != "":
				_paper_line(column, tr(grade), 14)


func _mission_title(mission_id: StringName) -> String:
	var data: MissionData = MissionManager.load_mission(mission_id)
	return tr(data.title_key) if data != null else ""


func _mission_card(mission_id: StringName, offer: bool) -> void:
	var data: MissionData = MissionManager.load_mission(mission_id)
	if data == null:
		return
	var card: PanelContainer = TabletKit.add_card(_holder)
	var row: HBoxContainer = TabletKit.add_row(card, 12)
	var column: VBoxContainer = TabletKit.add_column(row, 2)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	TabletKit.add_text(column, tr(data.title_key), TabletKit.TITLE_SIZE, TabletKit.OFF_WHITE, &"title")
	var briefing: String = str(data.get(&"briefing_key")) if data.get(&"briefing_key") != null else ""
	if briefing != "":
		TabletKit.add_paragraph(column, tr(briefing), TabletKit.SMALL_SIZE)
	if offer:
		var button: Button = TabletKit.add_button(row, tr("BRIEFING_OPEN"), TabletKit.TEXT_SIZE)
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.pressed.connect(func() -> void:
			close()
			MissionManager.request_briefing(mission_id))


func _fill_archive() -> void:
	TabletKit.add_header(_holder, tr("BRIEFING_HEADS"), TabletKit.GOLD)
	var heads: HBoxContainer = TabletKit.add_row(_holder, 8)
	for case_id: StringName in CaseBoard.CASES:
		var closed: bool = StationData.is_boss_arrested(case_id)
		var card: PanelContainer = TabletKit.add_card(heads, PAPER if closed else TabletKit.CARD_LOCKED, 10)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var column: VBoxContainer = TabletKit.add_column(card, 2)
		var color: Color = INK if closed else TabletKit.DIM
		TabletKit.add_text(column, tr("BOSS_NICK_" + String(case_id).to_upper()), TabletKit.TEXT_SIZE, color, &"title")
		TabletKit.add_text(column, tr("BRIEFING_CLOSED" if closed else "BRIEFING_FREE"), TabletKit.SMALL_SIZE, TabletKit.GOOD.darkened(0.35) if closed else TabletKit.WARN, &"ui_bold")
		TabletKit.add_value(column, "%d / 100" % CaseFiles.get_case_strength(case_id), TabletKit.SMALL_SIZE, color)
	TabletKit.add_header(_holder, tr("BRIEFING_COURT"))
	var count: int = 0
	for record: Dictionary in StationOps.booking.records:
		if not str(record["stage"]) in [String(BookingOffice.STAGE_CHARGED), String(BookingOffice.STAGE_BAIL)]:
			continue
		count += 1
		if count > ARCHIVE_ROWS:
			break
		var card: PanelContainer = TabletKit.add_card(_holder, TabletKit.CARD, TabletKit.ROW_PADDING)
		var row: HBoxContainer = TabletKit.add_row(card, 12)
		var name: Label = TabletKit.add_text(row, StationOps.booking.get_display_name(record), TabletKit.TEXT_SIZE)
		name.custom_minimum_size = Vector2(220.0, 0.0)
		var charge: Label = TabletKit.add_text(row, tr("CHARGE_" + str(record["charge"]).to_upper()), TabletKit.SMALL_SIZE, TabletKit.SILVER)
		charge.custom_minimum_size = Vector2(150.0, 0.0)
		TabletKit.add_text(row, tr(CrimeSystem.get_district_name_key(StationData.i(record["district"]))), TabletKit.SMALL_SIZE, TabletKit.DIM)
		TabletKit.add_spacer(row)
		var charged: bool = str(record["stage"]) == String(BookingOffice.STAGE_CHARGED)
		TabletKit.add_text(row, tr("BRIEFING_CHARGED" if charged else "BRIEFING_BAIL"), TabletKit.SMALL_SIZE, TabletKit.GOOD if charged else TabletKit.WARN, &"ui_bold")
	if count == 0:
		TabletKit.add_paragraph(_holder, tr("BRIEFING_COURT_EMPTY"))
