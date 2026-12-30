class_name SevereInjury
extends Node
## "Badly hurt" (partE §2.3), rare: he lies still under an orange blinking bandage and needs help. 90 seconds, or
## three minutes from the moment somebody gave first aid (hold E four seconds); the ambulance comes in one or two
## minutes, so first aid in time is always enough. The nearest officer calls it by himself after a few seconds.
## Saved: "life saved" (+150) and he is arrested in the hospital. Not saved: one line on the radio, nothing shown.

signal stabilized(by: Node3D)
signal saved
signal not_saved
signal ambulance_needed(at: Vector3)

const GROUP: StringName = &"severe_injuries"
const BLINK_HZ: float = 1.6
const ORANGE: Color = Color(1.0, 0.62, 0.18)
const ORANGE_DIM: Color = Color(0.75, 0.45, 0.15, 0.55)
const AID_LINE_KEY: String = "COMBAT_LINE_NEEDS_HELP"

var suspect: Suspect = null
var time_left_s: float = 90.0
var total_s: float = 90.0
var is_stable: bool = false
var ambulance_called: bool = false
var over: bool = false
var handle: Interactable = null

var _since_s: float = 0.0
var _tuning: CombatTuning = null


func setup(for_suspect: Suspect) -> void:
	suspect = for_suspect
	_tuning = CombatTuning.get_default()
	total_s = _tuning.severe_time_s
	time_left_s = total_s


func _ready() -> void:
	add_to_group(GROUP)
	suspect.arrestable.needs_aid = true
	suspect.bandage.modulate = ORANGE
	handle = Interactable.new()
	handle.name = "FirstAid"
	handle.kind = Interactable.KIND_FIRST_AID
	handle.prompt_key = "COMBAT_PROMPT_FIRST_AID"
	handle.range_m = 1.9
	handle.priority = 4.0
	handle.position = Vector3(0.0, 0.5, 0.0)
	suspect.add_child(handle)
	handle.interaction_completed.connect(func(actor: Node) -> void: stabilize(actor as Node3D))
	CombatBus.get_bus().severe_injury_started.emit(suspect)
	if is_instance_valid(RadioSystem):
		RadioSystem.command_issued.connect(_on_command)
	_say_partner_line()


func _exit_tree() -> void:
	if is_instance_valid(RadioSystem) and RadioSystem.command_issued.is_connected(_on_command):
		RadioSystem.command_issued.disconnect(_on_command)


func _physics_process(delta: float) -> void:
	if suspect != null and not suspect.manual_step:
		tick(delta)


## Clock of the injury (tests call it with simulated time).
func tick(delta: float) -> void:
	if over:
		return
	_since_s += delta
	time_left_s -= delta
	suspect.bandage.modulate = ORANGE if fmod(_since_s * BLINK_HZ, 1.0) < 0.6 or is_stable else ORANGE_DIM
	if not ambulance_called and _since_s >= _tuning.partner_calls_ambulance_after_s and _somebody_can_call():
		call_ambulance()
	if time_left_s <= 0.0:
		_end_badly()


## First aid was given: three minutes from now, more than any ambulance needs.
func stabilize(by: Node3D) -> void:
	if over or is_stable:
		return
	is_stable = true
	total_s = _tuning.severe_time_with_aid_s
	time_left_s = total_s
	handle.enabled = false
	suspect.bandage.modulate = ORANGE
	CombatAudio.play_at(suspect, &"bandage", suspect.global_position)
	CombatBus.get_bus().first_aid_given.emit(suspect, by)
	stabilized.emit(by)
	if not ambulance_called:
		call_ambulance()


## Sends for the ambulance (the radio wheel, a partner, or first aid itself).
func call_ambulance() -> void:
	if ambulance_called or over:
		return
	ambulance_called = true
	ambulance_needed.emit(suspect.global_position)
	CombatBus.get_bus().ambulance_called.emit(suspect.global_position)


## The medics reached him in time: saved, and arrested in Dr. Levi's hospital.
func finish_saved() -> void:
	if over:
		return
	over = true
	handle.enabled = false
	suspect.arrestable.needs_aid = false
	CombatBus.get_bus().life_saved.emit(suspect)
	MissionManager.report_event(&"life_saved", suspect.suspect_id)
	saved.emit()


## 0..1 of the time left (HUD).
func get_ratio() -> float:
	return clampf(time_left_s / maxf(total_s, 0.01), 0.0, 1.0)


func _end_badly() -> void:
	over = true
	handle.enabled = false
	suspect.bandage.visible = false
	CombatBus.get_bus().suspect_not_survived.emit(suspect)
	MissionManager.mark_not_clean("COMBAT_REASON_NOT_SURVIVED")
	MissionManager.report_event(&"suspect_not_survived", suspect.suspect_id)
	not_saved.emit()
	_leave_quietly()


# Nothing is shown: he is gone as soon as nobody looks that way (or at the next moment the camera turns).
func _leave_quietly() -> void:
	suspect.collision_layer = 0
	suspect.mode = Suspect.Mode.ESCAPED
	suspect.arrestable.needs_aid = true
	var camera: Camera3D = suspect.get_viewport().get_camera_3d() if suspect.is_inside_tree() else null
	if camera == null or not camera.is_position_in_frustum(suspect.global_position + Vector3.UP * 0.4):
		suspect.visible = false
		return
	var tree: SceneTree = suspect.get_tree()
	for i: int in 24:
		await tree.create_timer(0.25, false).timeout
		if not is_instance_valid(suspect) or not suspect.is_inside_tree():
			return
		if not camera.is_position_in_frustum(suspect.global_position + Vector3.UP * 0.4):
			break
	if is_instance_valid(suspect):
		suspect.visible = false


func _somebody_can_call() -> bool:
	for group: StringName in [&"partners", &"player", &"station_people"]:
		for node: Node in suspect.get_tree().get_nodes_in_group(group):
			var person: Node3D = node as Node3D
			if person != null and person.global_position.distance_to(suspect.global_position) <= 70.0:
				return true
	return false


func _say_partner_line() -> void:
	for node: Node in suspect.get_tree().get_nodes_in_group(&"partners"):
		var partner: Node3D = node as Node3D
		if partner != null and partner.global_position.distance_to(suspect.global_position) <= 40.0:
			var speaker: Variant = partner.get("partner_id")
			RadioSystem.say(speaker as StringName if speaker is StringName else &"rafi", AID_LINE_KEY, RadioSystem.PRIORITY_URGENT, {},
					RadioSystem.CHANNEL_VOICE)
			return


func _on_command(_recipient: StringName, command_id: StringName, _mark: int) -> void:
	if command_id == &"call_ambulance":
		call_ambulance()
