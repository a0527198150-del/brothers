class_name ScreenClub
extends StationScreen
## Coach Gavriel's table at the youth club: the boys who help (only by day, only from far), what each can look at now,
## and the upgrades of the club. The same list is in the tablet's spies tab.

var _holder: VBoxContainer = null
var _panel: SpiesPanel = null


func get_screen_id() -> StringName:
	return &"youth_club"


func get_title_key() -> String:
	return "CLUB_TITLE"


func get_subtitle_key() -> String:
	return "CLUB_SUB"


func _build_body() -> void:
	_holder = TabletKit.add_scroll_column(body, 10)


func refresh() -> void:
	TabletKit.clear_children(_holder)
	_panel = SpiesPanel.new()
	_panel.notice.connect(func(text: String) -> void: show_notice(text))
	_panel.changed.connect(func() -> void:
		refresh()
		focus_first.call_deferred())
	_holder.add_child(_panel)
	TabletKit.add_header(_holder, tr("CLUB_UPGRADES"), TabletKit.GOLD)
	var row: HBoxContainer = TabletKit.add_row(_holder, 8)
	TabletKit.add_text(row, tr("CLUB_POINTS"), TabletKit.SMALL_SIZE, TabletKit.DIM)
	TabletKit.add_value(row, str(CaseFiles.spies.club_points), TabletKit.TEXT_SIZE, TabletKit.GOLD)
	var list: ShopList = ShopList.new()
	_holder.add_child(list)
	list.fill([&"club"])
	list.buy_requested.connect(func(item_id: StringName) -> void: ask_purchase(item_id))
