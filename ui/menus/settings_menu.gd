class_name SettingsMenu
extends Control
## Settings screen (partF §4 / §12): tabs graphics, audio, subtitles & accessibility, controls, game, radio voice. Every change is
## applied at once where possible and saved to user://settings.cfg through GameSettings. The graphics level
## (regular / high) goes through GraphicsLevel.apply_choice() and shows the restart / fell-back notes.
## Right-to-left, keyboard + gamepad (LB / RB switch tabs, arrows on the focused tab row too, B / Esc back). Built in code.
## Opened alone (from the main menu: a scene of its own) or over the game from the pause menu (over_game).

## The player left the screen (Back / Esc / B).
signal closed

const SCREEN_NAME: StringName = &"settings"
const MAIN_MENU_SCENE_PATH: String = "res://ui/menus/main_menu.tscn"
const PANEL_SIZE: Vector2 = Vector2(1060.0, 600.0)
const CONTROL_WIDTH: float = 330.0
const KEY_BUTTON_WIDTH: float = 190.0
const TAB_KEYS: Array[String] = ["MENUS_TAB_GRAPHICS", "MENUS_TAB_AUDIO", "MENUS_TAB_SUBTITLES",
		"MENUS_TAB_CONTROLS", "MENUS_TAB_GAME", "MENUS_TAB_VOICE"]
const QUALITY_KEYS: Array[String] = ["MENUS_QUALITY_AUTO", "MENUS_QUALITY_LOW", "MENUS_QUALITY_MEDIUM", "MENUS_QUALITY_HIGH"]
const VOLUME_LABEL_KEYS: Dictionary = {
	"master": "MENUS_VOLUME_MASTER", "music": "MENUS_VOLUME_MUSIC", "sfx": "MENUS_VOLUME_SFX",
	"radio": "MENUS_VOLUME_RADIO", "voice": "MENUS_VOLUME_VOICE", "ambience": "MENUS_VOLUME_AMBIENCE",
}
const SPEED_KEYS: Array[String] = ["MENUS_SPEECH_SLOW", "MENUS_SPEECH_NORMAL", "MENUS_SPEECH_FAST"]
const SUBTITLE_SIZE_KEYS: Array[String] = ["MENUS_SUB_SIZE_SMALL", "MENUS_SUB_SIZE_MEDIUM", "MENUS_SUB_SIZE_LARGE", "MENUS_SUB_SIZE_HUGE"]
const SUBTITLE_BG_KEYS: Array[String] = ["MENUS_SUB_BG_OFF", "MENUS_SUB_BG_HALF", "MENUS_SUB_BG_FULL"]
const SHAKE_KEYS: Array[String] = ["MENUS_SHAKE_FULL", "MENUS_SHAKE_WEAK", "MENUS_SHAKE_OFF"]
const DIFFICULTY_KEYS: Array[String] = ["MENUS_DIFFICULTY_EASY", "MENUS_DIFFICULTY_NORMAL", "MENUS_DIFFICULTY_HARD"]
const DIFFICULTY_HINT_KEYS: Array[String] = ["MENUS_DIFFICULTY_EASY_HINT", "MENUS_DIFFICULTY_NORMAL_HINT", "MENUS_DIFFICULTY_HARD_HINT"]
const LEVEL_HINT_KEYS: Array[String] = ["GRAPHICS_LEVEL_REGULAR_HINT", "GRAPHICS_LEVEL_HIGH_HINT"]
const VOICE_STATUS_KEYS: Dictionary = {
	&"ready": "MENUS_VOICE_STATUS_READY", &"preparing": "MENUS_VOICE_STATUS_PREPARING",
	&"no_hebrew_voice": "MENUS_VOICE_STATUS_NO_HEBREW", &"failed": "MENUS_VOICE_STATUS_FAILED",
	&"not_windows": "MENUS_VOICE_STATUS_NOT_WINDOWS", &"no_bank": "MENUS_VOICE_STATUS_NO_BANK",
	&"disabled": "AUDIO_VOICE_STATUS_DISABLED",
}
const MUSIC_MODE_KEYS: Array[String] = ["AUDIO_MUSIC_MODE_ALL", "AUDIO_MUSIC_MODE_ACTION", "AUDIO_MUSIC_MODE_OFF"]
## Actions shown in the key list (partF §5): on foot, then in the car.
const KEY_LIST_ACTIONS: Array[StringName] = [
	&"move_forward", &"move_back", &"move_left", &"move_right", &"sprint", &"jump", &"crouch", &"cover",
	&"aim", &"fire", &"reload", &"interact", &"takedown_cuff", &"shout", &"radio_wheel", &"mark", &"radio_yes",
	&"radio_no", &"radio_log", &"tablet", &"map", &"evidence_camera", &"forensic", &"binoculars", &"flashlight",
	&"shoulder_swap", &"show_hud", &"free_text", &"pause", &"photo_mode",
	&"throttle", &"brake", &"steer_left", &"steer_right", &"handbrake", &"siren_toggle", &"siren_tone", &"horn",
	&"plate_check", &"vehicle_camera", &"look_back", &"exit_vehicle",
]
const PAD_BUTTON_LABELS: Dictionary = {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_BACK: "View",
	JOY_BUTTON_START: "Menu", JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_DPAD_UP: "INPUT_PAD_DPAD_UP", JOY_BUTTON_DPAD_DOWN: "INPUT_PAD_DPAD_DOWN",
	JOY_BUTTON_DPAD_LEFT: "INPUT_PAD_DPAD_LEFT", JOY_BUTTON_DPAD_RIGHT: "INPUT_PAD_DPAD_RIGHT",
}
const MOUSE_LABEL_KEYS: Dictionary = {
	MOUSE_BUTTON_LEFT: "INPUT_MOUSE_LEFT", MOUSE_BUTTON_RIGHT: "INPUT_MOUSE_RIGHT",
	MOUSE_BUTTON_MIDDLE: "INPUT_MOUSE_MIDDLE", MOUSE_BUTTON_WHEEL_UP: "INPUT_MOUSE_WHEEL_UP",
	MOUSE_BUTTON_WHEEL_DOWN: "INPUT_MOUSE_WHEEL_DOWN",
}
const KEY_LABEL_KEYS: Dictionary = {
	KEY_SPACE: "INPUT_KEY_SPACE", KEY_LEFT: "INPUT_KEY_LEFT", KEY_RIGHT: "INPUT_KEY_RIGHT",
	KEY_UP: "INPUT_KEY_UP", KEY_DOWN: "INPUT_KEY_DOWN",
}

## Shown over the running game (dim overlay instead of the navy background).
@export var over_game: bool = false
## Paths used by the graphics-level choice (tests point them to temporary files).
var graphics_settings_path: String = GraphicsLevel.SETTINGS_PATH
var graphics_override_path: String = GraphicsLevel.OVERRIDE_PATH
## Settings instance this screen edits (the shared one unless a test sets another before adding the node).
var settings: GameSettings = null

var tabs: TabContainer
var back_button: Button
var defaults_button: Button
var level_option: OptionButton
var level_hint: Label
var level_note: Label
var quality_option: OptionButton
var scale_option: OptionButton
var voice_status_label: Label
var install_panel: PanelContainer
var voice_progress_label: Label
var subtitle_preview: Label
var subtitle_preview_box: PanelContainer
var key_note: Label
var easy_pause_check: CheckButton
var difficulty_hint: Label
var _key_buttons: Dictionary = {}
var _waiting_action: StringName = &""
var _first_controls: Array[Control] = []
var _stick_state: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if settings == null:
		settings = GameSettings.get_current()
	_build()
	_focus_first.call_deferred()
	UIManager.push_screen(SCREEN_NAME)


func _exit_tree() -> void:
	if UIManager.get_top_screen() == SCREEN_NAME:
		UIManager.pop_screen()


func _focus_first() -> void:
	if is_inside_tree() and tabs != null:
		var bar: TabBar = tabs.get_tab_bar()
		bar.grab_focus()


## Number of tabs (6).
func get_tab_count() -> int:
	return tabs.get_tab_count()


## Shows tab [param index] (0 = graphics).
func show_tab(index: int) -> void:
	tabs.current_tab = clampi(index, 0, tabs.get_tab_count() - 1)


## Picks a graphics level (GraphicsLevel.Level): saves it, writes the override and updates the notes.
## Returns what GraphicsLevel.apply_choice() returned.
func choose_graphics_level(level: int) -> Dictionary:
	var result: Dictionary = GraphicsLevel.apply_choice(level, graphics_settings_path, graphics_override_path)
	_update_level_texts(level, result)
	return result


## Leaves the screen: emits closed; when nobody listens and it runs as its own scene, goes to the main menu.
func close() -> void:
	if not _waiting_action.is_empty():
		_stop_waiting()
	closed.emit()
	if closed.get_connections().is_empty() and get_tree().current_scene == self:
		get_tree().change_scene_to_file(MAIN_MENU_SCENE_PATH)


func _unhandled_input(event: InputEvent) -> void:
	if not _waiting_action.is_empty():
		return
	if install_panel != null and install_panel.visible and event.is_action_pressed(&"ui_cancel"):
		install_panel.visible = false
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
		return
	var pad: InputEventJoypadButton = event as InputEventJoypadButton
	if pad != null and pad.pressed and (pad.button_index == JOY_BUTTON_LEFT_SHOULDER or pad.button_index == JOY_BUTTON_RIGHT_SHOULDER):
		# Right-to-left: RB moves to the tab on the left (the next one), LB back.
		var step: int = 1 if pad.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1
		show_tab(wrapi(tabs.current_tab + step, 0, tabs.get_tab_count()))
		get_viewport().set_input_as_handled()
		return
	if MenuFocus.handle_stick(event, get_viewport(), _stick_state):
		get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if _waiting_action.is_empty():
		return
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	get_viewport().set_input_as_handled()
	if key.physical_keycode == KEY_ESCAPE:
		_stop_waiting()
		return
	var action: StringName = _waiting_action
	var clash: StringName = _find_key_clash(action, key.physical_keycode)
	settings.bind_key(action, key.physical_keycode)
	_stop_waiting()
	if not clash.is_empty():
		key_note.text = tr(&"MENUS_KEY_CLASH").format({"action": tr(_action_label_key(clash))})
		key_note.add_theme_color_override(&"font_color", SettingsKit.WARN)
	else:
		key_note.text = tr(&"MENUS_KEY_SAVED")
		key_note.add_theme_color_override(&"font_color", SettingsKit.DIM)


# --- building -------------------------------------------------------------------------------------------

func _build() -> void:
	SettingsKit.add_background(self, over_game)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel: PanelContainer = SettingsKit.add_panel(center)
	panel.custom_minimum_size = PANEL_SIZE
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	panel.add_child(column)
	SettingsKit.add_header(column, "MENUS_SETTINGS_TITLE")
	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.add_theme_font_override(&"font", UIManager.get_font(&"ui_bold"))
	tabs.add_theme_font_size_override(&"font_size", 22)
	tabs.add_theme_stylebox_override(&"panel", SettingsKit.tab_panel_style())
	column.add_child(tabs)
	_build_graphics_tab(_new_tab(0))
	_build_audio_tab(_new_tab(1))
	_build_subtitles_tab(_new_tab(2))
	_build_controls_tab(_new_tab(3))
	_build_game_tab(_new_tab(4))
	_build_voice_tab(_new_tab(5))
	for i: int in TAB_KEYS.size():
		tabs.set_tab_title(i, tr(TAB_KEYS[i]))
	tabs.tab_changed.connect(_on_tab_changed)
	var bottom: HBoxContainer = HBoxContainer.new()
	bottom.add_theme_constant_override(&"separation", 16)
	column.add_child(bottom)
	back_button = SettingsKit.add_button(bottom, "COMMON_BACK", 200.0)
	back_button.pressed.connect(close)
	defaults_button = SettingsKit.add_button(bottom, "MENUS_DEFAULTS", 0.0, 20)
	defaults_button.pressed.connect(_on_defaults)
	var hint: Label = SettingsKit.add_note(bottom, "MENUS_SETTINGS_HINT")
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var bar: TabBar = tabs.get_tab_bar()
	bar.focus_neighbor_bottom = bar.get_path_to(_first_controls[0]) if not _first_controls.is_empty() else NodePath()


func _new_tab(index: int) -> VBoxContainer:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "Tab%d" % index
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	tabs.add_child(scroll)
	var margin: MarginContainer = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side: String in ["margin_left", "margin_right", "margin_top"]:
		margin.add_theme_constant_override(side, 14)
	scroll.add_child(margin)
	var rows: VBoxContainer = VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override(&"separation", 10)
	margin.add_child(rows)
	return rows


func _row(parent: VBoxContainer, label_key: String) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 18)
	parent.add_child(row)
	var label: Label = SettingsKit.add_label(row, label_key)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return row


func _remember_first(parent: VBoxContainer, control: Control) -> void:
	var index: int = parent.get_parent().get_parent().get_index()
	while _first_controls.size() <= index:
		_first_controls.append(null)
	if _first_controls[index] == null:
		_first_controls[index] = control


func _add_option(parent: VBoxContainer, label_key: String, item_keys: Array[String], selected: int,
		on_selected: Callable) -> OptionButton:
	var row: HBoxContainer = _row(parent, label_key)
	var option: OptionButton = OptionButton.new()
	option.custom_minimum_size = Vector2(CONTROL_WIDTH, 0.0)
	option.add_theme_font_size_override(&"font_size", SettingsKit.TEXT_SIZE)
	SettingsKit.style_option_button(option)
	for key: String in item_keys:
		option.add_item(tr(key))
	option.select(clampi(selected, 0, item_keys.size() - 1))
	option.item_selected.connect(on_selected)
	row.add_child(option)
	_remember_first(parent, option)
	return option


func _add_check(parent: VBoxContainer, label_key: String, pressed: bool, on_toggled: Callable) -> CheckButton:
	var row: HBoxContainer = _row(parent, label_key)
	var check: CheckButton = CheckButton.new()
	check.button_pressed = pressed
	check.custom_minimum_size = Vector2(CONTROL_WIDTH, 0.0)
	check.text = tr(&"COMMON_ON") if pressed else tr(&"COMMON_OFF")
	check.toggled.connect(func(on: bool) -> void:
		check.text = tr(&"COMMON_ON") if on else tr(&"COMMON_OFF")
		on_toggled.call(on))
	row.add_child(check)
	_remember_first(parent, check)
	return check


func _add_slider(parent: VBoxContainer, label_key: String, min_value: float, max_value: float, step: float,
		value: float, percent: bool, on_changed: Callable) -> HSlider:
	var row: HBoxContainer = _row(parent, label_key)
	var value_label: Label = SettingsKit.add_label(row, "", SettingsKit.TEXT_SIZE, &"ui_bold", SettingsKit.GOLD)
	value_label.custom_minimum_size = Vector2(64.0, 0.0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var slider: HSlider = HSlider.new()
	slider.custom_minimum_size = Vector2(CONTROL_WIDTH - 82.0, 28.0)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.value = value
	slider.focus_mode = Control.FOCUS_ALL
	SettingsKit.style_slider(slider)
	# The slider keeps its physical direction (left = less), like every volume control.
	slider.layout_direction = Control.LAYOUT_DIRECTION_LTR
	row.add_child(slider)
	row.move_child(value_label, row.get_child_count() - 1)
	var show_value: Callable = func(v: float) -> void:
		value_label.text = ("%d%%" % roundi(v)) if percent else str(roundi(v))
	show_value.call(value)
	slider.value_changed.connect(func(v: float) -> void:
		show_value.call(v)
		on_changed.call(v))
	_remember_first(parent, slider)
	return slider


func _build_graphics_tab(rows: VBoxContainer) -> void:
	var requested: int = GraphicsLevel.load_requested_level(graphics_settings_path)
	level_option = _add_option(rows, "GRAPHICS_LEVEL_TITLE", GraphicsLevel.LEVEL_NAME_KEYS, requested,
			func(index: int) -> void: choose_graphics_level(index))
	level_hint = SettingsKit.add_note(rows, "")
	level_note = SettingsKit.add_note(rows, "", SettingsKit.GOLD)
	_update_level_texts(requested, {})
	var quality: int = settings.get_int(GameSettings.SECTION_GRAPHICS, "quality")
	quality_option = _add_option(rows, "MENUS_QUALITY", QUALITY_KEYS, quality + 1, _on_quality_selected)
	var scale_keys: Array[String] = ["MENUS_SCALE_60", "MENUS_SCALE_80", "MENUS_SCALE_100"]
	scale_option = _add_option(rows, "MENUS_RENDER_SCALE", scale_keys, _scale_index(), _on_scale_selected)
	_add_check(rows, "MENUS_SHADOWS", settings.get_bool(GameSettings.SECTION_GRAPHICS, "shadows"),
			func(on: bool) -> void: _set_graphics("shadows", on))
	var fps_index: int = GameSettings.FPS_CAP_CHOICES.find(settings.get_int(GameSettings.SECTION_GRAPHICS, "fps_cap"))
	_add_option(rows, "MENUS_FPS_CAP", ["MENUS_FPS_30", "MENUS_FPS_60"] as Array[String], maxi(fps_index, 0),
			func(index: int) -> void: _set_graphics("fps_cap", GameSettings.FPS_CAP_CHOICES[index]))
	_add_check(rows, "MENUS_VSYNC", settings.get_bool(GameSettings.SECTION_GRAPHICS, "vsync"),
			func(on: bool) -> void: _set_graphics("vsync", on))
	_add_check(rows, "MENUS_FULLSCREEN", settings.get_bool(GameSettings.SECTION_GRAPHICS, "fullscreen"),
			func(on: bool) -> void: _set_graphics("fullscreen", on))
	SettingsKit.add_note(rows, "MENUS_GRAPHICS_NOTE")


func _build_audio_tab(rows: VBoxContainer) -> void:
	for key: String in GameSettings.VOLUME_KEYS:
		var volume_key: String = key
		_add_slider(rows, str(VOLUME_LABEL_KEYS[key]), 0.0, 100.0, 5.0,
				settings.get_float(GameSettings.SECTION_AUDIO, key) * 100.0, true,
				func(v: float) -> void:
					settings.set_and_apply(get_tree(), GameSettings.SECTION_AUDIO, volume_key, v / 100.0))
	_add_option(rows, "MENUS_SPEECH_SPEED", SPEED_KEYS, settings.get_int(GameSettings.SECTION_AUDIO, "speech_speed"),
			func(index: int) -> void: settings.set_value(GameSettings.SECTION_AUDIO, "speech_speed", index))
	SettingsKit.add_note(rows, "MENUS_SPEECH_SPEED_NOTE")
	_add_option(rows, "AUDIO_MUSIC_MODE", MUSIC_MODE_KEYS, settings.get_int(GameSettings.SECTION_AUDIO, "music_mode"),
			func(index: int) -> void: settings.set_value(GameSettings.SECTION_AUDIO, "music_mode", index))


func _build_subtitles_tab(rows: VBoxContainer) -> void:
	_add_option(rows, "MENUS_SUB_SIZE", SUBTITLE_SIZE_KEYS, settings.get_int(GameSettings.SECTION_SUBTITLES, "size"),
			func(index: int) -> void: _set_subtitles("size", index))
	_add_option(rows, "MENUS_SUB_BG", SUBTITLE_BG_KEYS, settings.get_int(GameSettings.SECTION_SUBTITLES, "background"),
			func(index: int) -> void: _set_subtitles("background", index))
	subtitle_preview_box = PanelContainer.new()
	subtitle_preview_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rows.add_child(subtitle_preview_box)
	subtitle_preview = SettingsKit.add_label(subtitle_preview_box, "MENUS_SUB_PREVIEW", SettingsKit.TEXT_SIZE, &"ui_bold")
	subtitle_preview.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_update_subtitle_preview()
	_add_check(rows, "MENUS_REDUCED_FLASHING", settings.get_bool(GameSettings.SECTION_SUBTITLES, "reduced_flashing"),
			func(on: bool) -> void: _set_subtitles("reduced_flashing", on))
	SettingsKit.add_note(rows, "MENUS_REDUCED_FLASHING_NOTE")
	_add_option(rows, "MENUS_CAMERA_SHAKE", SHAKE_KEYS, settings.get_int(GameSettings.SECTION_SUBTITLES, "camera_shake"),
			func(index: int) -> void: _set_subtitles("camera_shake", index))


func _build_controls_tab(rows: VBoxContainer) -> void:
	_add_slider(rows, "MENUS_MOUSE_SENSITIVITY", float(GameSettings.MOUSE_SENSITIVITY_MIN),
			float(GameSettings.MOUSE_SENSITIVITY_MAX), 1.0,
			float(settings.get_int(GameSettings.SECTION_CONTROLS, "mouse_sensitivity")), false,
			func(v: float) -> void: settings.set_value(GameSettings.SECTION_CONTROLS, "mouse_sensitivity", roundi(v)))
	_add_check(rows, "MENUS_INVERT_Y", settings.get_bool(GameSettings.SECTION_CONTROLS, "invert_y"),
			func(on: bool) -> void: settings.set_value(GameSettings.SECTION_CONTROLS, "invert_y", on))
	var header: Label = SettingsKit.add_label(rows, "MENUS_KEYS_HEADER", 26, &"title", SettingsKit.SILVER)
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key_note = SettingsKit.add_note(rows, "MENUS_KEYS_NOTE")
	var columns: HBoxContainer = HBoxContainer.new()
	columns.add_theme_constant_override(&"separation", 18)
	rows.add_child(columns)
	var spacer: Label = SettingsKit.add_label(columns, "MENUS_KEYS_COL_ACTION", SettingsKit.SMALL_SIZE, &"ui_bold", SettingsKit.DIM)
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col_kb: Label = SettingsKit.add_label(columns, "MENUS_KEYS_COL_KEYBOARD", SettingsKit.SMALL_SIZE, &"ui_bold", SettingsKit.DIM)
	col_kb.custom_minimum_size = Vector2(KEY_BUTTON_WIDTH, 0.0)
	col_kb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var col_pad: Label = SettingsKit.add_label(columns, "MENUS_KEYS_COL_PAD", SettingsKit.SMALL_SIZE, &"ui_bold", SettingsKit.DIM)
	col_pad.custom_minimum_size = Vector2(150.0, 0.0)
	col_pad.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for action: StringName in KEY_LIST_ACTIONS:
		if not InputMap.has_action(action):
			continue
		var row: HBoxContainer = _row(rows, _action_label_key(action))
		var key_button: Button = Button.new()
		key_button.custom_minimum_size = Vector2(KEY_BUTTON_WIDTH, 0.0)
		key_button.add_theme_font_size_override(&"font_size", 20)
		key_button.text = get_keyboard_label(action)
		key_button.disabled = not _has_key_event(action)
		var bound_action: StringName = action
		key_button.pressed.connect(func() -> void: _start_waiting(bound_action))
		row.add_child(key_button)
		_key_buttons[action] = key_button
		var pad_label: Label = SettingsKit.add_label(row, "", 20, &"ui_bold", SettingsKit.SILVER)
		pad_label.custom_minimum_size = Vector2(150.0, 0.0)
		pad_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pad_label.text = get_pad_label(action)
	var reset_keys: Button = SettingsKit.add_button(rows, "MENUS_KEYS_RESET", 0.0, 20)
	reset_keys.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	reset_keys.pressed.connect(_on_reset_keys)


func _build_game_tab(rows: VBoxContainer) -> void:
	var difficulty: int = settings.get_int(GameSettings.SECTION_GAME, "difficulty")
	_add_option(rows, "MENUS_DIFFICULTY", DIFFICULTY_KEYS, difficulty, _on_difficulty_selected)
	difficulty_hint = SettingsKit.add_note(rows, DIFFICULTY_HINT_KEYS[difficulty])
	easy_pause_check = _add_check(rows, "MENUS_EASY_FULL_PAUSE", settings.get_bool(GameSettings.SECTION_GAME, "easy_full_pause"),
			func(on: bool) -> void: settings.set_value(GameSettings.SECTION_GAME, "easy_full_pause", on))
	easy_pause_check.disabled = difficulty != GameSettings.Difficulty.EASY
	SettingsKit.add_note(rows, "MENUS_EASY_FULL_PAUSE_NOTE")
	SettingsKit.add_note(rows, "MENUS_DIFFICULTY_NOTE", SettingsKit.GOLD)


func _build_voice_tab(rows: VBoxContainer) -> void:
	var status_row: HBoxContainer = _row(rows, "MENUS_VOICE_STATUS")
	voice_status_label = SettingsKit.add_label(status_row, "", SettingsKit.TEXT_SIZE, &"ui_bold", SettingsKit.GOLD)
	voice_status_label.custom_minimum_size = Vector2(CONTROL_WIDTH, 0.0)
	_update_voice_status(AudioDirector.voice_status)
	if not AudioDirector.voice_status_changed.is_connected(_update_voice_status):
		AudioDirector.voice_status_changed.connect(_update_voice_status)
	_add_check(rows, "AUDIO_VOICES_ON", settings.get_bool(GameSettings.SECTION_AUDIO, "voices"),
			func(on: bool) -> void: settings.set_value(GameSettings.SECTION_AUDIO, "voices", on))
	var progress_row: HBoxContainer = _row(rows, "AUDIO_VOICE_PROGRESS_LABEL")
	voice_progress_label = SettingsKit.add_label(progress_row, "", SettingsKit.TEXT_SIZE)
	voice_progress_label.custom_minimum_size = Vector2(CONTROL_WIDTH, 0.0)
	if not AudioDirector.voice_progress.is_connected(_update_voice_progress):
		AudioDirector.voice_progress.connect(_update_voice_progress)
	var progress: Vector2i = AudioDirector.get_voice_progress()
	_update_voice_progress(progress.x, progress.y)
	var remake: Button = SettingsKit.add_button(rows, "AUDIO_VOICE_REMAKE", 0.0, 22)
	remake.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	remake.pressed.connect(func() -> void: AudioDirector.regenerate_voices())
	SettingsKit.add_note(rows, "MENUS_VOICE_NOTE")
	var how: Button = SettingsKit.add_button(rows, "MENUS_VOICE_HOW_TO", 0.0, 22)
	how.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	how.pressed.connect(_toggle_install_help)
	_remember_first(rows, how)
	install_panel = SettingsKit.add_panel(rows, SettingsKit.ROW_COLOR)
	install_panel.visible = false
	var text_box: VBoxContainer = VBoxContainer.new()
	text_box.add_theme_constant_override(&"separation", 6)
	install_panel.add_child(text_box)
	SettingsKit.add_label(text_box, "MENUS_VOICE_HOW_TITLE", 24, &"ui_bold", SettingsKit.GOLD)
	for key: String in ["MENUS_VOICE_HOW_1", "MENUS_VOICE_HOW_2", "MENUS_VOICE_HOW_3", "MENUS_VOICE_HOW_4", "MENUS_VOICE_HOW_5",
			"AUDIO_VOICE_HOW_6", "AUDIO_VOICE_HOW_7"]:
		var line: Label = SettingsKit.add_label(text_box, key, 20)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


# --- handlers -------------------------------------------------------------------------------------------

func _on_tab_changed(index: int) -> void:
	if index < _first_controls.size() and _first_controls[index] != null:
		var bar: TabBar = tabs.get_tab_bar()
		bar.focus_neighbor_bottom = bar.get_path_to(_first_controls[index])


func _set_graphics(key: String, value: Variant) -> void:
	settings.set_and_apply(get_tree(), GameSettings.SECTION_GRAPHICS, key, value)


func _set_subtitles(key: String, value: Variant) -> void:
	settings.set_value(GameSettings.SECTION_SUBTITLES, key, value)
	_update_subtitle_preview()


func _on_quality_selected(index: int) -> void:
	var quality: int = index - 1
	settings.set_value(GameSettings.SECTION_GRAPHICS, "quality", quality, false)
	# A preset brings its own 3D scale and fps cap; the player may change them again afterwards.
	var level: int = settings.resolve_quality_level()
	settings.set_value(GameSettings.SECTION_GRAPHICS, "render_scale", Constants.QUALITY_SCALE_3D[level], false)
	settings.set_value(GameSettings.SECTION_GRAPHICS, "fps_cap", Constants.QUALITY_FPS_CAP[level], false)
	settings.save_file()
	settings.apply_graphics(get_tree())
	scale_option.select(_scale_index())


func _on_scale_selected(index: int) -> void:
	_set_graphics("render_scale", GameSettings.RENDER_SCALE_CHOICES[index])


func _scale_index() -> int:
	var current: float = settings.get_float(GameSettings.SECTION_GRAPHICS, "render_scale")
	var best: int = 0
	for i: int in GameSettings.RENDER_SCALE_CHOICES.size():
		if absf(GameSettings.RENDER_SCALE_CHOICES[i] - current) < absf(GameSettings.RENDER_SCALE_CHOICES[best] - current):
			best = i
	return best


func _on_difficulty_selected(index: int) -> void:
	settings.set_and_apply(get_tree(), GameSettings.SECTION_GAME, "difficulty", index)
	difficulty_hint.text = tr(DIFFICULTY_HINT_KEYS[index])
	easy_pause_check.disabled = index != GameSettings.Difficulty.EASY


func _on_defaults() -> void:
	var bindings: Variant = settings.get_value(GameSettings.SECTION_CONTROLS, "bindings")
	settings.reset_to_defaults()
	settings.set_value(GameSettings.SECTION_CONTROLS, "bindings", bindings, true)
	settings.apply_all(get_tree())
	_rebuild()


func _on_reset_keys() -> void:
	settings.clear_bindings()
	var game_state: Node = get_node_or_null(^"/root/GameState")
	for action: StringName in KEY_LIST_ACTIONS:
		if InputMap.has_action(action):
			InputMap.erase_action(action)
	if game_state != null:
		game_state.call(&"build_input_map")
	_refresh_key_buttons()
	key_note.text = tr(&"MENUS_KEYS_RESET_DONE")


func _rebuild() -> void:
	var current: int = tabs.current_tab
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_key_buttons.clear()
	_first_controls.clear()
	_build()
	show_tab(current)
	_focus_first.call_deferred()


func _update_level_texts(level: int, result: Dictionary) -> void:
	level_hint.text = tr(LEVEL_HINT_KEYS[GraphicsLevel.sanitize(level)])
	var notes: PackedStringArray = []
	if type_convert(result.get("restart_needed", false), TYPE_BOOL):
		notes.append(tr(&"GRAPHICS_LEVEL_RESTART_NOTE"))
	elif result.is_empty() and GraphicsLevel.needs_restart(level, GraphicsLevel.get_running_method()):
		notes.append(tr(&"GRAPHICS_LEVEL_RESTART_NOTE"))
	var fell_back: bool = type_convert(GameSettings.boot_graphics_state.get("fallen_back", false), TYPE_BOOL)
	if fell_back and GraphicsLevel.sanitize(level) == GraphicsLevel.Level.HIGH:
		notes.append(tr(&"GRAPHICS_LEVEL_FELL_BACK"))
	level_note.text = "\n".join(notes)
	level_note.visible = not notes.is_empty()


func _update_subtitle_preview() -> void:
	if subtitle_preview == null:
		return
	subtitle_preview.add_theme_font_size_override(&"font_size", settings.get_subtitle_font_size())
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.0, 0.0, 0.0, settings.get_subtitle_background_alpha())
	style.set_corner_radius_all(6)
	style.set_content_margin_all(10)
	subtitle_preview_box.add_theme_stylebox_override(&"panel", style)


func _update_voice_status(status: StringName) -> void:
	if voice_status_label == null:
		return
	voice_status_label.text = tr(StringName(str(VOICE_STATUS_KEYS.get(status, "MENUS_VOICE_STATUS_UNKNOWN"))))


func _update_voice_progress(done: int, total: int) -> void:
	if voice_progress_label == null:
		return
	voice_progress_label.text = tr(&"AUDIO_VOICE_PROGRESS").format({"done": done, "total": total}) if total > 0 else tr(&"AUDIO_VOICE_PROGRESS_NONE")


func _toggle_install_help() -> void:
	install_panel.visible = not install_panel.visible


# --- key list -------------------------------------------------------------------------------------------

## strings.csv key of an action's name in the key list.
static func _action_label_key(action: StringName) -> String:
	return "MENUS_KEY_" + String(action).to_upper()


static func _has_key_event(action: StringName) -> bool:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			return true
	return false


## Keyboard / mouse label of an action ("W", the Space word, the left-button word); "–" when nothing is bound.
func get_keyboard_label(action: StringName) -> String:
	var parts: PackedStringArray = []
	for event: InputEvent in InputMap.action_get_events(action):
		var key: InputEventKey = event as InputEventKey
		if key != null:
			var code: Key = key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
			parts.append(tr(StringName(str(KEY_LABEL_KEYS[code]))) if KEY_LABEL_KEYS.has(code) else OS.get_keycode_string(code))
			continue
		var mouse: InputEventMouseButton = event as InputEventMouseButton
		if mouse != null and MOUSE_LABEL_KEYS.has(mouse.button_index):
			parts.append(tr(StringName(str(MOUSE_LABEL_KEYS[mouse.button_index]))))
	return " / ".join(parts) if not parts.is_empty() else "–"


## Xbox pad label of an action ("A", "LB", the left-stick word); "–" when nothing is bound.
func get_pad_label(action: StringName) -> String:
	for event: InputEvent in InputMap.action_get_events(action):
		var button: InputEventJoypadButton = event as InputEventJoypadButton
		if button != null and PAD_BUTTON_LABELS.has(button.button_index):
			var text: String = PAD_BUTTON_LABELS[button.button_index]
			return tr(text) if text.begins_with("INPUT_") else text
		var motion: InputEventJoypadMotion = event as InputEventJoypadMotion
		if motion != null:
			match motion.axis:
				JOY_AXIS_TRIGGER_LEFT:
					return "LT"
				JOY_AXIS_TRIGGER_RIGHT:
					return "RT"
				JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y:
					return tr(&"INPUT_PAD_LEFT_STICK")
				_:
					return tr(&"INPUT_PAD_RIGHT_STICK")
	return "–"


func _find_key_clash(action: StringName, keycode: int) -> StringName:
	var own_index: int = KEY_LIST_ACTIONS.find(action)
	var own_vehicle: bool = own_index >= KEY_LIST_ACTIONS.find(&"throttle")
	for other: StringName in KEY_LIST_ACTIONS:
		if other == action or not InputMap.has_action(other):
			continue
		var other_vehicle: bool = KEY_LIST_ACTIONS.find(other) >= KEY_LIST_ACTIONS.find(&"throttle")
		if other_vehicle != own_vehicle:
			continue
		for event: InputEvent in InputMap.action_get_events(other):
			var key: InputEventKey = event as InputEventKey
			if key != null and int(key.physical_keycode) == keycode:
				return other
	return &""


func _start_waiting(action: StringName) -> void:
	_stop_waiting()
	_waiting_action = action
	var button: Button = _key_buttons.get(action)
	if button != null:
		button.text = tr(&"MENUS_PRESS_KEY")


func _stop_waiting() -> void:
	_waiting_action = &""
	_refresh_key_buttons()


func _refresh_key_buttons() -> void:
	for action: StringName in _key_buttons.keys():
		var button: Button = _key_buttons[action]
		button.text = get_keyboard_label(action)
