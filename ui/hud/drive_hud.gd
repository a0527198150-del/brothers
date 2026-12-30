class_name DriveHud
extends CanvasLayer
## What the driver sees while he drives: the speedometer with gear, siren, damage and flat tyres (above the minimap), the
## computer's plate card, and the meter of what is going on - a chase (is he getting away, heat), a tail (distance
## and suspicion) or a race (place, lap, time). Everything is drawn by three small canvas items, so it costs a
## handful of draw calls; numbers are drawn separately from Hebrew words.

const LAYER_INDEX: int = 17
const DIAL_SIZE: Vector2 = Vector2(210.0, 210.0)
const EDGE: float = 22.0
## Height of the round minimap in the bottom right corner with its margin: the dial stands on it.
const MAP_HEIGHT: float = 192.0
const NAVY: Color = Color(0.043, 0.075, 0.145, 0.78)
const SILVER: Color = Color(0.78, 0.8, 0.84)
const DIM: Color = Color(0.5, 0.55, 0.62)
const GOLD: Color = Color(0.92, 0.72, 0.28)
const RED: Color = Color(0.95, 0.25, 0.2)
const GREEN: Color = Color(0.3, 0.85, 0.42)
const ORANGE: Color = Color(1.0, 0.58, 0.12)
const BLUE: Color = Color(0.3, 0.55, 1.0)
const CARD_S: float = 7.0
const REFRESH_S: float = 0.1
const BEEP_OK: String = "res://audio/sfx/computer_ok.wav"
const BEEP_ALERT: String = "res://audio/sfx/computer_alert.wav"

var source: VehicleWorld = null
## The race the player drives in (set by whoever runs it), null = none.
var race: RaceCourse = null
var dial: Dial = null
var meter: Meter = null
var card: PlateCard = null
var _refresh_s: float = 0.0
var _beep: AudioStreamPlayer = null


## Round speedometer: the face is one quad with a shader, the numbers stand on it.
class Dial:
	extends Control
	const FACE_SHADER: String = "res://shaders/ui_speed_dial.gdshader"
	const RPM_FULL: float = 6200.0
	var speed: float = 0.0
	var top: float = 160.0
	var gear: int = 1
	var rpm: float = 0.0
	var siren: bool = false
	var tone_text: String = ""
	var stage: int = 0
	var flats: int = 0
	var lights_off: bool = false
	var blink: float = 0.0
	var bold: Font = null
	var title: Font = null
	var small: Font = null
	var _face: ColorRect = null
	var _paint: ShaderMaterial = null

	func _ready() -> void:
		_face = ColorRect.new()
		_face.name = "Face"
		_face.show_behind_parent = true
		_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_paint = ShaderMaterial.new()
		_paint.shader = load(FACE_SHADER) as Shader
		_face.material = _paint
		add_child(_face)

	func get_step() -> int:
		return 20 if top <= 200.0 else 40

	## The face follows the values (called with every refresh).
	func paint_face() -> void:
		var t: float = clampf(speed / top, 0.0, 1.0)
		_paint.set_shader_parameter(&"value", t)
		_paint.set_shader_parameter(&"rpm", clampf(rpm / RPM_FULL, 0.0, 1.0))
		_paint.set_shader_parameter(&"top_speed", top)
		_paint.set_shader_parameter(&"tick_step", float(get_step()))
		_paint.set_shader_parameter(&"arc_color", SILVER.lerp(ORANGE, smoothstep(0.6, 0.85, t)).lerp(RED, smoothstep(0.85, 1.0, t)))
		_paint.set_shader_parameter(&"siren", 1.0 if siren else 0.0)
		_paint.set_shader_parameter(&"phase", fmod(blink, 0.5) * 2.0)

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = size.x * 0.5 - 6.0
		if stage > 0 or flats > 0:
			_draw_damage(c + Vector2(0.0, -58.0))
		_center(title, str(roundi(speed)), c + Vector2(0.0, -4.0), 52, Color.WHITE)
		_center(bold, "R" if gear < 0 else str(gear), c + Vector2(0.0, 58.0), 24, GOLD)
		var step: int = get_step() * 2
		var v: int = 0
		while v <= int(top):
			_center(small, str(v), c + Vector2.from_angle(lerpf(PI * 0.75, PI * 2.25, float(v) / top)) * (r - 37.0), 13, DIM)
			v += step
		_center(small, tr("DRIVE_KMH"), c + Vector2(0.0, 30.0), 14, DIM)
		if siren:
			_center(small, tone_text, c + Vector2(0.0, 82.0), 13, SILVER)
		elif lights_off:
			_center(small, tr("DRIVE_LIGHTS_OFF"), c + Vector2(0.0, 82.0), 13, ORANGE)

	## A small car with its hurt: colour by stage, flat wheels in red.
	func _draw_damage(at: Vector2) -> void:
		var paint: Color = [SILVER, SILVER, GOLD, ORANGE, RED][clampi(stage, 0, 4)]
		if stage >= 4 and fmod(blink, 0.8) < 0.4:
			paint = Color(RED, 0.4)
		draw_rect(Rect2(at + Vector2(-15.0, -7.0), Vector2(30.0, 14.0)), paint, false, 2.0)
		draw_rect(Rect2(at + Vector2(-7.0, -5.0), Vector2(13.0, 10.0)), Color(paint, 0.35))
		for i: int in 4:
			var w: Vector2 = at + Vector2(-9.0 if i % 2 == 0 else 9.0, -10.0 if i < 2 else 10.0)
			draw_rect(Rect2(w - Vector2(4.0, 1.5), Vector2(8.0, 3.0)), RED if i < flats else SILVER)

	func _center(font: Font, text: String, at: Vector2, font_size: int, color: Color) -> void:
		var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		draw_string(font, at + Vector2(-width * 0.5, float(font_size) * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


## The bar at the top centre: chase, tail or race.
class Meter:
	extends Control
	var mode: StringName = &""
	var ratio: float = 0.0
	var second: float = 0.0
	var label: String = ""
	var value: String = ""
	var unit: String = ""
	var note: String = ""
	var color: Color = SILVER
	var stars: int = 0
	var blink: float = 0.0
	var bold: Font = null
	var small: Font = null

	func _draw() -> void:
		if mode == &"":
			return
		draw_rect(Rect2(Vector2.ZERO, size), NAVY)
		draw_rect(Rect2(Vector2(size.x - 4.0, 0.0), Vector2(4.0, size.y)), color)
		_right(bold, label, Vector2(size.x - 18.0, 25.0), 19, Color.WHITE)
		if not value.is_empty():
			var x0: float = 16.0
			if not unit.is_empty():
				draw_string(small, Vector2(x0, 25.0), unit, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, DIM)
				x0 += small.get_string_size(unit, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 5.0
			draw_string(bold, Vector2(x0, 26.0), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, color)
		if mode == &"race":
			_right(small, note, Vector2(size.x - 18.0, 47.0), 15, DIM)
			return
		# The bar fills from the right (Hebrew).
		var bar: Rect2 = Rect2(16.0, 36.0, size.x - 34.0, 8.0)
		draw_rect(bar, Color(1, 1, 1, 0.13))
		var w: float = bar.size.x * clampf(ratio, 0.0, 1.0)
		draw_rect(Rect2(bar.end.x - w, bar.position.y, w, bar.size.y), color)
		if mode == &"tail":
			# Second bar: the distance with the good band marked.
			var line: Rect2 = Rect2(16.0, 52.0, size.x - 34.0, 4.0)
			draw_rect(line, Color(1, 1, 1, 0.13))
			draw_rect(Rect2(line.end.x - line.size.x * 0.68, line.position.y, line.size.x * 0.45, line.size.y), Color(GREEN, 0.45))
			var x: float = line.end.x - line.size.x * clampf(second, 0.0, 1.0)
			draw_rect(Rect2(x - 2.5, line.position.y - 4.0, 5.0, 12.0), Color.WHITE)
		for i: int in stars:
			draw_rect(Rect2(20.0 + 14.0 * float(i), 54.0, 9.0, 5.0), ORANGE if stars < 4 else RED)
		if not note.is_empty():
			_right(small, note, Vector2(size.x - 18.0, 61.0 if mode == &"chase" else 74.0), 15, SILVER)

	func _right(font: Font, text: String, at: Vector2, font_size: int, tint: Color) -> void:
		var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		draw_string(font, at - Vector2(width, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, tint)


## The answer of the police computer: a little number plate and what it means.
class PlateCard:
	extends Control
	var plate: String = ""
	var line_a: String = ""
	var line_b: String = ""
	var line_c: String = ""
	var color: Color = GREEN
	var left_s: float = 0.0
	var waiting: bool = false
	var blink: float = 0.0
	var bold: Font = null
	var small: Font = null
	var title: Font = null

	func _draw() -> void:
		if left_s <= 0.0:
			return
		draw_rect(Rect2(Vector2.ZERO, size), NAVY)
		draw_rect(Rect2(Vector2(size.x - 4.0, 0.0), Vector2(4.0, size.y)), color)
		# The plate itself.
		var box: Rect2 = Rect2(size.x - 176.0, 14.0, 158.0, 46.0)
		draw_rect(box, Color(0.94, 0.95, 0.96))
		draw_rect(Rect2(box.position, Vector2(box.size.x, 11.0)), Color(0.1, 0.25, 0.62))
		var head: String = tr("CAR_DECAL_CITY")
		var hw: float = small.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(small, box.position + Vector2((box.size.x - hw) * 0.5, 9.0), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)
		_plate_text(box)
		if waiting:
			var dots: String = ".".repeat(1 + floori(fmod(blink * 3.0, 3.0)))
			_right(small, tr("PLATE_CHECKING") + dots, Vector2(size.x - 190.0, 42.0), 17, SILVER)
			return
		_right(bold, line_a, Vector2(size.x - 190.0, 34.0), 21, color)
		_right(small, line_b, Vector2(size.x - 190.0, 57.0), 15, SILVER)
		_right(small, line_c, Vector2(size.x - 190.0, 77.0), 15, DIM)

	## "482-ק17" as it stands on the car: digits, letter, digits from left to right, each piece drawn by itself.
	func _plate_text(box: Rect2) -> void:
		var pieces: PackedStringArray = PackedStringArray([plate.substr(0, 3), "-", plate.substr(4, 1), plate.substr(5)])
		var total: float = 0.0
		for p: String in pieces:
			total += title.get_string_size(p, HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x + 1.0
		var x: float = box.position.x + (box.size.x - total) * 0.5
		for p: String in pieces:
			draw_string(title, Vector2(x, box.end.y - 8.0), p, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, Color(0.06, 0.08, 0.14))
			x += title.get_string_size(p, HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x + 1.0

	func _right(font: Font, text: String, at: Vector2, font_size: int, tint: Color) -> void:
		var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		draw_string(font, at - Vector2(width, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, tint)


func setup(vehicle_world: VehicleWorld) -> void:
	source = vehicle_world


func _ready() -> void:
	layer = LAYER_INDEX
	var root: Control = Control.new()
	root.name = "Root"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.layout_direction = Control.LAYOUT_DIRECTION_LTR
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	dial = Dial.new()
	dial.name = "Dial"
	dial.bold = UIManager.get_font(&"ui_bold")
	dial.title = UIManager.get_font(&"title")
	dial.small = UIManager.get_font(&"ui")
	_pin(dial, root, DIAL_SIZE, 1.0, 1.0, Vector2(-4.0, -MAP_HEIGHT))
	meter = Meter.new()
	meter.name = "Meter"
	meter.bold = dial.bold
	meter.small = dial.small
	_pin(meter, root, Vector2(330.0, 84.0), 0.5, 0.0, Vector2(60.0, EDGE))
	card = PlateCard.new()
	card.name = "PlateCard"
	card.bold = dial.bold
	card.small = dial.small
	card.title = dial.title
	_pin(card, root, Vector2(430.0, 90.0), 0.5, 0.0, Vector2(60.0, EDGE + 84.0 + 10.0))
	_beep = AudioStreamPlayer.new()
	_beep.bus = Constants.BUS_UI
	add_child(_beep)
	dial.visible = false
	if source != null:
		source.plates.check_started.connect(_on_check_started)
		source.plates.checked.connect(_on_checked)


## Pins [param item] to a corner or edge: anchors, then offset toward the inside.
static func _pin(item: Control, parent: Control, item_size: Vector2, ax: float, ay: float, offset: Vector2) -> void:
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(item)
	item.anchor_left = ax
	item.anchor_right = ax
	item.anchor_top = ay
	item.anchor_bottom = ay
	item.offset_left = offset.x - item_size.x * ax
	item.offset_right = item.offset_left + item_size.x
	item.offset_top = offset.y - item_size.y * ay
	item.offset_bottom = item.offset_top + item_size.y


func _process(delta: float) -> void:
	dial.blink += delta
	meter.blink += delta
	card.blink += delta
	if card.left_s > 0.0:
		card.left_s -= delta
		if card.waiting or card.left_s <= 0.0:
			card.queue_redraw()
	_refresh_s -= delta
	if _refresh_s > 0.0:
		return
	_refresh_s = REFRESH_S
	var car: DrivableVehicle = source.get_player_car() if source != null else null
	_update_dial(car)
	_update_meter(car)


func _update_dial(car: DrivableVehicle) -> void:
	card.visible = source == null or source.stops.current == null or not source.stops.current.talking
	dial.visible = car != null and car.camera_mode != DrivableVehicle.CameraMode.COCKPIT
	if not dial.visible:
		return
	dial.speed = absf(car.get_speed_kmh())
	dial.top = ceilf(car.tuning.max_speed_kmh * 1.05 / 20.0) * 20.0
	dial.gear = car.get_gear()
	dial.rpm = car.get_rpm()
	dial.siren = car.is_siren_on()
	dial.tone_text = tr(car.get_siren_tone_key())
	dial.stage = car.get_damage_stage()
	dial.flats = car.damage.flat_count()
	dial.lights_off = car.lights_off
	dial.paint_face()
	dial.queue_redraw()


func _update_meter(car: DrivableVehicle) -> void:
	meter.note = ""
	meter.value = ""
	meter.unit = ""
	meter.stars = 0
	var was: StringName = meter.mode
	if race != null and is_instance_valid(race) and race.running and race.get_player_racer() != null:
		_show_race(car)
	elif source != null and source.chase.is_active():
		_show_chase()
	elif source != null and source.tail.active:
		_show_tail()
	else:
		meter.mode = &""
	if meter.mode != &"" or was != &"":
		meter.queue_redraw()


func _show_chase() -> void:
	var chase: ChaseDirector = source.chase
	meter.mode = &"chase"
	meter.ratio = chase.get_loss_ratio()
	meter.stars = chase.heat
	if chase.state == ChaseDirector.State.SEARCHING:
		meter.label = tr("CHASE_HUD_SEARCH")
		meter.note = tr("CHASE_HUD_SEARCH_NOTE")
		meter.color = GOLD
		meter.ratio = clampf(chase.search_s / chase.tuning.search_time_s, 0.0, 1.0)
		return
	meter.label = tr("CHASE_HUD_TITLE")
	meter.value = str(roundi(minf(chase.distance, 999.0)))
	meter.unit = tr("CHASE_HUD_METERS")
	meter.color = RED if meter.ratio > 0.7 else (ORANGE if meter.ratio > 0.4 else GREEN)
	meter.note = tr("CHASE_HUD_SEEN") if chase.seen else tr("CHASE_HUD_UNSEEN")


func _show_tail() -> void:
	var tail: TailTracker = source.tail
	meter.mode = &"tail"
	meter.ratio = tail.suspicion
	meter.second = clampf(tail.distance / 220.0, 0.0, 1.0)
	meter.label = tr("TAIL_HUD_TITLE")
	meter.value = str(roundi(minf(tail.distance, 999.0)))
	meter.unit = tr("CHASE_HUD_METERS")
	meter.color = RED if tail.suspicion > 0.75 else (ORANGE if tail.suspicion > 0.45 else GREEN)
	match tail.get_zone():
		&"near":
			meter.note = tr("TAIL_HUD_NEAR")
		&"far":
			meter.note = tr("TAIL_HUD_FAR")


func _show_race(car: DrivableVehicle) -> void:
	var me: RaceCourse.Racer = race.get_player_racer()
	meter.mode = &"race"
	meter.color = GOLD
	meter.label = tr("RACE_HUD_PLACE").format({"place": race.get_place(car if car != null else me.node), "count": race.racers.size()})
	var seconds: float = race.time_s
	meter.value = "%d:%02d" % [floori(seconds / 60.0), floori(fmod(seconds, 60.0))]
	meter.note = tr("RACE_HUD_LAP").format({"lap": me.lap, "laps": race.laps}) if race.closed else tr("RACE_HUD_GATES").format({"done": me.passed, "all": race.gates_per_race()})


# --- plates ---------------------------------------------------------------------------------------------------------

func _on_check_started(contact: VehicleRadar.Contact) -> void:
	card.plate = contact.plate
	card.waiting = true
	card.color = SILVER
	card.left_s = CARD_S
	card.queue_redraw()


func _on_checked(record: Dictionary, _vehicle_id: StringName, _by_radio: bool) -> void:
	var result: StringName = StringName(str(record["result"]))
	card.plate = str(record["plate"])
	card.waiting = false
	card.left_s = CARD_S
	card.color = GREEN if result == CriminalCars.PLATE_CLEAN else (ORANGE if result == CriminalCars.PLATE_FAKE else RED)
	card.line_a = tr(PlateRegistry.RESULT_KEYS[result])
	if result == CriminalCars.PLATE_FAMILY:
		card.line_a = tr("PLATE_FAMILY_" + String(record["family"]).to_upper())
	card.line_b = tr("PLATE_OWNER").format({"owner": str(record["owner"])})
	card.line_c = tr(VehicleCatalog.get_spec(StringName(str(record["vehicle"]))).name_key)
	if record.has("last_seen") and not str(record["last_seen"]).is_empty():
		card.line_c = tr("PLATE_LAST_SEEN").format({"street": str(record["last_seen"])})
	_beep.stream = load(BEEP_OK if result == CriminalCars.PLATE_CLEAN else BEEP_ALERT) as AudioStream
	_beep.play()
	card.queue_redraw()
