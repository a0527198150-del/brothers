class_name CaseBoardPanel
extends RefCounted
## The parts around the board: a tab for every case, and the side with the strength meter and Davies' steps.


static func fill_tabs(row: HBoxContainer, case_id: StringName, on_case: Callable) -> void:
	TabletKit.clear_children(row)
	for id: StringName in CaseBoard.CASES:
		var button: Button = TabletKit.add_button(row, StationData.text("BOSS_NICK_" + String(id).to_upper()), TabletKit.TEXT_SIZE)
		button.toggle_mode = true
		button.button_pressed = id == case_id
		button.disabled = not CaseFiles.board.is_open(id)
		button.pressed.connect(on_case.bind(id))
		if StationData.is_boss_arrested(id):
			button.text += "  ✓"


static func fill_side(column: VBoxContainer, case_id: StringName, answer_line: String = "") -> void:
	TabletKit.clear_children(column)
	var up: String = String(case_id).to_upper()
	var name_key: String = "BOSS_NAME_SHADOW_KNOWN" if case_id == &"shadow" and MissionManager.is_completed(&"m_5_7") else "BOSS_NAME_" + up
	TabletKit.add_text(column, StationData.text("BOSS_NICK_" + up), TabletKit.TITLE_SIZE, TabletKit.GOLD, &"title")
	TabletKit.add_text(column, StationData.text(name_key), TabletKit.SMALL_SIZE)
	TabletKit.add_paragraph(column, StationData.text("BOSS_BUSINESS_" + up), TabletKit.TINY_SIZE)
	var strength: int = CaseFiles.get_case_strength(case_id)
	var row: HBoxContainer = TabletKit.add_row(column, 8)
	TabletKit.add_text(row, StationData.text("BOARD_STRENGTH"), TabletKit.SMALL_SIZE, TabletKit.SILVER)
	TabletKit.add_spacer(row)
	TabletKit.add_value(row, "%d / 100" % strength, TabletKit.TEXT_SIZE, TabletKit.OFF_WHITE)
	var bar: TabletBar = TabletKit.add_bar(column, float(strength) / 100.0, TabletKit.GOOD if strength >= 80 else TabletKit.GOLD, 268.0)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for warrant: StringName in CaseBoard.WARRANTS:
		var line: HBoxContainer = TabletKit.add_row(column, 8)
		var has: bool = CaseFiles.board.has_warrant(case_id, warrant)
		var value: Label = TabletKit.add_value(line, str(CaseFiles.board.get_threshold(warrant)), TabletKit.SMALL_SIZE, TabletKit.GOOD if has else TabletKit.DIM)
		value.custom_minimum_size = Vector2(34.0, 0.0)
		TabletKit.add_text(line, StationData.text("BOARD_WARRANT_" + String(warrant).to_upper()), TabletKit.SMALL_SIZE, TabletKit.OFF_WHITE if has else TabletKit.DIM)
	var closed: int = CaseFiles.board.get_closed_escapes(case_id)
	if closed > 0:
		TabletKit.add_text(column, StationData.text("BOARD_ESCAPES").format({"count": TabletText.number_ltr(closed)}), TabletKit.SMALL_SIZE, TabletKit.GOOD)
	if answer_line != "":
		var card: PanelContainer = TabletKit.add_card(column, Color(0.13, 0.18, 0.3), 10)
		TabletKit.add_paragraph(card, answer_line, TabletKit.SMALL_SIZE, TabletKit.OFF_WHITE)
	else:
		TabletKit.add_paragraph(column, StationData.text("BOARD_HOW"), TabletKit.TINY_SIZE)
