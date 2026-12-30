class_name ClipPlayer
extends Control
## Plays a saved clip over any screen (evidence store, evidence board, tablet): the picture of the camera made again
## from the clip's data. Space / A stops and goes on, the arrows step a picture, Esc / B closes. A rectangle dragged on
## a stopped picture reads a plate, exactly as on the wall.

signal closed

const SCENE_NAME: StringName = &"clip_player"
const PICTURE_W: float = 860.0

static var _open: ClipPlayer = null

var clip: Dictionary = {}
var stage: ReplayStage = null
var view: MonitorZoomView = null
var paused: bool = false
## Place in the clip, in frames.
var position_f: float = 0.0

var _frames: Array = []
var _render_left_s: float = 0.0
var _hint: Label = null
var _back: Control = null


## True while a clip is on the screen (the screen below then keeps its hands off the keys).
static func is_showing() -> bool:
	return is_instance_valid(_open) and not _open.is_queued_for_deletion()


## Plays clip [param clip_id] over [param host]. Null when the clip is gone.
static func open_on(host: Control, clip_id: int) -> ClipPlayer:
	var data: Dictionary = CameraSystem.get_clip(clip_id)
	if data.is_empty() or StationData.list(data.get("frames", [])).is_empty():
		return null
	var player: ClipPlayer = ClipPlayer.new()
	player.clip = data
	player._frames = StationData.list(data["frames"])
	player._back = host.get_viewport().gui_get_focus_owner()
	player.top_level = true
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	host.add_child(player)
	player.global_position = Vector2.ZERO
	player.size = host.get_viewport_rect().size
	_open = player
	return player


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	grab_focus.call_deferred()
	layout_direction = Control.LAYOUT_DIRECTION_RTL
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.86)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	stage = ReplayStage.new()
	add_child(stage)
	stage.set_camera(StringName(str(clip["camera_id"])))
	view = MonitorZoomView.new()
	add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.offset_left = 110.0
	view.offset_right = -110.0
	view.offset_top = 30.0
	view.offset_bottom = -40.0
	view.set_texture(stage.get_texture())
	view.rect_drawn.connect(read_plate)
	_hint = Label.new()
	_hint.add_theme_font_override(&"font", UIManager.get_font(&"ui"))
	_hint.add_theme_font_size_override(&"font_size", 17)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.offset_top = -44.0
	_hint.offset_bottom = -14.0
	add_child(_hint)
	_show()


func _process(delta: float) -> void:
	var real: float = TabletContext.real_delta(delta)
	if not paused:
		position_f = fmod(position_f + real * CameraSystem.settings.sample_hz, float(_frames.size()))
	_render_left_s -= real
	if _render_left_s <= 0.0 and CameraSystem.claim_render_frame():
		_render_left_s = Constants.CAMERA_LIVE_INTERVAL_S
		_show()
		stage.render()


## Absolute game hour of the picture on the screen.
func get_moment_h() -> float:
	return StationData.f(clip["from_h"]) + position_f / (CameraSystem.settings.sample_hz * CameraRecorder.REAL_S_PER_HOUR)


func _show() -> void:
	var at_h: float = get_moment_h()
	stage.show_moment(at_h, not paused, _frames[clampi(floori(position_f), 0, _frames.size() - 1)])
	view.set_view_state(paused, 0.0, 1.0, 0.0, 0.0, false)
	view.set_playback(tr("CAM_CLIP_TITLE").format({"number": TabletText.number_ltr(StationData.i(clip["id"]))}), paused)
	view.set_texts(CameraSystem.get_screen_name(StringName(str(clip["camera_id"]))), StationData.moment_text(at_h), "")
	_hint.text = tr("CAM_CLIP_HINT").format({"pause": TabletText.ltr(GameState.get_action_prompt(&"wall_pause")), "prev": TabletText.ltr("←"), "next": TabletText.ltr("→"), "close": TabletText.ltr(GameState.get_action_prompt(&"wall_stand"))})


func set_paused(value: bool) -> void:
	paused = value
	_show()


## Steps [param count] pictures (negative = back) and stops there.
func step(count: int) -> void:
	paused = true
	position_f = float(posmod(floori(position_f) + count, _frames.size()))
	_show()


func read_plate(rect: Rect2) -> Dictionary:
	if not paused:
		view.show_message(tr("CAM_WALL_PLATE_NEED_PAUSE"))
		return {}
	var result: Dictionary = CameraSystem.read_plate_in_picture(stage.camera_id, stage.camera.transform, stage.camera.fov, 1.0, Vector2(Constants.CAMERA_LIVE_SIZE), rect, stage.entities)
	view.show_message(MonitorWall.get_plate_text(result))
	return result


func _input(event: InputEvent) -> void:
	if event is InputEventMouse or event is InputEventJoypadMotion:
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"wall_stand"):
		close()
	elif event.is_action_pressed(&"wall_pause") or event.is_action_pressed(&"ui_accept"):
		set_paused(not paused)
	elif event.is_action_pressed(&"wall_frame_prev"):
		step(-1)
	elif event.is_action_pressed(&"wall_frame_next"):
		step(1)
	get_viewport().set_input_as_handled()


func close() -> void:
	if is_queued_for_deletion():
		return
	if is_instance_valid(_back) and _back.is_inside_tree() and _back.is_visible_in_tree():
		_back.grab_focus()
	closed.emit()
	queue_free()
