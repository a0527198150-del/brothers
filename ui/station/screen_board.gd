class_name ScreenBoard
extends StationScreen
## The evidence board on the wall: choose a case, see its strength and what Davies gives for it, pull red threads.

const SIDE_WIDTH: float = 300.0

var case_id: StringName = &""
var view: CaseBoardView = null
var _tabs: HBoxContainer = null
var _side: VBoxContainer = null
var _answer_line: String = ""


func get_screen_id() -> StringName:
	return &"station_board"


func get_title_key() -> String:
	return "BOARD_TITLE"


func get_subtitle_key() -> String:
	return "BOARD_SUB"


func shows_money() -> bool:
	return false


func get_extra_hint() -> String:
	return tr("BOARD_HINT")


func _build_body() -> void:
	_answer_line = ""
	if case_id == &"":
		case_id = CaseFiles.board.get_current_case()
	_tabs = TabletKit.add_row(body, 8)
	var row: HBoxContainer = TabletKit.add_row(body, 12)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view = CaseBoardView.new()
	view.pair_chosen.connect(_on_pair)
	row.add_child(view)
	var card: PanelContainer = TabletKit.add_card(row)
	card.custom_minimum_size = Vector2(SIDE_WIDTH, 0.0)
	_side = TabletKit.add_column(card, 8)
	view.show_case(case_id)


func refresh() -> void:
	CaseBoardPanel.fill_tabs(_tabs, case_id, _show_case)
	CaseBoardPanel.fill_side(_side, case_id, _answer_line)


func focus_first() -> void:
	var control: Control = find_focusable(_overlay) if has_overlay() else view.first_card()
	if is_open and control != null:
		control.grab_focus()


func _show_case(new_case: StringName) -> void:
	case_id = new_case
	_answer_line = ""
	view.show_case(case_id)
	refresh()


## Two cards: what connects them?
func _on_pair(card_a: StringName, card_b: StringName) -> void:
	var link: Dictionary = CaseFiles.board.find_link(case_id, card_a, card_b)
	if link.is_empty() or bool(link["solved"]):
		_say(CaseFiles.link_cards(case_id, card_a, card_b, &""), card_a)
		return
	var column: VBoxContainer = _open_overlay(TabletKit.CARD, ASK_WIDTH)
	TabletKit.add_header(column, tr("BOARD_WHAT_LINK"), TabletKit.GOLD)
	CaseBoardPanel.add_options(column, case_id, link, func(relation: StringName) -> void:
		_close_overlay()
		_say(CaseFiles.link_cards(case_id, card_a, card_b, relation), card_a))
	focus_first.call_deferred()


func _say(result: Dictionary, card_a: StringName) -> void:
	_answer_line = CaseBoardPanel.apply_answer(view, case_id, result, card_a)
	if result["result"] == CaseBoard.RESULT_LINKED:
		show_notice(tr("BOARD_LINKED"), TabletKit.GOOD)
	refresh()
