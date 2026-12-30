class_name ScreenInterrogation
extends StationScreen
## The interrogation room (partE §5.6): the man under the lamp, two meters, patience, five ways to go on and the
## evidence on the table. A statement is chosen on his side; evidence shown while it is chosen is put against it.

const ROOM_SIZE: Vector2i = Vector2i(600, 268)
const TALK_HEIGHT: float = 120.0
const TALK_LINES: int = 4
const ACTIONS: Array[StringName] = [Interrogation.ACT_FRIENDLY, Interrogation.ACT_PUSH, Interrogation.ACT_SILENCE, Interrogation.ACT_DEAL]
const TYPE_SPEED: float = 48.0

var talk: Interrogation = null
var look: HumanLook = null
var chosen_statement: String = ""
var room: PortraitView = null

var _lines: VBoxContainer = null
var _pressure: TabletBar = null
var _trust: TabletBar = null
var _pressure_value: Label = null
var _trust_value: Label = null
var _patience: PatienceBar = null
var _statements: VBoxContainer = null
var _evidence: VBoxContainer = null
var _actions: HBoxContainer = null
var _hint_label: Label = null
var _last_line: Label = null
var _typed: float = 0.0
var _lamp_time: float = 0.0


func get_screen_id() -> StringName:
	return &"station_interrogation"


func get_title_key() -> String:
	return "INTERROGATION_TITLE"


func shows_money() -> bool:
	return false


func get_extra_hint() -> String:
	return tr("INTERROGATION_HINT")


func _build_body() -> void:
	chosen_statement = ""
	_title.text = talk.name_text
	_subtitle.text = talk.role_text if talk.role_text != "" else tr("INTERROGATION_TITLE")
	_subtitle.visible = true
	talk.changed.connect(refresh)
	var row: HBoxContainer = TabletKit.add_row(body, 14)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left: VBoxContainer = TabletKit.add_column(row, 8)
	var glass: PanelContainer = TabletKit.add_card(left, Color(0.02, 0.022, 0.03), 4)
	room = PortraitView.create(PortraitView.SCENE_TABLE, ROOM_SIZE)
	glass.add_child(room)
	room.show_look(look if look != null else PeopleLooks.named(talk.suspect_id), HumanModel.Pose.SIT_TALK)
	var meters: HBoxContainer = TabletKit.add_row(left, 12)
	_pressure = _add_meter(meters, "INTERROGATION_PRESSURE", TabletKit.SIREN_RED.lightened(0.1))
	_pressure_value = _pressure.get_parent().get_child(0).get_child(2) as Label
	_trust = _add_meter(meters, "INTERROGATION_TRUST", TabletKit.TRUST_BLUE)
	_trust_value = _trust.get_parent().get_child(0).get_child(2) as Label
	_patience = PatienceBar.new()
	_patience.total = talk.patience
	left.add_child(_patience)
	var speech: PanelContainer = TabletKit.add_card(left, Color(0.06, 0.075, 0.12), 12)
	speech.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# The talk is glued to the bottom; older lines slide out at the top instead of stretching the screen.
	var window: Control = Control.new()
	window.clip_contents = true
	window.custom_minimum_size = Vector2(0.0, TALK_HEIGHT)
	speech.add_child(window)
	_lines = TabletKit.add_column(window, 4)
	_lines.alignment = BoxContainer.ALIGNMENT_END
	_lines.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_lines.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var right: VBoxContainer = TabletKit.add_column(row, 8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	TabletKit.add_text(right, tr("INTERROGATION_HE_SAID"), TabletKit.SMALL_SIZE, TabletKit.SILVER, &"ui_bold")
	_statements = TabletKit.add_column(right, 4)
	TabletKit.add_text(right, tr("INTERROGATION_ON_TABLE"), TabletKit.SMALL_SIZE, TabletKit.SILVER, &"ui_bold")
	_evidence = TabletKit.add_scroll_column(right, 4)
	_hint_label = TabletKit.add_paragraph(right, "", TabletKit.SMALL_SIZE, TabletKit.GOLD)
	_actions = TabletKit.add_row(right, 6)


func _add_meter(parent: Control, name_key: String, color: Color) -> TabletBar:
	var column: VBoxContainer = TabletKit.add_column(parent, 2)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row: HBoxContainer = TabletKit.add_row(column, 6)
	TabletKit.add_text(row, tr(name_key), TabletKit.SMALL_SIZE, TabletKit.OFF_WHITE, &"ui_bold")
	TabletKit.add_spacer(row)
	TabletKit.add_value(row, "0", TabletKit.SMALL_SIZE)
	var bar: TabletBar = TabletKit.add_bar(column, 0.0, color, 200.0)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return bar


func refresh() -> void:
	if talk == null or not is_open:
		return
	_pressure.fraction = talk.pressure / 100.0
	_pressure.queue_redraw()
	_pressure_value.text = str(roundi(talk.pressure))
	_trust.fraction = talk.trust / 100.0
	_trust.queue_redraw()
	_trust_value.text = str(roundi(talk.trust))
	_patience.left = talk.patience
	_patience.queue_redraw()
	_fill_lines()
	_fill_statements()
	_fill_evidence()
	_fill_actions()
	_hint_label.text = tr(talk.get_rafi_hint()) if StationOps.rooms.is_built(&"interrogation_room") and not talk.is_over() else ""
	_hint_label.visible = _hint_label.text != ""


func _fill_lines() -> void:
	TabletKit.clear_children(_lines)
	var from: int = maxi(talk.lines.size() - TALK_LINES, 0)
	for index: int in range(from, talk.lines.size()):
		var line: Dictionary = talk.lines[index]
		var mine: bool = line["who"] == &"you"
		var text: String = tr(str(line["key"])).format(StationInbox._translate_args(StationData.dict(line["args"])))
		_last_line = TabletKit.add_paragraph(_lines, text, TabletKit.TEXT_SIZE, TabletKit.SILVER if mine else TabletKit.OFF_WHITE)
		_last_line.modulate.a = 1.0 if index >= talk.lines.size() - 2 else 0.5
	_typed = 0.0


func _fill_statements() -> void:
	TabletKit.clear_children(_statements)
	for statement: Dictionary in talk.statements:
		var id: String = str(statement["id"])
		var broken: bool = bool(statement["broken"])
		var button: Button = TabletKit.add_button(_statements, "\"%s\"" % tr(str(statement["text_key"])), TabletKit.SMALL_SIZE)
		button.toggle_mode = true
		button.button_pressed = id == chosen_statement
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.disabled = broken or talk.is_over()
		button.set_meta(&"statement", id)
		if broken:
			button.text += "   ✗"
			button.add_theme_color_override(&"font_disabled_color", TabletKit.GOOD)
		button.pressed.connect(func() -> void:
			chosen_statement = "" if chosen_statement == id else id
			refresh()
			_focus_meta(&"statement", id))


func _fill_evidence() -> void:
	TabletKit.clear_children(_evidence)
	if talk.is_over():
		return
	var any: bool = false
	for item: Dictionary in _get_table_items():
		any = true
		var id: String = str(item["id"])
		var button: Button = TabletKit.add_button(_evidence, "%s – %s" % [tr("EVIDENCE_KIND_" + str(item["kind"]).to_upper()), tr(str(item["name_key"]))], TabletKit.SMALL_SIZE)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.set_meta(&"evidence", id)
		button.pressed.connect(_use_evidence.bind(id))
	if not any:
		TabletKit.add_paragraph(_evidence, tr("INTERROGATION_NO_EVIDENCE"))


## Verified evidence that was not used yet: his case first.
func _get_table_items() -> Array[Dictionary]:
	var own: Array[Dictionary] = []
	var others: Array[Dictionary] = []
	for item: Dictionary in CaseFiles.evidence.items:
		if talk.shown.has(str(item["id"])) or not EvidenceStore.is_verified(item):
			continue
		if str(item["case"]) == str(talk.suspect.get("case", "")):
			own.append(item)
		else:
			others.append(item)
	own.append_array(others)
	return own.slice(0, 14)


func _use_evidence(evidence_id: String) -> void:
	var item: Dictionary = CaseFiles.evidence.get_item(evidence_id)
	if chosen_statement != "":
		var statement: String = chosen_statement
		chosen_statement = ""
		if talk.contradict(statement, item):
			show_notice(tr("INTERROGATION_CAUGHT"), TabletKit.GOOD)
			_shake = 0.45
	else:
		talk.show_evidence(item)
	_after_turn()


func _fill_actions() -> void:
	TabletKit.clear_children(_actions)
	if talk.is_over():
		var column: VBoxContainer = TabletKit.add_column(_actions, 8)
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		TabletKit.add_header(column, tr("INTERROGATION_END_" + String(talk.outcome).to_upper()), TabletKit.WARN if talk.outcome == Interrogation.OUTCOME_LAWYER else TabletKit.GOOD)
		TabletKit.add_paragraph(column, tr("INTERROGATION_END_%s_NOTE" % String(talk.outcome).to_upper()), TabletKit.TEXT_SIZE, TabletKit.OFF_WHITE)
		if talk.outcome != Interrogation.OUTCOME_LAWYER and str(talk.suspect.get("lead_key", "")) != "":
			TabletKit.add_paragraph(column, tr(str(talk.suspect["lead_key"])), TabletKit.SMALL_SIZE, TabletKit.GOLD)
		var done: Button = TabletKit.add_button(column, tr("STATION_OK"), TabletKit.TEXT_SIZE)
		done.pressed.connect(close)
		done.grab_focus.call_deferred()
		return
	for action: StringName in ACTIONS:
		if action == Interrogation.ACT_DEAL and not bool(talk.suspect.get("deal", false)):
			continue
		var button: Button = TabletKit.add_button(_actions, tr("INTERROGATION_ACT_" + String(action).to_upper()), TabletKit.SMALL_SIZE)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.set_meta(&"action", action)
		button.disabled = (action == Interrogation.ACT_SILENCE and not talk.can_be_silent()) or (action == Interrogation.ACT_DEAL and not talk.deal_allowed)
		button.pressed.connect(_do.bind(action))


func _do(action: StringName) -> void:
	talk.act(action)
	_after_turn()
	_focus_meta(&"action", action)


func _after_turn() -> void:
	refresh()
	if not talk.is_over():
		focus_first.call_deferred()


func _focus_meta(meta: StringName, value: Variant) -> void:
	for node: Node in body.find_children("*", "Button", true, false):
		if node.has_meta(meta) and node.get_meta(meta) == value and not (node as Button).disabled:
			(node as Button).grab_focus.call_deferred()
			return


func focus_first() -> void:
	if is_open and not has_overlay():
		var control: Control = find_focusable(_actions)
		if control != null:
			control.grab_focus()


## Leaving in the middle is walking out: he gets his lawyer.
func on_back() -> bool:
	if talk == null or talk.is_over():
		return false
	ask(tr("INTERROGATION_LEAVE"), tr("INTERROGATION_LEAVE_NOTE"), tr("INTERROGATION_LEAVE_YES"), func() -> void:
		talk.patience = 1
		talk.act(Interrogation.ACT_PUSH) if talk.pressure < 60.0 else talk._finish(Interrogation.OUTCOME_LAWYER)
		if not talk.is_over():
			talk._finish(Interrogation.OUTCOME_LAWYER)
		close())
	return true


var _shake: float = 0.0


func _live(real_delta: float) -> void:
	if talk == null or room == null:
		return
	_typed += real_delta * TYPE_SPEED
	if is_instance_valid(_last_line):
		_last_line.visible_characters = -1 if _typed >= float(_last_line.text.length()) else int(_typed)
	# The lamp hums a little; he fidgets more the higher the pressure is.
	_lamp_time += real_delta
	room.key_light.light_energy = 7.5 + sin(_lamp_time * 13.0) * 0.12 + (0.6 if fposmod(_lamp_time, 7.3) < 0.05 else 0.0)
	if room.model != null:
		var nervous: float = talk.pressure / 100.0
		room.model.position.x = sin(_lamp_time * (2.0 + nervous * 9.0)) * 0.004 * nervous
		room.model.rotation.y = sin(_lamp_time * 0.6) * 0.06 + sin(_lamp_time * 2.3) * 0.08 * nervous
	if _shake > 0.0:
		_shake -= real_delta
		room.position.x = sin(_shake * 70.0) * 7.0 * maxf(_shake, 0.0)


## Patience: one little clock face for every turn that is left.
class PatienceBar:
	extends Control

	var total: int = 10
	var left: int = 10

	func _init() -> void:
		custom_minimum_size = Vector2(300.0, 24.0)

	func _draw() -> void:
		var step_x: float = minf(size.x / float(maxi(total, 1)), 30.0)
		for index: int in total:
			var at: Vector2 = Vector2(size.x - step_x * (float(index) + 0.5), size.y * 0.5)
			var on: bool = index < left
			draw_circle(at, 9.0, Color(0.88, 0.86, 0.78) if on else Color(0.16, 0.18, 0.23))
			if on:
				draw_line(at, at + Vector2(0.0, -6.0), Color(0.15, 0.16, 0.2), 1.8)
				draw_line(at, at + Vector2(4.0, 1.5), Color(0.15, 0.16, 0.2), 1.8)
