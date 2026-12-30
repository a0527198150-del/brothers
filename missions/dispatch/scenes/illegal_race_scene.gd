extends CallScene
## Call 12: a night race. Two cars stand at the line with a small crowd. When the police come one driver gives up at once
## and the other drives off; both have to be stopped (block the road on both sides before you go in).

var cars: Array[UnitVehicle] = []
var drivers: Array[Suspect] = []
var fans: Array[SceneActor] = []
var runner_left: bool = false


func build() -> void:
	var paints: Array[Color] = [Color(0.9, 0.35, 0.02), Color(0.1, 0.42, 0.14)]
	for i: int in 2:
		var car: UnitVehicle = director.make_suspect_car(self, "RaceCar_%d_%d" % [dispatch_call.id, i], road(0.0, -0.6 - 3.2 * float(i)), dispatch_call.road_yaw, paints[i])
		car.set_meta(&"plate", TrafficManager.make_plate(rng))
		cars.append(car)
		drivers.append(add_suspect(car.global_transform * Vector3(1.5, 0.0, 0.4), {"vehicle": car, "courage": 0.15 + 0.2 * float(i), "preferred_flight": &"car", "archetype": &"thief",
				"route": director.make_escape_route(car.global_position, dispatch_call.road_yaw), "car_search_radius_m": 10.0, "escape_distance_m": 330.0}) as Suspect)
	for i: int in 4:
		var where: Vector3 = at(-6.0 + 3.0 * float(i), -1.6)
		var fan: SceneActor = add_man(where, facing_yaw(where, road(0.0, -2.0)))
		fan.set_rest_pose(HumanModel.Pose.TALK if i % 2 == 0 else HumanModel.Pose.SHOUT)
		fans.append(fan)
	add_prop(road(3.4, -2.0), dispatch_call.road_yaw, {&"white": Color(0.85, 0.85, 0.84)}, func(kit: VehicleMeshKit) -> void:
		for i: int in 8:
			kit.add_box(&"white", Vector3(0.5, 0.012, 0.35), Transform3D(Basis.IDENTITY, Vector3(-4.0 + 1.0 * float(i), 0.012, 0.35 * float(i % 2)))))


func arrive() -> void:
	hint("CALL_H_RACE")
	partner_says("CALL_S_RACE_PARTNER", &"meir")
	for i: int in fans.size():
		fans[i].set_rest_pose(HumanModel.Pose.LOCOMOTION)
		fans[i].walk_to(at(-30.0 + 20.0 * float(i), -1.0), 3.6)
	drivers[0].arrestable.force_state(ArrestableComponent.State.SURRENDERED)


func tick(_delta: float) -> void:
	if not runner_left and time_s > 1.5 and is_instance_valid(drivers[1]) and drivers[1].arrestable.state == ArrestableComponent.State.FREE \
			and (for_unit or player_distance(cars[1].global_position) < 60.0):
		runner_left = true
		drivers[1].enter_getaway_car(cars[1])
	if runner_left and is_instance_valid(drivers[1]) and drivers[1].mode == Suspect.Mode.DRIVING:
		_box_in()
	if suspects_settled():
		finish(caught_any())


func _box_in() -> void:
	var pilot: GetawayDriver = cars[1].get_node_or_null("GetawayDriver") as GetawayDriver
	var ride: Node3D = director.get_player_vehicle()
	if pilot != null and pilot.active and ride != null and ride.global_position.distance_to(cars[1].global_position) < 8.5 and pilot.speed < 7.0:
		pilot.force_stop()


func get_moving_things() -> Array[Node3D]:
	var out: Array[Node3D] = []
	out.append_array(cars)
	return out


func get_bot_action() -> Dictionary:
	if is_instance_valid(drivers[1]) and drivers[1].mode == Suspect.Mode.DRIVING:
		return {"do": &"drive_after", "target": cars[1]}
	for driver: Suspect in [drivers[1], drivers[0]]:
		if is_instance_valid(driver) and driver.is_at_large():
			return {"do": &"arrest", "target": driver}
	return BOT_WAIT
