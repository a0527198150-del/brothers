class_name StageHud
extends CanvasLayer
## HUD of MissionStage: the objective marker with its distance (held at the screen edge when it is behind you), guards'
## suspicion and marks, meters (tail, listening, search), the time limit, short lines, the choice panel, the views of
## the binoculars and the evidence camera, and a fade.

const LAYER: int = 17
const EDGE_M: float = 60.0
const MARKER_R: float = 11.0
const MARKER_HIDE_M: float = 2.2
const GOLD: Color = Color(1.0, 0.8, 0.3)
const DARK: Color = Color(0.03, 0.04, 0.06, 0.78)
const CALM: Color = Color(0.92, 0.94, 0.97)
const WARN: Color = Color(1.0, 0.72, 0.2)
const ALARM: Color = Color(1.0, 0.33, 0.26)
const BLUE: Color = Color(0.42, 0.68, 1.0)
const TOAST_S: float = 3.6
const FADE_S: float = 0.5
const GUARD_SHOW_M: float = 40.0
const METER_SIZE: Vector2 = Vector2(320.0, 14.0)
const PHOTO_FLASH_S: float = 0.22
const BINOCULAR_SHADER: String = """
shader_type canvas_item;
uniform float aspect = 1.78;
void fragment() {
	vec2 p = vec2((UV.x - 0.5) * aspect, UV.y - 0.5);
	float d = min(length(p - vec2(0.27, 0.0)), length(p + vec2(0.27, 0.0)));
	COLOR = vec4(0.0, 0.0, 0.0, smoothstep(0.42, 0.455, d));
}
"""

var stage: MissionStage = null
var canvas: Control = null
var choice: ChoicePanel = null
var toast_label: Label = null
var fade_rect: ColorRect = null
var binocular_mask: ColorRect = null

var _toast_s: float = 0.0
var _flash_s: float = 0.0
var _photo_text_s: float = 0.0
var _photo_text: String = ""
var _sound: AudioStreamPlayer = null
var _clatter: AudioStreamPlayer3D = null
var _font: Font = null
var _fade_tween: Tween = null

static var _streams: Dictionary = {}


func setup(owner_stage: MissionStage) -> void:
	stage = owner_stage
	layer = LAYER
	_font = UIManager.get_font(&"ui_bold")
	binocular_mask = ColorRect.new()
	binocular_mask.set_anchors_preset(Control.PRESET_FULL_RECT)
	binocular_mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader: Shader = Shader.new()
	shader.code = BINOCULAR_SHADER
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = shader
	binocular_mask.material = material
	binocular_mask.visible = false
	add_child(binocular_mask)
	canvas = Control.new()
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(_draw_canvas)
	add_child(canvas)
	toast_label = Label.new()
	toast_label.anchor_right = 1.0
	toast_label.anchor_top = 0.17
	toast_label.anchor_bottom = 0.17
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.add_theme_font_override(&"font", _font)
	toast_label.add_theme_font_size_override(&"font_size", 26)
	toast_label.add_theme_constant_override(&"outline_size", 7)
	toast_label.add_theme_color_override(&"font_outline_color", Color(0.0, 0.0, 0.0, 0.8))
	toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(toast_label)
	choice = ChoicePanel.new()
	add_child(choice)
	choice.setup(stage)
	fade_rect = ColorRect.new()
	fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade_rect)
	_sound = AudioStreamPlayer.new()
	_sound.bus = Constants.BUS_UI
	add_child(_sound)
	_clatter = AudioStreamPlayer3D.new()
	_clatter.bus = Constants.BUS_SFX
	_clatter.max_distance = 40.0
	stage.add_child(_clatter)
	stage.tools.view_changed.connect(_on_view_changed)
	stage.tools.photo_taken.connect(_on_photo_taken)


## A short line under the top of the screen (already translated).
func toast(text: String) -> void:
	toast_label.text = text
	_toast_s = TOAST_S


func clear() -> void:
	choice.close()


## Black, callback(), and back.
func fade(callback: Callable) -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(fade_rect, ^"color:a", 1.0, FADE_S)
	_fade_tween.tween_callback(callback)
	_fade_tween.tween_interval(0.35)
	_fade_tween.tween_property(fade_rect, ^"color:a", 0.0, FADE_S)


func play_pickup() -> void:
	_play(&"pickup")


func play_clatter(at: Vector3) -> void:
	_clatter.global_position = at
	_clatter.stream = _get_stream(&"clatter")
	_clatter.play()


func _play(sound_id: StringName) -> void:
	_sound.stream = _get_stream(sound_id)
	_sound.play()


func _on_view_changed() -> void:
	binocular_mask.visible = stage.tools.view == PlayerTools.View.BINOCULARS and not stage.combat.is_there()


func _on_photo_taken(ids: Array[StringName]) -> void:
	if stage.combat.is_there():
		return
	_flash_s = PHOTO_FLASH_S
	_play(&"shutter")
	_photo_text = tr("STAGE_PHOTO_GOOD" if not ids.is_empty() else "STAGE_PHOTO_NOTHING")
	_photo_text_s = 1.6


func _process(delta: float) -> void:
	_toast_s = maxf(0.0, _toast_s - delta)
	_flash_s = maxf(0.0, _flash_s - delta)
	_photo_text_s = maxf(0.0, _photo_text_s - delta)
	toast_label.modulate.a = clampf(_toast_s / 0.4, 0.0, 1.0)
	if binocular_mask.visible and canvas.size.y > 0.0:
		(binocular_mask.material as ShaderMaterial).set_shader_parameter(&"aspect", canvas.size.x / canvas.size.y)
	canvas.queue_redraw()


# --- Drawing --------------------------------------------------------------------------------------------------------------------

func _draw_canvas() -> void:
	if stage == null or stage.world == null or stage.scenes.is_playing():
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	match stage.tools.view if not stage.combat.is_there() else PlayerTools.View.NONE:
		PlayerTools.View.BINOCULARS:
			_draw_binoculars()
		PlayerTools.View.CAMERA:
			_draw_viewfinder()
	_draw_guards(camera)
	_draw_objective(camera)
	_draw_offers(camera)
	_draw_meters()
	_draw_timer()
	if _flash_s > 0.0:
		canvas.draw_rect(Rect2(Vector2.ZERO, canvas.size), Color(1.0, 1.0, 1.0, _flash_s / PHOTO_FLASH_S * 0.8))


func _text(text: String, at: Vector2, font_size: int, color: Color) -> void:
	var width: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var from: Vector2 = at - Vector2(width * 0.5, 0.0)
	canvas.draw_string_outline(_font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, Color(0.0, 0.0, 0.0, 0.85))
	canvas.draw_string(_font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _draw_objective(camera: Camera3D) -> void:
	var point: Variant = stage.get_objective_point()
	if point == null:
		return
	var world_at: Vector3 = (point as Vector3) + Vector3.UP * 2.1
	var from: Vector3 = stage.world.get_player_position()
	var meters: float = Vector2(world_at.x - from.x, world_at.z - from.z).length()
	if meters < MARKER_HIDE_M:
		return
	var at: Vector2 = _screen_point(camera, world_at)
	var s: float = MARKER_R
	var diamond: PackedVector2Array = PackedVector2Array([at + Vector2(0, -s * 1.35), at + Vector2(s, 0), at + Vector2(0, s * 1.35), at + Vector2(-s, 0)])
	var rim: PackedVector2Array = PackedVector2Array([at + Vector2(0, -s * 1.35 - 4), at + Vector2(s + 3, 0), at + Vector2(0, s * 1.35 + 4), at + Vector2(-s - 3, 0)])
	canvas.draw_colored_polygon(rim, DARK)
	canvas.draw_colored_polygon(diamond, GOLD)
	_text(tr("STAGE_METERS").format({"m": roundi(meters)}), at + Vector2(0.0, 36.0), 18, CALM)


## On the screen, or pulled to its edge when it is outside or behind.
func _screen_point(camera: Camera3D, world_at: Vector3) -> Vector2:
	var size: Vector2 = canvas.size
	var is_behind: bool = camera.is_position_behind(world_at)
	var at: Vector2 = camera.unproject_position(world_at)
	var inside: Rect2 = Rect2(Vector2(EDGE_M, EDGE_M), size - Vector2(EDGE_M, EDGE_M) * 2.0)
	if not is_behind and inside.has_point(at):
		return at
	var middle: Vector2 = size * 0.5
	var way: Vector2 = at - middle
	if is_behind:
		way = -way
	if way.length() < 1.0:
		way = Vector2.DOWN
	var scale_x: float = (inside.size.x * 0.5) / maxf(absf(way.x), 0.001)
	var scale_y: float = (inside.size.y * 0.5) / maxf(absf(way.y), 0.001)
	return middle + way * minf(scale_x, scale_y)


## White marks over people with something to tell (MissionOffers).
func _draw_offers(camera: Camera3D) -> void:
	for offer: Dictionary in stage.offers.get_heads():
		var head: Vector3 = offer["at"] as Vector3
		var distance: float = camera.global_position.distance_to(head)
		if distance > 55.0 or camera.is_position_behind(head):
			continue
		var at: Vector2 = camera.unproject_position(head)
		var r: float = clampf(260.0 / distance, 7.0, 20.0)
		canvas.draw_circle(at, r + 3.0, DARK)
		match offer["kind"] as StringName:
			MissionData.OFFER_SPY:
				MapIcons.draw_basketball(canvas, at, r)
			MissionData.OFFER_PARTNER, MissionData.OFFER_NOTE, MissionData.OFFER_AUTO:
				MapIcons.draw_star(canvas, at, r, GOLD)
			MissionData.OFFER_BADGE:
				MapIcons.draw_marker(canvas, MapMarkers.KIND_PARTNER, at, r, "", _font)
			_:
				MapIcons.draw_exclamation(canvas, at, r * 0.8)


func _draw_guards(camera: Camera3D) -> void:
	for guard: GuardBehaviour in stage.get_guards():
		var head: Vector3 = guard.actor.global_position + Vector3.UP * 2.15
		var is_marked: bool = stage.marked.has(guard.entry.id) and not guard.is_hidden
		var distance: float = camera.global_position.distance_to(head)
		if camera.is_position_behind(head) or (guard.is_hidden) or (not is_marked and distance > GUARD_SHOW_M):
			continue
		var at: Vector2 = camera.unproject_position(head)
		if is_marked:
			var tri: PackedVector2Array = PackedVector2Array([at + Vector2(-8, -16), at + Vector2(8, -16), at + Vector2(0, -4)])
			canvas.draw_primitive(tri, PackedColorArray([ALARM if guard.state == GuardBehaviour.State.ALARM else WARN]), PackedVector2Array())
		if guard.suspicion <= 0.02 or guard.state == GuardBehaviour.State.ALARM:
			continue
		var color: Color = CALM.lerp(WARN, clampf(guard.suspicion * 2.0, 0.0, 1.0)) if guard.suspicion < 0.5 else WARN.lerp(ALARM, guard.suspicion * 2.0 - 1.0)
		canvas.draw_arc(at + Vector2(0, -32), 12.0, 0.0, TAU, 24, DARK, 7.0)
		canvas.draw_arc(at + Vector2(0, -32), 12.0, -PI * 0.5, -PI * 0.5 + TAU * guard.suspicion, 24, color, 5.0)


func _draw_meters() -> void:
	var y: float = 96.0
	for source: StageBehaviour in stage.get_meters():
		var tail: TailBehaviour = source as TailBehaviour
		if tail != null and stage.current_step_target() == tail.entry.id:
			var color: Color = CALM.lerp(ALARM, tail.suspicion)
			_bar(tr("STAGE_METER_TAIL"), tail.suspicion, color, y)
			y += 46.0
			if tail.lost_left_s < TailBehaviour.LOST_S:
				_text(tr("STAGE_METER_TOO_FAR").format({"s": ceili(tail.lost_left_s)}), Vector2(canvas.size.x * 0.5, y + 8.0), 22, ALARM)
				y += 34.0
		var listening: ListenBehaviour = source as ListenBehaviour
		if listening != null and stage.current_step_target() == listening.entry.id:
			_bar(tr("STAGE_METER_LISTEN"), listening.progress, BLUE, y)
			y += 46.0
	if not stage.chase.circle.is_empty():
		_text(tr("STAGE_METER_SEARCH").format({"s": ceili(float(stage.chase.circle["left_s"]))}), Vector2(canvas.size.x * 0.5, y + 8.0), 22, WARN)


func _bar(label: String, share: float, color: Color, y: float) -> void:
	var at: Vector2 = Vector2((canvas.size.x - METER_SIZE.x) * 0.5, y)
	canvas.draw_rect(Rect2(at - Vector2(3, 3), METER_SIZE + Vector2(6, 6)), DARK)
	canvas.draw_rect(Rect2(at + Vector2(METER_SIZE.x * (1.0 - clampf(share, 0.0, 1.0)), 0.0), Vector2(METER_SIZE.x * clampf(share, 0.0, 1.0), METER_SIZE.y)), color)
	_text(label, at + Vector2(METER_SIZE.x * 0.5, -9.0), 18, CALM)


func _draw_timer() -> void:
	var step: MissionStep = MissionManager.get_current_step()
	var runner: MissionStepRunner = MissionManager.get_runner()
	if step == null or runner == null or step.timer_key.is_empty() or step.time_limit_s <= 0.0 or not step.answers.is_empty():
		return
	var left: float = maxf(0.0, step.time_limit_s - runner.elapsed_s)
	var seconds: int = ceili(left)
	@warning_ignore("integer_division")
	var clock: String = "%d:%02d" % [seconds / 60, seconds % 60]
	var color: Color = CALM if left > 15.0 else ALARM
	_text(tr(step.timer_key), Vector2(canvas.size.x * 0.5, 34.0), 18, CALM)
	_text(clock, Vector2(canvas.size.x * 0.5, 66.0), 34, color)


func _draw_binoculars() -> void:
	var middle: Vector2 = canvas.size * 0.5
	for side: float in [-1.0, 1.0]:
		canvas.draw_line(middle + Vector2(side * 16.0, 0.0), middle + Vector2(side * 46.0, 0.0), Color(0.85, 1.0, 0.88, 0.8), 2.0)
		canvas.draw_line(middle + Vector2(0.0, side * 16.0), middle + Vector2(0.0, side * 34.0), Color(0.85, 1.0, 0.88, 0.8), 2.0)
	_text(tr("STAGE_BINOCULARS_HELP").format({"mark": GameState.get_action_prompt(&"mark"), "close": GameState.get_action_prompt(&"binoculars")}),
		Vector2(middle.x, canvas.size.y - 40.0), 19, CALM)


func _draw_viewfinder() -> void:
	var size: Vector2 = canvas.size
	var frame: Rect2 = Rect2(size * 0.12, size * 0.76)
	var color: Color = Color(1.0, 1.0, 1.0, 0.85)
	var arm: float = 44.0
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		var at: Vector2 = frame.position + frame.size * corner
		canvas.draw_line(at, at + Vector2(arm * (1.0 - 2.0 * corner.x), 0.0), color, 3.0)
		canvas.draw_line(at, at + Vector2(0.0, arm * (1.0 - 2.0 * corner.y)), color, 3.0)
	canvas.draw_arc(size * 0.5, 22.0, 0.0, TAU, 24, color, 2.0)
	canvas.draw_circle(frame.position + Vector2(20.0, 22.0), 6.0, ALARM)
	_text(tr("STAGE_CAMERA_HELP").format({"close": GameState.get_action_prompt(&"evidence_camera")}), Vector2(size.x * 0.5, frame.end.y + 34.0), 19, CALM)
	if _photo_text_s > 0.0:
		_text(_photo_text, Vector2(size.x * 0.5, frame.position.y + 44.0), 26, GOLD)


# --- Small synthesized sounds ------------------------------------------------------------------------------------------------------------

static func _get_stream(sound_id: StringName) -> AudioStreamWAV:
	if _streams.has(sound_id):
		return _streams[sound_id] as AudioStreamWAV
	const RATE: int = 22050
	var seconds: float = {&"pickup": 0.16, &"shutter": 0.13, &"clatter": 0.55}.get(sound_id, 0.1)
	var count: int = int(seconds * RATE)
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(count * 2)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(sound_id)
	for i: int in count:
		var time_s: float = float(i) / float(RATE)
		var t: float = time_s / seconds
		var value: float = 0.0
		match sound_id:
			&"pickup":
				value = (sin(TAU * lerpf(520.0, 900.0, t) * time_s) * 0.5 + rng.randf_range(-0.12, 0.12)) * pow(1.0 - t, 1.6)
			&"shutter":
				var click: float = 1.0 if t < 0.12 or (t > 0.55 and t < 0.68) else 0.08
				value = rng.randf_range(-1.0, 1.0) * click * (1.0 - t) * 0.7
			_:
				for hit: int in 4:
					var from: float = float(hit) * 0.13
					if time_s >= from:
						var age: float = time_s - from
						value += sin(TAU * (1750.0 + 260.0 * float(hit)) * age) * exp(-age * 34.0) * (0.7 - 0.14 * float(hit))
						value += rng.randf_range(-0.3, 0.3) * exp(-age * 70.0)
		bytes.encode_s16(i * 2, int(clampf(value, -1.0, 1.0) * 22000.0))
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = bytes
	_streams[sound_id] = stream
	return stream
