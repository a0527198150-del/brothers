class_name SuspectAwareness
extends Node
## Eyes and ears of a guard (partE §1.9), child "Awareness" of a Suspect with config "guard": a 90-degree view cone
## (8 m in the dark, 25 m in the light, 40 m when the officer holds a lit torch), noises (steps, a thrown can, a door,
## a shot), and a suspicion meter. Half full: he goes to look, a yellow question mark over his head (easy and normal).
## Full: he raises the alarm for his whole group and MissionManager hears "detected". Partners never give the player
## away. Between those he walks his patrol points or looks around.

signal suspicion_changed(value: float)
signal went_to_look(at: Vector3)
signal calmed_down
signal alarmed

enum State { CALM, LOOKING, SEARCHING, ALARMED }

const INVESTIGATE_AT: float = 0.5
const LOOK_S: float = 4.0
const PATROL_WAIT_S: float = 3.5
const TURN_DEG: float = 55.0
const TURN_EVERY_S: float = 3.2
const EDGE_START: float = 0.55
const CLOSE_M: float = 4.0
const NOISE_SUSPICION: float = 0.55
const STEP_NOISE_RATE: float = 0.75
const ICON_HEIGHT_M: float = 2.25

var suspect: Suspect = null
var state: State = State.CALM
var suspicion: float = 0.0
var investigate_at: Vector3 = Vector3.ZERO

var _tuning: CombatTuning = null
var _look_s: float = 0.0
var _turn_s: float = 0.0
var _turn_side: float = 1.0
var _home: Vector3 = Vector3.ZERO
var _home_yaw: float = 0.0
var _patrol: Array[Vector3] = []
var _patrol_index: int = 0
var _wait_s: float = 0.0
var _icon: Label3D = null
var _icon_s: float = 0.0


func setup(for_suspect: Suspect) -> void:
	suspect = for_suspect
	_tuning = CombatTuning.get_default()
	_home = suspect.position
	_home_yaw = suspect.rotation.y
	if suspect.config.get("patrol") is Array:
		for point: Variant in suspect.config["patrol"] as Array:
			if point is Vector3:
				_patrol.append(point as Vector3)


func _ready() -> void:
	_home = suspect.global_position
	var facing: Vector3 = suspect.get_facing()
	_home_yaw = atan2(-facing.x, -facing.z)
	CombatBus.get_bus().noise_made.connect(_on_noise)
	_icon = Label3D.new()
	_icon.name = "Suspicion"
	_icon.text = "?"
	_icon.font = UIManager.get_font(&"title")
	_icon.font_size = 96
	_icon.outline_size = 18
	_icon.pixel_size = 0.0042
	_icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_icon.modulate = Color(1.0, 0.82, 0.2)
	_icon.outline_modulate = Color(0.1, 0.09, 0.05, 0.9)
	_icon.position = Vector3(0.0, ICON_HEIGHT_M, 0.0)
	_icon.visible = false
	suspect.add_child(_icon)


func _exit_tree() -> void:
	if CombatBus.get_bus().noise_made.is_connected(_on_noise):
		CombatBus.get_bus().noise_made.disconnect(_on_noise)


func is_alarmed() -> bool:
	return state == State.ALARMED


## One think while the guard is calm or looks around (Suspect calls it on its AILod timer).
func think(delta: float) -> void:
	if state == State.ALARMED:
		return
	var gain: float = _sight_gain() + _step_noise_gain()
	if gain > 0.0:
		_set_suspicion(suspicion + gain * delta)
	else:
		_set_suspicion(suspicion - delta / _tuning.suspicion_decay_s)
	if suspicion >= 1.0:
		raise_alarm(suspect.get_tree().get_first_node_in_group(Suspect.PLAYER_GROUP) as Node3D)
		return
	if suspicion >= INVESTIGATE_AT and state == State.CALM:
		_start_looking(investigate_at)
	match state:
		State.LOOKING:
			if _flat(investigate_at, suspect.global_position) <= 1.4:
				state = State.SEARCHING
				_look_s = LOOK_S
			else:
				suspect.walk_to(investigate_at, float(suspect.config["walk_speed"]) * 1.25, delta)
		State.SEARCHING:
			_look_s -= delta
			_look_around(delta, 1.4)
			if _look_s <= 0.0 and suspicion < INVESTIGATE_AT:
				state = State.CALM
				calmed_down.emit()
				suspect.steering.clear()
		_:
			_walk_patrol(delta)
	_update_icon(delta)


## Seen: everybody of his group is alarmed. The mission hears "detected" with his id.
func raise_alarm(officer: Node3D) -> void:
	if state == State.ALARMED:
		return
	state = State.ALARMED
	_set_suspicion(1.0)
	_show_icon("!", Color(1.0, 0.55, 0.15), 1.6)
	alarmed.emit()
	CombatBus.get_bus().guard_alarmed.emit(suspect)
	MissionManager.report_event(&"detected", suspect.suspect_id)
	if suspect.combat.group == null:
		suspect.combat.group = CombatGroup.for_suspect(suspect)
	for member: Suspect in suspect.combat.group.get_active():
		if member != suspect and member.awareness != null:
			member.awareness.hear_alarm()
	suspect.combat.begin(officer)
	suspect.combat.group.call_others(suspect, officer)


## A comrade raised the alarm.
func hear_alarm() -> void:
	if state == State.ALARMED:
		return
	state = State.ALARMED
	suspicion = 1.0
	_show_icon("!", Color(1.0, 0.55, 0.15), 1.2)


## Everything as before (a mission's checkpoint).
func calm_down() -> void:
	state = State.CALM
	_set_suspicion(0.0)
	if _icon != null:
		_icon.visible = false


## 0..1 how fast his suspicion rises because of what he sees now (1 / s).
func _sight_gain() -> float:
	var player: PlayerController = suspect.get_tree().get_first_node_in_group(Suspect.PLAYER_GROUP) as PlayerController
	if player == null or not player.is_visible_in_tree() or player.process_mode == Node.PROCESS_MODE_DISABLED:
		return 0.0
	var gain: float = rate_for(player.global_position, player.crouching, LightZone.get_light_at(suspect.get_tree(), player.global_position),
			player.gear != null and player.gear.torch_on)
	if gain <= 0.0 or not suspect.can_see_point(player.global_position + Vector3.UP * (0.7 if player.crouching else 1.3)):
		return 0.0
	investigate_at = player.global_position
	return gain


## Pure numbers (tests): how fast a man at [param at] raises the suspicion, without walls.
func rate_for(at: Vector3, crouched: bool, light: float, torch_on: bool) -> float:
	var to_man: Vector3 = at - suspect.global_position
	to_man.y = 0.0
	var distance: float = to_man.length()
	var limit: float = CombatMath.view_range(_tuning, light, torch_on)
	if distance > limit or distance < 0.01:
		return 0.0
	var angle: float = rad_to_deg(suspect.get_facing().angle_to(to_man.normalized()))
	var half: float = _tuning.view_cone_deg * 0.5
	if angle > half:
		return 0.0
	var gain: float = 1.0 / _tuning.suspicion_fill_s
	if angle > half * EDGE_START:
		gain *= _tuning.suspicion_edge_factor
	gain *= lerpf(3.2, 0.55, clampf((distance - CLOSE_M) / maxf(limit - CLOSE_M, 0.1), 0.0, 1.0))
	if crouched:
		gain *= 0.65
	return gain


func _step_noise_gain() -> float:
	var player: PlayerController = suspect.get_tree().get_first_node_in_group(Suspect.PLAYER_GROUP) as PlayerController
	if player == null or player.process_mode == Node.PROCESS_MODE_DISABLED:
		return 0.0
	var speed: float = Vector2(player.velocity.x, player.velocity.z).length()
	var radius: float = CombatMath.noise_radius(_tuning, speed, player.crouching, false)
	var distance: float = _flat(player.global_position, suspect.global_position)
	if radius <= 0.0 or distance > radius:
		return 0.0
	investigate_at = player.global_position
	return STEP_NOISE_RATE * lerpf(1.0, 0.4, distance / radius)


# A thrown can, a bump, a voice: he goes to look. A shot or a broken door: alarm.
func _on_noise(at: Vector3, radius: float, source: Node3D) -> void:
	if state == State.ALARMED or suspect.mode != Suspect.Mode.IDLE or not suspect.is_inside_tree() or suspect.held_silently or source == suspect:
		return
	var distance: float = suspect.global_position.distance_to(at)
	if distance > radius:
		return
	investigate_at = Vector3(at.x, suspect.global_position.y, at.z)
	if radius >= 40.0:
		raise_alarm(suspect.get_tree().get_first_node_in_group(Suspect.PLAYER_GROUP) as Node3D)
		return
	_set_suspicion(maxf(suspicion, NOISE_SUSPICION))
	_start_looking(investigate_at)


func _start_looking(at: Vector3) -> void:
	state = State.LOOKING
	suspect.steering.set_goal(suspect, at)
	CombatBus.get_bus().guard_suspicious.emit(suspect)
	went_to_look.emit(at)
	if suspect.combat.group != null or not str(suspect.config["group"]).is_empty():
		if suspect.combat.group == null:
			suspect.combat.group = CombatGroup.for_suspect(suspect)
		suspect.combat.group.shout_line(suspect, "COMBAT_LINE_WHO_IS_THERE")


func _walk_patrol(delta: float) -> void:
	if _patrol.is_empty():
		if _flat(_home, suspect.global_position) > 0.8:
			suspect.walk_to(_home, float(suspect.config["walk_speed"]), delta)
			return
		_look_around(delta, 1.0)
		return
	if _wait_s > 0.0:
		_wait_s -= delta
		_look_around(delta, 1.0)
		return
	var point: Vector3 = _patrol[_patrol_index]
	if _flat(point, suspect.global_position) <= 0.7:
		_patrol_index = (_patrol_index + 1) % _patrol.size()
		_wait_s = PATROL_WAIT_S
		var facing: Vector3 = suspect.get_facing()
		_home_yaw = atan2(-facing.x, -facing.z)
		return
	suspect.walk_to(point, float(suspect.config["walk_speed"]), delta)


func _look_around(delta: float, speed: float) -> void:
	_turn_s -= delta * speed
	if _turn_s <= 0.0:
		_turn_s = TURN_EVERY_S
		_turn_side = -_turn_side
		var yaw: float = _home_yaw + deg_to_rad(TURN_DEG) * _turn_side * suspect.rng.randf_range(0.4, 1.0)
		suspect.face_point(suspect.global_position + Vector3(-sin(yaw), 0.0, -cos(yaw)))


func _set_suspicion(value: float) -> void:
	var clamped: float = clampf(value, 0.0, 1.0)
	if is_equal_approx(clamped, suspicion):
		return
	suspicion = clamped
	suspicion_changed.emit(suspicion)


func _update_icon(delta: float) -> void:
	if _icon == null:
		return
	if _icon_s > 0.0:
		_icon_s -= delta
		return
	var shows: bool = suspicion > 0.12 and DifficultyRules.shows_suspicion_icon()
	_icon.visible = shows
	if shows:
		_icon.text = "?"
		_icon.modulate = Color(1.0, 0.82, 0.2, clampf(0.35 + suspicion, 0.0, 1.0))
		_icon.scale = Vector3.ONE * lerpf(0.7, 1.25, suspicion)


func _show_icon(text: String, color: Color, seconds: float) -> void:
	if _icon == null or not suspect.is_inside_tree():
		return
	_icon.text = text
	_icon.modulate = color
	_icon.scale = Vector3.ONE * 1.3
	_icon.visible = DifficultyRules.shows_suspicion_icon()
	_icon_s = seconds
	suspect.get_tree().create_timer(seconds, false).timeout.connect(func() -> void:
		if is_instance_valid(_icon):
			_icon.visible = false)


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
