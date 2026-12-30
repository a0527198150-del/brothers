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
	var first: Dictionary = CaseFiles.board.get_card(case_id, StringName(str(link["a"])))
	var second: Dictionary = CaseFiles.board.get_card(case_id, StringName(str(link["b"])))
	for option: Variant in StationData.list(link["options"]):
		var button: Button = TabletKit.add_button(column, "%s  %s  %s" % [tr(str(first["title_key"])), tr("RELATION_" + str(option).to_upper()), tr(str(second["title_key"]))], TabletKit.SMALL_SIZE)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.set_meta(&"relation", str(option))
		button.pressed.connect(func() -> void:
			_close_overlay()
			_say(CaseFiles.link_cards(case_id, card_a, card_b, StringName(str(option))), card_a))
	focus_first.call_deferred()


func _say(result: Dictionary, card_a: StringName) -> void:
	_answer_line = tr(str(result["text_key"]))
	view.set_hint(&"")
	if result["result"] == CaseBoard.RESULT_LINKED:
		view.update_threads(int(CaseFiles.board.find_link(case_id, card_a, _other_card(card_a)).get("index", -1)))
		if str(result["lead_key"]) != "":
			_answer_line += "\n" + tr("BOARD_LEAD").format({"lead": tr(str(result["lead_key"]))})
		show_notice(tr("BOARD_LINKED"), TabletKit.GOOD)
	elif bool(result["hint"]):
		var hint: Dictionary = CaseFiles.board.get_hint(case_id, card_a)
		if not hint.is_empty():
			view.set_hint(StringName(str(hint["id"])))
			_answer_line += "\n" + tr("BOARD_HINT_CARD").format({"card": tr(str(hint["title_key"]))})
	refresh()


## The card that the newest solved link joins to [param card_a].
func _other_card(card_a: StringName) -> StringName:
	var last: PackedStringArray = CaseFiles.board.solved[CaseFiles.board.solved.size() - 1].split(":")
	for link: Dictionary in CaseFiles.board.get_links(case_id):
		if int(link["index"]) == int(last[1]):
			return StringName(str(link["b"])) if str(link["a"]) == String(card_a) else StringName(str(link["a"]))
	return &""
