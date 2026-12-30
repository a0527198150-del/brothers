extends CallScene
## Call 2: a pickpocket in a crowd in front of a shop. The victim describes him (hat and coat), the officer finds him among
## the people, arrests him, and brings the wallet back.

const HATS: Array[int] = [HumanLook.Hat.BALL_CAP, HumanLook.Hat.KNIT_CAP, HumanLook.Hat.FLAT_CAP]
const COLORS: Array[Color] = [Color(0.72, 0.1, 0.1), Color(0.12, 0.3, 0.62), Color(0.12, 0.42, 0.2)]
const COLOR_KEYS: Array[String] = ["CALL_COLOR_RED", "CALL_COLOR_BLUE", "CALL_COLOR_GREEN"]
const HAT_KEYS: Array[String] = ["CALL_HAT_CAP", "CALL_HAT_KNIT", "CALL_HAT_FLAT"]
const PEOPLE: int = 7

var victim: SceneActor = null
var thief: Suspect = null
var hat: int = 0
var color: int = 0
var told: bool = false
var returned: Interactable = null


func build() -> void:
	trust_event = &"property_returned"
	hat = rng.randi_range(0, 2)
	color = rng.randi_range(0, 2)
	victim = add_man(at(-7.0, 1.2), facing_yaw(at(-7.0, 1.2), at(0.0, 1.2)))
	victim.set_rest_pose(HumanModel.Pose.TALK)
	for i: int in PEOPLE:
		var where: Vector3 = at(-1.0 + 2.4 * float(i % 4), 0.6 + 1.9 * float(i / 4))
		var look: HumanLook = HumanLook.random_civilian(rng)
		# Some have the same hat or the same colour, nobody has both.
		if i % 3 == 0:
			look.hat = HATS[hat] as HumanLook.Hat
			look.hat_color = COLORS[(color + 1 + i / 3 % 2) % 3]
		elif i % 3 == 1:
			look.hat = HATS[(hat + 1) % 3] as HumanLook.Hat
			look.hat_color = COLORS[color]
		var man: SceneActor = add_man(where, rng.randf_range(-PI, PI), look)
		if i % 2 == 0:
			man.set_rest_pose(HumanModel.Pose.TALK)
	var thief_look: HumanLook = HumanLook.random_civilian(rng)
	thief_look.hat = HATS[hat] as HumanLook.Hat
	thief_look.hat_color = COLORS[color]
	thief = add_suspect(at(4.2, 2.9), {"look": thief_look, "archetype": &"thief", "courage": 0.3, "preferred_flight": &"foot", "items": [&"wallet"]}) as Suspect


func arrive() -> void:
	hint("CALL_H_PICKPOCKET_ASK")
	speak("CALL_S_PICKPOCKET_CALLS")
	add_talk(victim, "CALL_P_TALK", _describe)


func _describe() -> void:
	told = true
	var args: Dictionary = {"color": tr(COLOR_KEYS[color]), "hat": tr(HAT_KEYS[hat])}
	speak("CALL_S_PICKPOCKET", args)
	hint("CALL_H_PICKPOCKET_FIND", args)


func tick(_delta: float) -> void:
	if done or thief == null:
		return
	if not is_instance_valid(thief) or thief.mode == Suspect.Mode.ESCAPED:
		finish(false)
	elif thief.arrestable.is_arrested() and returned == null and not for_unit:
		hint("CALL_H_WALLET_BACK")
		returned = add_talk(victim, "CALL_P_GIVE_WALLET", func() -> void:
			speak("CALL_S_THANKS")
			finish(true))
		victim.walk_to(thief.global_position + Vector3(1.6, 0.0, 0.6))


func unit_jobs() -> Array[Dictionary]:
	return [{"at": victim.global_position + Vector3(0.9, 0.0, 0.4), "s": 5.0, "pose": HumanModel.Pose.TALK, "face": victim.global_position}]


func get_bot_action() -> Dictionary:
	if not told:
		return {"do": &"interact", "target": victim.talk}
	if is_instance_valid(thief) and not thief.arrestable.is_arrested():
		return {"do": &"arrest", "target": thief}
	return {"do": &"interact", "target": returned} if returned != null else BOT_WAIT
