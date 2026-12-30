extends CallScene
## Call 6: a man's bag was torn off his shoulder. The thief runs with it; after the arrest the officer picks the bag up and
## gives it back to its owner.

var victim: SceneActor = null
var thief: Suspect = null
var bag: Node3D = null
var pick_up: Interactable = null
var give: Interactable = null
var has_bag: bool = false


func build() -> void:
	trust_event = &"property_returned"
	victim = add_man(at(-3.0, -2.0), facing_yaw(at(-3.0, -2.0), at(8.0, -2.0)))
	victim.set_rest_pose(HumanModel.Pose.SHOUT)
	thief = add_suspect(at(9.0, -2.2), {"preferred_flight": &"foot", "courage": 0.25, "archetype": &"thief"}) as Suspect


func arrive() -> void:
	speak("CALL_S_BAG_VICTIM")
	hint("CALL_H_BAG_CHASE")
	if is_instance_valid(thief) and thief.arrestable.state == ArrestableComponent.State.FREE:
		thief.gather_facts(director.get_player_position())
		thief.arrestable.force_state(ArrestableComponent.State.FLEEING)


func tick(_delta: float) -> void:
	if not is_instance_valid(thief) or thief.mode == Suspect.Mode.ESCAPED:
		finish(false)
		return
	if not thief.arrestable.is_arrested() or bag != null or for_unit:
		return
	bag = add_prop(thief.global_position + Vector3(0.7, 0.0, 0.5), 0.4, {&"leather": Color(0.3, 0.17, 0.08), &"strap": Color(0.12, 0.07, 0.04)}, func(kit: VehicleMeshKit) -> void:
		kit.append_mesh(&"leather", CarShapeBuilder.rounded_box(Vector3(0.42, 0.3, 0.13), 0.04), Transform3D(Basis(Vector3.RIGHT, 1.3), Vector3(0.0, 0.08, 0.0)))
		kit.add_box(&"strap", Vector3(0.03, 0.02, 0.5), Transform3D(Basis(Vector3.UP, 0.5), Vector3(0.2, 0.02, 0.1))))
	pick_up = add_point(bag.global_position, "CALL_P_TAKE_BAG", 0.0, _take)
	hint("CALL_H_BAG_TAKE")
	victim.walk_to(bag.global_position + Vector3(3.2, 0.0, 1.2), 2.6)


func _take() -> void:
	has_bag = true
	bag.visible = false
	hint("CALL_H_BAG_BACK")
	give = add_talk(victim, "CALL_P_GIVE_BAG", func() -> void:
		speak("CALL_S_THANKS")
		finish(true))


func get_bot_action() -> Dictionary:
	if is_instance_valid(thief) and thief.is_at_large():
		return {"do": &"arrest", "target": thief}
	if give != null:
		return {"do": &"interact", "target": give}
	return {"do": &"interact", "target": pick_up} if pick_up != null else BOT_WAIT
