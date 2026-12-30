class_name TabDistricts
extends TabletTab
## Districts tab: the seven districts with their crime meter (number, bar and tier name in the tier
## colour, CLAUDE.md §7.3) and trust meter, what the street looks like now, what the people do for the police at this
## trust, the hot spots that are left, the floor of 35 while the mafia head is free, and the districts the story has
## not reached yet in grey.

const BAR_WIDTH: float = 300.0
const NAME_WIDTH: float = 190.0
const LABEL_WIDTH: float = 64.0
const NUMBER_WIDTH: float = 52.0


func refresh() -> void:
	TabletKit.clear_children(self)
	var column: VBoxContainer = TabletKit.add_scroll_column(self, 8)
	TabletKit.add_header(column, tr("TABLET_DISTRICTS_TITLE"))
	for row: Dictionary in TabletModel.district_rows():
		_add_district(column, row)


func live_update() -> void:
	pass


func _add_district(parent: Control, row: Dictionary) -> void:
	var is_open: bool = bool(row["open"])
	var card: PanelContainer = TabletKit.add_card(parent, TabletKit.CARD if is_open else TabletKit.CARD_LOCKED)
	var line: HBoxContainer = TabletKit.add_row(card, 14)
	var name_label: Label = TabletKit.add_text(line, tr(str(row["name_key"])), TabletKit.TEXT_SIZE,
		TabletKit.OFF_WHITE if is_open else TabletKit.DIM, &"ui_bold")
	name_label.custom_minimum_size = Vector2(NAME_WIDTH, 0.0)
	if not is_open:
		TabletKit.add_text(line, tr("TABLET_DISTRICT_CLOSED").format({
			"chapter": TabletText.number_ltr(int(row["opens_in_chapter"]))}), TabletKit.SMALL_SIZE, TabletKit.DIM)
		return
	var meters: VBoxContainer = TabletKit.add_column(line, 4)
	meters.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var crime: float = float(row["crime"])
	var tier_color: Color = row["tier_color"] as Color
	var crime_bar: TabletBar = _add_meter(meters, tr("TABLET_DISTRICT_CRIME"), TabletModel.crime_display_value(crime),
		crime / CrimeSystem.config.meter_max, tier_color, tr(str(row["tier_key"])))
	if bool(row["boss_free"]) and float(row["floor"]) > 0.0:
		crime_bar.marker = float(row["floor"]) / CrimeSystem.config.meter_max
	var trust: float = float(row["trust"])
	_add_meter(meters, tr("TABLET_DISTRICT_TRUST"), roundi(trust), trust / CrimeSystem.config.meter_max,
		TabletKit.TRUST_BLUE, tr(str(row["trust_tier_key"])))
	var d: int = int(row["index"])
	TabletKit.add_paragraph(meters, tr(NeighbourhoodRules.get_change_key(d)), TabletKit.TINY_SIZE, TabletKit.SILVER)
	TabletKit.add_paragraph(meters, tr("TRUST_EFFECT_%d" % CrimeSystem.get_trust_tier(d)), TabletKit.TINY_SIZE, TabletKit.TRUST_BLUE.lightened(0.25))
	var spots: Array[StringName] = StationOps.city.get_active_spots(d)
	if not spots.is_empty():
		_add_spots(meters, spots)
	if bool(row["cleaned"]):
		TabletKit.add_text(meters, tr("TABLET_DISTRICT_CLEANED"), TabletKit.SMALL_SIZE, TabletKit.GOOD)
	elif bool(row["boss_free"]) and float(row["floor"]) > 0.0:
		TabletKit.add_text(meters, tr("TABLET_DISTRICT_FLOOR").format({
			"floor": TabletText.number_ltr(roundi(float(row["floor"])))}), TabletKit.TINY_SIZE, TabletKit.DIM)


## Hot spots that are known are named (a press shows them on the map), the others are only counted.
func _add_spots(parent: Control, spots: Array[StringName]) -> void:
	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override(&"h_separation", 6)
	flow.add_theme_constant_override(&"v_separation", 4)
	parent.add_child(flow)
	TabletKit.add_text(flow, tr("TABLET_DISTRICT_SPOTS").format({"count": TabletText.number_ltr(spots.size())}), TabletKit.TINY_SIZE, TabletKit.WARN)
	for spot_id: StringName in spots:
		if StationOps.city.known_spots.has(spot_id):
			var button: Button = TabletKit.add_button(flow, tr(str(StationOps.city.get_spot(spot_id)["name_key"])), TabletKit.TINY_SIZE)
			button.pressed.connect(func() -> void: map_point_requested.emit(StationOps.city.get_spot_position(spot_id)))


func _add_meter(parent: Control, label_text: String, value: int, fraction: float, color: Color,
		tier_text: String) -> TabletBar:
	var row: HBoxContainer = TabletKit.add_row(parent, 10)
	var label: Label = TabletKit.add_text(row, label_text, TabletKit.SMALL_SIZE, TabletKit.SILVER)
	label.custom_minimum_size = Vector2(LABEL_WIDTH, 0.0)
	var number: Label = TabletKit.add_value(row, str(value), TabletKit.TEXT_SIZE, color.lightened(0.15))
	number.custom_minimum_size = Vector2(NUMBER_WIDTH, 0.0)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var bar: TabletBar = TabletKit.add_bar(row, fraction, color, BAR_WIDTH)
	TabletKit.add_text(row, tier_text, TabletKit.SMALL_SIZE, color.lightened(0.15), &"ui_bold")
	return bar
