extends CallScene
## Call 11: a driver races through the streets. Follow him with the siren and stay behind him until he stops at the kerb,
## then walk to his window and take his licence. No arrest: a fine and a lecture.

const FOLLOW_M: float = 32.0
const FOLLOW_S: float = 5.0

var car: UnitVehicle = null
var pilot: GetawayDriver = null
var man: SceneActor = null
var stopped: bool = false
var followed_s: float = 0.0
var talk: Interactable = null


func build() -> void:
	var paints: Array[Color] = [Color(0.8, 0.55, 0.05), Color(0.6, 0.06, 0.06), Color(0.06, 0.25, 0.5)]
	car = director.make_suspect_car(self, "RecklessCar_%d" % dispatch_call.id, road(0.0, -0.6), dispatch_call.road_yaw, paints[rng.randi_range(0, 2)])
	car.remove_from_group(Suspect.SUSPECT_VEHICLES_GROUP)
	car.set_meta(&"plate", TrafficManager.make_plate(rng))


func arrive() -> void:
	hint("CALL_H_RECKLESS_FOLLOW")
	pilot = GetawayDriver.new()
	pilot.name = "GetawayDriver"
	pilot.max_speed = 14.5
	pilot.max_distance_m = 1.0e6
	car.add_child(pilot)
	pilot.start(car, director.make_escape_route(car.global_position, dispatch_call.road_yaw, 900.0))
	pilot.stopped.connect(func(_reason: StringName) -> void: _stop())


func tick(delta: float) -> void:
	if stopped or done:
		return
	if pilot.route.size() < 3:
		pilot.route.append_array(director.make_escape_route(car.global_position, car.global_rotation.y, 600.0))
	var chaser: Node3D = director.get_player_vehicle()
	if for_unit:
		followed_s += delta
	elif chaser != null and chaser.global_position.distance_to(car.global_position) < FOLLOW_M:
		var siren: bool = chaser.has_method(&"is_siren_on") and chaser.call(&"is_siren_on") == true
		followed_s += delta if siren else delta * 0.25
	else:
		followed_s = maxf(0.0, followed_s - delta * 0.5)
	if followed_s > FOLLOW_S:
		pilot.max_speed = maxf(pilot.max_speed - 5.0 * delta, 0.0)
		pilot.speed = minf(pilot.speed, pilot.max_speed)
		if pilot.speed < 0.8:
			_stop()
	elif player_distance(car.global_position) > 380.0 and not for_unit:
		speak("CALL_S_RECKLESS_GONE", {}, &"dispatch")
		finish(false)


func _stop() -> void:
	if stopped or done:
		return
	stopped = true
	pilot.active = false
	car.set_physics_process(false)
	man = add_man(car.global_transform * Vector3(1.7, 0.0, 0.3), car.global_rotation.y + PI * 0.5)
	man.set_rest_pose(HumanModel.Pose.TALK)
	hint("CALL_H_RECKLESS_TALK")
	talk = add_talk(man, "CALL_P_LICENCE", func() -> void:
		speak("CALL_S_RECKLESS_SORRY")
		finish(true), 1.5)
	if for_unit:
		finish(true)


func unit_jobs() -> Array[Dictionary]:
	return [{"at": origin(), "s": 9.0, "pose": HumanModel.Pose.SHOUT, "face": road(10.0, 0.0)}]


func get_moving_things() -> Array[Node3D]:
	return [car]


func get_bot_action() -> Dictionary:
	if talk != null:
		return {"do": &"interact", "target": talk}
	return {"do": &"drive_after", "target": car}
