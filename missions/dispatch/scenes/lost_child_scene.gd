extends CallScene
## Call 15: a boy lost his father. Passers-by tell where they saw him; the boy sits behind something 40-80 m away, takes
## the officer's side, and walks back with him to his father.

const NAMES: int = 5

var father: SceneActor = null
var boy: SceneActor = null
var people: Array[SceneActor] = []
var hiding: Vector3 = Vector3.ZERO
var asked: int = 0
var spoke_father: bool = false
var found: bool = false
var boy_name: String = ""


func build() -> void:
	trust_event = &"harm_prevented"
	boy_name = tr("CALL_BOY_NAME_%d" % rng.randi_range(1, NAMES))
	father = add_man(at(0.0, 0.8), dispatch_call.yaw)
	father.set_rest_pose(HumanModel.Pose.SHOUT)
	hiding = director.find_walk_point(at(0.0, 1.5), 38.0, 78.0, rng)
	boy = add_boy(hiding, facing_yaw(hiding, origin()))
	boy.set_rest_pose(HumanModel.Pose.SIT_BENCH)
	add_prop(hiding, boy.get_facing().x, {&"wood": Color(0.36, 0.24, 0.13)}, func(kit: VehicleMeshKit) -> void:
		kit.append_mesh(&"wood", CarShapeBuilder.rounded_box(Vector3(0.6, 0.4, 0.5), 0.03), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.2, 0.0))))
	var to: Vector3 = hiding - origin()
	for i: int in 3:
		var where: Vector3 = origin() + to * (0.22 + 0.24 * float(i)) + Vector3(-to.z, 0.0, to.x).normalized() * 1.2
		people.append(add_man(where, rng.randf_range(-PI, PI)))


func arrive() -> void:
	hint("CALL_H_CHILD_FATHER")
	add_talk(father, "CALL_P_TALK", func() -> void:
		spoke_father = true
		speak("CALL_S_CHILD_FATHER", {"name": boy_name})
		hint("CALL_H_CHILD_ASK", {"name": boy_name}))
	for i: int in people.size():
		add_talk(people[i], "CALL_P_ASK_BOY", _asked.bind(i))


func _asked(index: int) -> void:
	asked += 1
	var from: Vector3 = people[index].global_position
	var dir: String = tr(UnitWork.direction_key(hiding - from))
	people[index].face(hiding)
	people[index].set_rest_pose(HumanModel.Pose.SHOUT)
	speak("CALL_S_CHILD_SEEN_%d" % (index % 3 + 1), {"dir": dir})
	hint("CALL_H_CHILD_LOOK", {"name": boy_name, "dir": dir})


func tick(_delta: float) -> void:
	if done or for_unit:
		return
	var man: Node3D = player()
	if man == null:
		return
	if not found:
		if boy.talk == null and man.global_position.distance_to(boy.global_position) < 9.0:
			hint("CALL_H_CHILD_THERE", {"name": boy_name})
			add_talk(boy, "CALL_P_TALK_BOY", func() -> void:
				found = true
				speak("CALL_S_CHILD_BOY")
				boy.set_rest_pose(HumanModel.Pose.LOCOMOTION)
				boy.follow(player(), 1.5, 3.4)
				hint("CALL_H_CHILD_BACK", {"name": boy_name}))
		return
	if boy.global_position.distance_to(father.global_position) < 6.0:
		boy.follow(father, 0.8)
		father.set_rest_pose(HumanModel.Pose.LOCOMOTION)
		father.walk_to(boy.global_position)
		speak("CALL_S_CHILD_HOME", {"name": boy_name})
		finish(true)


func unit_jobs() -> Array[Dictionary]:
	return [{"at": at(0.8, 1.4), "s": 4.0, "pose": HumanModel.Pose.TALK, "face": father.global_position},
			{"at": hiding + (origin() - hiding).normalized() * 1.2, "s": 3.0, "pose": HumanModel.Pose.KNEEL_WORK, "face": hiding, "then": func() -> void: boy.walk_to(at(0.6, 1.2), 2.4)},
			{"at": at(1.4, 1.8), "s": 8.0, "pose": HumanModel.Pose.TALK, "face": father.global_position}]


func get_bot_action() -> Dictionary:
	if not spoke_father:
		return {"do": &"interact", "target": father.talk}
	if asked == 0:
		return {"do": &"interact", "target": people[1].talk}
	if not found:
		return {"do": &"interact", "target": boy.talk} if boy.talk != null and boy.talk.enabled else {"do": &"go", "at": hiding + (origin() - hiding).normalized() * 4.0}
	return {"do": &"walk", "at": father.global_position}
