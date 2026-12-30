extends CallScene
## Call 7: two men fight. The officer shouts or steps between them, asks a witness who started, and arrests only that one;
## the other goes home with a warning.

var fighters: Array[SceneActor] = []
var witness: SceneActor = null
var split: bool = false
var starter: int = 0
var starter_man: Suspect = null
var step_in: Interactable = null
var _swing_s: float = 0.0
var _heard: bool = false


func build() -> void:
	starter = rng.randi_range(0, 1)
	for i: int in 2:
		var where: Vector3 = at(-0.7 + 1.4 * float(i), -2.2)
		var man: SceneActor = add_man(where, facing_yaw(where, at(0.7 - 1.4 * float(i), -2.2)))
		fighters.append(man)
	witness = add_man(at(-6.5, -2.0), facing_yaw(at(-6.5, -2.0), at(0.0, -2.2)))
	witness.set_rest_pose(HumanModel.Pose.TALK)


func arrive() -> void:
	hint("CALL_H_FIGHT_SPLIT")
	step_in = add_point(at(0.0, -2.2), "CALL_P_SPLIT", 1.0, _split, 3.2)
	var man: Node3D = player()
	if man != null and man.has_signal(&"shouted") and not for_unit:
		man.connect(&"shouted", _on_shout)


func _on_shout(from: Vector3, _radius: float, _key: String, _kneel: bool) -> void:
	if not _heard and from.distance_to(at(0.0, -2.2)) < 14.0:
		_heard = true
		_split()


func _exit_tree() -> void:
	var man: Node3D = player()
	if man != null and man.has_signal(&"shouted") and man.is_connected(&"shouted", _on_shout):
		man.disconnect(&"shouted", _on_shout)


func _split() -> void:
	if split or done:
		return
	split = true
	step_in.enabled = false
	for i: int in 2:
		fighters[i].set_rest_pose(HumanModel.Pose.LOCOMOTION)
		fighters[i].walk_to(at(-2.4 + 4.8 * float(i), -2.2))
	hint("CALL_H_FIGHT_ASK")
	add_talk(witness, "CALL_P_ASK_WHO", _told)
	if for_unit:
		_told()


func _told() -> void:
	speak("CALL_S_FIGHT_WITNESS_%s" % ("LEFT" if starter == 0 else "RIGHT"))
	hint("CALL_H_FIGHT_ARREST")
	var man: SceneActor = fighters[starter]
	starter_man = add_suspect(man.global_position, {"look": man.look, "archetype": &"gang_member", "courage": 0.35, "may_shoot": false, "armed": false,
			"preferred_flight": &"foot"}) as Suspect
	man.queue_free()
	actors.erase(man)
	fighters[1 - starter].walk_to(at(-14.0 + 28.0 * float(1 - starter), -1.6))


func tick(delta: float) -> void:
	if not split:
		_swing_s += delta
		for i: int in 2:
			fighters[i].set_rest_pose(HumanModel.Pose.LUNGE if fmod(_swing_s + float(i) * 0.7, 1.4) < 0.35 else HumanModel.Pose.SHOUT)
		return
	if starter_man != null and suspects_settled():
		finish(caught_any())


func unit_jobs() -> Array[Dictionary]:
	return [{"at": at(0.0, -2.6), "s": 2.0, "pose": HumanModel.Pose.SHOUT, "face": at(0.0, -2.2), "then": _split},
			{"at": at(-5.4, -2.0), "s": 4.0, "pose": HumanModel.Pose.TALK, "face": at(-6.5, -2.0)}]


func get_bot_action() -> Dictionary:
	if not split:
		return {"do": &"interact", "target": step_in}
	if starter_man == null:
		return {"do": &"interact", "target": witness.talk}
	return {"do": &"arrest", "target": starter_man} if is_instance_valid(starter_man) and starter_man.is_at_large() else BOT_WAIT
