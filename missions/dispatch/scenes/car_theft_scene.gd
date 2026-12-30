extends CallScene
## Call 5: a car thief. The dispatcher gives the plate; when the police come the thief drives off in the stolen car, and
## the player (or the units he calls: roadblock, spikes) must stop it and arrest him. The owner gets his car back.

const DRIVE_OFF_M: float = 42.0
const PAINTS: Array[Color] = [Color(0.75, 0.76, 0.78), Color(0.52, 0.08, 0.07), Color(0.1, 0.18, 0.34), Color(0.1, 0.1, 0.11)]
const PAINT_KEYS: Array[String] = ["CALL_COLOR_WHITE", "CALL_COLOR_RED", "CALL_COLOR_BLUE", "CALL_COLOR_BLACK"]

var car: UnitVehicle = null
var thief: Suspect = null
var owner_man: SceneActor = null
var plate: String = ""
var drives: bool = false
var paint: int = 0
var _still_s: float = 0.0


func build() -> void:
	trust_event = &"property_returned"
	paint = rng.randi_range(0, PAINTS.size() - 1)
	plate = TrafficManager.make_plate(rng)
	car = director.make_suspect_car(self, "StolenCar_%d" % dispatch_call.id, road(0.0, -0.4), dispatch_call.road_yaw, PAINTS[paint])
	car.set_meta(&"plate", plate)
	car.set_meta(&"stolen", true)
	CameraSystem.add_wanted_plate(plate)
	var door: Vector3 = car.global_transform * Vector3(1.5, 0.0, 0.4)
	thief = add_suspect(door, {"vehicle": car, "preferred_flight": &"car", "courage": 0.3, "archetype": &"thief", "route": director.make_escape_route(car.global_position, dispatch_call.road_yaw),
			"car_search_radius_m": 12.0, "escape_distance_m": 330.0, "yaw": dispatch_call.road_yaw}) as Suspect
	owner_man = add_man(at(-6.0, -2.4), facing_yaw(at(-6.0, -2.4), door))
	owner_man.set_rest_pose(HumanModel.Pose.SHOUT)


func arrive() -> void:
	hint("CALL_H_CAR_THEFT", {"color": tr(PAINT_KEYS[paint]), "plate": plate})
	speak("CALL_S_CAR_OWNER", {"color": tr(PAINT_KEYS[paint]), "plate": plate})
	owner_man.set_rest_pose(HumanModel.Pose.TALK)


func step(delta: float) -> void:
	super(delta)
	if drives or done or not is_instance_valid(thief) or not arrived:
		return
	if (player_distance(car.global_position) < DRIVE_OFF_M or for_unit) and thief.arrestable.state == ArrestableComponent.State.FREE and time_s > 1.0:
		drives = true
		thief.vehicle = car
		thief.enter_getaway_car(car)


func tick(delta: float) -> void:
	if not is_instance_valid(thief) or thief.mode == Suspect.Mode.ESCAPED:
		finish(false)
		return
	if drives and thief.mode == Suspect.Mode.DRIVING:
		_box_in(delta)
	if thief.arrestable.is_arrested():
		speak("CALL_S_CAR_BACK")
		finish(true)


## A car that stands with a police car close to it for a moment is caught (blocked from the side as well).
func _box_in(delta: float) -> void:
	var driver: GetawayDriver = car.get_node_or_null("GetawayDriver") as GetawayDriver
	if driver == null or not driver.active:
		return
	var ride: Node3D = director.get_player_vehicle()
	var close: bool = ride != null and ride.global_position.distance_to(car.global_position) < 8.5
	_still_s = _still_s + delta if close and driver.speed < 7.0 else maxf(0.0, _still_s - delta)
	if _still_s > 1.6:
		driver.force_stop()


func get_moving_things() -> Array[Node3D]:
	return [car]


func get_bot_action() -> Dictionary:
	if is_instance_valid(thief) and thief.mode == Suspect.Mode.DRIVING:
		return {"do": &"drive_after", "target": car}
	return {"do": &"arrest", "target": thief} if is_instance_valid(thief) and thief.is_at_large() else BOT_WAIT
