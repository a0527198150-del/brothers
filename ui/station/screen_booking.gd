class_name ScreenBooking
extends StationScreen
## The booking desk (partE §4.3): photo, fingerprints, what is evidence, the charge, and where he sleeps tonight.
## Each step takes seconds; the quality goes to Davies. "Rafi will do it" books with middle quality.

const STEP_PHOTO: int = 0
const STEP_PRINTS: int = 1
const STEP_ITEMS: int = 2
const STEP_CHARGE: int = 3
const STEP_DONE: int = 4
const STEP_KEYS: Array[String] = ["BOOKING_STEP_PHOTO", "BOOKING_STEP_PRINTS", "BOOKING_STEP_ITEMS", "BOOKING_STEP_CHARGE", "BOOKING_STEP_DONE"]
const MUGSHOT_SIZE: Vector2i = Vector2i(330, 336)
const FINGERS: int = 10
const BLUR_MAX: float = 5.0

var record_id: int = 0
var step: int = STEP_PHOTO
var photo_quality: float = 0.0
var prints_quality: float = 0.0
var tagged: Array[String] = []
var charge: String = ""
var gauge: SkillGauge = null
var portrait: PortraitView = null

var _panel: VBoxContainer = null
var _side: VBoxContainer = null
var _steps_row: HBoxContainer = null
var _hand: int = 0
var _hand_quality: Array[float] = []
var _flash: ColorRect = null
var _flash_left: float = 0.0
var _fingers: FingerCard = null
var _blur: ShaderMaterial = null


func get_screen_id() -> StringName:
	return &"station_booking"


func get_title_key() -> String:
	return "BOOKING_TITLE"


func get_subtitle_key() -> String:
	return "BOOKING_SUB"


func shows_money() -> bool:
	return false


func get_extra_hint() -> String:
	return tr("BOOKING_HINT").format({"key": TabletText.ltr(GameState.get_action_prompt(&"interact"))})


func _build_body() -> void:
	_steps_row = TabletKit.add_row(body, 8)
	var row: HBoxContainer = TabletKit.add_row(body, 16)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var card: PanelContainer = TabletKit.add_card(row, Color(0.9, 0.9, 0.87), 10)
	var card_column: VBoxContainer = TabletKit.add_column(card, 6)
	portrait = PortraitView.create(PortraitView.SCENE_MUGSHOT, MUGSHOT_SIZE)
	_blur = ShaderMaterial.new()
	_blur.shader = preload("res://shaders/station_focus_blur.gdshader")
	portrait.material = _blur
	card_column.add_child(portrait)
	_side = TabletKit.add_column(card_column, 2)
	var panel_card: PanelContainer = TabletKit.add_card(row)
	panel_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel = TabletKit.add_column(panel_card, 12)
	_flash = ColorRect.new()
	_flash.color = Color(1.0, 1.0, 1.0, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	portrait.add_child(_flash)
	_next_man()


## Takes the next man at the desk. Closes when nobody waits.
func _next_man() -> void:
	var waiting: Array[Dictionary] = StationOps.booking.get_in_stage(BookingOffice.STAGE_DESK)
	record_id = StationData.i(waiting[0]["id"]) if not waiting.is_empty() else 0
	step = STEP_PHOTO
	photo_quality = 0.0
	prints_quality = 0.0
	tagged.clear()
	charge = ""
	_hand = 0
	_hand_quality.clear()
	if record_id > 0:
		portrait.show_look(BookingLooks.get_look(waiting[0]), HumanModel.Pose.STAND_CUFFED)


func refresh() -> void:
	TabletKit.clear_children(_panel)
	TabletKit.clear_children(_steps_row)
	TabletKit.clear_children(_side)
	gauge = null
	_fingers = null
	var record: Dictionary = StationOps.booking.get_record(record_id)
	if record.is_empty():
		portrait.visible = false
		TabletKit.add_header(_panel, tr("BOOKING_NOBODY"))
		TabletKit.add_paragraph(_panel, tr("BOOKING_NOBODY_NOTE"), TabletKit.TEXT_SIZE)
		return
	portrait.visible = true
	for index: int in STEP_KEYS.size():
		var color: Color = TabletKit.GOLD if index == step else TabletKit.GOOD if index < step else TabletKit.DIM
		TabletKit.add_text(_steps_row, "%d. %s" % [index + 1, tr(STEP_KEYS[index])], TabletKit.SMALL_SIZE, color, &"ui_bold" if index == step else &"ui")
		if index < STEP_KEYS.size() - 1:
			TabletKit.add_text(_steps_row, "·", TabletKit.SMALL_SIZE, TabletKit.DIM)
	_fill_card(record)
	match step:
		STEP_PHOTO:
			_build_photo()
		STEP_PRINTS:
			_build_prints()
		STEP_ITEMS:
			_build_items(record)
		STEP_CHARGE:
			_build_charge(record)
		_:
			_build_done(record)
	if step < STEP_ITEMS:
		TabletKit.add_spacer(_panel).size_flags_vertical = Control.SIZE_EXPAND_FILL
		var skip: Button = TabletKit.add_button(_panel, tr("BOOKING_RAFI"))
		skip.pressed.connect(_auto_book)
	focus_first.call_deferred()


func focus_first() -> void:
	var button: Control = find_focusable(_overlay if has_overlay() else _panel)
	if is_open and button != null:
		button.grab_focus()


## The card under the photo: name, age, what for.
func _fill_card(record: Dictionary) -> void:
	_paper_line(_side, StationOps.booking.get_display_name(record), 24, &"title")
	_paper_line(_side, tr("BOOKING_AGE").format({"age": TabletText.number_ltr(StationData.i(record["age"]))}), 16)
	_paper_line(_side, tr("BOOKING_FROM").format({"district": tr(CrimeSystem.get_district_name_key(StationData.i(record["district"])))}), 16)
	if StationData.b(record["repeat"]):
		_paper_line(_side, tr("BOOKING_KNOWN"), 16, &"ui_bold")


func _build_photo() -> void:
	TabletKit.add_header(_panel, tr("BOOKING_PHOTO_TITLE"), TabletKit.GOLD)
	TabletKit.add_paragraph(_panel, tr("BOOKING_PHOTO_TEXT"), TabletKit.TEXT_SIZE, TabletKit.OFF_WHITE)
	gauge = SkillGauge.new()
	gauge.good_from = 0.55 + 0.02 * float(record_id % 5)
	gauge.good_to = gauge.good_from + 0.13
	_panel.add_child(gauge)
	gauge.start()
	var shoot: Button = TabletKit.add_button(_panel, tr("BOOKING_SHOOT"), TabletKit.TEXT_SIZE)
	shoot.pressed.connect(_press_task)


func _build_prints() -> void:
	TabletKit.add_header(_panel, tr("BOOKING_PRINTS_TITLE"), TabletKit.GOLD)
	TabletKit.add_paragraph(_panel, tr("BOOKING_PRINTS_TEXT"), TabletKit.TEXT_SIZE, TabletKit.OFF_WHITE)
	_fingers = FingerCard.new()
	_fingers.seed_value = StationData.i(StationOps.booking.get_record(record_id)["look_seed"])
	_fingers.qualities = _hand_quality
	_panel.add_child(_fingers)
	gauge = SkillGauge.new()
	gauge.ping_pong = false
	gauge.speed = 0.75
	gauge.good_from = 0.68
	gauge.good_to = 0.86
	_panel.add_child(gauge)
	gauge.start()
	gauge.stopped.connect(_on_hand_done)
	var roll: Button = TabletKit.add_button(_panel, tr("BOOKING_ROLL_RIGHT" if _hand == 0 else "BOOKING_ROLL_LEFT"), TabletKit.TEXT_SIZE)
	roll.button_down.connect(func() -> void: gauge.held = true)
	roll.button_up.connect(_release_task)


## Photo: the shutter.
func _press_task() -> void:
	if step != STEP_PHOTO or gauge == null or not gauge.running:
		return
	photo_quality = gauge.stop()
	StationSounds.play(self, StationSounds.CLICK, Constants.BUS_UI, -4.0)
	_flash_left = 0.35
	show_notice(tr("BOOKING_PHOTO_SHARP" if photo_quality >= BookingOffice.GOOD_QUALITY else "BOOKING_PHOTO_BLURRY"), TabletKit.GOOD if photo_quality >= BookingOffice.GOOD_QUALITY else TabletKit.WARN)
	step = STEP_PRINTS
	refresh()


## Prints: the finger leaves the paper.
func _release_task() -> void:
	if step == STEP_PRINTS and gauge != null and gauge.running and gauge.value > 0.02:
		gauge.stop()


func _on_hand_done(quality: float) -> void:
	_hand_quality.append(quality)
	_hand += 1
	if _hand < 2:
		refresh.call_deferred()
		return
	prints_quality = (_hand_quality[0] + _hand_quality[1]) * 0.5
	_compare_prints()
	step = STEP_ITEMS
	refresh.call_deferred()


## A print from a scene that waits in the evidence store may be his.
func _compare_prints() -> void:
	if prints_quality < BookingOffice.GOOD_QUALITY:
		show_notice(tr("BOOKING_PRINTS_BAD"), TabletKit.WARN)
		return
	var record: Dictionary = StationOps.booking.get_record(record_id)
	for item: Dictionary in CaseFiles.evidence.find(EvidenceStore.KIND_FINGERPRINT):
		if StationData.i(item["record"]) == record_id and str(item["lab"]) == String(EvidenceStore.LAB_MATCH):
			record["print_match"] = true
			show_notice(tr("BOOKING_PRINTS_MATCH"), TabletKit.GOOD)
			return
	show_notice(tr("BOOKING_PRINTS_GOOD"), TabletKit.GOOD)


func _build_items(record: Dictionary) -> void:
	TabletKit.add_header(_panel, tr("BOOKING_ITEMS_TITLE"), TabletKit.GOLD)
	TabletKit.add_paragraph(_panel, tr("BOOKING_ITEMS_TEXT"), TabletKit.TEXT_SIZE, TabletKit.OFF_WHITE)
	for item: Variant in StationData.list(record["items"]):
		var id: String = str(item)
		var button: Button = TabletKit.add_button(_panel, "", TabletKit.TEXT_SIZE)
		button.toggle_mode = true
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.button_pressed = tagged.has(id)
		var update: Callable = func() -> void:
			button.text = "%s   –   %s" % [tr(str(StationOps.booking.get_item(id)["name_key"])), tr("BOOKING_IS_EVIDENCE" if tagged.has(id) else "BOOKING_GIVE_BACK")]
		update.call()
		button.toggled.connect(func(on: bool) -> void:
			if on and not tagged.has(id):
				tagged.append(id)
			elif not on:
				tagged.erase(id)
			update.call())
	var next: Button = TabletKit.add_button(_panel, tr("BOOKING_NEXT"), TabletKit.TEXT_SIZE)
	next.pressed.connect(func() -> void:
		step = STEP_CHARGE
		refresh())


func _build_charge(record: Dictionary) -> void:
	TabletKit.add_header(_panel, tr("BOOKING_CHARGE_TITLE"), TabletKit.GOLD)
	TabletKit.add_paragraph(_panel, tr("BOOKING_CHARGE_TEXT"), TabletKit.TEXT_SIZE, TabletKit.OFF_WHITE)
	TabletKit.add_paragraph(_panel, tr("BOOKING_HE_SAYS").format({"line": tr("SUSPECT_ALIBI_%d" % StationData.i(record["alibi"]))}), TabletKit.SMALL_SIZE, TabletKit.SILVER)
	for option: String in StationOps.booking.get_charge_options(record):
		var button: Button = TabletKit.add_button(_panel, tr("CHARGE_" + option.to_upper()), TabletKit.TEXT_SIZE)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.set_meta(&"charge", option)
		button.pressed.connect(_finish.bind(option))


func _finish(option: String) -> void:
	charge = option
	_last_result = StationOps.booking.book(record_id, {"photo": photo_quality, "prints": prints_quality, "tagged": tagged, "charge": charge}, StationOps.rooms.get_cell_capacity())
	StationSounds.play(self, StationSounds.STAMP, Constants.BUS_UI, -3.0)
	step = STEP_DONE
	refresh()


var _last_result: Dictionary = {}


func _auto_book() -> void:
	_last_result = StationOps.booking.auto_book(record_id, StationOps.rooms.get_cell_capacity())
	step = STEP_DONE
	refresh()


func _build_done(record: Dictionary) -> void:
	TabletKit.add_header(_panel, tr("BOOKING_DONE_TITLE"), TabletKit.GOLD)
	_done_row(tr("BOOKING_CHARGE"), tr("CHARGE_" + str(record["charge"]).to_upper()))
	_done_row(tr("BOOKING_PLACE"), tr("BOOKING_PLACE_CELL" if _last_result.get("place", &"") == BookingOffice.STAGE_CELL else "BOOKING_PLACE_JAIL"))
	var row: HBoxContainer = TabletKit.add_row(_panel, 12)
	TabletKit.add_text(row, tr("BOOKING_STRENGTH"), TabletKit.TEXT_SIZE, TabletKit.DIM)
	var score: int = StationData.i(record["score"])
	TabletKit.add_bar(row, float(score) / 100.0, TabletKit.GOOD if score >= 50 else TabletKit.WARN, 260.0)
	TabletKit.add_value(row, str(score), TabletKit.TEXT_SIZE)
	var line_key: String = "BOOKING_DAVIES_REFUSED" if StationData.b(_last_result.get("refused", false)) else "BOOKING_DAVIES_GOOD" if score >= 50 else "BOOKING_DAVIES_WEAK"
	TabletKit.add_paragraph(_panel, tr(line_key), TabletKit.TEXT_SIZE, TabletKit.SILVER)
	var more: bool = not StationOps.booking.get_in_stage(BookingOffice.STAGE_DESK).is_empty()
	var next: Button = TabletKit.add_button(_panel, tr("BOOKING_NEXT_MAN" if more else "STATION_OK"), TabletKit.TEXT_SIZE)
	next.pressed.connect(func() -> void:
		if more:
			_next_man()
			refresh()
		else:
			close())


func _done_row(name: String, value: String) -> void:
	var row: HBoxContainer = TabletKit.add_row(_panel, 12)
	TabletKit.add_text(row, name, TabletKit.TEXT_SIZE, TabletKit.DIM)
	TabletKit.add_text(row, value, TabletKit.TEXT_SIZE, TabletKit.OFF_WHITE, &"ui_bold")


func handle_screen_input(event: InputEvent) -> bool:
	if step > STEP_PRINTS or gauge == null:
		return false
	if event.is_action(&"interact"):
		if step == STEP_PHOTO and event.is_pressed():
			_press_task()
		elif step == STEP_PRINTS:
			gauge.held = event.is_pressed()
			if not event.is_pressed():
				_release_task()
		return true
	return false


func _live(real_delta: float) -> void:
	if gauge != null and is_instance_valid(gauge):
		gauge.advance(real_delta)
		if step == STEP_PHOTO:
			var middle: float = (gauge.good_from + gauge.good_to) * 0.5
			_blur.set_shader_parameter(&"amount", clampf(absf(gauge.value - middle) - 0.06, 0.0, 0.6) / 0.6 * BLUR_MAX)
		else:
			_blur.set_shader_parameter(&"amount", (1.0 - photo_quality) * BLUR_MAX * 0.7)
			if _fingers != null and is_instance_valid(_fingers):
				_fingers.progress = gauge.value
				_fingers.queue_redraw()
	if _flash_left > 0.0:
		_flash_left -= real_delta
		_flash.color.a = clampf(_flash_left / 0.35, 0.0, 1.0)


## The fingerprint card: ten boxes, five filled by each hand.
class FingerCard:
	extends Control

	const COLUMNS: int = 5

	var seed_value: int = 0
	var qualities: Array[float] = []
	var progress: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(420.0, 150.0)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.93, 0.91, 0.85))
		var cell: Vector2 = Vector2(size.x / float(COLUMNS), size.y * 0.5)
		for index: int in FINGERS:
			var hand: int = floori(float(index) / float(COLUMNS))
			var at: Rect2 = Rect2(Vector2(float(index % COLUMNS), float(hand)) * cell, cell).grow(-5.0)
			draw_rect(at, Color(0.35, 0.37, 0.42), false, 1.5)
			var fill: float = 1.0 if hand < qualities.size() else progress if hand == qualities.size() else 0.0
			var quality: float = qualities[hand] if hand < qualities.size() else 1.0
			if fill > 0.02:
				_draw_print(at, index, fill, quality)

	func _draw_print(at: Rect2, index: int, fill: float, quality: float) -> void:
		var center: Vector2 = at.get_center() + Vector2(0.0, 3.0)
		var whorl: float = float((seed_value * 7 + index * 13) % 10) * 0.35 - 1.6
		var ink: Color = Color(0.1, 0.11, 0.2, 0.35 + 0.55 * quality)
		for ring: int in 8:
			var radius: float = 4.0 + float(ring) * 3.6
			if radius > at.size.y * 0.5 * fill:
				break
			var points: PackedVector2Array = PackedVector2Array()
			for step_index: int in 25:
				var angle: float = -PI * 1.15 + float(step_index) / 24.0 * PI * 1.35 + whorl * 0.2
				var wobble: float = sin(angle * 3.0 + whorl + float(ring) * 0.6) * 0.9 * (1.0 + (1.0 - quality) * 2.5)
				points.append(center + Vector2(cos(angle) * (radius * 0.78 + wobble), sin(angle) * (radius + wobble)))
			draw_polyline(points, ink, 1.6 if quality > 0.55 else 2.8, true)
