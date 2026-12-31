class_name MicrophoneMinigame
extends Minigame
## The directional microphone (partC 1.6): turned like the needle of an old radio. Left and right (or the mouse) move
## it over the street; a refrigerator, music and rolling balls sound in between, and somewhere people talk. Only while
## the needle stands on them the words come out clear and the talk goes on; they walk a little, so one has to follow.
## A line that was missed is said again. settings: talk (dialogue id), at (0-1), drift, others (Array of
## {at, name}: what is heard elsewhere), notes ({line number: text key} for the notebook), start (0-1).

const LINE_S: float = 3.0
const NEEDLE_SPEED: float = 0.3
const DIAL: Rect2 = Rect2(20.0, 34.0, 760.0, 56.0)
const WAVE: Rect2 = Rect2(20.0, 118.0, 760.0, 96.0)
## So wide is a voice on the dial: clear up to the first, gone from the second on.
const CLEAR_WITHIN: float = 0.035
const GONE_FROM: float = 0.12
const HEARD_FROM: float = 0.6
const WAVE_STEPS: int = 120
const DRIFT_HZ: float = 0.09
const BOT_FOLLOWS: float = 0.9
const STATIC_DB: float = -14.0
const STATIC_PATH: String = "res://audio/sfx/radio_static.wav"
const NEEDLE_COLOR: Color = Color(0.98, 0.42, 0.24)
const SCALE_COLOR: Color = Color(0.86, 0.78, 0.58)
const DIAL_COLOR: Color = Color(0.16, 0.13, 0.09)

var needle: float = 0.5
## 0-1: how clear the people are now.
var clarity: float = 0.0
var line_index: int = 0
var line_s: float = 0.0

var _at: float = 0.5
var _drift: float = 0.0
var _others: Array[Dictionary] = []
var _lines: Array = []
var _notes: Dictionary = {}
var _time_s: float = 0.0
var _voiced_line: int = -1
var _text: Label = null
var _notebook: Label = null
var _static: AudioStreamPlayer = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _build(settings: Dictionary) -> void:
	title_key = "MINIGAME_MICROPHONE_TITLE"
	help_key = "MINIGAME_MICROPHONE_HELP"
	_at = float(settings.get("at", _at))
	_drift = float(settings.get("drift", 0.0))
	needle = float(settings.get("start", 0.1))
	for other: Variant in settings.get("others", []) as Array:
		_others.append(other as Dictionary)
	_notes = settings.get("notes", {}) as Dictionary
	_lines = RadioSystem.dialogue_db.get_dialogue(StringName(str(settings.get("talk", ""))))
	_rng.seed = 16
	_text = _add_text(Rect2(10.0, 226.0, 780.0, 74.0), 27, &"ui_bold", TEXT_COLOR)
	_notebook = _add_text(Rect2(10.0, 312.0, 780.0, 40.0), 22, &"ui", TITLE_COLOR)
	board.draw.connect(_draw_board)
	if DisplayServer.get_name() != "headless" and ResourceLoader.exists(STATIC_PATH):
		_static = AudioStreamPlayer.new()
		_static.stream = load(STATIC_PATH) as AudioStream
		_static.bus = Constants.BUS_RADIO
		_static.volume_db = -80.0
		_static.finished.connect(_static.play)
		add_child(_static)
		_static.play()


func _add_text(area: Rect2, font_size: int, font: StringName, color: Color) -> Label:
	var label: Label = Label.new()
	label.add_theme_font_override(&"font", UIManager.get_font(font))
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.layout_direction = Control.LAYOUT_DIRECTION_LTR
	label.text_direction = Control.TEXT_DIRECTION_RTL
	board.add_child(label)
	label.size = area.size
	label.position = area.position
	return label


## Where the people stand on the dial now.
func get_voice_at() -> float:
	return _at + _drift * sin(TAU * DRIFT_HZ * _time_s)


static func _clear(distance: float) -> float:
	return 1.0 - smoothstep(CLEAR_WITHIN, GONE_FROM, distance)


func _tick(delta: float) -> void:
	_time_s += delta
	needle = clampf(needle + Input.get_axis(&"move_left", &"move_right") * NEEDLE_SPEED * delta, 0.0, 1.0)
	clarity = _clear(absf(needle - get_voice_at()))
	if _static != null:
		_static.volume_db = linear_to_db(maxf(1.0 - clarity, 0.02)) + STATIC_DB
	if line_index >= _lines.size():
		return
	var line: Dictionary = _lines[line_index] as Dictionary
	if clarity >= HEARD_FROM:
		if _voiced_line != line_index:
			_voiced_line = line_index
			AudioDirector.play_voice_for_speaker(str(line["text_key"]), line["speaker"] as StringName, Constants.BUS_RADIO)
		line_s += delta
	_text.text = garble(tr(str(line["text_key"])), clarity)
	_text.add_theme_color_override(&"font_color", TEXT_COLOR.lerp(BAD_COLOR, 0.6 * (1.0 - clarity)))
	_tell_what_is_heard()
	if line_s < LINE_S:
		return
	if _notes.has(line_index + 1):
		_notebook.text = tr("MINIGAME_MICROPHONE_NOTE").format({"words": tr(str(_notes[line_index + 1]))})
	line_index += 1
	line_s = 0.0
	if line_index >= _lines.size():
		win()


func _tell_what_is_heard() -> void:
	if clarity >= HEARD_FROM:
		set_status("MINIGAME_MICROPHONE_CLEAR")
		return
	for other: Dictionary in _others:
		if absf(needle - float(other["at"])) < GONE_FROM * 0.6:
			set_status(str(other["name"]), false)
			return
	set_status("MINIGAME_MICROPHONE_NOTHING" if clarity < 0.05 else "MINIGAME_MICROPHONE_NEAR", false)


## The words as they come through: letters drop out where it is not clear (always the same ones).
static func garble(text: String, how_clear: float) -> String:
	var out: String = ""
	for i: int in text.length():
		var letter: String = text[i]
		var weight: float = fposmod(sin(float(i) * 12.9898 + 4.1) * 43758.5453, 1.0)
		out += letter if letter == " " or weight < how_clear * 1.05 else "·"
	return out


func _game_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var over: Vector2 = board.get_local_mouse_position()
		if DIAL.grow(40.0).has_point(over):
			needle = clampf((over.x - DIAL.position.x) / DIAL.size.x, 0.0, 1.0)


## Turns the needle to the voices (bot, tests).
func solve_step() -> bool:
	needle = move_toward(needle, get_voice_at(), BOT_FOLLOWS * get_process_delta_time())
	return true


func _draw_board() -> void:
	board.draw_rect(DIAL, DIAL_COLOR)
	board.draw_rect(DIAL, SCALE_COLOR, false, 2.0)
	for i: int in 41:
		var x: float = DIAL.position.x + DIAL.size.x * float(i) / 40.0
		var tall: float = 22.0 if i % 5 == 0 else 11.0
		board.draw_line(Vector2(x, DIAL.end.y - 4.0), Vector2(x, DIAL.end.y - 4.0 - tall), SCALE_COLOR, 2.0)
	# A warm glow over everything that sounds: people and things look the same from here.
	var spots: Array[float] = [get_voice_at()]
	for other: Dictionary in _others:
		spots.append(float(other["at"]))
	for at: float in spots:
		var near: float = _clear(absf(needle - at) * 0.5)
		board.draw_circle(Vector2(DIAL.position.x + DIAL.size.x * at, DIAL.position.y + 16.0), 6.0 + 5.0 * near, Color(1.0, 0.8, 0.4, 0.35 + 0.5 * near))
	var n: float = DIAL.position.x + DIAL.size.x * needle
	board.draw_line(Vector2(n, DIAL.position.y - 12.0), Vector2(n, DIAL.end.y + 8.0), NEEDLE_COLOR, 4.0)
	board.draw_circle(Vector2(n, DIAL.position.y - 14.0), 8.0, NEEDLE_COLOR)
	board.draw_rect(WAVE, Color(0.03, 0.05, 0.05))
	board.draw_rect(WAVE, Color(0.3, 0.42, 0.4), false, 2.0)
	var points: PackedVector2Array = PackedVector2Array()
	for s: int in WAVE_STEPS + 1:
		var share: float = float(s) / float(WAVE_STEPS)
		var voice: float = sin(share * 46.0 + _time_s * 9.0) * (0.45 + 0.5 * sin(share * 9.0 - _time_s * 4.0))
		var value: float = lerpf(_rng.randf_range(-0.75, 0.75), voice, clarity)
		points.append(Vector2(WAVE.position.x + WAVE.size.x * share, WAVE.position.y + WAVE.size.y * (0.5 + 0.42 * value)))
	board.draw_polyline(points, GOOD_COLOR if clarity >= HEARD_FROM else Color(0.62, 0.66, 0.6), 2.0, true)
	var done: float = (float(line_index) + clampf(line_s / LINE_S, 0.0, 1.0)) / maxf(float(_lines.size()), 1.0)
	board.draw_rect(Rect2(WAVE.position.x, WAVE.end.y + 4.0, WAVE.size.x * done, 4.0), GOOD_COLOR)
