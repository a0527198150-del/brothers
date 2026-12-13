class_name MenuFocus
extends RefCounted
## Keyboard / gamepad focus helpers for the stage-0 screens: wrap-around vertical focus links and
## left-stick navigation (the default ui_up / ui_down actions cover the arrows and the D-pad).

const STICK_THRESHOLD: float = 0.6


## Links [param controls] top-to-bottom (wrapping around) so ui_up / ui_down move between them.
static func link_vertical(controls: Array[Control]) -> void:
	var count: int = controls.size()
	for i: int in count:
		var control: Control = controls[i]
		control.focus_neighbor_top = control.get_path_to(controls[(i - 1 + count) % count])
		control.focus_neighbor_bottom = control.get_path_to(controls[(i + 1) % count])


## Moves the focus with the left stick (one step per push). Returns true if it handled the event.
static func handle_stick(event: InputEvent, viewport: Viewport, state: Dictionary) -> bool:
	var motion: InputEventJoypadMotion = event as InputEventJoypadMotion
	if motion == null or motion.axis != JOY_AXIS_LEFT_Y:
		return false
	var direction: int = 0
	if motion.axis_value > STICK_THRESHOLD:
		direction = 1
	elif motion.axis_value < -STICK_THRESHOLD:
		direction = -1
	var previous: int = type_convert(state.get("stick", 0), TYPE_INT)
	state["stick"] = direction
	if direction == 0 or direction == previous:
		return true
	var focused: Control = viewport.gui_get_focus_owner()
	if focused == null:
		return true
	var side: Side = SIDE_BOTTOM if direction > 0 else SIDE_TOP
	var next_path: NodePath = focused.get_focus_neighbor(side)
	var next: Control = focused.get_node_or_null(next_path) as Control if not next_path.is_empty() else null
	if next == null:
		next = focused.find_next_valid_focus() if direction > 0 else focused.find_prev_valid_focus()
	if next != null:
		next.grab_focus()
	return true
