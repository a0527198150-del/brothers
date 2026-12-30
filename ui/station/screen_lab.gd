class_name ScreenLab
extends StationScreen
## Evidence store and lab: every item with its card (what, where, when, who found it), and tests with their time.

var _list: VBoxContainer = null
var _tests: VBoxContainer = null
var _live_left: float = 0.0


func get_screen_id() -> StringName:
	return &"station_lab"


func get_title_key() -> String:
	return "LAB_TITLE"


func get_subtitle_key() -> String:
	return "LAB_SUB_OWN" if CaseFiles.lab.has_station_lab() else "LAB_SUB_CITY"


func shows_money() -> bool:
	return false


func _build_body() -> void:
	var row: HBoxContainer = TabletKit.add_row(body, 14)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list = TabletKit.add_scroll_column(row, 6)
	var card: PanelContainer = TabletKit.add_card(row)
	card.custom_minimum_size = Vector2(320.0, 0.0)
	_tests = TabletKit.add_column(card, 8)


func refresh() -> void:
	TabletKit.clear_children(_list)
	if CaseFiles.evidence.items.is_empty():
		TabletKit.add_paragraph(_list, tr("LAB_EMPTY"), TabletKit.TEXT_SIZE)
	for item: Dictionary in CaseFiles.evidence.items:
		EvidenceRow.add(_list, item, _start)
	_refresh_tests()


func _refresh_tests() -> void:
	TabletKit.clear_children(_tests)
	TabletKit.add_text(_tests, tr("LAB_RUNNING"), TabletKit.TEXT_SIZE, TabletKit.GOLD, &"ui_bold")
	var row: HBoxContainer = TabletKit.add_row(_tests, 8)
	TabletKit.add_text(row, tr("LAB_SLOTS"), TabletKit.SMALL_SIZE, TabletKit.DIM)
	TabletKit.add_value(row, "%d / %d" % [CaseFiles.lab.running.size(), CaseFiles.lab.get_slots()], TabletKit.SMALL_SIZE)
	for test: Dictionary in CaseFiles.lab.running:
		var id: String = str(test["id"])
		var column: VBoxContainer = TabletKit.add_column(_tests, 2)
		TabletKit.add_text(column, tr(str(CaseFiles.evidence.get_item(id)["name_key"])), TabletKit.SMALL_SIZE)
		TabletKit.add_text(column, get_time_text(CaseFiles.lab.get_hours_left(id)), TabletKit.TINY_SIZE, TabletKit.GOLD)
	if CaseFiles.lab.running.is_empty():
		TabletKit.add_paragraph(_tests, tr("LAB_IDLE"))


## "ready in N game hours" / "N real minutes".
static func get_time_text(hours: float) -> String:
	if hours >= 5.0:
		return StationData.text("LAB_HOURS_LEFT").format({"hours": TabletText.number_ltr(ceili(hours))})
	return StationData.text("LAB_MINUTES_LEFT").format({"minutes": TabletText.number_ltr(maxi(ceili(StationData.real_seconds(hours) / 60.0), 1))})


func _start(evidence_id: String) -> void:
	if CaseFiles.lab.start_test(evidence_id):
		show_notice(tr("LAB_STARTED"))
	else:
		show_notice(tr("LAB_BUSY"), TabletKit.WARN)
	refresh()
	focus_first.call_deferred()


func _live(real_delta: float) -> void:
	_live_left -= real_delta
	if _live_left <= 0.0:
		_live_left = 1.0
		_refresh_tests()


func _on_closing() -> void:
	for item: Dictionary in CaseFiles.evidence.items:
		item["read"] = true
