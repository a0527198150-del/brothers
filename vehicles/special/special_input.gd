class_name SpecialInput
extends RefCounted
## Input rows of the helicopter and the drone (partF §5, helicopter tables). Boats use the car's actions
## (throttle, brake, steer_*, siren_*, horn, flashlight = searchlight, exit_vehicle, vehicle_camera, mark).
## InputBindings.get_rows() appends these rows, so the settings screen can rebind them like the others.

const CONTEXT_AIR: StringName = &"air"


static func get_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	rows.append(_row(&"air_up", [KEY_SPACE], [], [Vector2(JOY_AXIS_TRIGGER_RIGHT, 1.0)]))
	rows.append(_row(&"air_down", [KEY_CTRL], [], [Vector2(JOY_AXIS_TRIGGER_LEFT, 1.0)]))
	rows.append(_row(&"air_forward", [KEY_W], [], [Vector2(JOY_AXIS_LEFT_Y, -1.0)]))
	rows.append(_row(&"air_back", [KEY_S], [], [Vector2(JOY_AXIS_LEFT_Y, 1.0)]))
	rows.append(_row(&"air_yaw_left", [KEY_A], [], [Vector2(JOY_AXIS_LEFT_X, -1.0)]))
	rows.append(_row(&"air_yaw_right", [KEY_D], [], [Vector2(JOY_AXIS_LEFT_X, 1.0)]))
	# Held: A / D (or the stick) slide sideways instead of turning.
	rows.append(_row(&"air_slide", [KEY_SHIFT], [JOY_BUTTON_RIGHT_SHOULDER], []))
	rows.append(_row(&"air_land", [KEY_E], [JOY_BUTTON_A], []))
	rows.append(_row(&"air_exit", [KEY_E], [JOY_BUTTON_X], []))
	rows.append(_row(&"air_camera", [KEY_Z], [JOY_BUTTON_DPAD_DOWN], []))
	rows.append(_row(&"air_view", [KEY_C], [JOY_BUTTON_RIGHT_STICK], []))
	rows.append(_row(&"air_thermal", [KEY_X], [JOY_BUTTON_Y], []))
	return rows


static func _row(action: StringName, keys: Array, pad_buttons: Array, pad_axes: Array) -> Dictionary:
	return {
		"action": action,
		"context": CONTEXT_AIR,
		"keys": keys,
		"mouse": [],
		"pad_buttons": pad_buttons,
		"pad_axes": pad_axes,
		"deadzone": Constants.INPUT_DEADZONE_ANALOG if not pad_axes.is_empty() else Constants.INPUT_DEADZONE_BUTTON,
	}
