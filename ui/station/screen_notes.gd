class_name ScreenNotes
extends StationScreen
## The notice board of the lobby: what residents wrote, on paper, newest first.

const PAPERS: Array[Color] = [Color(0.96, 0.94, 0.86), Color(1.0, 0.95, 0.62), Color(0.82, 0.92, 0.96), Color(0.94, 0.86, 0.86)]

var _flow: HFlowContainer = null


func get_screen_id() -> StringName:
	return &"station_notes"


func get_title_key() -> String:
	return "NOTES_TITLE"


func get_subtitle_key() -> String:
	return "NOTES_SUB"


func shows_money() -> bool:
	return false


func _build_body() -> void:
	var board: PanelContainer = TabletKit.add_card(body, CaseBoardView.CORK, 18)
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var column: VBoxContainer = TabletKit.add_scroll_column(board, 10)
	_flow = HFlowContainer.new()
	_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_flow.add_theme_constant_override(&"h_separation", 18)
	_flow.add_theme_constant_override(&"v_separation", 18)
	column.add_child(_flow)


func refresh() -> void:
	TabletKit.clear_children(_flow)
	if StationOps.visitors.notes.is_empty():
		_add_note(tr("NOTES_EMPTY"), 0, 0)
	for note: Dictionary in StationOps.visitors.notes:
		_add_note(tr(str(note["text_key"])), StationData.i(note["day"]), StationData.i(note["look_seed"]))
	StationOps.visitors.mark_all_read()


func _add_note(text: String, day: int, seed_value: int) -> void:
	var card: PanelContainer = TabletKit.add_card(_flow, PAPERS[seed_value % PAPERS.size()], 14)
	card.custom_minimum_size = Vector2(262.0, 0.0)
	card.focus_mode = Control.FOCUS_ALL
	(card.get_theme_stylebox(&"panel") as StyleBoxFlat).shadow_color = Color(0.0, 0.0, 0.0, 0.4)
	(card.get_theme_stylebox(&"panel") as StyleBoxFlat).shadow_size = 6
	(card.get_theme_stylebox(&"panel") as StyleBoxFlat).set_corner_radius_all(2)
	var column: VBoxContainer = TabletKit.add_column(card, 8)
	TabletKit.add_paragraph(column, text, TabletKit.TEXT_SIZE, INK)
	if day > 0:
		TabletKit.add_text(column, tr("TABLET_DAY").format({"day": TabletText.number_ltr(day)}), TabletKit.TINY_SIZE, Color(0.35, 0.36, 0.42))
