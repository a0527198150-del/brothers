class_name TabSpies
extends TabletTab
## Spies tab: the boys who help, what each may look at now (only by day, only from far), the report of the morning, and
## the freight train's hours.


func refresh() -> void:
	TabletKit.clear_children(self)
	var column: VBoxContainer = TabletKit.add_scroll_column(self, 8)
	var top: HBoxContainer = TabletKit.add_row(column, 12)
	TabletKit.add_header(top, tr("TABLET_SPIES_TITLE"))
	TabletKit.add_value(top, "%d / %d" % [CaseFiles.spies.boys.size(), CaseFiles.spies.get_ids().size()], TabletKit.TEXT_SIZE, TabletKit.GOLD)
	TabletKit.add_paragraph(column, tr("TABLET_SPIES_RULE"), TabletKit.TINY_SIZE)
	var panel: SpiesPanel = SpiesPanel.new()
	panel.notice.connect(func(text: String) -> void: notice_requested.emit(text))
	panel.changed.connect(refresh)
	column.add_child(panel)
	var trains: Array[int] = CaseFiles.spies.get_train_minutes(TimeWeather.day)
	if not trains.is_empty():
		var hours: PackedStringArray = PackedStringArray()
		for minutes: int in trains:
			hours.append(TabletText.ltr("%02d:%02d" % [floori(float(minutes) / 60.0), minutes % 60]))
		var card: PanelContainer = TabletKit.add_card(column, TabletKit.CARD, 10)
		TabletKit.add_paragraph(card, tr("TABLET_SPIES_TRAIN").format({"hours": ", ".join(hours)}), TabletKit.SMALL_SIZE, TabletKit.OFF_WHITE)
	if not CaseFiles.spies.reports.is_empty():
		CaseFiles.spies.reports[0]["read"] = true
