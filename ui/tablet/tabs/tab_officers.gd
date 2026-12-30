class_name TabOfficers
extends TabletTab
## Officers tab (partD): four pages - the roster with the officer card (skills, mood, energy, XP, history, training,
## courses, specialty), the academy list, the units (crew, vehicle, home district, new units) and the partners (trust,
## who comes along). Works with mouse, keyboard and pad: every action is a focusable button.

const PAGE_ROSTER: StringName = &"roster"
const PAGE_ACADEMY: StringName = &"academy"
const PAGE_UNITS: StringName = &"units"
const PAGE_PARTNERS: StringName = &"partners"
const PAGE_CALLS: StringName = &"calls"
const PAGES: Array[StringName] = [PAGE_ROSTER, PAGE_ACADEMY, PAGE_UNITS, PAGE_CALLS, PAGE_PARTNERS]
const LIST_WIDTH: float = 330.0
const SKILL_BAR_WIDTH: float = 150.0
const HISTORY_LINES: int = 6

var page: StringName = PAGE_ROSTER
var selected_id: int = -1
var selected_unit: StringName = &""
## Crew picked for a new unit, and its kind.
var new_crew: Array[int] = []
var new_kind: StringName = OfficerConfig.KIND_PATROL
var portrait: OfficerPortrait = null
var calls_board: CallsBoard = null
var _force: OfficerForce = null
var _focus_name: String = ""
var _stamp: String = ""


func refresh() -> void:
	_force = context.roster if context.roster != null else OfficerForce.shared()
	var focused: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	_focus_name = String(focused.name) if focused != null and is_ancestor_of(focused) else ""
	if portrait != null and portrait.get_parent() != null:
		portrait.get_parent().remove_child(portrait)
	TabletKit.clear_children(self)
	_build_header()
	match page:
		PAGE_ACADEMY:
			_build_academy()
		PAGE_UNITS:
			_build_units()
		PAGE_CALLS:
			_build_calls()
		PAGE_PARTNERS:
			_build_partners()
		_:
			_build_roster()
	_stamp = _make_stamp()
	if not _focus_name.is_empty():
		var again: Control = find_child(_focus_name, true, false) as Control
		if again != null and again.focus_mode == Control.FOCUS_ALL:
			again.grab_focus.call_deferred()


func live_update() -> void:
	if _force != null and _make_stamp() != _stamp:
		refresh()


func _exit_tree() -> void:
	if portrait != null and portrait.get_parent() == null:
		portrait.queue_free()


## Changes when something the page shows changed (rebuilding only then keeps the focus calm).
func _make_stamp() -> String:
	if page == PAGE_CALLS:
		return calls_board.get_stamp() if calls_board != null else ""
	var parts: PackedStringArray = PackedStringArray([String(page), str(RankSystem.rank), str(EconomySystem.station_funds), str(TimeWeather.day)])
	for o: Officer in _force.officers:
		parts.append("%d%s%d%d%d%d" % [o.id, o.status, o.rank, roundi(float(o.mood) / 5.0), roundi(o.energy / 5.0), o.get_skill_sum()])
	for u: PoliceUnit in _force.units:
		parts.append("%s%s%s%d%d" % [u.id, u.state, u.vehicle, u.home_district, u.officer_ids.size() * 10 + u.kit.size()])
	return "|".join(parts)


func show_page(new_page: StringName) -> void:
	page = new_page
	refresh()


func _named(control: Control, node_name: String) -> Control:
	control.name = node_name
	return control


func _build_header() -> void:
	var row: HBoxContainer = TabletKit.add_row(self, 8)
	for id: StringName in PAGES:
		var button: Button = TabletKit.add_button(row, tr("OFF_PAGE_" + String(id).to_upper()), TabletKit.SMALL_SIZE)
		_named(button, "Page_" + String(id))
		button.toggle_mode = true
		button.button_pressed = id == page
		if id == page:
			button.add_theme_color_override(&"font_pressed_color", TabletKit.GOLD)
		button.pressed.connect(show_page.bind(id))
	TabletKit.add_spacer(row)
	TabletKit.add_text(row, tr("TABLET_OFFICERS_QUOTA"), TabletKit.SMALL_SIZE, TabletKit.SILVER)
	TabletKit.add_value(row, "%d / %d" % [_force.officers.size(), _force.get_quota()], TabletKit.TEXT_SIZE, TabletKit.OFF_WHITE)
	TabletKit.add_text(row, tr("TABLET_SHOP_WAGES").format({"money": TabletText.money_ltr(TabletModel.daily_wages(_force.count_paid()))}),
		TabletKit.TINY_SIZE, TabletKit.DIM)


# --- Roster ---------------------------------------------------------------------------------------------------------

func _build_roster() -> void:
	if _force.officers.is_empty():
		TabletKit.add_paragraph(self, tr("TABLET_OFFICERS_EMPTY"), TabletKit.TEXT_SIZE, TabletKit.OFF_WHITE)
		if _force.get_quota() <= 0:
			TabletKit.add_paragraph(self, OfficerText.block_text(OfficerForce.BLOCK_NO_QUOTA), TabletKit.SMALL_SIZE, TabletKit.WARN)
		return
	if _force.get_officer(selected_id) == null:
		selected_id = _force.officers[0].id
	var body: HBoxContainer = TabletKit.add_row(self, 12)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var side: VBoxContainer = VBoxContainer.new()
	side.custom_minimum_size = Vector2(LIST_WIDTH, 0.0)
	body.add_child(side)
	var list: VBoxContainer = TabletKit.add_scroll_column(side, 6)
	for officer: Officer in _force.officers:
		_add_officer_row(list, officer)
	var card_side: VBoxContainer = VBoxContainer.new()
	card_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(card_side)
	_build_card(TabletKit.add_scroll_column(card_side, 8), _force.get_officer(selected_id))


func _add_officer_row(parent: Control, officer: Officer) -> void:
	var unit: PoliceUnit = _force.get_unit_of(officer)
	var status: Array = OfficerText.status(officer, context.current_day())
	var line: String = "%s\n%s · %s" % [officer.get_full_name(), unit.get_call_sign() if unit != null else tr("OFF_NO_UNIT"), status[0]]
	var button: Button = TabletKit.add_button(parent, line, TabletKit.SMALL_SIZE)
	_named(button, "Officer_%d" % officer.id)
	button.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	button.toggle_mode = true
	button.button_pressed = officer.id == selected_id
	button.custom_minimum_size = Vector2(LIST_WIDTH - 16.0, 58.0)
	button.add_theme_color_override(&"font_color", TabletKit.OFF_WHITE if officer.is_available() else TabletKit.DIM)
	button.pressed.connect(func() -> void:
		selected_id = officer.id
		refresh())


func _build_card(parent: Control, officer: Officer) -> void:
	var card: PanelContainer = TabletKit.add_card(parent)
	var row: HBoxContainer = TabletKit.add_row(card, 14)
	if portrait == null:
		portrait = OfficerPortrait.new()
	row.add_child(portrait)
	portrait.show_look(officer.make_look(), officer.look_seed)
	var facts: VBoxContainer = TabletKit.add_column(row, 4)
	facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var unit: PoliceUnit = _force.get_unit_of(officer)
	var title: HBoxContainer = TabletKit.add_row(facts, 10)
	TabletKit.add_text(title, officer.get_full_name(), TabletKit.TITLE_SIZE, TabletKit.OFF_WHITE, &"title")
	if officer.star:
		TabletKit.add_text(title, tr("OFF_STAR"), TabletKit.SMALL_SIZE, TabletKit.GOLD, &"ui_bold")
	TabletKit.add_text(facts, "%s · %s" % [tr(officer.get_rank_name_key()), unit.get_call_sign() if unit != null else tr("OFF_NO_UNIT")],
		TabletKit.TEXT_SIZE, TabletKit.SILVER, &"ui_bold")
	TabletKit.add_text(facts, tr("OFF_CARD_FACTS").format({"age": TabletText.number_ltr(officer.age),
		"trait": tr(OfficerConfig.trait_name_key(officer.trait_id)), "kind": tr(OfficerConfig.kind_name_key(officer.specialty))}),
		TabletKit.SMALL_SIZE, TabletKit.DIM)
	var status: Array = OfficerText.status(officer, context.current_day())
	TabletKit.add_text(facts, status[0], TabletKit.SMALL_SIZE, status[1])
	_add_meter(facts, tr("OFF_MOOD"), float(officer.mood) / 100.0, str(officer.mood), _mood_color(officer.mood))
	_add_meter(facts, tr("OFF_ENERGY"), officer.energy / 100.0, str(roundi(officer.energy)), TabletKit.TRUST_BLUE)
	_add_meter(facts, tr("OFF_XP"), officer.get_rank_progress(), str(officer.xp), TabletKit.GOLD)
	TabletKit.add_paragraph(facts, "\"%s\"" % tr("OFF_MOTTO_%d" % officer.motto), TabletKit.SMALL_SIZE, TabletKit.SILVER)
	_build_skills(parent, officer)
	_build_actions(parent, officer)
	_build_history(parent, officer)


func _mood_color(mood: int) -> Color:
	if mood > _force.cfg.mood_high:
		return TabletKit.GOOD
	return TabletKit.WARN if mood < _force.cfg.mood_low else TabletKit.GOLD


func _add_meter(parent: Control, label: String, fraction: float, value: String, color: Color) -> void:
	var row: HBoxContainer = TabletKit.add_row(parent, 8)
	TabletKit.add_text(row, label, TabletKit.SMALL_SIZE, TabletKit.DIM).custom_minimum_size = Vector2(92.0, 0.0)
	TabletKit.add_bar(row, clampf(fraction, 0.0, 1.0), color, 210.0)
	TabletKit.add_value(row, value, TabletKit.SMALL_SIZE, TabletKit.OFF_WHITE)


func _build_skills(parent: Control, officer: Officer) -> void:
	var card: PanelContainer = TabletKit.add_card(parent)
	var column: VBoxContainer = TabletKit.add_column(card, 4)
	if officer.skill_points > 0:
		TabletKit.add_text(column, tr("OFF_SKILL_POINTS").format({"n": TabletText.number_ltr(officer.skill_points)}), TabletKit.SMALL_SIZE,
			TabletKit.GOLD, &"ui_bold")
	for skill: StringName in OfficerConfig.SKILLS:
		var row: HBoxContainer = TabletKit.add_row(column, 8)
		TabletKit.add_text(row, tr(OfficerConfig.skill_name_key(skill)), TabletKit.SMALL_SIZE, TabletKit.OFF_WHITE).custom_minimum_size = Vector2(80.0, 0.0)
		TabletKit.add_bar(row, float(officer.get_skill(skill)) / 10.0, TabletKit.SIREN_BLUE.lightened(0.2), SKILL_BAR_WIDTH)
		TabletKit.add_value(row, str(officer.get_skill(skill)), TabletKit.SMALL_SIZE).custom_minimum_size = Vector2(26.0, 0.0)
		if officer.skill_points > 0:
			var plus: Button = TabletKit.add_button(row, "+1", TabletKit.TINY_SIZE)
			_named(plus, "Plus_" + String(skill))
			plus.disabled = officer.get_skill(skill) >= 10
			plus.pressed.connect(func() -> void:
				_force.spend_point(officer, skill)
				refresh())
		var train_reason: StringName = _force.get_training_block_reason(officer, skill)
		var train: Button = TabletKit.add_button(row, tr("OFF_TRAIN"), TabletKit.TINY_SIZE)
		_named(train, "Train_" + String(skill))
		train.disabled = train_reason != &""
		train.tooltip_text = OfficerText.block_text(train_reason, skill) if train_reason != &"" else ""
		train.pressed.connect(func() -> void:
			if _force.start_training(officer, skill):
				notice_requested.emit(tr("OFF_TRAIN_STARTED").format({"name": officer.get_full_name(), "skill": tr(OfficerConfig.skill_name_key(skill))}))
			refresh())
		var course_reason: StringName = _force.get_course_block_reason(officer, skill)
		var course: Button = TabletKit.add_button(row, tr("OFF_COURSE").format({"price": TabletText.money_ltr(_force.cfg.course_price)}), TabletKit.TINY_SIZE)
		_named(course, "Course_" + String(skill))
		course.disabled = course_reason != &""
		course.tooltip_text = OfficerText.block_text(course_reason, skill) if course_reason != &"" else ""
		course.pressed.connect(func() -> void:
			if _force.send_to_course(officer, skill):
				notice_requested.emit(tr("OFF_COURSE_STARTED").format({"name": officer.get_full_name()}))
			refresh())
	TabletKit.add_paragraph(column, tr("OFF_TRAIN_NOTE"), TabletKit.TINY_SIZE)


func _build_actions(parent: Control, officer: Officer) -> void:
	var card: PanelContainer = TabletKit.add_card(parent)
	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override(&"h_separation", 8)
	flow.add_theme_constant_override(&"v_separation", 6)
	card.add_child(flow)
	if officer.status == Officer.STATUS_TRAINING:
		_action(flow, "StopTraining", tr("OFF_STOP_TRAINING"), &"", func() -> void: _force.stop_training(officer))
	if officer.status == Officer.STATUS_HOSPITAL:
		_action(flow, "CallHospital", tr("OFF_CALL_HOSPITAL"), OfficerForce.BLOCK_DONE if officer.visited_day == context.current_day() else &"",
			func() -> void: _force.visit_hospital(officer, true, context.current_day()))
	for kind: StringName in OfficerConfig.UNIT_KINDS:
		if kind == OfficerConfig.KIND_PATROL or kind == OfficerConfig.KIND_AIR or officer.specialty == kind:
			continue
		var reason: StringName = _force.get_specialty_block_reason(officer, kind)
		if reason == OfficerForce.BLOCK_RANK:
			continue
		_action(flow, "Specialty_" + String(kind), tr("OFF_LEARN").format({"kind": tr(OfficerConfig.kind_name_key(kind)),
			"price": TabletText.money_ltr(_force.cfg.specialty_price)}), reason, func() -> void: _force.learn_specialty(officer, kind), kind)
	if officer.is_available():
		_action(flow, "DayOff", tr("OFF_DAY_OFF"), &"", func() -> void: _force.give_day_off(officer))
		_action(flow, "Transfer", tr("OFF_TRANSFER"), &"", func() -> void:
			notice_requested.emit(tr("OFF_TRANSFERRED").format({"name": officer.get_full_name()}))
			_force.transfer_out(officer))
	if flow.get_child_count() == 0:
		TabletKit.add_text(flow, tr("OFF_NO_ACTIONS"), TabletKit.SMALL_SIZE, TabletKit.DIM)


func _action(parent: Control, node_name: String, text: String, reason: StringName, work: Callable, kind: StringName = &"") -> void:
	var button: Button = TabletKit.add_button(parent, text, TabletKit.TINY_SIZE)
	_named(button, node_name)
	button.disabled = reason != &""
	if reason != &"":
		button.tooltip_text = OfficerText.block_text(reason, &"", kind)
	button.pressed.connect(func() -> void:
		work.call()
		refresh())


func _build_history(parent: Control, officer: Officer) -> void:
	var card: PanelContainer = TabletKit.add_card(parent)
	var column: VBoxContainer = TabletKit.add_column(card, 3)
	var stats: Dictionary = officer.stats
	TabletKit.add_text(column, tr("OFF_STATS").format({"arrests": TabletText.number_ltr(int(stats[&"arrests"])),
		"clean": TabletText.number_ltr(int(stats[&"clean_arrests"])), "calls": TabletText.number_ltr(int(stats[&"calls"])),
		"missions": TabletText.number_ltr(int(stats[&"missions"]))}), TabletKit.SMALL_SIZE, TabletKit.SILVER)
	var first: int = maxi(officer.history.size() - HISTORY_LINES, 0)
	for i: int in range(officer.history.size() - 1, first - 1, -1):
		TabletKit.add_paragraph(column, OfficerText.history_line(officer.history[i]), TabletKit.TINY_SIZE)


# --- Academy ----------------------------------------------------------------------------------------------------------

func _build_academy() -> void:
	var free: int = _force.get_free_picks()
	var note: String = tr("OFF_ACADEMY_NOTE") if free <= 0 else tr("OFF_ACADEMY_FREE").format({"n": TabletText.number_ltr(free)})
	TabletKit.add_paragraph(self, note, TabletKit.SMALL_SIZE, TabletKit.GOLD if free > 0 else TabletKit.DIM)
	var general: StringName = _force.get_hire_block_reason(-1, free > 0)
	if general != &"":
		TabletKit.add_text(self, OfficerText.block_text(general), TabletKit.SMALL_SIZE, TabletKit.WARN)
	var column: VBoxContainer = TabletKit.add_scroll_column(self, 8)
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override(&"h_separation", 10)
	grid.add_theme_constant_override(&"v_separation", 10)
	column.add_child(grid)
	for candidate: Officer in _force.candidates:
		_add_candidate(grid, candidate, free > 0)


func _add_candidate(parent: Control, candidate: Officer, free: bool) -> void:
	var card: PanelContainer = TabletKit.add_card(parent)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column: VBoxContainer = TabletKit.add_column(card, 4)
	var head: HBoxContainer = TabletKit.add_row(column, 8)
	TabletKit.add_text(head, candidate.get_full_name(), TabletKit.TEXT_SIZE, TabletKit.OFF_WHITE, &"ui_bold")
	if candidate.star:
		TabletKit.add_text(head, tr("OFF_STAR"), TabletKit.TINY_SIZE, TabletKit.GOLD, &"ui_bold")
	TabletKit.add_text(column, tr("OFF_CANDIDATE_FACTS").format({"age": TabletText.number_ltr(candidate.age),
		"trait": tr(OfficerConfig.trait_name_key(candidate.trait_id)), "kind": tr(OfficerConfig.kind_name_key(candidate.preferred_kind))}),
		TabletKit.TINY_SIZE, TabletKit.SILVER)
	var skills: HBoxContainer = TabletKit.add_row(column, 10)
	for skill: StringName in OfficerConfig.SKILLS:
		var cell: VBoxContainer = TabletKit.add_column(skills, 0)
		var value: Label = TabletKit.add_value(cell, str(candidate.get_skill(skill)), TabletKit.TEXT_SIZE,
			TabletKit.GOOD if candidate.get_skill(skill) >= 7 else TabletKit.OFF_WHITE)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		TabletKit.add_text(cell, tr(OfficerConfig.skill_name_key(skill)), TabletKit.TINY_SIZE, TabletKit.DIM)
	TabletKit.add_paragraph(column, "\"%s\"" % tr("OFF_MOTTO_%d" % candidate.motto), TabletKit.TINY_SIZE)
	var reason: StringName = _force.get_hire_block_reason(candidate.id, free)
	var item: ShopItemData = EconomySystem.get_item(OfficerForce.RECRUIT_ITEM)
	var hire: Button = TabletKit.add_button(column, tr("OFF_PICK_FREE") if free else tr("OFF_HIRE").format({
		"price": TabletText.money_ltr(item.price if item != null else 0)}), TabletKit.SMALL_SIZE)
	_named(hire, "Hire_%d" % candidate.id)
	hire.disabled = reason != &""
	hire.pressed.connect(func() -> void:
		var officer: Officer = _force.hire(candidate.id, free, context.current_day())
		if officer != null:
			notice_requested.emit(tr("TABLET_OFFICERS_RECRUITED").format({"name": officer.get_full_name()}))
		else:
			notice_requested.emit(OfficerText.block_text(_force.get_hire_block_reason(candidate.id, free)))
		refresh())


# --- Units ----------------------------------------------------------------------------------------------------------------

func _build_units() -> void:
	var column: VBoxContainer = TabletKit.add_scroll_column(self, 8)
	if _force.units.is_empty():
		TabletKit.add_paragraph(column, tr("OFF_UNITS_EMPTY"), TabletKit.SMALL_SIZE)
	for unit: PoliceUnit in _force.units:
		_add_unit(column, unit)
	_build_new_unit(column)


func _add_unit(parent: Control, unit: PoliceUnit) -> void:
	var card: PanelContainer = TabletKit.add_card(parent)
	var column: VBoxContainer = TabletKit.add_column(card, 6)
	var head: HBoxContainer = TabletKit.add_row(column, 12)
	TabletKit.add_text(head, unit.get_call_sign(), TabletKit.TEXT_SIZE, RadioSystem.kind_colors.get(String(unit.kind), TabletKit.OFF_WHITE) as Color, &"ui_bold")
	TabletKit.add_text(head, OfficerText.crew_names(unit), TabletKit.SMALL_SIZE, TabletKit.OFF_WHITE)
	if _force.is_veteran(unit):
		TabletKit.add_text(head, tr("OFF_VETERAN"), TabletKit.TINY_SIZE, TabletKit.GOLD)
	TabletKit.add_spacer(head)
	TabletKit.add_text(head, OfficerText.unit_state(unit), TabletKit.SMALL_SIZE, TabletKit.GOOD if unit.is_free() else TabletKit.SILVER)
	var row: HFlowContainer = HFlowContainer.new()
	row.add_theme_constant_override(&"h_separation", 8)
	column.add_child(row)
	if not str(_force.cfg.kind_row(unit.kind).get("crime_type", "")).is_empty():
		var district: String = tr("OFF_RESERVE") if unit.home_district < 0 else tr(CrimeSystem.get_district_name_key(unit.home_district))
		_action(row, "District_" + String(unit.id), tr("OFF_DISTRICT_BUTTON").format({"district": district}), &"", func() -> void:
			_force.assign_district(unit.id, _next_district(unit.home_district)))
	_action(row, "Vehicle_" + String(unit.id), tr("OFF_VEHICLE_BUTTON").format({"vehicle": OfficerText.vehicle_name(unit.vehicle)}), &"", func() -> void:
		_cycle_vehicle(unit))
	_action(row, "Rest_" + String(unit.id), tr("OFF_REST"), OfficerForce.BLOCK_BUSY if unit.resting else &"", func() -> void: _force.rest_unit(unit))
	_action(row, "Show_" + String(unit.id), tr("OFF_SHOW_ON_MAP"), &"", func() -> void: map_point_requested.emit(unit.position))
	_add_kit(column, unit)
	if unit.kind != OfficerConfig.KIND_AIR:
		_action(row, "Close_" + String(unit.id), tr("OFF_CLOSE_UNIT"), &"", func() -> void: _force.disband_unit(unit))


## What the car carries: a button per piece of the station's equipment, lit when it is in the car.
func _add_kit(parent: Control, unit: PoliceUnit) -> void:
	var items: Array[StringName] = _force.get_kit_items()
	if items.is_empty() or unit.kind == OfficerConfig.KIND_AIR:
		return
	var row: HFlowContainer = HFlowContainer.new()
	row.add_theme_constant_override(&"h_separation", 6)
	parent.add_child(row)
	TabletKit.add_text(row, tr("OFF_KIT").format({"n": TabletText.number_ltr(unit.kit.size()), "max": TabletText.number_ltr(_force.cfg.kit_slots)}), TabletKit.TINY_SIZE, TabletKit.SILVER)
	for item: StringName in items:
		var data: ShopItemData = EconomySystem.get_item(item)
		var chip: Button = TabletKit.add_button(row, tr(data.name_key) if data != null else String(item), TabletKit.TINY_SIZE)
		_named(chip, "Kit_%s_%s" % [unit.id, item])
		chip.toggle_mode = true
		chip.button_pressed = unit.kit.has(item)
		chip.pressed.connect(func() -> void:
			if not _force.toggle_kit(unit, item):
				notice_requested.emit(tr("OFF_KIT_FULL"))
			refresh())


func _next_district(now: int) -> int:
	for step: int in CrimeSystem.districts.size() + 1:
		var next: int = now + 1 + step
		if next >= CrimeSystem.districts.size():
			return PoliceUnit.NO_DISTRICT
		if CameraSystem.is_district_open(next):
			return next
	return PoliceUnit.NO_DISTRICT


func _cycle_vehicle(unit: PoliceUnit) -> void:
	var free: Array[StringName] = _force.get_free_vehicles(unit.kind)
	free.erase(unit.vehicle)
	if free.is_empty():
		notice_requested.emit(tr("OFF_NO_OTHER_VEHICLE"))
		return
	_force.set_vehicle(unit, free[0])


## A new unit: choose the kind, tick the men (those with the specialty), open it.
func _build_new_unit(parent: Control) -> void:
	var card: PanelContainer = TabletKit.add_card(parent)
	var column: VBoxContainer = TabletKit.add_column(card, 6)
	TabletKit.add_text(column, tr("OFF_NEW_UNIT"), TabletKit.TEXT_SIZE, TabletKit.SILVER, &"ui_bold")
	var kinds: HFlowContainer = HFlowContainer.new()
	kinds.add_theme_constant_override(&"h_separation", 6)
	column.add_child(kinds)
	for kind: StringName in OfficerConfig.UNIT_KINDS:
		if kind == OfficerConfig.KIND_AIR or int(_force.cfg.kind_row(kind)["rank"]) > RankSystem.rank:
			continue
		var button: Button = TabletKit.add_button(kinds, tr(OfficerConfig.kind_name_key(kind)), TabletKit.TINY_SIZE)
		_named(button, "NewKind_" + String(kind))
		button.toggle_mode = true
		button.button_pressed = kind == new_kind
		button.pressed.connect(func() -> void:
			new_kind = kind
			new_crew.clear()
			refresh())
	var men: HFlowContainer = HFlowContainer.new()
	men.add_theme_constant_override(&"h_separation", 6)
	column.add_child(men)
	var crew: Array[Officer] = []
	for officer: Officer in _force.officers:
		if not officer.is_available() or (new_kind != OfficerConfig.KIND_PATROL and officer.specialty != new_kind):
			continue
		if new_crew.has(officer.id):
			crew.append(officer)
		var pick: Button = TabletKit.add_button(men, officer.get_full_name(), TabletKit.TINY_SIZE)
		_named(pick, "Crew_%d" % officer.id)
		pick.toggle_mode = true
		pick.button_pressed = new_crew.has(officer.id)
		pick.pressed.connect(func() -> void:
			if new_crew.has(officer.id):
				new_crew.erase(officer.id)
			elif new_crew.size() < int(_force.cfg.kind_row(new_kind)["crew"]):
				new_crew.append(officer.id)
			refresh())
	var reason: StringName = _force.get_unit_block_reason(new_kind, crew)
	var create: Button = TabletKit.add_button(column, tr("OFF_CREATE_UNIT"), TabletKit.SMALL_SIZE)
	_named(create, "CreateUnit")
	create.disabled = reason != &"" or crew.is_empty()
	if reason != &"" and reason != OfficerForce.BLOCK_BUSY:
		TabletKit.add_text(column, OfficerText.block_text(reason, &"", new_kind), TabletKit.TINY_SIZE, TabletKit.WARN)
	create.pressed.connect(func() -> void:
		var unit: PoliceUnit = _force.create_unit(new_kind, crew)
		if unit != null:
			new_crew.clear()
			_force.assign_district(unit.id, _force.get_default_district())
			notice_requested.emit(tr("OFF_UNIT_READY").format({"unit": unit.get_call_sign()}))
		refresh())


# --- Calls -------------------------------------------------------------------------------------------------------------------

func _build_calls() -> void:
	var giving: int = calls_board.giving_id if is_instance_valid(calls_board) else -1
	calls_board = CallsBoard.new()
	calls_board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	calls_board.giving_id = giving
	TabletKit.add_scroll_column(self, 0).add_child(calls_board)
	calls_board.setup(get_tree().get_first_node_in_group(DispatchDirector.GROUP) as DispatchDirector if is_inside_tree() else null,
			func(text: String) -> void: notice_requested.emit(text), func(at: Vector3) -> void: map_point_requested.emit(at))
	calls_board.changed.connect(func() -> void: _stamp = _make_stamp())


# --- Partners ----------------------------------------------------------------------------------------------------------------

func _build_partners() -> void:
	var bond: PartnerBond = PartnerBond.shared()
	var column: VBoxContainer = TabletKit.add_scroll_column(self, 10)
	TabletKit.add_paragraph(column, tr("TABLET_OFFICERS_PARTNERS_NOTE"))
	for id: StringName in PartnerBond.PARTNERS:
		var card: PanelContainer = TabletKit.add_card(column)
		var box: VBoxContainer = TabletKit.add_column(card, 6)
		var head: HBoxContainer = TabletKit.add_row(box, 12)
		TabletKit.add_text(head, tr("OFF_PARTNER_FULL_" + String(id).to_upper()), TabletKit.TEXT_SIZE, TabletKit.OFF_WHITE, &"ui_bold")
		TabletKit.add_text(head, "%s · %s" % [RadioSystem.get_call_sign(id), tr(RankSystem.get_rank_name_key(bond.get_partner_rank()))],
			TabletKit.SMALL_SIZE, TabletKit.GOLD)
		TabletKit.add_spacer(head)
		TabletKit.add_text(head, tr(PartnerBond.tier_name_key(bond.get_tier(id))), TabletKit.SMALL_SIZE, TabletKit.SILVER)
		_add_meter(box, tr("OFF_TRUST"), float(bond.get_trust(id)) / 100.0, str(bond.get_trust(id)), TabletKit.TRUST_BLUE)
		TabletKit.add_paragraph(box, tr("OFF_PARTNER_SKILLS_" + String(id).to_upper()), TabletKit.SMALL_SIZE, TabletKit.DIM)
		TabletKit.add_paragraph(box, tr("OFF_TRUST_EFFECT_%d" % bond.get_tier(id)), TabletKit.TINY_SIZE)
	TabletKit.add_text(column, tr("OFF_COMPANIONS"), TabletKit.TEXT_SIZE, TabletKit.SILVER, &"ui_bold")
	var row: HBoxContainer = TabletKit.add_row(column, 8)
	for choice: StringName in [&"both", &"rafi", &"meir", &"none"]:
		var button: Button = TabletKit.add_button(row, tr("OFF_COMPANION_" + String(choice).to_upper()), TabletKit.SMALL_SIZE)
		_named(button, "Companion_" + String(choice))
		button.toggle_mode = true
		button.button_pressed = bond.get_companion_choice() == choice
		button.pressed.connect(func() -> void:
			bond.set_companions(choice)
			refresh())
