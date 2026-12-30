class_name ScreenGarage
extends StationScreen
## Buddy's garage (partD "מוסך באדי"): every car of the yard with its damage, repairs, engine, brakes, tyres, armour,
## equipment, sirens and paint. What is chosen is fitted on the car the player really drives.

const LIST_WIDTH: float = 300.0
const KINDS: Array[StringName] = [&"engine", &"brakes", &"tires", &"armor", &"bumper", &"spotlight", &"computer", &"siren", &"paint"]
const PAINTS: Dictionary = {
	&"paint_classic": [Color(0.05, 0.05, 0.06), Color(0.93, 0.93, 0.92)], &"paint_city_blue": [Color(0.12, 0.3, 0.66), Color(0.94, 0.95, 0.96)],
	&"paint_unmarked": [Color(0.23, 0.25, 0.28), Color(0.23, 0.25, 0.28)], &"paint_seven": [Color(0.83, 0.65, 0.17), Color(0.09, 0.17, 0.42)],
}

var selected: int = 0
var _cars: VBoxContainer = null
var _detail: VBoxContainer = null


func get_screen_id() -> StringName:
	return &"station_garage"


func get_title_key() -> String:
	return "GARAGE_TITLE"


func get_subtitle_key() -> String:
	return "GARAGE_SUB"


func _build_body() -> void:
	if StationOps.fleet.get_vehicle(selected).is_empty():
		selected = StationData.i(StationOps.fleet.get_active().get("id", 0))
	var row: HBoxContainer = TabletKit.add_row(body, 14)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var holder: PanelContainer = TabletKit.add_card(row)
	holder.custom_minimum_size = Vector2(LIST_WIDTH, 0.0)
	_cars = TabletKit.add_scroll_column(holder, 6)
	_detail = TabletKit.add_scroll_column(row, 8)


func refresh() -> void:
	TabletKit.clear_children(_cars)
	for vehicle: Dictionary in StationOps.fleet.vehicles:
		var id: int = StationData.i(vehicle["id"])
		var button: Button = TabletKit.add_button(_cars, get_vehicle_text(vehicle), TabletKit.TEXT_SIZE)
		button.toggle_mode = true
		button.button_pressed = id == selected
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(_select.bind(id))
	TabletKit.clear_children(_detail)
	var chosen: Dictionary = StationOps.fleet.get_vehicle(selected)
	if chosen.is_empty():
		return
	_fill_state(chosen)
	if not StationOps.rooms.is_built(&"garage"):
		TabletKit.add_paragraph(_detail, tr("GARAGE_NOT_BUILT"), TabletKit.TEXT_SIZE, TabletKit.WARN)
		return
	for kind: StringName in KINDS:
		_add_kind(kind)


## "Name · side number" of a vehicle.
static func get_vehicle_text(vehicle: Dictionary) -> String:
	var name: String = StationFleet.get_type_name(StringName(str(vehicle["type"])))
	return name if StationData.i(vehicle["side"]) <= 0 else "%s  %s" % [name, TabletText.number_ltr(StationData.i(vehicle["side"]))]


func _select(vehicle_id: int) -> void:
	selected = vehicle_id
	refresh()


func _fill_state(vehicle: Dictionary) -> void:
	var card: PanelContainer = TabletKit.add_card(_detail)
	var column: VBoxContainer = TabletKit.add_column(card, 8)
	var row: HBoxContainer = TabletKit.add_row(column, 12)
	var paint: PaintSwatch = PaintSwatch.new()
	paint.colors = PAINTS.get(StationOps.fleet.get_paint(selected), PAINTS[&"paint_classic"])
	row.add_child(paint)
	TabletKit.add_text(row, get_vehicle_text(vehicle), TabletKit.TITLE_SIZE, TabletKit.OFF_WHITE, &"title")
	TabletKit.add_spacer(row)
	var active: bool = StationData.i(StationOps.fleet.get_active().get("id", -1)) == selected
	if active:
		TabletKit.add_text(row, tr("GARAGE_YOUR_CAR"), TabletKit.SMALL_SIZE, TabletKit.GOOD, &"ui_bold")
	elif StationOps.fleet.is_ready(selected) and StationOps.fleet.get_type_kind(StringName(str(vehicle["type"]))) in ["car", "private"]:
		var take: Button = TabletKit.add_button(row, tr("GARAGE_TAKE"))
		take.pressed.connect(func() -> void:
			StationOps.fleet.set_active(selected)
			refresh())
	var stage: int = StationData.i(vehicle["damage"])
	var condition: HBoxContainer = TabletKit.add_row(column, 10)
	TabletKit.add_text(condition, tr("GARAGE_CONDITION"), TabletKit.SMALL_SIZE, TabletKit.DIM)
	TabletKit.add_bar(condition, 1.0 - float(stage) / 4.0, TabletKit.GOOD if stage < 2 else TabletKit.WARN if stage < 4 else TabletKit.SIREN_RED, 220.0)
	TabletKit.add_text(condition, tr("GARAGE_DAMAGE_%d" % stage), TabletKit.SMALL_SIZE)
	TabletKit.add_spacer(condition)
	var job: Dictionary = StationData.dict(vehicle["job"])
	if not job.is_empty():
		TabletKit.add_text(condition, tr("GARAGE_JOB_" + str(job["kind"]).to_upper()).format({"hours": TabletText.number_ltr(ceili(StationOps.fleet.get_job_hours_left(selected)))}), TabletKit.SMALL_SIZE, TabletKit.GOLD)
	elif stage > 0:
		var fix: Button = TabletKit.add_button(condition, tr("GARAGE_REPAIR").format({"price": TabletText.money_ltr(StationOps.fleet.get_repair_cost(selected))}))
		fix.pressed.connect(_repair)


func _repair() -> void:
	var reason: StringName = StationOps.fleet.repair(selected)
	if reason != &"":
		show_refusal(reason)
	else:
		show_notice(tr("GARAGE_REPAIR_STARTED"))
	refresh()


func _add_kind(kind: StringName) -> void:
	var card: PanelContainer = TabletKit.add_card(_detail, TabletKit.CARD, TabletKit.ROW_PADDING)
	var row: HBoxContainer = TabletKit.add_row(card, 10)
	var title: Label = TabletKit.add_text(row, tr("GARAGE_KIND_" + String(kind).to_upper()), TabletKit.TEXT_SIZE, TabletKit.SILVER, &"ui_bold")
	title.custom_minimum_size = Vector2(110.0, 0.0)
	for upgrade_id: StringName in StationOps.fleet.get_upgrade_ids(kind):
		var item: ShopItemData = EconomySystem.get_item(upgrade_id)
		var reason: StringName = StationOps.fleet.get_upgrade_block(selected, upgrade_id)
		var column: VBoxContainer = TabletKit.add_column(row, 2)
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.size_flags_stretch_ratio = 1.0
		var fitted: bool = StationOps.fleet.has_upgrade(selected, upgrade_id) or reason == StationFleet.REASON_INSTALLED or (upgrade_id == &"paint_classic" and StationOps.fleet.get_paint(selected) == upgrade_id)
		var button: Button = TabletKit.add_button(column, tr(item.name_key), 17)
		button.clip_text = true
		button.disabled = reason != &""
		button.tooltip_text = tr("GARAGE_NOTE_" + String(upgrade_id).to_upper())
		button.pressed.connect(_ask_upgrade.bind(upgrade_id))
		button.focus_entered.connect(func() -> void: show_notice(tr("GARAGE_NOTE_" + String(upgrade_id).to_upper()), TabletKit.SILVER))
		button.set_meta(&"item_id", upgrade_id)
		if fitted:
			TabletKit.add_text(column, tr("GARAGE_FITTED"), TabletKit.TINY_SIZE, TabletKit.GOOD).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		elif reason == &"":
			TabletKit.add_value(column, TabletText.money(item.price), TabletKit.TINY_SIZE, TabletKit.GOLD).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		else:
			var why: String = tr("GARAGE_RANK").format({"rank": TabletText.number_ltr(item.rank_required)}) if reason == &"rank_too_low" else tr(EconomySystem.get_purchase_fail_key(reason))
			TabletKit.add_paragraph(column, why, TabletKit.TINY_SIZE, TabletKit.DIM).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _ask_upgrade(upgrade_id: StringName) -> void:
	var item: ShopItemData = EconomySystem.get_item(upgrade_id)
	var hours: int = ceili(StationData.f(StationOps.fleet.get_upgrade(upgrade_id)["hours"]))
	ask(tr(item.name_key), "%s\n%s" % [tr("GARAGE_NOTE_" + String(upgrade_id).to_upper()), tr("GARAGE_ASK").format({"price": TabletText.money_ltr(item.price), "hours": TabletText.number_ltr(hours)})],
		tr("GARAGE_FIT"), _fit.bind(upgrade_id))


func _fit(upgrade_id: StringName) -> void:
	var reason: StringName = StationOps.fleet.buy_upgrade(selected, upgrade_id)
	if reason != &"":
		show_refusal(reason)
	else:
		show_notice(tr("GARAGE_STARTED"))
	refresh()


## The colours of a paint job on a little car.
class PaintSwatch:
	extends Control

	var colors: Array = [Color.BLACK, Color.WHITE]

	func _init() -> void:
		custom_minimum_size = Vector2(92.0, 40.0)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		var body_color: Color = colors[0]
		var door: Color = colors[1]
		draw_colored_polygon(PackedVector2Array([Vector2(2, 24), Vector2(6, 17), Vector2(24, 15), Vector2(34, 5), Vector2(60, 5), Vector2(70, 15), Vector2(86, 18), Vector2(90, 26), Vector2(88, 31), Vector2(3, 31)]), body_color)
		draw_rect(Rect2(31.0, 16.0, 32.0, 15.0), door)
		draw_colored_polygon(PackedVector2Array([Vector2(29, 14), Vector2(36, 7), Vector2(46, 7), Vector2(46, 14)]), Color(0.5, 0.66, 0.8))
		draw_colored_polygon(PackedVector2Array([Vector2(49, 7), Vector2(58, 7), Vector2(65, 14), Vector2(49, 14)]), Color(0.5, 0.66, 0.8))
		draw_rect(Rect2(41.0, 1.5, 6.0, 3.5), TabletKit.SIREN_RED)
		draw_rect(Rect2(47.0, 1.5, 6.0, 3.5), TabletKit.SIREN_BLUE)
		for x: float in [20.0, 72.0]:
			draw_circle(Vector2(x, 31.0), 7.0, Color(0.03, 0.03, 0.035))
			draw_circle(Vector2(x, 31.0), 3.5, Color(0.6, 0.62, 0.66))
