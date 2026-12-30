extends TestCase
## The Input Map built by GameState from core/input_bindings.gd (CLAUDE.md §8.3, §7.12).


func test_all_plan_actions_exist_with_events() -> void:
	for action: StringName in InputBindings.PLAN_ACTIONS + InputBindings.EXTRA_ACTIONS:
		if assert_true(InputMap.has_action(action), "missing action %s" % action):
			assert_false(InputMap.action_get_events(action).is_empty(), "action %s has no events" % action)


func test_rows_cover_every_plan_action_once() -> void:
	var seen: Dictionary = {}
	for row: Dictionary in InputBindings.get_rows():
		var action: StringName = row["action"]
		assert_false(seen.has(action), "action %s has two rows" % action)
		seen[action] = true
	for action: StringName in InputBindings.PLAN_ACTIONS:
		assert_true(seen.has(action), "no binding row for %s" % action)


func test_every_event_matches_all_devices() -> void:
	for action: StringName in InputBindings.PLAN_ACTIONS:
		for event: InputEvent in InputMap.action_get_events(action):
			assert_eq(event.device, Constants.INPUT_ALL_DEVICES, "device of %s event" % action)


func test_keyboard_spot_checks() -> void:
	assert_true(_has_key(&"takedown_cuff", KEY_F), "F = takedown / cuff")
	assert_true(_has_key(&"siren_toggle", KEY_F), "F = siren in the car")
	assert_true(_has_key(&"radio_wheel", KEY_Q), "Q = radio wheel")
	assert_true(_has_key(&"mark", KEY_T), "T = mark")
	assert_true(_has_key(&"interact", KEY_E), "E = interact")
	assert_true(_has_key(&"throttle", KEY_W), "W = throttle")
	assert_true(_has_key(&"pause", KEY_ESCAPE), "Esc = pause")
	assert_true(_has_mouse(&"fire", MOUSE_BUTTON_LEFT), "left mouse = fire")


func test_pad_spot_checks() -> void:
	assert_true(_has_pad_button(&"siren_toggle", JOY_BUTTON_B), "B = siren")
	assert_true(_has_pad_button(&"radio_wheel", JOY_BUTTON_LEFT_SHOULDER), "LB = radio wheel")
	assert_true(_has_pad_button(&"pause", JOY_BUTTON_START), "Menu = pause")
	assert_true(_has_pad_axis(&"throttle", JOY_AXIS_TRIGGER_RIGHT), "RT = throttle")
	assert_true(_has_pad_axis(&"brake", JOY_AXIS_TRIGGER_LEFT), "LT = brake")


func test_real_keyboard_event_triggers_action() -> void:
	var event: InputEventKey = InputEventKey.new()
	event.device = InputEvent.DEVICE_ID_KEYBOARD
	event.physical_keycode = KEY_F
	event.pressed = true
	assert_true(InputMap.event_is_action(event, &"siren_toggle"), "physical F from the keyboard device")
	var pad_event: InputEventJoypadButton = InputEventJoypadButton.new()
	pad_event.device = 0
	pad_event.button_index = JOY_BUTTON_B
	pad_event.pressed = true
	assert_true(InputMap.event_is_action(pad_event, &"siren_toggle"), "B on pad 0")


func test_action_prompts_follow_device() -> void:
	var saved_device: String = GameState.last_input_device
	GameState.last_input_device = Constants.INPUT_DEVICE_KEYBOARD
	assert_eq(GameState.get_action_prompt(&"siren_toggle"), "F", "keyboard prompt")
	GameState.last_input_device = Constants.INPUT_DEVICE_PAD
	assert_eq(GameState.get_action_prompt(&"siren_toggle"), "B", "pad prompt")
	assert_eq(GameState.get_action_prompt(&"throttle"), "RT", "pad trigger prompt")
	GameState.last_input_device = Constants.INPUT_DEVICE_KEYBOARD
	assert_true(has_hebrew_letter(GameState.get_action_prompt(&"handbrake")), "Space has a Hebrew label")
	GameState.last_input_device = saved_device


func test_build_is_idempotent() -> void:
	assert_eq(GameState.build_input_map(), 0, "second build adds nothing")


func _has_key(action: StringName, key: Key) -> bool:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey and (event as InputEventKey).physical_keycode == key:
			return true
	return false


func _has_mouse(action: StringName, button: MouseButton) -> bool:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == button:
			return true
	return false


func _has_pad_button(action: StringName, button: JoyButton) -> bool:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventJoypadButton and (event as InputEventJoypadButton).button_index == button:
			return true
	return false


func _has_pad_axis(action: StringName, axis: JoyAxis) -> bool:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventJoypadMotion and (event as InputEventJoypadMotion).axis == axis:
			return true
	return false


func test_menus_listen_to_the_pad() -> void:
	assert_true(_has_pad_button(&"ui_accept", JOY_BUTTON_A), "A = choose")
	assert_true(_has_pad_button(&"ui_cancel", JOY_BUTTON_B), "B = back")
