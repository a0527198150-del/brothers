class_name TabMissions
extends TabletTab
## Missions tab: the active mission with what to do now and "mark on map", the missions open now with
## their reward and a briefing button, and the completed ones with their best grade.


func refresh() -> void:
	TabletKit.clear_children(self)
	var column: VBoxContainer = TabletKit.add_scroll_column(self)
	var lists: Dictionary = TabletModel.mission_lists()
	TabletKit.add_header(column, tr("TABLET_MISSIONS_CURRENT"))
	var active: StringName = lists["active"] as StringName
	if active == &"":
		TabletKit.add_paragraph(column, tr("TABLET_MISSIONS_NONE_ACTIVE"))
	else:
		_add_active_card(column, active)
	TabletKit.add_header(column, tr("TABLET_MISSIONS_AVAILABLE"))
	var available: Array = lists["available"] as Array
	if available.is_empty():
		TabletKit.add_paragraph(column, tr("TABLET_MISSIONS_NONE_AVAILABLE"))
	for mission_id: StringName in available:
		_add_available_card(column, mission_id)
	TabletKit.add_header(column, tr("TABLET_MISSIONS_COMPLETED"))
	var completed: Array = lists["completed"] as Array
	if completed.is_empty():
		TabletKit.add_paragraph(column, tr("TABLET_MISSIONS_NONE_COMPLETED"))
	for mission_id: StringName in completed:
		_add_completed_row(column, mission_id)


func _add_title_row(parent: Control, data: MissionData) -> void:
	var row: HBoxContainer = TabletKit.add_row(parent, 14)
	TabletKit.add_text(row, tr("TABLET_MISSION_NUMBER").format({"number": TabletText.ltr(data.number_text)}),
		TabletKit.SMALL_SIZE, TabletKit.GOLD, &"ui_bold")
	TabletKit.add_text(row, tr(data.title_key), TabletKit.TEXT_SIZE, TabletKit.OFF_WHITE, &"ui_bold")


func _add_active_card(parent: Control, mission_id: StringName) -> void:
	var data: MissionData = MissionManager.load_mission(mission_id)
	if data == null:
		return
	var card: PanelContainer = TabletKit.add_card(parent)
	var column: VBoxContainer = TabletKit.add_column(card, 6)
	_add_title_row(column, data)
	if data.place_key != "":
		TabletKit.add_text(column, tr(data.place_key), TabletKit.SMALL_SIZE, TabletKit.DIM)
	var hint: String = MissionManager.get_hint_text()
	if hint != "":
		TabletKit.add_paragraph(column, tr("TABLET_MISSION_NOW").format({"hint": hint}), TabletKit.SMALL_SIZE,
			TabletKit.OFF_WHITE)
	var target: Variant = _objective_position()
	if target != null:
		var button: Button = TabletKit.add_button(column, tr("TABLET_MISSION_MARK_ON_MAP"))
		button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		button.pressed.connect(func() -> void: map_point_requested.emit(target as Vector3))


func _add_available_card(parent: Control, mission_id: StringName) -> void:
	var data: MissionData = MissionManager.load_mission(mission_id)
	if data == null:
		return
	var card: PanelContainer = TabletKit.add_card(parent)
	var row: HBoxContainer = TabletKit.add_row(card, 16)
	var column: VBoxContainer = TabletKit.add_column(row, 4)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_add_title_row(column, data)
	var details: HBoxContainer = TabletKit.add_row(column, 14)
	if data.place_key != "":
		TabletKit.add_text(details, tr(data.place_key), TabletKit.SMALL_SIZE, TabletKit.DIM)
	if data.time_window == &"night":
		TabletKit.add_text(details, tr("TABLET_MISSION_NIGHT"), TabletKit.SMALL_SIZE, TabletKit.SILVER)
	elif data.time_window == &"day":
		TabletKit.add_text(details, tr("TABLET_MISSION_DAY"), TabletKit.SMALL_SIZE, TabletKit.SILVER)
	var rewards: HBoxContainer = TabletKit.add_row(row, 12)
	if data.xp_reward > 0:
		TabletKit.add_text(rewards, tr("TABLET_MISSION_REWARD_XP").format({"xp": TabletText.number_ltr(data.xp_reward)}),
			TabletKit.SMALL_SIZE, TabletKit.GOLD, &"ui_bold")
	if data.station_reward > 0:
		TabletKit.add_value(rewards, TabletText.money(data.station_reward), TabletKit.SMALL_SIZE, TabletKit.GOOD)
	var button: Button = TabletKit.add_button(row, tr("TABLET_MISSION_BRIEFING"))
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(_on_briefing.bind(mission_id))


func _add_completed_row(parent: Control, mission_id: StringName) -> void:
	var data: MissionData = MissionManager.load_mission(mission_id)
	if data == null:
		return
	var card: PanelContainer = TabletKit.add_card(parent, TabletKit.CARD.darkened(0.2))
	var row: HBoxContainer = TabletKit.add_row(card, 14)
	var title: VBoxContainer = TabletKit.add_column(row, 2)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_add_title_row(title, data)
	var grade_key: String = TabletModel.mission_grade_key(mission_id)
	if grade_key != "":
		TabletKit.add_text(row, tr("TABLET_MISSION_GRADE").format({"grade": tr(grade_key)}), TabletKit.SMALL_SIZE,
			TabletKit.GOLD)
	# The case archive (partC 8): the briefing card offers to play it again without touching the town.
	var button: Button = TabletKit.add_button(row, tr("TABLET_MISSION_REPLAY"))
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.disabled = MissionManager.has_active_mission()
	button.pressed.connect(_on_briefing.bind(mission_id))


func _objective_position() -> Variant:
	var step: MissionStep = MissionManager.get_current_step()
	if step == null or context == null or context.probe == null:
		return null
	return context.probe.get_location_position(step.location_id)


func _on_briefing(mission_id: StringName) -> void:
	if MissionManager.request_briefing(mission_id):
		close_requested.emit()
