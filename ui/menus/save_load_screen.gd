class_name SaveLoadScreen
extends Control
## Save / load screen (partF §7): the 3 manual slots and, for loading, the autosave (the newer of the two
## that take turns, SaveSystem slot 0). Each row: picture (slot_N.png), name, date and time of the save,
## rank, game day and clock (or play time when the save has it), district. Empty and broken slots are shown
## as such; overwriting a slot and loading over a running game ask first. Right-to-left, keyboard + gamepad.

## Back / Esc / B.
signal closed
## The game was saved into [param slot].
signal slot_saved(slot: int)
## [param slot] was loaded into every system (the owner then rebuilds the world / changes the scene).
signal slot_loaded(slot: int)

enum Mode { SAVE = 0, LOAD = 1 }

const SCREEN_NAME: StringName = &"save_load"
const PANEL_WIDTH: float = 980.0
const THUMB_SIZE: Vector2 = Vector2(128.0, 72.0)
const ACTION_WIDTH: float = 170.0
const DISTRICT_NAME_KEYS: Array[String] = ["DISTRICT_SOUTH_QUARTER", "DISTRICT_OLD_MARKET", "DISTRICT_INDUSTRIAL",
		"DISTRICT_HARBOR", "DISTRICT_DOWNTOWN", "DISTRICT_HILL", "DISTRICT_OUTSKIRTS"]
const SECONDS_PER_HOUR: int = 3600
const SECONDS_PER_MINUTE: int = 60
const MINUTES_PER_HOUR: int = 60

@export var mode: Mode = Mode.LOAD
## Shown over the running game (dim overlay instead of the navy background).
@export var over_game: bool = false
## Ask before loading (true from the pause menu: the running game is replaced).
var confirm_load: bool = false
## Picture saved with a manual save (PauseMenu takes it before it opens).
var thumbnail: Image = null

var title_label: Label
var rows_box: VBoxContainer
var back_button: Button
var status_label: Label
var confirm_panel: PanelContainer
var confirm_label: Label
var confirm_yes: Button
var confirm_no: Button
var row_buttons: Array[Button] = []
var _pending_slot: int = -1
var _stick_state: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	refresh()
	UIManager.push_screen(SCREEN_NAME)


func _exit_tree() -> void:
	if UIManager.get_top_screen() == SCREEN_NAME:
		UIManager.pop_screen()


## Slots shown in this mode, top to bottom: autosave (load only), then 1 .. Constants.MANUAL_SAVE_SLOTS.
func get_listed_slots() -> Array[int]:
	var slots: Array[int] = []
	if mode == Mode.LOAD:
		slots.append(SaveSystem.AUTOSAVE_SLOT)
	for slot_number: int in range(1, Constants.MANUAL_SAVE_SLOTS + 1):
		slots.append(slot_number)
	return slots


## What one row shows: {"slot", "exists", "corrupt", "saved_at", "rank", "xp", "day", "minute_of_day",
## "district", "play_time_s", "thumbnail_path"} (missing numbers are -1).
static func describe_slot(slot_number: int) -> Dictionary:
	var info: Dictionary = SaveSystem.get_slot_info(slot_number)
	var exists: bool = type_convert(info.get("exists", false), TYPE_BOOL)
	var summary: Dictionary = info.get("summary", {}) if info.get("summary", {}) is Dictionary else {}
	var thumb: String = SaveSystem.save_dir.path_join(SaveSystem.THUMBNAIL_FORMAT % slot_number)
	return {
		"slot": slot_number,
		"exists": exists,
		"corrupt": not exists and _has_any_file(slot_number),
		"saved_at": str(info.get("saved_at", "")),
		"rank": _int_or(summary, "rank", -1),
		"xp": _int_or(summary, "xp", -1),
		"day": _int_or(summary, "day", -1),
		"minute_of_day": _int_or(summary, "minute_of_day", -1),
		"district": _int_or(summary, "district", -1),
		"play_time_s": _int_or(summary, "play_time_s", -1),
		"thumbnail_path": thumb if exists and FileAccess.file_exists(thumb) else "",
	}


## "13.12.2026" and "01:20" from a save's "YYYY-MM-DDTHH:MM:SS" (two strings, each its own label).
static func format_saved_at(saved_at: String) -> PackedStringArray:
	var parts: PackedStringArray = saved_at.split("T")
	if parts.size() != 2:
		return PackedStringArray([saved_at, ""])
	var date: PackedStringArray = parts[0].split("-")
	var clock: String = parts[1].substr(0, 5)
	if date.size() != 3:
		return PackedStringArray([parts[0], clock])
	return PackedStringArray(["%s.%s.%s" % [date[2], date[1], date[0]], clock])


## Play time "3:07" (hours:minutes) from seconds.
static func format_play_time(seconds: int) -> String:
	var hours: int = floori(float(seconds) / float(SECONDS_PER_HOUR))
	var minutes: int = floori(float(seconds % SECONDS_PER_HOUR) / float(SECONDS_PER_MINUTE))
	return "%d:%02d" % [hours, minutes]


## Rebuilds the rows from SaveSystem.
func refresh() -> void:
	for child: Node in rows_box.get_children():
		rows_box.remove_child(child)
		child.queue_free()
	row_buttons.clear()
	for slot_number: int in get_listed_slots():
		_add_row(describe_slot(slot_number))
	var focus_list: Array[Control] = []
	for button: Button in row_buttons:
		focus_list.append(button)
	focus_list.append(back_button)
	MenuFocus.link_vertical(focus_list)
	_focus_first.call_deferred()


## Acts on a slot as if its button was pressed (asks first where needed).
func choose_slot(slot_number: int) -> void:
	var row: Dictionary = describe_slot(slot_number)
	if mode == Mode.SAVE:
		if slot_number == SaveSystem.AUTOSAVE_SLOT:
			return
		if row["exists"] or row["corrupt"]:
			_ask(slot_number, tr(&"MENUS_SAVE_OVERWRITE_CONFIRM").format({"slot": slot_number}))
		else:
			save_now(slot_number)
	else:
		if not row["exists"]:
			return
		if confirm_load:
			_ask(slot_number, tr(&"MENUS_LOAD_CONFIRM"))
		else:
			load_now(slot_number)


## Saves into [param slot_number] at once. Returns true on success.
func save_now(slot_number: int) -> bool:
	if not SaveSystem.can_manual_save():
		status_label.text = tr(&"MENUS_PAUSE_SAVE_BLOCKED")
		return false
	var ok: bool = SaveSystem.save_to_slot(slot_number, thumbnail)
	status_label.text = tr(&"MENUS_SAVE_DONE") if ok else tr(&"MENUS_SAVE_FAILED")
	refresh()
	if ok:
		slot_saved.emit(slot_number)
	return ok


## Loads [param slot_number] into the systems at once. Returns true on success.
func load_now(slot_number: int) -> bool:
	var ok: bool = SaveSystem.load_from_slot(slot_number)
	if not ok:
		status_label.text = tr(&"MENUS_LOAD_FAILED")
		refresh()
		return false
	slot_loaded.emit(slot_number)
	return true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		if confirm_panel.visible:
			_hide_confirm()
		else:
			closed.emit()
		return
	if MenuFocus.handle_stick(event, get_viewport(), _stick_state):
		get_viewport().set_input_as_handled()


# --- building -------------------------------------------------------------------------------------------

func _build() -> void:
	SettingsKit.add_background(self, over_game)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel: PanelContainer = SettingsKit.add_panel(center)
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 8)
	panel.add_child(column)
	title_label = SettingsKit.add_header(column, "MENUS_SAVE_TITLE" if mode == Mode.SAVE else "MENUS_LOAD_TITLE")
	var hint: Label = SettingsKit.add_note(column, "MENUS_SAVE_HINT" if mode == Mode.SAVE else "MENUS_LOAD_HINT")
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows_box = VBoxContainer.new()
	rows_box.add_theme_constant_override(&"separation", 8)
	column.add_child(rows_box)
	status_label = SettingsKit.add_label(column, "", SettingsKit.SMALL_SIZE, &"ui_bold", SettingsKit.GOLD)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	confirm_panel = SettingsKit.add_panel(column, SettingsKit.ROW_COLOR)
	confirm_panel.visible = false
	var confirm_column: VBoxContainer = VBoxContainer.new()
	confirm_column.add_theme_constant_override(&"separation", 10)
	confirm_panel.add_child(confirm_column)
	confirm_label = SettingsKit.add_label(confirm_column, "", 24, &"ui_bold")
	confirm_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	confirm_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var confirm_buttons: HBoxContainer = HBoxContainer.new()
	confirm_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	confirm_buttons.add_theme_constant_override(&"separation", 16)
	confirm_column.add_child(confirm_buttons)
	confirm_yes = SettingsKit.add_button(confirm_buttons, "COMMON_YES", 200.0)
	confirm_no = SettingsKit.add_button(confirm_buttons, "COMMON_CANCEL", 200.0)
	confirm_yes.pressed.connect(_on_confirm_yes)
	confirm_no.pressed.connect(_hide_confirm)
	back_button = SettingsKit.add_button(column, "COMMON_BACK", 240.0)
	back_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back_button.pressed.connect(func() -> void: closed.emit())


func _add_row(row: Dictionary) -> void:
	var slot_number: int = row["slot"]
	var panel: PanelContainer = SettingsKit.add_panel(rows_box, SettingsKit.ROW_COLOR)
	panel.add_theme_stylebox_override(&"panel", _row_style())
	var line: HBoxContainer = HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 16)
	panel.add_child(line)
	var info: VBoxContainer = VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override(&"separation", 2)
	line.add_child(info)
	var name_key: String = "MENUS_SLOT_AUTOSAVE" if slot_number == SaveSystem.AUTOSAVE_SLOT else "MENUS_SLOT_MANUAL"
	var title_row: HBoxContainer = HBoxContainer.new()
	title_row.add_theme_constant_override(&"separation", 12)
	info.add_child(title_row)
	var name_label: Label = SettingsKit.add_label(title_row, "", 24, &"ui_bold", SettingsKit.OFF_WHITE)
	name_label.text = tr(name_key).format({"slot": slot_number})
	var details: HBoxContainer = HBoxContainer.new()
	details.add_theme_constant_override(&"separation", 14)
	info.add_child(details)
	if row["exists"]:
		var when: PackedStringArray = format_saved_at(str(row["saved_at"]))
		_detail(title_row, when[0], SettingsKit.SILVER)
		_detail(title_row, when[1], SettingsKit.SILVER)
		var rank: int = row["rank"]
		if rank > 0:
			_detail(details, tr("RANK_NAME_%d" % rank), SettingsKit.GOLD)
		var play_time: int = row["play_time_s"]
		if play_time >= 0:
			_detail(details, tr(&"MENUS_SLOT_PLAY_TIME"), SettingsKit.DIM)
			_detail(details, format_play_time(play_time), SettingsKit.OFF_WHITE)
		var day: int = row["day"]
		if day > 0:
			_detail(details, tr(&"MENUS_SLOT_DAY"), SettingsKit.DIM)
			_detail(details, str(day), SettingsKit.OFF_WHITE)
		var minute: int = row["minute_of_day"]
		if minute >= 0:
			_detail(details, "%02d:%02d" % [floori(float(minute) / float(MINUTES_PER_HOUR)), minute % MINUTES_PER_HOUR], SettingsKit.OFF_WHITE)
		var district: int = row["district"]
		var district_key: String = DISTRICT_NAME_KEYS[district] if district >= 0 and district < DISTRICT_NAME_KEYS.size() \
				else DISTRICT_NAME_KEYS[0]
		_detail(details, tr(district_key), SettingsKit.SILVER)
	elif row["corrupt"]:
		_detail(details, tr(&"MENUS_SLOT_CORRUPT"), SettingsKit.WARN)
	else:
		_detail(details, tr(&"MENUS_SLOT_EMPTY"), SettingsKit.DIM)
	var thumb_rect: TextureRect = TextureRect.new()
	thumb_rect.custom_minimum_size = THUMB_SIZE
	thumb_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var thumb_path: String = row["thumbnail_path"]
	if not thumb_path.is_empty():
		var image: Image = Image.load_from_file(thumb_path)
		if image != null and not image.is_empty():
			thumb_rect.texture = ImageTexture.create_from_image(image)
	line.add_child(thumb_rect)
	if thumb_rect.texture == null:
		var empty_style: ColorRect = ColorRect.new()
		empty_style.color = Color(0.0, 0.0, 0.0, 0.35)
		empty_style.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		empty_style.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thumb_rect.add_child(empty_style)
	var action_key: String = "MENUS_SLOT_SAVE_HERE" if mode == Mode.SAVE else "MENUS_SLOT_LOAD"
	var button: Button = SettingsKit.add_button(line, action_key, ACTION_WIDTH, 22)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.disabled = (mode == Mode.LOAD and not row["exists"]) or (mode == Mode.SAVE and not SaveSystem.can_manual_save())
	button.pressed.connect(choose_slot.bind(slot_number))
	row_buttons.append(button)


func _detail(parent: Control, text: String, color: Color) -> Label:
	var label: Label = SettingsKit.add_label(parent, "", SettingsKit.SMALL_SIZE + 1, &"ui", color)
	label.text = text
	return label


func _row_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = SettingsKit.panel_style(SettingsKit.ROW_COLOR)
	style.set_content_margin_all(8)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.border_color = Color(SettingsKit.SILVER, 0.25)
	return style


func _focus_first() -> void:
	if not is_inside_tree():
		return
	for button: Button in row_buttons:
		if not button.disabled:
			button.grab_focus()
			return
	back_button.grab_focus()


func _ask(slot_number: int, question: String) -> void:
	_pending_slot = slot_number
	confirm_label.text = question
	confirm_panel.visible = true
	var grab: Callable = func() -> void:
		if is_instance_valid(confirm_no) and confirm_no.is_inside_tree():
			confirm_no.grab_focus()
	grab.call_deferred()


func _hide_confirm() -> void:
	_pending_slot = -1
	confirm_panel.visible = false
	_focus_first.call_deferred()


func _on_confirm_yes() -> void:
	var slot_number: int = _pending_slot
	_hide_confirm()
	if slot_number < 0:
		return
	if mode == Mode.SAVE:
		save_now(slot_number)
	else:
		load_now(slot_number)


static func _has_any_file(slot_number: int) -> bool:
	var paths: Array[String] = []
	if slot_number == SaveSystem.AUTOSAVE_SLOT:
		paths = SaveSystem.get_autosave_paths()
	else:
		paths.append(SaveSystem.get_slot_path(slot_number))
	for path: String in paths:
		if FileAccess.file_exists(path) or FileAccess.file_exists(path + SaveSystem.BACKUP_SUFFIX):
			return true
	return false


static func _int_or(source: Dictionary, key: String, fallback: int) -> int:
	if not source.has(key):
		return fallback
	var value: Variant = source[key]
	if value is int or value is float:
		return type_convert(value, TYPE_INT)
	return fallback
