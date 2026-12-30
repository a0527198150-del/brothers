class_name ScenePlayer
extends Node
## Plays the cut-scenes of the missions (MissionScript.shots): its own camera with moves, black bars, titles, fades and
## the lines of each shot. Skippable: Space or E skips the shot, holding Esc / Menu the whole scene. The officer can't
## move meanwhile; the world goes on.

signal started()
## A picture of the scene begins (index from 0).
signal shot_started(index: int)
signal finished()

const BAR_SHARE: float = 0.115
const BAR_S: float = 0.35
const FADE_S: float = 0.7
const LAYER: int = 18
const HIDE_UP_TO_LAYER: int = 19
const HOLD_SKIP_S: float = 0.7
const MIN_SHOT_S: float = 0.35
const TITLE_SIZE: int = 64
const SUBTITLE_SIZE: int = 30
const EASE: float = 0.5
const BLINK_S: float = 0.22
const CAMERA_SHADER: String = "res://shaders/stage_camera_view.gdshader"
const CAMERA_LABEL_SIZE: int = 26
const CAMERA_LABEL_MARGIN: float = 34.0

var stage: MissionStage = null
var camera: Camera3D = null

var _shots: Array[SceneShot] = []
var _index: int = -1
var _age_s: float = 0.0
var _done: Callable = Callable()
var _waits_for: StringName = &""
var _skip_held_s: float = 0.0
var _from: Vector3 = Vector3.ZERO
var _to: Vector3 = Vector3.ZERO
var _look_id: StringName = &""
var _bars: Array[ColorRect] = []
var _layer: CanvasLayer = null
var _black: ColorRect = null
var _title: Label = null
var _subtitle: Label = null
var _hint: Label = null
## The look of a street camera over the picture, and its name.
var _camera_look: ColorRect = null
var _blink: ColorRect = null
var _camera_label: Label = null
## HUD layers hidden while the scene plays.
var _hidden: Array[CanvasLayer] = []


func setup(owner_stage: MissionStage) -> void:
	stage = owner_stage
	camera = Camera3D.new()
	camera.name = "SceneCamera"
	camera.cull_mask = Constants.PLAYER_CAMERA_CULL_MASK
	add_child(camera)
	camera.current = false
	_layer = CanvasLayer.new()
	_layer.layer = LAYER
	_layer.visible = false
	add_child(_layer)
	_camera_look = ColorRect.new()
	_camera_look.set_anchors_preset(Control.PRESET_FULL_RECT)
	_camera_look.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var look: ShaderMaterial = ShaderMaterial.new()
	look.shader = load(CAMERA_SHADER) as Shader
	_camera_look.material = look
	_camera_look.visible = false
	_layer.add_child(_camera_look)
	for is_top: bool in [true, false]:
		var bar: ColorRect = ColorRect.new()
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.anchor_right = 1.0
		bar.anchor_top = 0.0 if is_top else 1.0 - BAR_SHARE
		bar.anchor_bottom = BAR_SHARE if is_top else 1.0
		_layer.add_child(bar)
		_bars.append(bar)
	_black = ColorRect.new()
	_black.color = Color(0.0, 0.0, 0.0, 0.0)
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_black)
	_title = _make_label(TITLE_SIZE, &"title_black", Color(1.0, 0.93, 0.76), 0.60)
	_subtitle = _make_label(SUBTITLE_SIZE, &"ui_bold", Color(0.9, 0.93, 1.0), 0.73)
	_camera_label = _make_label(CAMERA_LABEL_SIZE, &"ui_bold", Color(0.93, 1.0, 0.95), BAR_SHARE + 0.02)
	_camera_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_camera_label.offset_right = -CAMERA_LABEL_MARGIN
	_camera_label.visible = false
	_hint = _make_label(18, &"ui", Color(1.0, 1.0, 1.0, 0.55), 0.935)


func _make_label(font_size: int, font: StringName, color: Color, at: float) -> Label:
	var label: Label = Label.new()
	label.anchor_right = 1.0
	label.anchor_top = at
	label.anchor_bottom = at
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override(&"font", UIManager.get_font(font))
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_constant_override(&"outline_size", 8)
	label.add_theme_color_override(&"font_outline_color", Color(0.0, 0.0, 0.0, 0.75))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(label)
	return label


## A short black (shortcuts, doors into another place): dark, action(), light again. The player stands still.
func blink(action: Callable) -> void:
	if _blink == null:
		var layer: CanvasLayer = CanvasLayer.new()
		layer.name = "Blink"
		layer.layer = LAYER
		add_child(layer)
		_blink = ColorRect.new()
		_blink.color = Color(0.0, 0.0, 0.0, 0.0)
		_blink.set_anchors_preset(Control.PRESET_FULL_RECT)
		_blink.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(_blink)
	stage.lock_input(&"blink", true)
	var tween: Tween = create_tween()
	tween.tween_property(_blink, ^"color:a", 1.0, BLINK_S)
	tween.tween_callback(action)
	tween.tween_interval(BLINK_S * 0.5)
	tween.tween_callback(stage.lock_input.bind(&"blink", false))
	tween.tween_property(_blink, ^"color:a", 0.0, BLINK_S)


func is_playing() -> bool:
	return _index >= 0


## Plays a list of shots; done() at the end. An empty list calls done() at once.
func play(list: Array[SceneShot], done: Callable) -> void:
	if is_playing():
		stop()
	if list.is_empty():
		if done.is_valid():
			done.call()
		return
	stage.tools.close_view()
	_shots = list
	_done = done
	_layer.visible = true
	_hint.text = tr("STAGE_SCENE_SKIP").format({"key": GameState.get_action_prompt(&"jump")})
	stage.lock_input(&"scene", true)
	stage.world.prompts.visible = false
	_show_hud(false)
	RadioSystem.dialogue_finished.connect(_on_dialogue_finished)
	started.emit()
	_start_shot(0)


## Ends the scene now without done() (mission left, checkpoint).
func stop() -> void:
	if not is_playing():
		return
	_index = -1
	_shots = []
	_layer.visible = false
	_black.color.a = 0.0
	if RadioSystem.dialogue_finished.is_connected(_on_dialogue_finished):
		RadioSystem.dialogue_finished.disconnect(_on_dialogue_finished)
	camera.current = false
	var world: GameWorld = stage.world
	world.prompts.visible = true
	_show_hud(true)
	if world.driving:
		world.car.set_controlled(true)
	else:
		world.player.camera.make_current()
	stage.lock_input(&"scene", false)
	finished.emit()


## The map, the panels and the marks go away for the scene; subtitles and the pause menu stay.
func _show_hud(on: bool) -> void:
	if on:
		for layer: CanvasLayer in _hidden:
			if is_instance_valid(layer):
				layer.visible = true
		_hidden.clear()
		return
	for node: Node in stage.world.find_children("*", "CanvasLayer", true, false):
		var layer: CanvasLayer = node as CanvasLayer
		if layer.visible and layer != _layer and layer.layer <= HIDE_UP_TO_LAYER and not layer is StageHud:
			layer.visible = false
			_hidden.append(layer)


## Goes on to the next shot (Space / E, the bot).
func skip_shot() -> void:
	if not is_playing() or _age_s < MIN_SHOT_S:
		return
	if _waits_for != &"":
		_waits_for = &""
		RadioSystem.drop_dialogues()
	_next()


## Ends the whole scene; its last action and done() still happen.
func skip_all() -> void:
	while is_playing():
		_age_s = MIN_SHOT_S
		skip_shot()


func _start_shot(index: int) -> void:
	_index = index
	_age_s = 0.0
	var shot: SceneShot = _shots[index]
	var base: Vector3 = stage.place_position(shot.from_place)
	_from = base + shot.from_offset
	_to = base + shot.to_offset if shot.to_offset.is_finite() else _from
	if shot.camera_id != &"" and CameraSystem.has_world_pose(shot.camera_id):
		_from = CameraSystem.get_point_position(shot.camera_id)
		_to = _from
	_camera_look.visible = shot.camera_id != &""
	_camera_label.visible = _camera_look.visible
	if _camera_look.visible:
		_camera_label.text = "%s\n%s" % [CameraSystem.get_screen_name(shot.camera_id), tr(shot.camera_note_key)]
	_look_id = shot.look_place
	camera.fov = shot.fov
	_title.text = tr(shot.title_key) if not shot.title_key.is_empty() else ""
	_subtitle.text = tr(shot.subtitle_key) if not shot.subtitle_key.is_empty() else ""
	if shot.action.is_valid():
		shot.action.call()
	_update_camera()
	camera.make_current()
	_waits_for = &""
	if shot.dialogue_id != &"":
		_waits_for = shot.dialogue_id
		RadioSystem.play_dialogue(shot.dialogue_id, shot.channel)
	shot_started.emit(index)


func _on_dialogue_finished(dialogue_id: StringName) -> void:
	if dialogue_id == _waits_for:
		_waits_for = &""


func _next() -> void:
	if _index + 1 < _shots.size():
		_start_shot(_index + 1)
		return
	var done: Callable = _done
	_done = Callable()
	stop()
	if done.is_valid():
		done.call()


func _update_camera() -> void:
	var shot: SceneShot = _shots[_index]
	var length: float = maxf(shot.seconds, 0.1)
	var t: float = smoothstep(0.0, 1.0, clampf(_age_s / length, 0.0, 1.0))
	var at: Vector3 = _from.lerp(_to, t)
	var look: Vector3 = stage.place_position(_look_id) + shot.look_offset
	if at.distance_to(look) < 0.1:
		look += Vector3.FORWARD
	camera.global_position = at
	var way: Vector3 = (look - at).normalized()
	camera.look_at(look, Vector3.UP if absf(way.y) < 0.98 else Vector3.FORWARD)


func _process(delta: float) -> void:
	if not is_playing():
		return
	_age_s += delta
	var shot: SceneShot = _shots[_index]
	_update_camera()
	var bar: float = clampf((_age_s if _index == 0 else BAR_S) / BAR_S, 0.0, 1.0)
	_bars[0].anchor_bottom = BAR_SHARE * bar
	_bars[1].anchor_top = 1.0 - BAR_SHARE * bar
	_black.color.a = clampf(1.0 - _age_s / FADE_S, 0.0, 1.0) if shot.fade_in else 0.0
	_title.modulate.a = clampf(minf(_age_s / 0.8, (shot.seconds - _age_s) / 0.6), 0.0, 1.0)
	_subtitle.modulate.a = _title.modulate.a
	if Input.is_action_just_pressed(&"jump") or Input.is_action_just_pressed(&"interact"):
		skip_shot()
		return
	_skip_held_s = _skip_held_s + delta if Input.is_action_pressed(&"pause") else 0.0
	if _skip_held_s >= HOLD_SKIP_S:
		_skip_held_s = 0.0
		skip_all()
		return
	if _age_s >= shot.seconds and _waits_for == &"":
		_next()
