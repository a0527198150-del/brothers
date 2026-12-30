class_name ChoicePanel
extends PanelContainer
## A decision with 2-4 answers (MissionManager.open_choice): the question, the answers with their numbers, the time left.
## Keys 1-4, mouse, or arrows and E. The world goes on slowly while it is open; the officer stands.

const WIDTH: float = 760.0
const SLOW: float = 0.35
const COLOR_WHO: Color = Color(0.98, 0.86, 0.55)
const COLOR_TIME: Color = Color(0.45, 0.7, 1.0)

var stage: MissionStage = null
var buttons: Array[Button] = []

var _question: Label = null
var _who: Label = null
var _list: VBoxContainer = null
var _bar: ProgressBar = null
var _saved_scale: float = 1.0


func setup(owner_stage: MissionStage) -> void:
	stage = owner_stage
	visible = false
	anchor_left = 0.5
	anchor_right = 0.5
	# Over the lines of the radio.
	anchor_top = 0.62
	anchor_bottom = 0.62
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	custom_minimum_size = Vector2(WIDTH, 0.0)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.065, 0.1, 0.92)
	style.border_color = Color(0.4, 0.55, 0.8, 0.8)
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(22.0)
	add_theme_stylebox_override(&"panel", style)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 10)
	add_child(column)
	_who = _label(20, COLOR_WHO)
	_question = _label(26, Constants.UI_COLOR_TEXT)
	column.add_child(_who)
	column.add_child(_question)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override(&"separation", 8)
	column.add_child(_list)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0.0, 6.0)
	_bar.max_value = 1.0
	_bar.fill_mode = ProgressBar.FILL_END_TO_BEGIN
	_bar.modulate = COLOR_TIME
	column.add_child(_bar)
	MissionManager.choice_opened.connect(_on_opened)
	MissionManager.choice_closed.connect(func(_answer: StringName) -> void: close())


func _label(font_size: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.text_direction = Control.TEXT_DIRECTION_RTL
	label.add_theme_font_override(&"font", UIManager.get_font(&"ui_bold"))
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	return label


func _on_opened(choice: Dictionary) -> void:
	var who: StringName = choice["who"] as StringName
	_who.text = RadioSystem.get_speaker_name(who) if who != &"" else ""
	_who.visible = who != &""
	_question.text = tr(str(choice["prompt_key"]))
	for button: Button in buttons:
		button.queue_free()
	buttons.clear()
	var number: int = 1
	for answer: Dictionary in choice["answers"] as Array:
		var button: Button = Button.new()
		button.text = "%d.  %s" % [number, tr(str(answer["text_key"]))]
		button.text_direction = Control.TEXT_DIRECTION_RTL
		button.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.add_theme_font_size_override(&"font_size", 22)
		button.custom_minimum_size = Vector2(WIDTH - 60.0, 46.0)
		button.pressed.connect(MissionManager.answer_choice.bind(answer["id"] as StringName))
		_list.add_child(button)
		buttons.append(button)
		number += 1
	_bar.visible = float(choice["timeout_s"]) > 0.0
	visible = true
	stage.lock_input(&"choice", true)
	if stage.world.capture_mouse:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if not buttons.is_empty():
		buttons[0].grab_focus()
	if DisplayServer.get_name() != "headless":
		_saved_scale = Engine.time_scale
		Engine.time_scale = _saved_scale * SLOW


## Off the screen (answered, mission left).
func close() -> void:
	if not visible:
		return
	visible = false
	if DisplayServer.get_name() != "headless":
		Engine.time_scale = _saved_scale
	stage.lock_input(&"choice", false)


func _process(_delta: float) -> void:
	if visible and _bar.visible and MissionManager.has_open_choice():
		var choice: Dictionary = MissionManager.current_choice
		_bar.value = clampf(float(choice["left_s"]) / maxf(float(choice["timeout_s"]), 0.1), 0.0, 1.0)


func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	var code: Key = (event as InputEventKey).keycode
	var number: int = int(code) - int(KEY_1) if code >= KEY_1 and code <= KEY_4 else int(code) - int(KEY_KP_1)
	if number >= 0 and number < mini(buttons.size(), 4):
		get_viewport().set_input_as_handled()
		buttons[number].pressed.emit()
