class_name InputBindings
extends RefCounted
## Default Input Map table (CLAUDE.md §7.12 and §8.3, partF §5 "control" tables).
## GameState builds the Input Map from get_rows() at startup and only adds actions that do not exist yet.
## Keyboard keys are PHYSICAL keycodes: the bindings stay on the same keys when Windows uses a Hebrew layout.
## Pad bindings follow the Xbox layout. Several actions share a key or button on purpose (on foot / vehicle /
## monitor wall, tap vs. hold, context such as "a radio request is open"): only the controller of the active
## mode reads its own actions. Mouse-wheel actions arrive as events: read them in _unhandled_input, not by polling.

const CONTEXT_FOOT: StringName = &"foot"
const CONTEXT_LOOK: StringName = &"look"
const CONTEXT_VEHICLE: StringName = &"vehicle"
const CONTEXT_WALL: StringName = &"wall"

## Every action named in CLAUDE.md §8.3 (the tests check that each one exists).
const PLAN_ACTIONS: Array[StringName] = [
	&"move_forward", &"move_back", &"move_left", &"move_right", &"sprint", &"jump", &"crouch", &"cover",
	&"aim", &"fire", &"reload", &"weapon_1", &"weapon_2", &"weapon_3", &"weapon_4", &"gear_wheel",
	&"interact", &"takedown_cuff", &"shout", &"radio_wheel", &"mark", &"radio_yes", &"radio_no",
	&"radio_log", &"tablet", &"map", &"evidence_camera", &"forensic", &"binoculars", &"flashlight",
	&"shoulder_swap", &"show_hud", &"free_text", &"pause", &"photo_mode",
	&"throttle", &"brake", &"steer_left", &"steer_right", &"handbrake", &"siren_toggle", &"siren_tone",
	&"horn", &"plate_check", &"vehicle_camera", &"look_back", &"exit_vehicle",
	&"wall_select_1", &"wall_select_2", &"wall_select_3", &"wall_select_4", &"wall_select_5",
	&"wall_select_6", &"wall_select_7", &"wall_select_8", &"wall_select_9", &"wall_page_prev",
	&"wall_page_next", &"wall_zoom_in", &"wall_zoom_out", &"wall_pause", &"wall_frame_prev",
	&"wall_frame_next", &"wall_rewind", &"wall_forward", &"wall_save_clip", &"wall_stand",
]

## Actions added by the foundation beyond §8.3 (pad right-stick look, mouse-wheel weapon switch).
const EXTRA_ACTIONS: Array[StringName] = [
	&"look_left", &"look_right", &"look_up", &"look_down", &"weapon_next", &"weapon_prev",
]

## The pad buttons of every menu, added to Godot's built-in actions.
const MENU_PAD_BUTTONS: Dictionary[StringName, JoyButton] = {&"ui_accept": JOY_BUTTON_A, &"ui_cancel": JOY_BUTTON_B}


## Returns one Dictionary per action: action, context, keys (physical Key), mouse (MouseButton),
## pad_buttons (JoyButton), pad_axes (Vector2(JoyAxis, direction)), deadzone.
static func get_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	# --- On foot ---------------------------------------------------------------------------------------
	rows.append(_row(&"move_forward", CONTEXT_FOOT, [KEY_W], [], [], [Vector2(JOY_AXIS_LEFT_Y, -1.0)]))
	rows.append(_row(&"move_back", CONTEXT_FOOT, [KEY_S], [], [], [Vector2(JOY_AXIS_LEFT_Y, 1.0)]))
	rows.append(_row(&"move_left", CONTEXT_FOOT, [KEY_A], [], [], [Vector2(JOY_AXIS_LEFT_X, -1.0)]))
	rows.append(_row(&"move_right", CONTEXT_FOOT, [KEY_D], [], [], [Vector2(JOY_AXIS_LEFT_X, 1.0)]))
	rows.append(_row(&"sprint", CONTEXT_FOOT, [KEY_SHIFT], [], [JOY_BUTTON_LEFT_STICK], []))
	rows.append(_row(&"jump", CONTEXT_FOOT, [KEY_SPACE], [], [JOY_BUTTON_A], []))
	rows.append(_row(&"crouch", CONTEXT_FOOT, [KEY_CTRL], [], [JOY_BUTTON_RIGHT_STICK], []))
	rows.append(_row(&"cover", CONTEXT_FOOT, [KEY_C], [], [JOY_BUTTON_RIGHT_SHOULDER], []))
	rows.append(_row(&"aim", CONTEXT_FOOT, [], [MOUSE_BUTTON_RIGHT], [], [Vector2(JOY_AXIS_TRIGGER_LEFT, 1.0)]))
	rows.append(_row(&"fire", CONTEXT_FOOT, [], [MOUSE_BUTTON_LEFT], [], [Vector2(JOY_AXIS_TRIGGER_RIGHT, 1.0)]))
	# Pad X reloads only when there is nothing to interact with (shares X with interact).
	rows.append(_row(&"reload", CONTEXT_FOOT, [KEY_R], [], [JOY_BUTTON_X], []))
	rows.append(_row(&"weapon_1", CONTEXT_FOOT, [KEY_1], [], [], []))
	rows.append(_row(&"weapon_2", CONTEXT_FOOT, [KEY_2], [], [], []))
	rows.append(_row(&"weapon_3", CONTEXT_FOOT, [KEY_3], [], [], []))
	rows.append(_row(&"weapon_4", CONTEXT_FOOT, [KEY_4], [], [], []))
	rows.append(_row(&"weapon_next", CONTEXT_FOOT, [], [MOUSE_BUTTON_WHEEL_DOWN], [JOY_BUTTON_DPAD_RIGHT], []))
	rows.append(_row(&"weapon_prev", CONTEXT_FOOT, [], [MOUSE_BUTTON_WHEEL_UP], [], []))
	# Hold: middle mouse button / hold d-pad right (tap of d-pad right = weapon_next).
	rows.append(_row(&"gear_wheel", CONTEXT_FOOT, [], [MOUSE_BUTTON_MIDDLE], [JOY_BUTTON_DPAD_RIGHT], []))
	rows.append(_row(&"interact", CONTEXT_FOOT, [KEY_E], [], [JOY_BUTTON_X], []))
	rows.append(_row(&"takedown_cuff", CONTEXT_FOOT, [KEY_F], [], [JOY_BUTTON_B], []))
	rows.append(_row(&"shout", CONTEXT_FOOT, [KEY_G], [], [JOY_BUTTON_Y], []))
	rows.append(_row(&"radio_wheel", CONTEXT_FOOT, [KEY_Q], [], [JOY_BUTTON_LEFT_SHOULDER], []))
	rows.append(_row(&"mark", CONTEXT_FOOT, [KEY_T], [], [JOY_BUTTON_DPAD_UP], []))
	# Pad: View opens the request, then A = accept, B = decline (only while a request window is open).
	rows.append(_row(&"radio_yes", CONTEXT_FOOT, [KEY_Y], [], [JOY_BUTTON_A], []))
	rows.append(_row(&"radio_no", CONTEXT_FOOT, [KEY_N], [], [JOY_BUTTON_B], []))
	# Pad: hold View = radio log, tap View = tablet.
	rows.append(_row(&"radio_log", CONTEXT_FOOT, [KEY_J], [], [JOY_BUTTON_BACK], []))
	rows.append(_row(&"tablet", CONTEXT_FOOT, [KEY_TAB], [], [JOY_BUTTON_BACK], []))
	rows.append(_row(&"map", CONTEXT_FOOT, [KEY_M], [], [], []))
	# Pad: d-pad down cycles evidence camera -> binoculars -> forensic mode (handled in code).
	rows.append(_row(&"evidence_camera", CONTEXT_FOOT, [KEY_Z], [], [JOY_BUTTON_DPAD_DOWN], []))
	rows.append(_row(&"forensic", CONTEXT_FOOT, [KEY_X], [], [], []))
	rows.append(_row(&"binoculars", CONTEXT_FOOT, [KEY_B], [], [], []))
	rows.append(_row(&"flashlight", CONTEXT_FOOT, [KEY_L], [], [JOY_BUTTON_DPAD_LEFT], []))
	# Pad: right-stick click while aiming (crouch otherwise).
	rows.append(_row(&"shoulder_swap", CONTEXT_FOOT, [KEY_V], [], [JOY_BUTTON_RIGHT_STICK], []))
	rows.append(_row(&"show_hud", CONTEXT_FOOT, [KEY_ALT], [], [], []))
	# Does nothing unless the future online option is enabled (CLAUDE.md §7.6).
	rows.append(_row(&"free_text", CONTEXT_FOOT, [KEY_ENTER, KEY_KP_ENTER], [], [], []))
	rows.append(_row(&"pause", CONTEXT_FOOT, [KEY_ESCAPE], [], [JOY_BUTTON_START], []))
	rows.append(_row(&"photo_mode", CONTEXT_FOOT, [KEY_F10], [], [], []))
	# --- Pad right stick look (mouse look uses InputEventMouseMotion directly) --------------------------
	rows.append(_row(&"look_left", CONTEXT_LOOK, [], [], [], [Vector2(JOY_AXIS_RIGHT_X, -1.0)]))
	rows.append(_row(&"look_right", CONTEXT_LOOK, [], [], [], [Vector2(JOY_AXIS_RIGHT_X, 1.0)]))
	rows.append(_row(&"look_up", CONTEXT_LOOK, [], [], [], [Vector2(JOY_AXIS_RIGHT_Y, -1.0)]))
	rows.append(_row(&"look_down", CONTEXT_LOOK, [], [], [], [Vector2(JOY_AXIS_RIGHT_Y, 1.0)]))
	# --- Vehicle (police car, jeep, motorcycle) -------------------------------------------------------------
	rows.append(_row(&"throttle", CONTEXT_VEHICLE, [KEY_W], [], [], [Vector2(JOY_AXIS_TRIGGER_RIGHT, 1.0)]))
	rows.append(_row(&"brake", CONTEXT_VEHICLE, [KEY_S], [], [], [Vector2(JOY_AXIS_TRIGGER_LEFT, 1.0)]))
	rows.append(_row(&"steer_left", CONTEXT_VEHICLE, [KEY_A], [], [], [Vector2(JOY_AXIS_LEFT_X, -1.0)]))
	rows.append(_row(&"steer_right", CONTEXT_VEHICLE, [KEY_D], [], [], [Vector2(JOY_AXIS_LEFT_X, 1.0)]))
	rows.append(_row(&"handbrake", CONTEXT_VEHICLE, [KEY_SPACE], [], [JOY_BUTTON_A], []))
	rows.append(_row(&"siren_toggle", CONTEXT_VEHICLE, [KEY_F], [], [JOY_BUTTON_B], []))
	rows.append(_row(&"siren_tone", CONTEXT_VEHICLE, [KEY_R], [], [JOY_BUTTON_Y], []))
	rows.append(_row(&"horn", CONTEXT_VEHICLE, [KEY_H], [], [JOY_BUTTON_LEFT_STICK], []))
	rows.append(_row(&"plate_check", CONTEXT_VEHICLE, [KEY_Z], [], [JOY_BUTTON_DPAD_DOWN], []))
	rows.append(_row(&"vehicle_camera", CONTEXT_VEHICLE, [KEY_C], [], [JOY_BUTTON_RIGHT_SHOULDER], []))
	rows.append(_row(&"look_back", CONTEXT_VEHICLE, [], [MOUSE_BUTTON_MIDDLE], [JOY_BUTTON_RIGHT_STICK], []))
	rows.append(_row(&"exit_vehicle", CONTEXT_VEHICLE, [KEY_E], [], [JOY_BUTTON_X], []))
	# --- Monitor wall in the station ---------------------------------------------------------------------
	var wall_keys: Array[int] = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9]
	for i: int in wall_keys.size():
		rows.append(_row(StringName("wall_select_%d" % (i + 1)), CONTEXT_WALL, [wall_keys[i]], [], [], []))
	rows.append(_row(&"wall_page_prev", CONTEXT_WALL, [KEY_A], [], [], [Vector2(JOY_AXIS_TRIGGER_LEFT, 1.0)]))
	rows.append(_row(&"wall_page_next", CONTEXT_WALL, [KEY_D], [], [], [Vector2(JOY_AXIS_TRIGGER_RIGHT, 1.0)]))
	rows.append(_row(&"wall_zoom_in", CONTEXT_WALL, [], [MOUSE_BUTTON_WHEEL_UP], [], [Vector2(JOY_AXIS_TRIGGER_RIGHT, 1.0)]))
	rows.append(_row(&"wall_zoom_out", CONTEXT_WALL, [], [MOUSE_BUTTON_WHEEL_DOWN], [], [Vector2(JOY_AXIS_TRIGGER_LEFT, 1.0)]))
	rows.append(_row(&"wall_pause", CONTEXT_WALL, [KEY_SPACE], [], [JOY_BUTTON_X], []))
	rows.append(_row(&"wall_frame_prev", CONTEXT_WALL, [KEY_LEFT], [], [JOY_BUTTON_DPAD_LEFT], []))
	rows.append(_row(&"wall_frame_next", CONTEXT_WALL, [KEY_RIGHT], [], [JOY_BUTTON_DPAD_RIGHT], []))
	rows.append(_row(&"wall_rewind", CONTEXT_WALL, [KEY_R], [], [JOY_BUTTON_RIGHT_SHOULDER], []))
	rows.append(_row(&"wall_forward", CONTEXT_WALL, [KEY_F], [], [JOY_BUTTON_Y], []))
	rows.append(_row(&"wall_save_clip", CONTEXT_WALL, [KEY_Z], [], [JOY_BUTTON_DPAD_DOWN], []))
	rows.append(_row(&"wall_stand", CONTEXT_WALL, [KEY_ESCAPE], [], [JOY_BUTTON_B], []))
	# --- Helicopter and drone (vehicles/special/special_input.gd) ---------------------------------------
	rows.append_array(SpecialInput.get_rows())
	return rows


## Builds one table row. Actions with a pad axis get the analog dead zone, the rest the button dead zone.
static func _row(action: StringName, context: StringName, keys: Array, mouse: Array, pad_buttons: Array,
		pad_axes: Array) -> Dictionary:
	var deadzone: float = Constants.INPUT_DEADZONE_ANALOG if not pad_axes.is_empty() else Constants.INPUT_DEADZONE_BUTTON
	return {
		"action": action,
		"context": context,
		"keys": keys,
		"mouse": mouse,
		"pad_buttons": pad_buttons,
		"pad_axes": pad_axes,
		"deadzone": deadzone,
	}
