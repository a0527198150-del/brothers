extends Control
## Audio demo (audio/test/audio_demo.tscn): switch the music states, play the success sting, change the
## ambience (night, rain, inside the station, in the car) and hear the radio click/kshhh and the spy beep.
## While it is open, the music and ambience directors take their facts from this screen; leaving restores
## AudioDirector's own facts. Esc or the back button returns to the main menu (the project's main scene).
## The root layout is right to left (project setting), so the default alignments start on the right.
## View it:     godot --path . res://audio/test/audio_demo.tscn
## Screenshot:  xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
##                  --audio-driver Dummy res://audio/test/audio_demo.tscn -- --capture [--out=PATH]

const STATE_BUTTONS: Array[Array] = [
	[&"menu", "AUDIO_DEMO_STATE_MENU"], [&"station", "AUDIO_DEMO_STATE_STATION"],
	[&"calm_day", "AUDIO_DEMO_STATE_CALM_DAY"], [&"calm_night", "AUDIO_DEMO_STATE_CALM_NIGHT"],
	[&"tension", "AUDIO_DEMO_STATE_TENSION"], [&"chase", "AUDIO_DEMO_STATE_CHASE"], [&"off", "AUDIO_DEMO_STATE_OFF"],
]
const STATE_KEYS: Dictionary = {
	&"off": "AUDIO_DEMO_STATE_OFF", &"menu": "AUDIO_DEMO_STATE_MENU", &"station": "AUDIO_DEMO_STATE_STATION",
	&"calm_day": "AUDIO_DEMO_STATE_CALM_DAY", &"calm_night": "AUDIO_DEMO_STATE_CALM_NIGHT",
	&"tension": "AUDIO_DEMO_STATE_TENSION", &"chase": "AUDIO_DEMO_STATE_CHASE",
}
const VOICE_STATUS_KEYS: Dictionary = {
	&"ready": "MENUS_VOICE_STATUS_READY", &"preparing": "MENUS_VOICE_STATUS_PREPARING",
	&"no_hebrew_voice": "MENUS_VOICE_STATUS_NO_HEBREW", &"failed": "MENUS_VOICE_STATUS_FAILED",
	&"not_windows": "MENUS_VOICE_STATUS_NOT_WINDOWS", &"no_bank": "MENUS_VOICE_STATUS_NO_BANK",
	&"disabled": "AUDIO_VOICE_STATUS_DISABLED",
}
const MARGIN: int = 32
const GAP: int = 10
const TITLE_SIZE: int = 40
const HEADING_SIZE: int = 28
const TEXT_SIZE: int = 24
const BUTTON_MIN: Vector2 = Vector2(190.0, 48.0)
const BACKGROUND: Color = Color(0.07, 0.09, 0.13)
const CAPTURE_ARG: String = "--capture"
const OUT_ARG_PREFIX: String = "--out="
const DEFAULT_OUT_PATH: String = "res://docs/screenshots/audio_demo.png"
const CAPTURE_WAIT_FRAMES: int = 20
const HEADLESS_DISPLAY: String = "headless"

## The music state the buttons ask for.
var wanted_state: StringName = &"calm_day"
var night: bool = false
var rain: bool = false
var inside: bool = false
var in_car: bool = false

var _now_label: Label
var _voice_label: Label


func _ready() -> void:
	var background: ColorRect = ColorRect.new()
	background.color = BACKGROUND
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, MARGIN)
	add_child(margin)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", GAP)
	margin.add_child(column)
	var title: Label = _add_label(column, "AUDIO_DEMO_TITLE", TITLE_SIZE)
	title.add_theme_font_override(&"font", UIManager.get_font(UIManager.FONT_KIND_TITLE))
	_add_label(column, "AUDIO_DEMO_MUSIC", HEADING_SIZE)
	var states: HFlowContainer = _add_flow(column)
	for entry: Array in STATE_BUTTONS:
		var state: StringName = entry[0]
		_add_button(states, str(entry[1]), func() -> void: wanted_state = state)
	_add_button(states, "AUDIO_DEMO_STING", func() -> void: AudioDirector.play_music_sting())
	_add_label(column, "AUDIO_DEMO_AMBIENCE", HEADING_SIZE)
	var toggles: HFlowContainer = _add_flow(column)
	_add_toggle(toggles, "AUDIO_DEMO_NIGHT", func(on: bool) -> void: night = on)
	_add_toggle(toggles, "AUDIO_DEMO_RAIN", func(on: bool) -> void: rain = on)
	_add_toggle(toggles, "AUDIO_DEMO_INSIDE", func(on: bool) -> void: inside = on)
	_add_toggle(toggles, "AUDIO_DEMO_IN_CAR", func(on: bool) -> void: in_car = on)
	_add_label(column, "AUDIO_DEMO_RADIO", HEADING_SIZE)
	var radio: HFlowContainer = _add_flow(column)
	_add_button(radio, "AUDIO_DEMO_RADIO_SOUNDS", _play_radio_sounds)
	_add_button(radio, "AUDIO_DEMO_SPY_BEEP", func() -> void: AudioDirector.play_spy_beep())
	_now_label = _add_label(column, "", TEXT_SIZE)
	_voice_label = _add_label(column, "", TEXT_SIZE)
	var back: Button = _add_button(column, "AUDIO_DEMO_BACK", _go_back)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	if AudioDirector.music != null:
		AudioDirector.music.facts_provider = demo_music_facts
	if AudioDirector.ambience != null:
		AudioDirector.ambience.facts_provider = demo_ambience_facts
	if OS.get_cmdline_user_args().has(CAPTURE_ARG):
		_capture_and_quit.call_deferred()


func _exit_tree() -> void:
	if AudioDirector.music != null:
		AudioDirector.music.facts_provider = AudioDirector.collect_music_facts
	if AudioDirector.ambience != null:
		AudioDirector.ambience.facts_provider = AudioDirector.collect_ambience_facts


func _process(_delta: float) -> void:
	var state: StringName = AudioDirector.music.state if AudioDirector.music != null else &"off"
	_now_label.text = tr(&"AUDIO_DEMO_NOW").format({"state": tr(StringName(str(STATE_KEYS.get(state, "AUDIO_DEMO_STATE_OFF"))))})
	var status_key: String = str(VOICE_STATUS_KEYS.get(AudioDirector.voice_status, "MENUS_VOICE_STATUS_UNKNOWN"))
	_voice_label.text = tr(&"AUDIO_DEMO_VOICES").format({"status": tr(StringName(status_key))})


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		_go_back()


## Facts for the music director while the demo is open (see MusicDirector.resolve_state).
func demo_music_facts() -> Dictionary:
	var intensity: StringName = MusicDirector.INTENSITY_NONE
	if wanted_state == MusicDirector.STATE_TENSION:
		intensity = MusicDirector.INTENSITY_TENSION
	elif wanted_state == MusicDirector.STATE_CHASE:
		intensity = MusicDirector.INTENSITY_CHASE
	# Calm day and calm night pick the time themselves; tension and chase follow the night toggle.
	var is_night: bool = night
	if wanted_state == MusicDirector.STATE_CALM_DAY:
		is_night = false
	elif wanted_state == MusicDirector.STATE_CALM_NIGHT:
		is_night = true
	return {
		"mode": AudioTuning.MUSIC_MODE_OFF if wanted_state == MusicDirector.STATE_OFF else AudioTuning.MUSIC_MODE_ALL,
		"in_world": wanted_state != MusicDirector.STATE_MENU,
		"in_menu": wanted_state == MusicDirector.STATE_MENU,
		"in_station": wanted_state == MusicDirector.STATE_STATION,
		"night": is_night,
		"intensity": intensity,
	}


## Facts for the ambience director while the demo is open (see AmbienceDirector.compute_layer_levels).
func demo_ambience_facts() -> Dictionary:
	return {
		"in_world": true, "night_factor": 1.0 if night else 0.0, "rain": 1.0 if rain else 0.0,
		"in_station": inside, "in_vehicle": in_car, "fog": 0.0, "wind": 0.0,
	}


func _play_radio_sounds() -> void:
	var open_sfx: AudioStream = load(Constants.RADIO_OPEN_SFX_PATH) as AudioStream
	var close_sfx: AudioStream = load(Constants.RADIO_CLOSE_SFX_PATH) as AudioStream
	AudioDirector.play_radio_stream(open_sfx)
	AudioDirector.play_radio_stream(close_sfx)


func _go_back() -> void:
	var main_scene: String = str(ProjectSettings.get_setting(&"application/run/main_scene", ""))
	if main_scene.is_empty() or not ResourceLoader.exists(main_scene):
		main_scene = Constants.MAIN_MENU_SCENE_PATH
	get_tree().change_scene_to_file(main_scene)


func _add_label(parent: Control, key: String, font_size: int) -> Label:
	var label: Label = Label.new()
	label.text = key
	label.add_theme_font_size_override(&"font_size", font_size)
	parent.add_child(label)
	return label


func _add_flow(parent: Control) -> HFlowContainer:
	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override(&"h_separation", GAP)
	flow.add_theme_constant_override(&"v_separation", GAP)
	parent.add_child(flow)
	return flow


func _add_button(parent: Control, key: String, on_pressed: Callable) -> Button:
	var button: Button = Button.new()
	button.text = key
	button.custom_minimum_size = BUTTON_MIN
	button.add_theme_font_size_override(&"font_size", TEXT_SIZE)
	button.pressed.connect(on_pressed)
	parent.add_child(button)
	return button


func _add_toggle(parent: Control, key: String, on_toggled: Callable) -> CheckButton:
	var check: CheckButton = CheckButton.new()
	check.text = key
	check.add_theme_font_size_override(&"font_size", TEXT_SIZE)
	check.toggled.connect(on_toggled)
	parent.add_child(check)
	return check


func _capture_and_quit() -> void:
	if DisplayServer.get_name() == HEADLESS_DISPLAY:
		print("audio_demo: no display, screenshot skipped")
		get_tree().quit()
		return
	for i: int in CAPTURE_WAIT_FRAMES:
		await get_tree().process_frame
	var out_path: String = ProjectSettings.globalize_path(DEFAULT_OUT_PATH)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(OUT_ARG_PREFIX):
			out_path = arg.trim_prefix(OUT_ARG_PREFIX)
	var image: Image = get_viewport().get_texture().get_image()
	var error: Error = image.save_png(out_path)
	print("audio_demo: saved %s (%dx%d) error=%d" % [out_path, image.get_width(), image.get_height(), error])
	get_tree().quit(0 if error == OK else 1)
