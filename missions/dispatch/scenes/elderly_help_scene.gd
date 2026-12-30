extends CallScene
## Call 16: an old man sits on the pavement and does not feel well, or lost his way. The officer talks to him, and either
## calls an ambulance and stays with him, or walks him home round the corner.

var old_man: SceneActor = null
var ill: bool = false
var home: Vector3 = Vector3.ZERO
var talked: bool = false
var walking: bool = false
var stay: Interactable = null


func build() -> void:
	trust_event = &"harm_prevented"
	ill = rng.randf() < 0.5
	old_man = add_man(at(0.0, 0.8), dispatch_call.yaw, old_man_look())
	old_man.set_rest_pose(HumanModel.Pose.SIT_BENCH)
	old_man.walk_speed = 1.15
	add_prop(at(0.0, 0.75), dispatch_call.yaw, {&"wood": Color(0.4, 0.27, 0.14), &"iron": Color(0.07, 0.07, 0.08)}, func(kit: VehicleMeshKit) -> void:
		for i: int in 3:
			kit.add_box(&"wood", Vector3(1.5, 0.04, 0.11), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.42, -0.14 + 0.14 * float(i))))
		for side: float in [1.0, -1.0]:
			kit.add_box(&"iron", Vector3(0.06, 0.42, 0.42), Transform3D(Basis.IDENTITY, Vector3(0.62 * side, 0.21, 0.0))))
	home = director.find_walk_point(at(0.0, 1.5), 24.0, 40.0, rng)


func arrive() -> void:
	hint("CALL_H_ELDER_TALK")
	add_talk(old_man, "CALL_P_TALK", _talk)


func _talk() -> void:
	talked = true
	if ill:
		speak("CALL_S_ELDER_ILL")
		hint("CALL_H_ELDER_STAY")
		stay = add_talk(old_man, "CALL_P_STAY", func() -> void: speak("CALL_S_ELDER_BREATHES"), 4.0)
		call_service(ServiceVehicles.AMBULANCE, old_man.global_position, 7.0, func() -> void:
			if is_instance_valid(old_man):
				old_man.queue_free()
			speak("CALL_S_AMBULANCE_TOOK", {}, &"dispatch")
			dispatch_call.add_incident(&"life_saved")
			finish(true))
		if not for_unit:
			RadioSystem.say(RadioSystem.DISPATCH_UNIT, "CALL_S_AMBULANCE_COMES")
	else:
		speak("CALL_S_ELDER_LOST")
		hint("CALL_H_ELDER_WALK")
		walking = true
		old_man.set_rest_pose(HumanModel.Pose.LOCOMOTION)
		old_man.follow(player(), 1.6, 1.5)
		add_child(_door_mark(home))


func _door_mark(where: Vector3) -> Node3D:
	var mark: DispatchMarker = DispatchMarker.new()
	mark.height_m = 6.0
	mark.show_at.call_deferred(where)
	return mark


func tick(_delta: float) -> void:
	if walking and not done and not for_unit and old_man.global_position.distance_to(home) < 4.0:
		speak("CALL_S_ELDER_HOME")
		old_man.walk_to(home)
		finish(true)


func unit_jobs() -> Array[Dictionary]:
	if ill:
		return [{"at": at(0.7, 1.4), "s": 3.0, "pose": HumanModel.Pose.KNEEL_WORK, "face": old_man.global_position, "then": _talk},
				{"at": at(-0.7, 1.5), "s": 40.0, "pose": HumanModel.Pose.KNEEL_WORK, "face": old_man.global_position}]
	return [{"at": at(0.7, 1.4), "s": 4.0, "pose": HumanModel.Pose.TALK, "face": old_man.global_position, "then": func() -> void:
			old_man.set_rest_pose(HumanModel.Pose.LOCOMOTION)
			old_man.walk_to(home)}, {"at": home + Vector3(1.0, 0.0, 0.8), "s": 6.0, "pose": HumanModel.Pose.TALK, "face": home}]


func get_bot_action() -> Dictionary:
	if not talked:
		return {"do": &"interact", "target": old_man.talk}
	if walking:
		return {"do": &"walk", "at": home}
	return {"do": &"interact", "target": stay} if stay != null and stay.enabled else BOT_WAIT
