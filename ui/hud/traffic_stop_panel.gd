class_name TrafficStopPanel
extends CanvasLayer
## The talk at a stopped car's window: the driver's licence on one side, what the computer and your eyes say, and
## the four choices (1-4, arrows + E, mouse or pad). Esc = back, the driver keeps waiting.

const LAYER_INDEX: int = 25
const PANEL_SIZE: Vector2 = Vector2(760.0, 330.0)
const CHOICE_KEYS: Array[String] = ["STOP_CHOICE_RELEASE", "STOP_CHOICE_TICKET", "STOP_CHOICE_SEARCH", "STOP_CHOICE_ARREST"]
const NAVY: Color = Color(0.05, 0.075, 0.13, 0.96)
const CARD_COLOR: Color = Color(0.88, 0.91, 0.94)
const INK: Color = Color(0.1, 0.14, 0.24)

var source: VehicleWorld = null
var licence: Licence = null
var facts: VBoxContainer = null
var buttons: Array[Button] = []
var result_label: Label = null
var _panel: PanelContainer = null


## The driver's licence, drawn: header, photo, name and plate.
class Licence:
	extends Control
	var owner_name: String = ""
	var car_text: String = ""
	var plate: String = ""
	var seed_value: int = 1
	var bold: Font = null
	var small: Font = null

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), CARD_COLOR)
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x, 34.0)), Color(0.12, 0.27, 0.62))
		_right(bold, tr("STOP_LICENCE"), Vector2(size.x - 12.0, 24.0), 18, Color.WHITE)
		draw_string(small, Vector2(12.0, 23.0), tr("CAR_DECAL_CITY"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.85, 0.9, 1.0))
		# Photo.
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = seed_value
		var box: Rect2 = Rect2(16.0, 50.0, 92.0, 116.0)
		draw_rect(box, Color(0.72, 0.79, 0.86))
		var skin: Color = Color(0.86, 0.68, 0.54).lerp(Color(0.52, 0.36, 0.26), rng.randf())
		var hair: Color = [Color(0.08, 0.07, 0.06), Color(0.25, 0.15, 0.08), Color(0.45, 0.43, 0.42)][rng.randi_range(0, 2)]
		var shirt: Color = Color.from_hsv(rng.randf(), 0.35, 0.45)
		var c: Vector2 = box.position + Vector2(46.0, 50.0)
		draw_colored_polygon(PackedVector2Array([box.position + Vector2(6.0, 116.0), box.position + Vector2(18.0, 92.0), box.position + Vector2(74.0, 92.0),
				box.position + Vector2(86.0, 116.0)]), shirt)
		draw_rect(Rect2(c + Vector2(-9.0, 18.0), Vector2(18.0, 26.0)), skin.darkened(0.12))
		_oval(c, Vector2(22.0, 28.0), skin)
		_oval(c + Vector2(0.0, -20.0), Vector2(23.0, 13.0), hair)
		if rng.randf() < 0.4:
			_oval(c + Vector2(0.0, 19.0), Vector2(17.0, 11.0), hair)
			_oval(c + Vector2(0.0, 13.0), Vector2(14.0, 8.0), skin)
		for side: float in [-1.0, 1.0]:
			draw_circle(c + Vector2(8.0 * side, -2.0), 2.2, Color(0.08, 0.07, 0.07))
			draw_line(c + Vector2(4.0 * side, -8.0), c + Vector2(12.0 * side, -8.5), hair, 2.0)
		draw_line(c + Vector2(-6.0, 14.0), c + Vector2(6.0, 14.0), Color(0.5, 0.25, 0.22), 2.0)
		_right(small, tr("STOP_LICENCE_NAME"), Vector2(size.x - 12.0, 66.0), 13, Color(0.35, 0.42, 0.55))
		_right(bold, owner_name, Vector2(size.x - 12.0, 90.0), 20, INK)
		_right(small, tr("STOP_LICENCE_CAR"), Vector2(size.x - 12.0, 116.0), 13, Color(0.35, 0.42, 0.55))
		_right(bold, car_text, Vector2(size.x - 12.0, 138.0), 17, INK)
		var number: String = "%s  %s" % [plate.substr(0, 3), plate.substr(5)]
		_right(small, number, Vector2(size.x - 12.0, 162.0), 15, INK)

	func _oval(center: Vector2, radius: Vector2, color: Color) -> void:
		var points: PackedVector2Array = PackedVector2Array()
		for i: int in 20:
			points.append(center + Vector2.from_angle(TAU * float(i) / 20.0) * radius)
		draw_colored_polygon(points, color)

	func _right(font: Font, text: String, at: Vector2, font_size: int, tint: Color) -> void:
		var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		draw_string(font, at - Vector2(width, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, tint)


func setup(vehicle_world: VehicleWorld) -> void:
	source = vehicle_world


func _ready() -> void:
	layer = LAYER_INDEX
	visible = false
	_panel = PanelContainer.new()
	_panel.name = "Panel"
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -PANEL_SIZE.x * 0.5
	_panel.offset_right = PANEL_SIZE.x * 0.5
	_panel.offset_top = -PANEL_SIZE.y - 40.0
	_panel.offset_bottom = -40.0
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = NAVY
	style.set_corner_radius_all(10)
	style.border_color = Constants.UI_COLOR_SILVER
	style.set_border_width_all(1)
	style.set_content_margin_all(18.0)
	style.shadow_color = Color(0, 0, 0, 0.45)
	style.shadow_size = 14
	_panel.add_theme_stylebox_override(&"panel", style)
	add_child(_panel)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 20)
	_panel.add_child(row)
	licence = Licence.new()
	licence.name = "Licence"
	licence.bold = UIManager.get_font(&"ui_bold")
	licence.small = UIManager.get_font(&"ui")
	licence.custom_minimum_size = Vector2(330.0, 182.0)
	licence.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var left: VBoxContainer = VBoxContainer.new()
	left.add_theme_constant_override(&"separation", 8)
	row.add_child(left)
	left.add_child(licence)
	facts = VBoxContainer.new()
	facts.add_theme_constant_override(&"separation", 2)
	left.add_child(facts)
	var right: VBoxContainer = VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override(&"separation", 8)
	row.add_child(right)
	var title: Label = _label(tr("STOP_TITLE"), 24, &"title", Color.WHITE)
	right.add_child(title)
	for i: int in CHOICE_KEYS.size():
		var button: Button = Button.new()
		button.name = "Choice%d" % i
		button.custom_minimum_size = Vector2(0.0, 44.0)
		button.add_theme_font_size_override(&"font_size", 20)
		button.pressed.connect(choose.bind(i))
		right.add_child(button)
		buttons.append(button)
	result_label = _label("", 17, &"ui", Constants.UI_COLOR_TEXT_DIM)
	result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(result_label)
	if source != null:
		source.stops.talk_opened.connect(open)
		source.stops.talk_closed.connect(close)


func _label(text: String, font_size: int, kind: StringName, color: Color) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_override(&"font", UIManager.get_font(kind))
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	return label


## Shows the driver of [param info] (TrafficStops.get_talk_info()).
func open(info: Dictionary) -> void:
	var again: bool = visible
	visible = true
	licence.owner_name = str(info["owner"])
	licence.car_text = tr(str(info["vehicle_key"]))
	licence.plate = str(info["plate"])
	licence.seed_value = str(info["plate"]).hash()
	licence.queue_redraw()
	for child: Node in facts.get_children():
		child.queue_free()
	var result: StringName = StringName(str(info["result"]))
	var text: String = tr(PlateRegistry.RESULT_KEYS[result])
	if result == CriminalCars.PLATE_FAMILY:
		text = tr("PLATE_FAMILY_" + String(info["family"]).to_upper())
	facts.add_child(_label(text, 18, &"ui_bold", DriveHud.GREEN if result == CriminalCars.PLATE_CLEAN else DriveHud.RED))
	if StringName(str(info["violation"])) != &"":
		facts.add_child(_label(tr("STOP_VIOLATION_" + String(info["violation"]).to_upper()), 16, &"ui", DriveHud.GOLD))
	if bool(info["nervous"]):
		facts.add_child(_label(tr("STOP_LOOKS_NERVOUS"), 16, &"ui", Constants.UI_COLOR_TEXT_DIM))
	if StringName(str(info["find"])) != &"":
		facts.add_child(_label(tr("STOP_FIND_" + String(info["find"]).to_upper()), 17, &"ui_bold", DriveHud.RED))
	elif bool(info["searched"]):
		facts.add_child(_label(tr("STOP_FIND_NOTHING"), 16, &"ui", Constants.UI_COLOR_TEXT_DIM))
	for i: int in buttons.size():
		buttons[i].text = tr(CHOICE_KEYS[i])
		buttons[i].disabled = i == TrafficStops.Choice.SEARCH and bool(info["searched"])
	if not again:
		result_label.text = tr("STOP_HOW")
		_hold_player(true)
		buttons[0].grab_focus()


func choose(index: int) -> void:
	if not visible or source == null or buttons[index].disabled:
		return
	var outcome: Dictionary = source.stops.choose(index as TrafficStops.Choice)
	if index == TrafficStops.Choice.SEARCH and not outcome.is_empty():
		result_label.text = tr(str(outcome["text_key"]))


func close() -> void:
	if not visible:
		return
	visible = false
	_hold_player(false)


func _hold_player(hold: bool) -> void:
	if source == null or source.world == null:
		return
	var player: Node = source.world.get(&"player") as Node
	if player != null:
		player.set(&"input_enabled", not hold)
	if source.world.get(&"capture_mouse") == true:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if hold else Input.MOUSE_MODE_CAPTURED


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		source.stops.close_talk()
		return
	if event.is_action_pressed(&"interact"):
		for i: int in buttons.size():
			if buttons[i].has_focus():
				get_viewport().set_input_as_handled()
				choose(i)
				return
	var key: InputEventKey = event as InputEventKey
	if key != null and key.pressed and not key.echo:
		var number: int = int(key.physical_keycode) - KEY_1
		if number >= 0 and number < buttons.size():
			get_viewport().set_input_as_handled()
			choose(number)
