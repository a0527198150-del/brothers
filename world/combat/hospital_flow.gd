class_name HospitalFlow
extends CanvasLayer
## Nobody dies (partE §2.4): when no partner came in time the picture goes dark, a siren passes, and the officer wakes
## up at Dr. Levi's. The doctor says one line, the clock runs four hours on, the fee of the difficulty is paid from
## his own money (never more than he has), and he goes on - from the last checkpoint of the mission, or on patrol from
## the station door. By difficulty he loses only time (easy), evidence that was not brought in yet (normal), or that
## and half of the ammunition he fired (hard).

signal started
signal finished(returned_to: StringName)

enum Step { IDLE, FADING, HOSPITAL, WAKING }

const LAYER: int = 60
const FADE_S: float = 1.1
const CLOCK_S: float = 2.6
const LINES: Array[String] = ["COMBAT_LEVI_1", "COMBAT_LEVI_2", "COMBAT_LEVI_3"]
const BACK: Color = Color(0.018, 0.028, 0.05)
const GOLD: Color = Color(0.93, 0.8, 0.5)
const DIM: Color = Color(0.66, 0.71, 0.78)

var player: PlayerController = null
var world: Node = null
var step: Step = Step.IDLE
## Paid at the last visit, dollars.
var last_fee: int = 0
var last_evidence_lost: int = 0
var visits: int = 0

var _back: ColorRect = null
var _box: VBoxContainer = null
var _title: Label = null
var _line: Label = null
var _clock: Label = null
var _fee: Label = null
var _lost: Label = null
var _buttons: HBoxContainer = null
var _checkpoint: Button = null
var _patrol: Button = null
var _time: float = 0.0
var _hour_from: float = 0.0
var _in_mission: bool = false
var _input_before: bool = true
var _mouse_before: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _siren: AudioStreamPlayer = null


func _ready() -> void:
	layer = LAYER
	name = "HospitalFlow"
	var root: Control = Control.new()
	root.name = "Root"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.layout_direction = Control.LAYOUT_DIRECTION_RTL
	root.theme = UIManager.build_theme()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_back = ColorRect.new()
	_back.color = BACK
	_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_back.modulate.a = 0.0
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_back)
	_box = VBoxContainer.new()
	_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_box.grow_vertical = Control.GROW_DIRECTION_BOTH
	_box.custom_minimum_size = Vector2(760.0, 0.0)
	_box.add_theme_constant_override(&"separation", 18)
	root.add_child(_box)
	_title = _label(34, &"title", Color.WHITE)
	_line = _label(24, &"ui", GOLD)
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_clock = _label(54, &"title", Color.WHITE)
	_clock.text_direction = Control.TEXT_DIRECTION_LTR
	_fee = _label(21, &"ui_bold", DIM)
	_lost = _label(19, &"ui", DIM)
	_buttons = HBoxContainer.new()
	_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_buttons.add_theme_constant_override(&"separation", 16)
	_box.add_child(_buttons)
	_checkpoint = _button(func() -> void: leave(&"checkpoint"))
	_patrol = _button(func() -> void: leave(&"patrol"))
	_box.visible = false
	_siren = AudioStreamPlayer.new()
	_siren.bus = Constants.BUS_SIRENS
	_siren.volume_db = -16.0
	if ResourceLoader.exists(Ambulance.SIREN_PATH):
		_siren.stream = load(Ambulance.SIREN_PATH) as AudioStream
	add_child(_siren)


func setup(for_player: PlayerController, game_world: Node = null) -> void:
	player = for_player
	world = game_world
	player.gear.injury.hospital_needed.connect(start)


## True while the hospital has the screen.
func is_running() -> bool:
	return step != Step.IDLE


## Goes to the hospital (PlayerInjury.hospital_needed, or a mission).
func start() -> void:
	if is_running():
		return
	step = Step.FADING
	_time = 0.0
	visits += 1
	_in_mission = MissionManager.has_active_mission()
	_input_before = player.input_enabled
	player.input_enabled = false
	_siren.play()
	started.emit()


func _process(delta: float) -> void:
	if step == Step.IDLE:
		return
	_time += delta / maxf(Engine.time_scale, 0.05)
	match step:
		Step.FADING:
			_back.modulate.a = clampf(_time / FADE_S, 0.0, 1.0)
			if _time >= FADE_S + 0.5:
				_arrive()
		Step.HOSPITAL:
			var t: float = clampf(_time / CLOCK_S, 0.0, 1.0)
			_clock.text = _clock_text(_hour_from + CombatTuning.get_default().hospital_hours * smoothstep(0.0, 1.0, t))
			_box.modulate.a = clampf(_time * 2.0, 0.0, 1.0)
			_buttons.modulate.a = clampf((_time - CLOCK_S) * 3.0, 0.0, 1.0)
			_checkpoint.disabled = _time < CLOCK_S
			_patrol.disabled = _time < CLOCK_S
			if _time >= CLOCK_S and _time - delta < CLOCK_S:
				(_checkpoint if _checkpoint.visible else _patrol).grab_focus()
		Step.WAKING:
			_back.modulate.a = 1.0 - clampf(_time / FADE_S, 0.0, 1.0)
			if _time >= FADE_S:
				step = Step.IDLE


# Behind the dark picture: the fight is over, he is treated, time passes, the fee is paid.
func _arrive() -> void:
	step = Step.HOSPITAL
	_time = 0.0
	_siren.stop()
	_hour_from = TimeWeather.hour
	_end_fights()
	last_fee = EconomySystem.charge_hospital_fee(DifficultyRules.hospital_fee_id())
	last_evidence_lost = EvidenceLog.drop_unsecured() if DifficultyRules.hospital_loses_evidence() else 0
	if DifficultyRules.hospital_ammo_loss() > 0.0:
		player.loadout.lose_ammo(DifficultyRules.hospital_ammo_loss())
	_pass_time(CombatTuning.get_default().hospital_hours)
	player.revive(player.health.max_health)
	player.gear.injury.down_left_s = 0.0
	_title.text = tr("COMBAT_HOSPITAL_TITLE")
	_line.text = tr(LINES[(visits - 1) % LINES.size()])
	_fee.text = tr("COMBAT_HOSPITAL_FREE") if last_fee <= 0 else tr("COMBAT_HOSPITAL_FEE").format({"money": "$" + ArmoryScreen._thousands(last_fee)})
	_lost.text = tr("COMBAT_HOSPITAL_LOST").format({"count": str(last_evidence_lost)}) if last_evidence_lost > 0 else ""
	_lost.visible = last_evidence_lost > 0
	_checkpoint.visible = _in_mission
	_checkpoint.text = tr("COMBAT_HOSPITAL_CHECKPOINT")
	_patrol.text = tr("COMBAT_HOSPITAL_PATROL" if _in_mission else "COMBAT_HOSPITAL_LEAVE")
	_box.visible = true
	_mouse_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Out of the hospital: &"checkpoint" (the mission goes on from there) or &"patrol".
func leave(to: StringName) -> void:
	if step != Step.HOSPITAL:
		return
	var place: StringName = to if _in_mission else &"patrol"
	if place == &"checkpoint" and not MissionManager.retry_from_checkpoint():
		place = &"patrol"
	if place == &"patrol":
		if _in_mission:
			MissionManager.abandon_mission()
		_put_at_station_door()
	_box.visible = false
	step = Step.WAKING
	_time = 0.0
	player.input_enabled = _input_before
	Input.mouse_mode = _mouse_before
	CombatBus.get_bus().hospital_visit.emit(last_fee, place)
	finished.emit(place)


func _put_at_station_door() -> void:
	if world == null or not world.has_method(&"has_location"):
		return
	if bool(world.call(&"has_location", &"loc_station_door")):
		player.global_position = (world.call(&"get_location", &"loc_station_door") as Transform3D).origin + Vector3.UP * 0.3
		player.velocity = Vector3.ZERO


func _end_fights() -> void:
	for node: Node in player.get_tree().get_nodes_in_group(Suspect.GROUP):
		var suspect: Suspect = node as Suspect
		if suspect != null and suspect.mode == Suspect.Mode.FIGHT:
			suspect.start_escape()
	CombatState.reset()


static func _pass_time(hours: float) -> void:
	# Through advance_time, so days, salaries and the lab see every hour go by.
	var seconds_per_hour: float = Constants.REAL_SECONDS_PER_GAME_HOUR
	for i: int in int(hours * 4.0):
		TimeWeather.advance_time(seconds_per_hour * 0.25)


static func _clock_text(hour: float) -> String:
	var minutes: int = int(fposmod(hour, 24.0) * 60.0)
	return "%02d:%02d" % [minutes / 60, minutes % 60]


func _label(font_size: int, font: StringName, color: Color) -> Label:
	var label: Label = Label.new()
	label.add_theme_font_override(&"font", UIManager.get_font(font))
	label.add_theme_font_size_override(&"font_size", font_size)
	label.modulate = color
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(label)
	return label


func _button(pressed: Callable) -> Button:
	var button: Button = Button.new()
	button.custom_minimum_size = Vector2(300.0, 54.0)
	button.pressed.connect(pressed)
	_buttons.add_child(button)
	return button
