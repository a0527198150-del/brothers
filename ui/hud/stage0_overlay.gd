class_name Stage0Overlay
extends Control
## Stage-0 overlay (CLAUDE.md §8.1): a side panel with the test toggles (night/day, rain, fog, shadows,
## occlusion, 3D scale 60/80/100 %, camera screen) and a live readout (fps, draw calls, primitives,
## RAM, video memory, speed). Tab or F1 shows/hides the panel. It only emits signals; the scene that owns
## it applies the toggles (children never call parents).

signal toggle_changed(toggle_id: StringName, enabled: bool)
signal scale_selected(render_scale: float)
signal back_requested

const TOGGLE_NIGHT: StringName = &"night"
const TOGGLE_RAIN: StringName = &"rain"
const TOGGLE_FOG: StringName = &"fog"
const TOGGLE_SHADOWS: StringName = &"shadows"
const TOGGLE_OCCLUSION: StringName = &"occlusion"
const TOGGLE_CAMERA: StringName = &"camera_screen"
const TOGGLE_ORDER: Array[StringName] = [
	TOGGLE_NIGHT, TOGGLE_RAIN, TOGGLE_FOG, TOGGLE_SHADOWS, TOGGLE_OCCLUSION, TOGGLE_CAMERA,
]
const TOGGLE_KEYS: Dictionary = {
	TOGGLE_NIGHT: "TOGGLE_NIGHT", TOGGLE_RAIN: "TOGGLE_RAIN", TOGGLE_FOG: "TOGGLE_FOG",
	TOGGLE_SHADOWS: "TOGGLE_SHADOWS", TOGGLE_OCCLUSION: "TOGGLE_OCCLUSION", TOGGLE_CAMERA: "TOGGLE_CAMERA_SCREEN",
}
const SCALE_STEPS: Array[float] = [0.6, 0.8, 1.0]
const SCALE_KEYS: Array[String] = ["SCALE_60", "SCALE_80", "SCALE_100"]
const PANEL_WIDTH_PX: float = 360.0
const PANEL_MARGIN_PX: float = 16.0
const READOUT_INTERVAL_S: float = 0.25
const BYTES_PER_MB: float = 1048576.0
const ROW_SEPARATION_PX: int = 6
const ACCENT_BAR_HEIGHT_PX: float = 4.0
const SIREN_RED: Color = Color(0.784, 0.063, 0.18)
const SIREN_BLUE: Color = Color(0.122, 0.373, 0.839)
const PANEL_COLOR: Color = Color(0.106, 0.165, 0.29, 0.9)
const SILVER: Color = Color(0.753, 0.776, 0.808)

var speed_source: Node = null
var toggles: Dictionary = {}
var scale_buttons: Array[Button] = []

var _panel: PanelContainer = null
var _readout: Label = null
var _corner_fps: Label = null
var _hint: Label = null
var _speed_label: Label = null
var _readout_timer: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_panel()
	_build_corner()
	_build_bottom()
	set_panel_visible(false)
	_update_readout()


func _process(delta: float) -> void:
	_readout_timer += delta
	if _readout_timer >= READOUT_INTERVAL_S:
		_readout_timer = 0.0
		_update_readout()


func _unhandled_input(event: InputEvent) -> void:
	var key_event: InputEventKey = event as InputEventKey
	var is_f1: bool = key_event != null and key_event.pressed and not key_event.echo \
			and key_event.physical_keycode == KEY_F1
	if is_f1 or event.is_action_pressed(&"tablet"):
		set_panel_visible(not _panel.visible)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		back_requested.emit()


## Shows or hides the toggle panel. When shown, the first toggle takes the focus (keyboard / pad).
func set_panel_visible(shown: bool) -> void:
	_panel.visible = shown
	_corner_fps.visible = not shown
	if shown:
		var first: Button = toggles[TOGGLE_ORDER[0]]
		first.grab_focus()
	else:
		var focused: Control = get_viewport().gui_get_focus_owner()
		if focused != null and _panel.is_ancestor_of(focused):
			focused.release_focus()


func is_panel_visible() -> bool:
	return _panel.visible


## Sets a toggle's state without emitting toggle_changed (for the initial state).
func set_toggle_state(toggle_id: StringName, enabled: bool) -> void:
	if toggles.has(toggle_id):
		var button: Button = toggles[toggle_id]
		button.set_pressed_no_signal(enabled)


## Marks the scale button that matches [param render_scale].
func set_scale_state(render_scale: float) -> void:
	for i: int in SCALE_STEPS.size():
		scale_buttons[i].set_pressed_no_signal(is_equal_approx(SCALE_STEPS[i], render_scale))


func _build_panel() -> void:
	_panel = PanelContainer.new()
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = PANEL_COLOR
	box.border_color = SILVER.darkened(0.3)
	box.set_border_width_all(2)
	box.set_corner_radius_all(Constants.UI_CORNER_RADIUS)
	box.set_content_margin_all(PANEL_MARGIN_PX)
	_panel.add_theme_stylebox_override(&"panel", box)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	_panel.offset_left = PANEL_MARGIN_PX
	_panel.offset_top = PANEL_MARGIN_PX
	_panel.offset_bottom = -PANEL_MARGIN_PX
	_panel.custom_minimum_size = Vector2(PANEL_WIDTH_PX, 0.0)
	add_child(_panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", ROW_SEPARATION_PX)
	_panel.add_child(column)
	column.add_child(_siren_bar())
	var title: Label = Label.new()
	title.text = tr(&"TOGGLES_TITLE")
	title.theme_type_variation = &"HeaderLabel"
	title.add_theme_font_size_override(&"font_size", Constants.UI_FONT_SIZE_LARGE)
	title.add_theme_color_override(&"font_color", SILVER)
	column.add_child(title)
	for toggle_id: StringName in TOGGLE_ORDER:
		var check: CheckButton = CheckButton.new()
		var text_key: String = TOGGLE_KEYS[toggle_id]
		check.text = tr(text_key)
		check.toggled.connect(_on_toggle_toggled.bind(toggle_id))
		column.add_child(check)
		toggles[toggle_id] = check
	var scale_title: Label = Label.new()
	scale_title.text = tr(&"TOGGLE_SCALE")
	column.add_child(scale_title)
	var scale_row: HBoxContainer = HBoxContainer.new()
	var group: ButtonGroup = ButtonGroup.new()
	for i: int in SCALE_STEPS.size():
		var button: Button = Button.new()
		button.text = tr(SCALE_KEYS[i])
		button.toggle_mode = true
		button.button_group = group
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_on_scale_pressed.bind(i))
		var selected: StyleBoxFlat = StyleBoxFlat.new()
		selected.bg_color = SIREN_BLUE
		selected.set_corner_radius_all(Constants.UI_CORNER_RADIUS)
		selected.set_content_margin_all(ROW_SEPARATION_PX)
		button.add_theme_stylebox_override(&"pressed", selected)
		button.add_theme_stylebox_override(&"hover_pressed", selected)
		scale_row.add_child(button)
		scale_buttons.append(button)
	column.add_child(scale_row)
	column.add_child(HSeparator.new())
	_readout = Label.new()
	_readout.theme_type_variation = &"SmallLabel"
	_readout.text_direction = Control.TEXT_DIRECTION_RTL
	_readout.add_theme_color_override(&"font_color", Constants.UI_COLOR_TEXT)
	column.add_child(_readout)
	var back: Button = Button.new()
	back.text = tr(&"MENU_BACK_TO_MENU")
	back.pressed.connect(func() -> void: back_requested.emit())
	column.add_child(back)


func _siren_bar() -> Control:
	var bar: HBoxContainer = HBoxContainer.new()
	bar.add_theme_constant_override(&"separation", 0)
	for colour: Color in [SIREN_RED, SIREN_BLUE]:
		var half: ColorRect = ColorRect.new()
		half.color = colour
		half.custom_minimum_size = Vector2(0.0, ACCENT_BAR_HEIGHT_PX)
		half.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.add_child(half)
	return bar


func _build_corner() -> void:
	_corner_fps = Label.new()
	_corner_fps.theme_type_variation = &"SmallLabel"
	_corner_fps.text_direction = Control.TEXT_DIRECTION_RTL
	_corner_fps.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_corner_fps.offset_left = PANEL_MARGIN_PX
	_corner_fps.offset_top = PANEL_MARGIN_PX
	_corner_fps.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_corner_fps.add_theme_constant_override(&"outline_size", 4)
	add_child(_corner_fps)


func _build_bottom() -> void:
	var bottom: PanelContainer = PanelContainer.new()
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = Color(0.02, 0.03, 0.06, 0.7)
	box.set_content_margin_all(ROW_SEPARATION_PX * 2)
	box.set_corner_radius_all(Constants.UI_CORNER_RADIUS)
	bottom.add_theme_stylebox_override(&"panel", box)
	bottom.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bottom.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.offset_bottom = -PANEL_MARGIN_PX
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bottom)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", int(PANEL_MARGIN_PX * 2.0))
	bottom.add_child(row)
	_speed_label = Label.new()
	_speed_label.add_theme_font_override(&"font", UIManager.get_font(&"ui_black"))
	_speed_label.add_theme_font_size_override(&"font_size", Constants.UI_FONT_SIZE_LARGE)
	row.add_child(_speed_label)
	_hint = Label.new()
	_hint.theme_type_variation = &"SmallLabel"
	_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hint.text_direction = Control.TEXT_DIRECTION_RTL
	_hint.text = _build_hint_text()
	row.add_child(_hint)
	GameState.input_device_changed.connect(func(_device: String) -> void: _hint.text = _build_hint_text())


func _build_hint_text() -> String:
	var parts: PackedStringArray = []
	var panel_key: String = GameState.get_action_prompt(&"tablet")
	if GameState.last_input_device == Constants.INPUT_DEVICE_KEYBOARD:
		panel_key = tr(&"TOOLS_KEY_TAB_F1")
	parts.append(tr(&"PROMPT_FORMAT").format({"key": panel_key, "action": tr(&"TOGGLES_TITLE")}))
	for action: StringName in [&"throttle", &"brake", &"siren_toggle", &"pause"]:
		var key: String = GameState.get_action_prompt(action)
		if key.is_empty():
			continue
		var action_key: String = "ACTION_" + String(action).to_upper()
		if action == &"pause":
			action_key = "MENU_BACK_TO_MENU"
		parts.append(tr(&"PROMPT_FORMAT").format({"key": key, "action": tr(action_key)}))
	return "   ".join(parts)


func _update_readout() -> void:
	var fps: float = Engine.get_frames_per_second()
	var draw_calls: int = roundi(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var primitives: int = roundi(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var ram_mb: float = float(OS.get_static_memory_usage()) / BYTES_PER_MB
	var vram_mb: float = Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / BYTES_PER_MB
	var lines: PackedStringArray = [
		tr(&"HUD_FPS").format({"fps": roundi(fps)}),
		tr(&"TOOLS_HUD_DRAW_CALLS").format({"count": draw_calls}),
		tr(&"TOOLS_HUD_PRIMITIVES").format({"count": primitives}),
		tr(&"TOOLS_HUD_RAM").format({"mb": roundi(ram_mb)}),
		tr(&"TOOLS_HUD_VRAM").format({"mb": roundi(vram_mb)}),
		tr(&"HUD_TIME").format({"time": TimeWeather.get_time_string()}),
	]
	_readout.text = "\n".join(lines)
	_corner_fps.text = tr(&"TOOLS_HUD_CORNER").format({"fps": roundi(fps), "calls": draw_calls})
	var speed: float = 0.0
	if speed_source != null and is_instance_valid(speed_source) and speed_source.has_method(&"get_speed_kmh"):
		speed = type_convert(speed_source.call(&"get_speed_kmh"), TYPE_FLOAT)
	_speed_label.text = tr(&"HUD_SPEED_KMH").format({"speed": roundi(speed)})


func _on_toggle_toggled(enabled: bool, toggle_id: StringName) -> void:
	toggle_changed.emit(toggle_id, enabled)


func _on_scale_pressed(index: int) -> void:
	scale_selected.emit(SCALE_STEPS[index])
