class_name TabStats
extends TabletTab
## Statistics tab: the numbers of the career, the crime meter of every district over the last days, and the trophies.

const COLUMNS: int = 4
const GRAPH: Vector2 = Vector2(0.0, 210.0)


func refresh() -> void:
	TabletKit.clear_children(self)
	var column: VBoxContainer = TabletKit.add_scroll_column(self, 10)
	TabletKit.add_header(column, tr("TABLET_STATS_CAREER"))
	var grid: GridContainer = GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override(&"h_separation", 8)
	grid.add_theme_constant_override(&"v_separation", 8)
	column.add_child(grid)
	for stat: StringName in RecordBook.STATS:
		_tile(grid, tr("STAT_" + String(stat).to_upper()), _value(stat))
	_tile(grid, tr("STAT_CLEAN_SHARE"), "%d%%" % roundi(StationOps.stats.get_clean_share() * 100.0))
	TabletKit.add_header(column, tr("TABLET_STATS_CRIME"))
	var graph: CrimeGraph = CrimeGraph.new()
	column.add_child(graph)
	var legend: HFlowContainer = HFlowContainer.new()
	legend.add_theme_constant_override(&"h_separation", 16)
	column.add_child(legend)
	for d: int in Constants.DISTRICT_COUNT:
		if TabletModel.is_district_open(d):
			var chip: HBoxContainer = TabletKit.add_row(legend, 5)
			TabletKit.add_text(chip, "■", TabletKit.SMALL_SIZE, CrimeGraph.COLORS[d])
			TabletKit.add_text(chip, tr(CrimeSystem.get_district_name_key(d)), TabletKit.TINY_SIZE, TabletKit.SILVER)
	var earned: int = 0
	var trophies: Array[Dictionary] = StationOps.get_trophies()
	for trophy: Dictionary in trophies:
		earned += 1 if StationData.b(trophy["earned"]) else 0
	var row: HBoxContainer = TabletKit.add_row(column, 10)
	TabletKit.add_header(row, tr("TROPHIES_TITLE"))
	TabletKit.add_value(row, "%d / %d" % [earned, trophies.size()], TabletKit.TEXT_SIZE, TabletKit.GOLD)
	var names: HFlowContainer = HFlowContainer.new()
	names.add_theme_constant_override(&"h_separation", 8)
	names.add_theme_constant_override(&"v_separation", 6)
	column.add_child(names)
	for trophy: Dictionary in trophies:
		if StationData.b(trophy["earned"]):
			TabletKit.add_text(TabletKit.add_card(names, TabletKit.CARD, 8), tr("TROPHY_" + String(trophy["id"]).to_upper()), TabletKit.TINY_SIZE, TabletKit.GOLD)


static func _value(stat: StringName) -> String:
	var value: int = StationOps.stats.get_value(stat)
	return TabletText.money(value) if stat == &"donated" else TabletText.number(value)


func _tile(parent: Control, name: String, value: String) -> void:
	var card: PanelContainer = TabletKit.add_card(parent, TabletKit.CARD, 8)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column: VBoxContainer = TabletKit.add_column(card, 0)
	var label: Label = TabletKit.add_value(column, value, TabletKit.TEXT_SIZE)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	TabletKit.add_text(column, name, TabletKit.TINY_SIZE, TabletKit.DIM)


## Lines of the crime meter, oldest day on the right (the tablet reads right to left).
class CrimeGraph:
	extends Control

	const COLORS: Array[Color] = [Color("#e0533d"), Color("#e8a13a"), Color("#c9c04a"), Color("#4fb6d6"), Color("#6f8df0"), Color("#7ccf7a"), Color("#c08be0")]
	const LEFT: float = 38.0
	const BOTTOM: float = 24.0

	func _init() -> void:
		custom_minimum_size = TabStats.GRAPH
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		layout_direction = Control.LAYOUT_DIRECTION_LTR

	func _draw() -> void:
		var area: Rect2 = Rect2(8.0, 8.0, size.x - LEFT - 8.0, size.y - BOTTOM - 8.0)
		draw_rect(area, Color(0.05, 0.07, 0.12))
		var font: Font = UIManager.get_font(&"ui")
		for value: int in [0, 25, 50, 75, 100]:
			var y: float = area.end.y - area.size.y * float(value) / 100.0
			draw_line(Vector2(area.position.x, y), Vector2(area.end.x, y), Color(1.0, 1.0, 1.0, 0.09), 1.0)
			draw_string(font, Vector2(area.end.x + 6.0, y + 5.0), str(value), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14, TabletKit.DIM)
		var days: Array[Dictionary] = StationOps.city.history.duplicate()
		var now: Array[int] = []
		for d: int in Constants.DISTRICT_COUNT:
			now.append(roundi(CrimeSystem.get_crime(d)))
		days.append({"day": TimeWeather.day, "crime": now})
		var step: float = area.size.x / float(maxi(days.size() - 1, 1))
		for d: int in Constants.DISTRICT_COUNT:
			if not TabletModel.is_district_open(d):
				continue
			var points: PackedVector2Array = PackedVector2Array()
			for index: int in days.size():
				var values: Array = StationData.list(days[index]["crime"])
				points.append(Vector2(area.end.x - step * float(index), area.end.y - area.size.y * StationData.f(values[d]) / 100.0))
			if points.size() == 1:
				draw_circle(points[0] + Vector2(-6.0, 0.0), 4.0, COLORS[d])
			else:
				draw_polyline(points, COLORS[d], 2.5, true)
				draw_circle(points[points.size() - 1], 4.0, COLORS[d])
		draw_string(font, Vector2(area.end.x - 60.0, size.y - 6.0), StationData.text("TABLET_DAY").format({"day": TabletText.number_ltr(StationData.i(days[0]["day"]))}), HORIZONTAL_ALIGNMENT_RIGHT, 60.0, 14, TabletKit.DIM, TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_RTL)
		if days.size() > 1:
			draw_string(font, Vector2(area.position.x, size.y - 6.0), StationData.text("TABLET_STATS_TODAY"), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14, TabletKit.DIM, TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_RTL)
