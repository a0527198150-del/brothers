class_name TabBoard
extends TabletTab
## Evidence tab: the same boards as on the station's wall (a page for every head of a family, red threads, the
## strength of the case), and the whole evidence store with what the lab says.

const SIDE_WIDTH: float = 262.0

var case_id: StringName = &""
## True = the list of evidence instead of the board.
var show_list: bool = false
var view: CaseBoardView = null

var _tabs: HBoxContainer = null
var _side: VBoxContainer = null
var _answer_line: String = ""


func refresh() -> void:
	TabletKit.clear_children(self)
	view = null
	if case_id == &"":
		case_id = CaseFiles.board.get_current_case()
	var top: HBoxContainer = TabletKit.add_row(self, 10)
	_tabs = TabletKit.add_row(top, 6)
	TabletKit.add_spacer(top)
	var toggle: Button = TabletKit.add_button(top, tr("TABLET_BOARD_TO_BOARD" if show_list else "TABLET_BOARD_TO_LIST"))
	toggle.pressed.connect(func() -> void:
		show_list = not show_list
		refresh())
	CaseBoardPanel.fill_tabs(_tabs, case_id, _show_case)
	if show_list:
		_build_list()
	else:
		_build_board()


func _build_board() -> void:
	var row: HBoxContainer = TabletKit.add_row(self, 10)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view = CaseBoardView.new()
	view.custom_minimum_size = Vector2(480.0, 320.0)
	view.pair_chosen.connect(_on_pair)
	row.add_child(view)
	var card: PanelContainer = TabletKit.add_card(row, TabletKit.CARD, 10)
	card.custom_minimum_size = Vector2(SIDE_WIDTH, 0.0)
	_side = TabletKit.add_column(card, 6)
	view.show_case(case_id)
	CaseBoardPanel.fill_side(_side, case_id, _answer_line)


func _build_list() -> void:
	var list: VBoxContainer = TabletKit.add_scroll_column(self, 6)
	var items: Array[Dictionary] = CaseFiles.evidence.find(&"", case_id)
	if items.is_empty():
		TabletKit.add_paragraph(list, tr("LAB_EMPTY"), TabletKit.TEXT_SIZE)
	for item: Dictionary in items:
		EvidenceRow.add(list, item)
		if str(item["clip"]) != "":
			var play: Button = TabletKit.add_button(list, tr("TABLET_PLAY_CLIP"))
			play.size_flags_horizontal = Control.SIZE_SHRINK_END
			play.pressed.connect(func() -> void: ClipPlayer.open_on(self, int(str(item["clip"]))))
		item["read"] = true


func _show_case(new_case: StringName) -> void:
	case_id = new_case
	_answer_line = ""
	refresh()


func first_focus() -> Control:
	return view.first_card() if view != null and view.first_card() != null else super()


func _on_pair(card_a: StringName, card_b: StringName) -> void:
	var link: Dictionary = CaseFiles.board.find_link(case_id, card_a, card_b)
	if link.is_empty() or bool(link["solved"]):
		_say(CaseFiles.link_cards(case_id, card_a, card_b, &""), card_a)
		return
	var popup: TabletPopup = TabletPopup.open_on(self, tr("BOARD_WHAT_LINK"))
	CaseBoardPanel.add_options(popup.column, case_id, link, func(relation: StringName) -> void:
		popup.close()
		_say(CaseFiles.link_cards(case_id, card_a, card_b, relation), card_a))
	popup.focus_first()


func _say(result: Dictionary, card_a: StringName) -> void:
	_answer_line = CaseBoardPanel.apply_answer(view, case_id, result, card_a)
	if result["result"] == CaseBoard.RESULT_LINKED:
		notice_requested.emit(tr("BOARD_LINKED"))
	CaseBoardPanel.fill_side(_side, case_id, _answer_line)
