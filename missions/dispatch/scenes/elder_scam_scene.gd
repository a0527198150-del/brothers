extends CallScene
## Call 17: a caller told an old man that a "messenger" will come for his money. Be at the door before the messenger leaves
## with the envelope, and arrest him there.

const MESSENGER_AFTER_S: float = 14.0
const TAKES_AFTER_S: float = 10.0

var old_man: SceneActor = null
var messenger: Suspect = null
var walker: SceneActor = null
var warned: bool = false
var has_money: bool = false
var _door_s: float = -1.0


func build() -> void:
	trust_event = &"property_returned"
	old_man = add_man(at(0.0, 0.0), dispatch_call.yaw, old_man_look())
	old_man.set_rest_pose(HumanModel.Pose.LOCOMOTION)
	walker = add_man(at(34.0, 1.6), 0.0, HumanLook.random_suspect(rng))


func arrive() -> void:
	hint("CALL_H_SCAM_WARN")
	add_talk(old_man, "CALL_P_TALK", func() -> void:
		warned = true
		speak("CALL_S_SCAM_OLD")
		hint("CALL_H_SCAM_WAIT"))


func tick(delta: float) -> void:
	if messenger == null:
		if walker != null and not walker.is_walking() and _door_s < 0.0 and time_s > MESSENGER_AFTER_S * (0.4 if warned else 1.0):
			walker.walk_to(at(1.6, 1.2), 1.9)
			_door_s = 0.0
		if _door_s >= 0.0 and walker.global_position.distance_to(at(1.6, 1.2)) < 1.8:
			messenger = add_suspect(walker.global_position, {"look": walker.look, "courage": 0.25, "preferred_flight": &"foot", "archetype": &"thief"}) as Suspect
			actors.erase(walker)
			walker.queue_free()
			walker = null
			speak("CALL_S_SCAM_MESSENGER", {}, &"resident")
			hint("CALL_H_SCAM_ARREST")
		return
	_door_s += delta
	if not has_money and is_instance_valid(messenger) and messenger.arrestable.state == ArrestableComponent.State.FREE and _door_s > TAKES_AFTER_S:
		has_money = true
		messenger.gather_facts(director.get_player_position())
		messenger.arrestable.force_state(ArrestableComponent.State.FLEEING)
		speak("CALL_S_SCAM_RUNS")
	if suspects_settled():
		if caught_any():
			speak("CALL_S_SCAM_THANKS")
		finish(caught_any())


func unit_jobs() -> Array[Dictionary]:
	return [{"at": at(-1.4, 0.8), "s": 16.0, "pose": HumanModel.Pose.TALK, "face": old_man.global_position}]


func unit_step(agent: UnitAgent, delta: float) -> StringName:
	if messenger == null and _jobs_ready and _jobs.is_empty() and _busy_jobs.is_empty() and time_s < 60.0:
		step(delta)
		return &"busy"
	return super(agent, delta)


func get_bot_action() -> Dictionary:
	if not warned:
		return {"do": &"interact", "target": old_man.talk}
	return {"do": &"arrest", "target": messenger} if is_instance_valid(messenger) and messenger.is_at_large() else BOT_WAIT
