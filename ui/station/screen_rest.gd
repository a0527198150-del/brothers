class_name ScreenRest
extends StationScreen
## The rest room (or home): sleep until the morning or the evening. Every hour passes for real: pay, building, the
## lab, the court.

const CHOICES: Array[String] = ["REST_TO_MORNING", "REST_TO_EVENING"]
const FADE_S: float = 0.9
const LOW_ENERGY: float = 40.0

var _energy: VBoxContainer = null
var _buttons: VBoxContainer = null
var _fade: ColorRect = null
var _fade_left: float = 0.0
var _target: float = -1.0


func get_screen_id() -> StringName:
	return &"station_rest"


func get_title_key() -> String:
	return "REST_TITLE"


func shows_money() -> bool:
	return false


func _build_body() -> void:
	_target = -1.0
	_fade_left = 0.0
	var center: CenterContainer = CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(center)
	var column: VBoxContainer = TabletKit.add_column(center, 14)
	column.custom_minimum_size = Vector2(540.0, 0.0)
	TabletKit.add_value(column, TimeWeather.get_time_string(), 64, TabletKit.OFF_WHITE, &"title").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	TabletKit.add_paragraph(column, tr("REST_AT").format({"home": tr("SHOP_" + String(StationOps.wardrobe.get_home()).to_upper())}), TabletKit.TEXT_SIZE, TabletKit.SILVER).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_energy = TabletKit.add_column(column, 4)
	_buttons = TabletKit.add_column(column, 10)
	_fade = ColorRect.new()
	_fade.color = Color(0.0, 0.0, 0.0, 0.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_fade)


func refresh() -> void:
	TabletKit.clear_children(_buttons)
	var block: StringName = StationOps.get_rest_block()
	if block != &"":
		TabletKit.add_paragraph(_buttons, tr("REST_BLOCK_" + String(block).to_upper()), TabletKit.TEXT_SIZE, TabletKit.WARN)
	for index: int in CHOICES.size():
		var button: Button = TabletKit.add_button(_buttons, tr(CHOICES[index]), TabletKit.TITLE_SIZE)
		button.disabled = block != &""
		button.pressed.connect(_sleep.bind(StationOps.REST_TARGETS[index]))


	if StationOps.rooms.is_built(&"gym"):
		if StationOps.form.has_trained_today():
			TabletKit.add_paragraph(_buttons, tr("REST_TRAINED"), TabletKit.SMALL_SIZE, TabletKit.GOOD).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		else:
			var train: Button = TabletKit.add_button(_buttons, tr("REST_TRAIN"), TabletKit.TEXT_SIZE)
			train.disabled = block != &""
			train.pressed.connect(_train)
	_refresh_energy()


func _refresh_energy() -> void:
	TabletKit.clear_children(_energy)
	var row: HBoxContainer = TabletKit.add_row(_energy, 10)
	TabletKit.add_text(row, tr("REST_ENERGY"), TabletKit.TEXT_SIZE)
	var line: TabletBar = TabletKit.add_bar(row, StationOps.form.energy / PlayerForm.FULL, TabletKit.GOOD if StationOps.form.energy >= LOW_ENERGY else TabletKit.WARN)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	TabletKit.add_value(row, str(roundi(StationOps.form.energy)), TabletKit.TEXT_SIZE)
	TabletKit.add_paragraph(_energy, tr("REST_ENERGY_NOTE").format({"energy": TabletText.ltr(str(roundi(StationOps.form.get_sleep_energy())))}), TabletKit.SMALL_SIZE, TabletKit.DIM)


func _train() -> void:
	if StationOps.train_in_gym():
		show_notice(tr("NOTICE_TRAINED"))
	refresh()


func _sleep(target: float) -> void:
	if _target < 0.0:
		_target = target
		_fade_left = FADE_S


func _live(real_delta: float) -> void:
	if _target < 0.0:
		return
	_fade_left -= real_delta
	_fade.color.a = clampf(1.0 - _fade_left / FADE_S, 0.0, 1.0)
	if _fade_left > 0.0:
		return
	var hours: float = StationOps.rest_until(_target)
	_target = -1.0
	if hours > 0.0:
		StationOps.notice.emit("NOTICE_RESTED", {"time": TabletText.ltr(TimeWeather.get_time_string())})
		if is_instance_valid(world) and world.has_method(&"on_player_rested"):
			world.call(&"on_player_rested")
	close()


func _on_closing() -> void:
	if is_instance_valid(_fade):
		_fade.queue_free()
