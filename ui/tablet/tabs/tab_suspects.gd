class_name TabSuspects
extends TabletTab
## Suspects tab: the family tree of every head - who is known, who sits, who talked - and the men in custody tonight.

const FACE: Vector2i = Vector2i(84, 100)
const CARD_WIDTH: float = 262.0

var case_id: StringName = &""


func refresh() -> void:
	TabletKit.clear_children(self)
	if case_id == &"":
		case_id = CaseFiles.board.get_current_case()
	var tabs: HBoxContainer = TabletKit.add_row(self, 6)
	CaseBoardPanel.fill_tabs(tabs, case_id, func(id: StringName) -> void:
		case_id = id
		refresh())
	var column: VBoxContainer = TabletKit.add_scroll_column(self, 10)
	TabletKit.add_header(column, tr("TABLET_SUSPECTS_FAMILY"), TabletKit.GOLD)
	var flow: HFlowContainer = _add_flow(column)
	for card: Dictionary in CaseFiles.board.get_cards(case_id):
		if str(card["kind"]) in ["person", "boss"]:
			_add_person(flow, card)
	TabletKit.add_header(column, tr("TABLET_SUSPECTS_CUSTODY"))
	var men: HFlowContainer = _add_flow(column)
	var count: int = 0
	for stage: StringName in [BookingOffice.STAGE_CAR, BookingOffice.STAGE_TRANSIT, BookingOffice.STAGE_DESK, BookingOffice.STAGE_CELL, BookingOffice.STAGE_JAIL, BookingOffice.STAGE_COURT]:
		for record: Dictionary in StationOps.booking.get_in_stage(stage):
			_add_man(men, record)
			count += 1
	if count == 0:
		TabletKit.add_paragraph(column, tr("CELLS_EMPTY"), TabletKit.SMALL_SIZE)


func _add_flow(parent: Control) -> HFlowContainer:
	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override(&"h_separation", 8)
	flow.add_theme_constant_override(&"v_separation", 8)
	parent.add_child(flow)
	return flow


func _add_card(parent: Control, look: HumanLook, name: String, color: Color) -> VBoxContainer:
	var card: PanelContainer = TabletKit.add_card(parent, TabletKit.CARD, 8)
	card.custom_minimum_size = Vector2(CARD_WIDTH, 0.0)
	var row: HBoxContainer = TabletKit.add_row(card, 10)
	if look != null:
		var face: PortraitView = PortraitView.create(PortraitView.SCENE_PHOTO, FACE)
		row.add_child(face)
		face.show_look(look)
	else:
		row.add_child(Silhouette.new())
	var column: VBoxContainer = TabletKit.add_column(row, 2)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	TabletKit.add_paragraph(column, name, TabletKit.SMALL_SIZE, color)
	return column


func _add_person(parent: Control, card: Dictionary) -> void:
	var id: StringName = StringName(str(card["id"]))
	var is_boss: bool = str(card["kind"]) == "boss"
	var arrested: bool = StationData.is_boss_arrested(case_id) if is_boss else CaseFiles.interrogated.has(String(id)) or _is_waiting(id)
	var hidden: bool = is_boss and case_id == &"shadow" and not arrested and not MissionManager.is_completed(&"m_5_7")
	var column: VBoxContainer = _add_card(parent, null if hidden else PeopleLooks.named(case_id if is_boss else id), tr(str(card["title_key"])), TabletKit.GOLD if is_boss else TabletKit.OFF_WHITE)
	TabletKit.add_paragraph(column, tr(str(card["sub_key"])), TabletKit.TINY_SIZE)
	var state_key: String = "SUSPECT_STATE_FREE"
	if CaseFiles.interrogated.has(String(id)):
		state_key = "SUSPECT_STATE_TALKED"
	elif arrested:
		state_key = "SUSPECT_STATE_ARRESTED"
	TabletKit.add_text(column, tr(state_key), TabletKit.TINY_SIZE, TabletKit.WARN if state_key.ends_with("FREE") else TabletKit.GOOD, &"ui_bold")


func _is_waiting(id: StringName) -> bool:
	return CaseFiles.get_waiting_suspects().has(id)


func _add_man(parent: Control, record: Dictionary) -> void:
	var column: VBoxContainer = _add_card(parent, BookingLooks.get_look(record), StationOps.booking.get_display_name(record), TabletKit.OFF_WHITE)
	var charge: String = str(record["charge"]) if str(record["charge"]) != "" else str(StationData.list(record["true_charges"])[0])
	TabletKit.add_text(column, tr("CHARGE_" + charge.to_upper()), TabletKit.TINY_SIZE, TabletKit.SILVER)
	TabletKit.add_text(column, tr("CUSTODY_" + str(record["stage"]).to_upper()), TabletKit.TINY_SIZE, TabletKit.GOLD, &"ui_bold")


## A face nobody knows yet.
class Silhouette:
	extends Control

	func _init() -> void:
		custom_minimum_size = Vector2(TabSuspects.FACE)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(TabSuspects.FACE)), Color(0.16, 0.18, 0.22))
		draw_circle(Vector2(42.0, 42.0), 17.0, Color(0.03, 0.03, 0.04))
		draw_colored_polygon(PackedVector2Array([Vector2(10, 100), Vector2(16, 72), Vector2(32, 62), Vector2(52, 62), Vector2(68, 72), Vector2(74, 100)]), Color(0.03, 0.03, 0.04))
		draw_string(UIManager.get_font(&"title_black"), Vector2(33.0, 53.0), "?", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 30, TabletKit.SIREN_RED)
