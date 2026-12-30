extends CallScene
## Call 8: shots were heard. An armed man stands behind parked cars in the dark: careful arrival, cover, a shout from afar.
## People behind windows are told to stay inside. If he gives up without a shot it counts as a shooting prevented.

var shooter: Suspect = null
var runner: SceneActor = null


func build() -> void:
	add_car(at(-4.0, 6.0), dispatch_call.yaw + PI * 0.5, TrafficCar.Variant.VAN, Color(0.35, 0.36, 0.38))
	add_car(at(5.5, 6.2), dispatch_call.yaw - PI * 0.5, TrafficCar.Variant.SEDAN, Color(0.18, 0.2, 0.24))
	shooter = add_suspect(at(0.8, 1.2), {"courage": 0.45, "archetype": &"gang_member", "yaw": dispatch_call.yaw}, true) as Suspect
	runner = add_man(at(-13.0, 2.0), facing_yaw(at(-13.0, 2.0), at(-20.0, 2.0)))


func arrive() -> void:
	speak("CALL_S_SHOTS_WITNESS")
	partner_says("CALL_S_SHOTS_PARTNER", &"meir")
	hint("CALL_H_SHOTS")
	runner.walk_to(at(-26.0, 2.0), 4.4)


func tick(_delta: float) -> void:
	if suspects_settled():
		finish(caught_any())


func get_bot_action() -> Dictionary:
	return {"do": &"arrest", "target": shooter} if is_instance_valid(shooter) and shooter.is_at_large() else BOT_WAIT
