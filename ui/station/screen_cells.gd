class_name ScreenCells
extends StationScreen
## The cell list at the bars: who sits there, for what, how strong his file is; talk to him (interrogation), and the
## important men who wait for a talk.

const FACE_SIZE: Vector2i = Vector2i(96, 116)

var _holder: VBoxContainer = null


func get_screen_id() -> StringName:
	return &"station_cells"


func get_title_key() -> String:
	return "CELLS_TITLE"


func get_subtitle_key() -> String:
	return "CELLS_SUB"


func shows_money() -> bool:
	return false


func _build_body() -> void:
	StationPages.add_capacity(body)
	_holder = TabletKit.add_scroll_column(body, 8)


func refresh() -> void:
	TabletKit.clear_children(_holder)
	var important: Array[StringName] = CaseFiles.get_waiting_suspects()
	if not important.is_empty():
		TabletKit.add_header(_holder, tr("CELLS_IMPORTANT"), TabletKit.GOLD)
		for suspect_id: StringName in important:
			_add_important(suspect_id)
	TabletKit.add_header(_holder, tr("CELLS_TONIGHT"))
	var men: Array[Dictionary] = StationOps.booking.get_in_stage(BookingOffice.STAGE_CELL)
	if men.is_empty():
		TabletKit.add_paragraph(_holder, tr("CELLS_EMPTY"), TabletKit.TEXT_SIZE)
	for record: Dictionary in men:
		_add_man(record)


func _add_important(suspect_id: StringName) -> void:
	var up: String = String(suspect_id).to_upper()
	var row: HBoxContainer = _add_row_card(PeopleLooks.named(suspect_id))
	var column: VBoxContainer = TabletKit.add_column(row, 2)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	TabletKit.add_text(column, "★ %s" % tr("INT_%s_NAME" % up), TabletKit.TEXT_SIZE, TabletKit.GOLD, &"ui_bold")
	TabletKit.add_text(column, tr("INT_%s_ROLE" % up), TabletKit.SMALL_SIZE, TabletKit.DIM)
	_add_talk_button(row, CaseFiles.get_interrogation_block(suspect_id), func() -> void: _talk(suspect_id, 0))


func _add_man(record: Dictionary) -> void:
	var row: HBoxContainer = _add_row_card(BookingLooks.get_look(record))
	var column: VBoxContainer = TabletKit.add_column(row, 2)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	TabletKit.add_text(column, StationOps.booking.get_display_name(record), TabletKit.TEXT_SIZE, TabletKit.OFF_WHITE, &"ui_bold")
	TabletKit.add_text(column, tr("CHARGE_" + str(record["charge"]).to_upper()), TabletKit.SMALL_SIZE, TabletKit.SILVER)
	var file: HBoxContainer = TabletKit.add_row(column, 8)
	TabletKit.add_text(file, tr("BOOKING_STRENGTH"), TabletKit.TINY_SIZE, TabletKit.DIM)
	var score: int = StationData.i(record["score"])
	TabletKit.add_bar(file, float(score) / 100.0, TabletKit.GOOD if score >= 50 else TabletKit.WARN, 180.0)
	TabletKit.add_value(file, str(score), TabletKit.SMALL_SIZE)
	var id: int = StationData.i(record["id"])
	var suspect_id: StringName = StringName(str(record["interrogation"])) if str(record["interrogation"]) != "" else &"street_nervous" if StationData.i(record["look_seed"]) % 2 == 0 else &"street_tough"
	_add_talk_button(row, CaseFiles.get_interrogation_block(suspect_id, id), func() -> void: _talk(&"", id))


func _add_row_card(look: HumanLook) -> HBoxContainer:
	var card: PanelContainer = TabletKit.add_card(_holder, TabletKit.CARD, TabletKit.ROW_PADDING)
	var row: HBoxContainer = TabletKit.add_row(card, 14)
	var face: PortraitView = PortraitView.create(PortraitView.SCENE_PHOTO, FACE_SIZE)
	row.add_child(face)
	face.show_look(look)
	return row


func _add_talk_button(row: HBoxContainer, block: StringName, action: Callable) -> void:
	if block == &"done":
		TabletKit.add_text(row, tr("CELLS_TALKED"), TabletKit.SMALL_SIZE, TabletKit.GOOD).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		return
	var button: Button = TabletKit.add_button(row, tr("CELLS_TALK" if block == &"" else "CELLS_TOMORROW"), TabletKit.TEXT_SIZE)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.disabled = block != &""
	button.pressed.connect(action)


## The interrogation opens after this screen is gone (one screen at a time).
func _talk(suspect_id: StringName, record_id: int) -> void:
	close()
	if record_id > 0:
		CaseFiles.request_cell_interrogation(record_id)
	else:
		CaseFiles.request_interrogation(suspect_id)
