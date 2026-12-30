extends CallScene
## Call 20: a bag nobody owns stands in a busy place. Move the people away, close it off with tape, let the expert check
## it: it is only a forgotten bag, and its owner comes running.

var bag: Node3D = null
var people: Array[SceneActor] = []
var moved: int = 0
var tape: Interactable = null
var taped: bool = false
var expert: ServiceVehicles.Job = null
var safe: bool = false
var owner_man: SceneActor = null
var give: Interactable = null
var pick: Interactable = null


func build() -> void:
	trust_event = &"harm_prevented"
	bag = add_prop(at(0.0, 1.0), 0.5, {&"cloth": Color(0.1, 0.16, 0.3), &"strap": Color(0.05, 0.05, 0.06)}, func(kit: VehicleMeshKit) -> void:
		kit.append_mesh(&"cloth", CarShapeBuilder.rounded_box(Vector3(0.36, 0.46, 0.22), 0.08), Transform3D(Basis(Vector3.RIGHT, 0.08), Vector3(0.0, 0.24, 0.0)))
		kit.append_mesh(&"cloth", CarShapeBuilder.rounded_box(Vector3(0.26, 0.2, 0.1), 0.04), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.18, 0.14)))
		for side: float in [1.0, -1.0]:
			kit.add_box(&"strap", Vector3(0.05, 0.42, 0.03), Transform3D(Basis.IDENTITY, Vector3(0.1 * side, 0.24, -0.13))))
	for i: int in 3:
		var where: Vector3 = at(-2.6 + 2.6 * float(i), 2.7 - 0.7 * float(i % 2))
		var man: SceneActor = add_man(where, facing_yaw(where, at(0.0, 1.0)))
		man.set_rest_pose(HumanModel.Pose.TALK if i == 1 else HumanModel.Pose.LOCOMOTION)
		people.append(man)


func arrive() -> void:
	hint("CALL_H_OBJECT_PEOPLE", {"n": 0})
	partner_says("CALL_S_OBJECT_PARTNER")
	for i: int in people.size():
		add_talk(people[i], "CALL_P_MOVE_BACK", _move.bind(i))
	tape = add_point(at(-3.2, 2.4), "CALL_P_TAPE", 3.0, _tape)


func _move(index: int) -> void:
	moved += 1
	people[index].set_rest_pose(HumanModel.Pose.LOCOMOTION)
	people[index].walk_to(at(-16.0 + 16.0 * float(index), 2.0 if index != 1 else 9.0), 2.4)
	hint("CALL_H_OBJECT_PEOPLE" if moved < 3 else "CALL_H_OBJECT_TAPE", {"n": moved})
	_check()


func _tape() -> void:
	taped = true
	add_child(RoadProps.make_tape(at(0.0, 1.2), dispatch_call.yaw, Vector2(4.0, 2.6), tr("CALL_TAPE_TEXT")))
	_check()


func _check() -> void:
	if moved < 3 or not taped or expert != null or safe:
		return
	hint("CALL_H_OBJECT_EXPERT")
	if not for_unit:
		RadioSystem.say(RadioSystem.DISPATCH_UNIT, "CALL_S_EXPERT_COMES")
	expert = call_service(ServiceVehicles.EXPERT, at(0.0, 1.9), 8.0, _checked)


func _checked() -> void:
	safe = true
	speak("CALL_S_OBJECT_SAFE", {}, &"dispatch")
	owner_man = add_man(at(-18.0, 2.0), 0.0)
	owner_man.walk_to(at(-2.4, 2.4), 4.0)
	hint("CALL_H_OBJECT_RETURN")
	if for_unit:
		finish(true)
		return
	pick = add_point(bag.global_position, "CALL_P_TAKE_BAG", 0.0, func() -> void:
		bag.visible = false
		give = add_talk(owner_man, "CALL_P_GIVE_BAG", func() -> void:
			speak("CALL_S_OBJECT_OWNER")
			finish(true)))


func unit_jobs() -> Array[Dictionary]:
	return [{"at": at(-1.2, 3.4), "s": 2.0, "pose": HumanModel.Pose.SHOUT, "face": at(0.0, 2.0), "then": func() -> void:
			_move(0)
			_move(1)}, {"at": at(2.4, 3.4), "s": 2.0, "pose": HumanModel.Pose.SHOUT, "face": at(2.6, 2.0), "then": _move.bind(2)},
			{"at": at(-3.4, 3.0), "s": 4.0, "then": _tape}, {"at": at(5.4, 3.4), "s": 110.0, "pose": HumanModel.Pose.LOCOMOTION, "face": at(12.0, 3.4)}]


func get_bot_action() -> Dictionary:
	for man: SceneActor in people:
		if man.talk != null and man.talk.enabled:
			return {"do": &"interact", "target": man.talk}
	for point: Interactable in [tape, pick, give]:
		if point != null and point.enabled:
			return {"do": &"interact", "target": point}
	return BOT_WAIT
