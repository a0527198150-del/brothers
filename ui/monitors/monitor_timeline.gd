class_name MonitorTimeline
extends Control
## The time line under the enlarged screen (camera room): the last game day of one camera, right to left like the rest
## of the screen - now on the left end. Marks: a crime, a stolen car, something the watching officer saw. While the
## picture is stopped a click jumps to that moment.

signal moment_chosen(at_h: float)

const BAR_Y: float = 20.0
const BAR_H: float = 14.0
const PAD: float = 26.0
const HOUR_STEP: int = 3
const MARK_REACH_PX: float = 9.0
const BACK: Color = Color(0.1, 0.12, 0.16)
const REAL: Color = Color(0.26, 0.42, 0.72)
const MADE: Color = Color(0.17, 0.22, 0.32)
const HEAD: Color = Color(1.0, 0.8, 0.25)
const MARK: Color = Color(0.95, 0.3, 0.26)
const TICK: Color = Color(1.0, 1.0, 1.0, 0.4)

var camera_id: StringName = &""
var now_h: float = 0.0
var play_h: float = -1.0

var _hover: float = -1.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	custom_minimum_size = Vector2(0.0, 58.0)


## [param at_h] = -1 while the screen is live.
func set_state(camera: StringName, now_hours: float, at_h: float) -> void:
	camera_id = camera
	now_h = now_hours
	play_h = at_h
	queue_redraw()


func get_oldest_h() -> float:
	return maxf(now_h - CameraRecorder.HOURS_KEPT, StationData.hours_at(Constants.START_DAY, 0.0))


func _x_of(at_h: float) -> float:
	return PAD + (now_h - at_h) / CameraRecorder.HOURS_KEPT * (size.x - PAD * 2.0)


func _h_at(x: float) -> float:
	return now_h - (x - PAD) / (size.x - PAD * 2.0) * CameraRecorder.HOURS_KEPT


func _gui_input(event: InputEvent) -> void:
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null:
		_hover = motion.position.x
		queue_redraw()
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		moment_chosen.emit(_snap(button.position.x))
		accept_event()


## A click near a mark goes a little before it.
func _snap(x: float) -> float:
	for mark: Dictionary in CameraSystem.recorder.get_marks(camera_id):
		if absf(_x_of(float(mark["h"])) - x) <= MARK_REACH_PX:
			return float(mark["h"]) - 4.0 / CameraRecorder.REAL_S_PER_HOUR
	return clampf(_h_at(x), get_oldest_h(), now_h)


func _draw() -> void:
	var font: Font = UIManager.get_font(&"ui")
	draw_rect(Rect2(PAD, BAR_Y, size.x - PAD * 2.0, BAR_H), BACK)
	var oldest_x: float = _x_of(get_oldest_h())
	draw_rect(Rect2(PAD, BAR_Y, oldest_x - PAD, BAR_H), MADE)
	for span: Vector2 in CameraSystem.recorder.covered.get(camera_id, []):
		var right: float = minf(_x_of(span.x), oldest_x)
		var left: float = maxf(_x_of(span.y), PAD)
		draw_rect(Rect2(left, BAR_Y, maxf(right - left, 1.0), BAR_H), REAL)
	for hour: int in range(ceili(get_oldest_h()), floori(now_h) + 1):
		if posmod(hour, HOUR_STEP) != 0:
			continue
		var x: float = _x_of(float(hour))
		draw_line(Vector2(x, BAR_Y), Vector2(x, BAR_Y + BAR_H + 4.0), TICK, 1.0)
		draw_string(font, Vector2(x - 22.0, BAR_Y + BAR_H + 19.0), "%02d:00" % posmod(hour, 24), HORIZONTAL_ALIGNMENT_CENTER, 44.0, 13, Color(1.0, 1.0, 1.0, 0.6))
	var words: String = ""
	for mark: Dictionary in CameraSystem.recorder.get_marks(camera_id):
		var x: float = _x_of(float(mark["h"]))
		draw_colored_polygon(PackedVector2Array([Vector2(x, BAR_Y - 1.0), Vector2(x - 6.0, BAR_Y - 12.0), Vector2(x + 6.0, BAR_Y - 12.0)]), MARK)
		draw_line(Vector2(x, BAR_Y), Vector2(x, BAR_Y + BAR_H), MARK, 2.0)
		if absf(x - _hover) <= MARK_REACH_PX or (play_h >= 0.0 and absf(play_h - float(mark["h"])) < 0.06):
			words = "%s · %s" % [StationData.text(str(mark["text_key"])), TabletText.ltr(StationData.clock_text(float(mark["h"])))]
	var head: float = _x_of(play_h if play_h >= 0.0 else now_h)
	draw_rect(Rect2(head - 2.0, BAR_Y - 5.0, 4.0, BAR_H + 10.0), HEAD)
	if words != "":
		draw_string(UIManager.get_font(&"ui_bold"), Vector2(PAD, BAR_Y - 6.0), words, HORIZONTAL_ALIGNMENT_CENTER, size.x - PAD * 2.0, 16, HEAD, TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_RTL)


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_hover = -1.0
		queue_redraw()
