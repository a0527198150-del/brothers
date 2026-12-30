extends Node
## GameState (autoload): general game state – player, chapter, flags – plus three stage-0 services:
## 1. builds the Input Map at startup from core/input_bindings.gd (only actions that do not exist yet),
## 2. tracks the last used input device ("kb" / "pad") for on-screen prompts such as "[F]" vs "[B]",
## 3. holds the quality level and applies its viewport/engine part (3D scale, MSAA, fps cap, shadow atlas).
##    World nodes apply the rest (shadow distance, view distance, caps) on quality_level_changed.
## Holds data only, never world nodes.

signal chapter_changed(chapter: int)
signal flag_changed(flag: StringName, value: Variant)
## Emitted when the player switches between keyboard/mouse ("kb") and gamepad ("pad").
signal input_device_changed(device: String)
signal quality_level_changed(level: int)
signal render_scale_changed(render_scale_value: float)

## Pad button labels shown in prompts (Xbox layout). Latin labels, not translated.
const PAD_BUTTON_LABELS: Dictionary = {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_BACK: "View", JOY_BUTTON_START: "Menu",
}
## Pad buttons and axes whose labels are Hebrew text (keys in localization/strings.csv).
const PAD_BUTTON_LABEL_KEYS: Dictionary = {
	JOY_BUTTON_DPAD_UP: "INPUT_PAD_DPAD_UP", JOY_BUTTON_DPAD_DOWN: "INPUT_PAD_DPAD_DOWN",
	JOY_BUTTON_DPAD_LEFT: "INPUT_PAD_DPAD_LEFT", JOY_BUTTON_DPAD_RIGHT: "INPUT_PAD_DPAD_RIGHT",
	JOY_BUTTON_LEFT_STICK: "INPUT_PAD_LEFT_STICK_PRESS", JOY_BUTTON_RIGHT_STICK: "INPUT_PAD_RIGHT_STICK_PRESS",
}
const KEY_LABEL_KEYS: Dictionary = {
	KEY_SPACE: "INPUT_KEY_SPACE", KEY_LEFT: "INPUT_KEY_LEFT", KEY_RIGHT: "INPUT_KEY_RIGHT",
	KEY_UP: "INPUT_KEY_UP", KEY_DOWN: "INPUT_KEY_DOWN",
}
const MOUSE_LABEL_KEYS: Dictionary = {
	MOUSE_BUTTON_LEFT: "INPUT_MOUSE_LEFT", MOUSE_BUTTON_RIGHT: "INPUT_MOUSE_RIGHT",
	MOUSE_BUTTON_MIDDLE: "INPUT_MOUSE_MIDDLE", MOUSE_BUTTON_WHEEL_UP: "INPUT_MOUSE_WHEEL_UP",
	MOUSE_BUTTON_WHEEL_DOWN: "INPUT_MOUSE_WHEEL_DOWN",
}

var player_name: String = ""
var player_family_name: String = ""
var chapter: int = 0
var flags: Dictionary = {}
## "kb" or "pad" (Constants.INPUT_DEVICE_KEYBOARD / INPUT_DEVICE_PAD).
var last_input_device: String = Constants.INPUT_DEVICE_KEYBOARD
var quality_level: int = Constants.QUALITY_DEFAULT
var render_scale: float = Constants.QUALITY_SCALE_3D[Constants.QUALITY_DEFAULT]
## Actions this run added to the Input Map (the rest already existed).
var added_actions: Array[StringName] = []


## Difficulty: 0 easy, 1 normal, 2 hard (filled from settings).
var difficulty: int = 1


func _ready() -> void:
	TranslationServer.set_locale(Constants.GAME_LOCALE)
	build_input_map()
	apply_quality_level(quality_level)
	GameSettings.boot.call_deferred(get_tree())


func _input(event: InputEvent) -> void:
	var device: String = _device_of(event)
	if device.is_empty() or device == last_input_device:
		return
	last_input_device = device
	input_device_changed.emit(device)


## Adds every action of InputBindings.get_rows() that is not in the Input Map yet. Returns how many were added.
func build_input_map() -> int:
	var count: int = 0
	for row: Dictionary in InputBindings.get_rows():
		var action: StringName = row["action"]
		if InputMap.has_action(action):
			continue
		var deadzone: float = row["deadzone"]
		InputMap.add_action(action, deadzone)
		for keycode: int in row["keys"]:
			var key_event: InputEventKey = InputEventKey.new()
			key_event.device = Constants.INPUT_ALL_DEVICES
			key_event.physical_keycode = keycode as Key
			InputMap.action_add_event(action, key_event)
		for button: int in row["mouse"]:
			var mouse_event: InputEventMouseButton = InputEventMouseButton.new()
			mouse_event.device = Constants.INPUT_ALL_DEVICES
			mouse_event.button_index = button as MouseButton
			InputMap.action_add_event(action, mouse_event)
		for pad_button: int in row["pad_buttons"]:
			var pad_event: InputEventJoypadButton = InputEventJoypadButton.new()
			pad_event.device = Constants.INPUT_ALL_DEVICES
			pad_event.button_index = pad_button as JoyButton
			InputMap.action_add_event(action, pad_event)
		for axis_dir: Vector2 in row["pad_axes"]:
			var motion_event: InputEventJoypadMotion = InputEventJoypadMotion.new()
			motion_event.device = Constants.INPUT_ALL_DEVICES
			motion_event.axis = int(axis_dir.x) as JoyAxis
			motion_event.axis_value = axis_dir.y
			InputMap.action_add_event(action, motion_event)
		added_actions.append(action)
		count += 1
	_add_pad_to_menus()
	return count


## Godot's own menu actions know the d-pad and the stick but no confirm or back button: A = ui_accept, B = ui_cancel.
func _add_pad_to_menus() -> void:
	for action: StringName in InputBindings.MENU_PAD_BUTTONS:
		if not InputMap.has_action(action) or InputMap.action_get_events(action).any(func(event: InputEvent) -> bool: return event is InputEventJoypadButton):
			continue
		var pad_event: InputEventJoypadButton = InputEventJoypadButton.new()
		pad_event.device = Constants.INPUT_ALL_DEVICES
		pad_event.button_index = InputBindings.MENU_PAD_BUTTONS[action]
		InputMap.action_add_event(action, pad_event)


## Short label of the key/button that triggers [param action] on the last used device, e.g. "F" or "B".
## Hebrew labels (Space, arrows, mouse buttons, d-pad) come from strings.csv. Empty if nothing is bound.
func get_action_prompt(action: StringName) -> String:
	if not InputMap.has_action(action):
		return ""
	var want_pad: bool = last_input_device == Constants.INPUT_DEVICE_PAD
	for event: InputEvent in InputMap.action_get_events(action):
		if want_pad:
			if event is InputEventJoypadButton:
				return _pad_button_label((event as InputEventJoypadButton).button_index)
			if event is InputEventJoypadMotion:
				return _pad_axis_label(event as InputEventJoypadMotion)
		else:
			if event is InputEventKey:
				return _key_label((event as InputEventKey).physical_keycode)
			if event is InputEventMouseButton:
				var mouse_key: String = MOUSE_LABEL_KEYS.get((event as InputEventMouseButton).button_index,
						"INPUT_MOUSE_LEFT")
				return tr(mouse_key)
	return ""


## Sets the story chapter and emits chapter_changed.
func set_chapter(new_chapter: int) -> void:
	if new_chapter == chapter:
		return
	chapter = new_chapter
	chapter_changed.emit(chapter)


## Sets a story flag and emits flag_changed.
func set_flag(flag: StringName, value: Variant) -> void:
	flags[flag] = value
	flag_changed.emit(flag, value)


## Returns a story flag, or [param default_value] if it was never set.
func get_flag(flag: StringName, default_value: Variant = null) -> Variant:
	return flags.get(flag, default_value)


## Applies a quality level (Constants.QUALITY_LOW/MEDIUM/HIGH): 3D scale, MSAA, fps cap and shadow atlas on
## the root viewport, then emits quality_level_changed so world nodes apply shadow/view distances and caps.
func apply_quality_level(level: int) -> void:
	var i: int = clampi(level, Constants.QUALITY_LOW, Constants.QUALITY_HIGH)
	quality_level = i
	var root_viewport: Viewport = get_tree().root
	root_viewport.msaa_3d = Constants.QUALITY_MSAA_3D[i] as Viewport.MSAA
	Engine.max_fps = Constants.QUALITY_FPS_CAP[i]
	RenderingServer.directional_shadow_atlas_set_size(Constants.QUALITY_SHADOW_ATLAS_SIZE[i], true)
	set_render_scale(Constants.QUALITY_SCALE_3D[i])
	quality_level_changed.emit(i)


## Sets the 3D render scale of the root viewport (bilinear, 50%–100% in 5% steps). The UI stays full size.
func set_render_scale(value: float) -> void:
	render_scale = clampf(snappedf(value, Constants.RENDER_SCALE_STEP), Constants.RENDER_SCALE_MIN,
			Constants.RENDER_SCALE_MAX)
	var root_viewport: Viewport = get_tree().root
	root_viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	root_viewport.scaling_3d_scale = render_scale
	render_scale_changed.emit(render_scale)


func _device_of(event: InputEvent) -> String:
	if event is InputEventKey:
		return Constants.INPUT_DEVICE_KEYBOARD if (event as InputEventKey).pressed else ""
	if event is InputEventMouseButton:
		return Constants.INPUT_DEVICE_KEYBOARD if (event as InputEventMouseButton).pressed else ""
	if event is InputEventMouseMotion:
		var moved: float = (event as InputEventMouseMotion).relative.length()
		return Constants.INPUT_DEVICE_KEYBOARD if moved >= Constants.INPUT_MOUSE_ACTIVITY_PX else ""
	if event is InputEventJoypadButton:
		return Constants.INPUT_DEVICE_PAD if (event as InputEventJoypadButton).pressed else ""
	if event is InputEventJoypadMotion:
		var amount: float = absf((event as InputEventJoypadMotion).axis_value)
		return Constants.INPUT_DEVICE_PAD if amount >= Constants.INPUT_PAD_ACTIVITY_THRESHOLD else ""
	return ""


func _key_label(keycode: Key) -> String:
	if KEY_LABEL_KEYS.has(keycode):
		var label_key: String = KEY_LABEL_KEYS[keycode]
		return tr(label_key)
	if keycode == KEY_ESCAPE:
		return "Esc"
	return OS.get_keycode_string(keycode)


func _pad_button_label(button: JoyButton) -> String:
	if PAD_BUTTON_LABELS.has(button):
		return PAD_BUTTON_LABELS[button]
	if PAD_BUTTON_LABEL_KEYS.has(button):
		var label_key: String = PAD_BUTTON_LABEL_KEYS[button]
		return tr(label_key)
	return str(button)


func _pad_axis_label(motion: InputEventJoypadMotion) -> String:
	match motion.axis:
		JOY_AXIS_TRIGGER_LEFT:
			return "LT"
		JOY_AXIS_TRIGGER_RIGHT:
			return "RT"
		JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y:
			return tr("INPUT_PAD_LEFT_STICK")
		JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y:
			return tr("INPUT_PAD_RIGHT_STICK")
	return str(motion.axis)
