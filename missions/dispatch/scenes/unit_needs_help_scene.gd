extends CallScene
## Call 13: a patrol unit in a chase asks for help. A getaway car comes down the street with a patrol car behind it: join
## in, block it, or set a roadblock with another unit.

var car: UnitVehicle = null
var thief: Suspect = null
var chaser: PoliceUnit = null


func build() -> void:
	car = director.make_suspect_car(self, "ChasedCar_%d" % dispatch_call.id, road(-12.0, -0.6), dispatch_call.road_yaw, Color(0.13, 0.13, 0.15))
	car.set_meta(&"plate", TrafficManager.make_plate(rng))
	car.set_meta(&"stolen", true)
	thief = add_suspect(car.global_transform * Vector3(1.5, 0.0, 0.4), {"vehicle": car, "preferred_flight": &"car", "courage": 0.35, "archetype": &"thief",
			"route": director.make_escape_route(car.global_position, dispatch_call.road_yaw), "car_search_radius_m": 10.0, "escape_distance_m": 420.0}) as Suspect


func arrive() -> void:
	hint("CALL_H_JOIN_CHASE")
	thief.enter_getaway_car(car)
	if director.office == null or for_unit:
		return
	var sim: UnitSim = director.office.sim
	var free: Array[PoliceUnit] = sim.force.get_free_units(origin(), [OfficerConfig.KIND_PATROL] as Array[StringName])
	if not free.is_empty():
		chaser = free[0]
	else:
		# A patrol of the neighbouring station (it drives home after the chase).
		chaser = sim.force.add_loaned_unit(OfficerConfig.KIND_PATROL, 2, 5)
	if sim.get_agent(chaser) == null:
		var from: Transform3D = sim.routes.snap_to_road(road(-46.0, -0.6))
		chaser.position = from.origin
		chaser.heading = dispatch_call.road_yaw
		chaser.set_state(PoliceUnit.STATE_EN_ROUTE)
	var task: UnitTask = UnitTask.make(UnitTask.PURSUE, car.global_position, true)
	task.set_target(car)
	task.data["driver"] = thief
	task.data["at_once"] = true
	sim.order(chaser, task)
	sim.say(chaser, "CALL_S_UNIT_HELP", {}, RadioSystem.PRIORITY_URGENT)


func tick(_delta: float) -> void:
	if not is_instance_valid(thief) or thief.mode == Suspect.Mode.ESCAPED:
		finish(not is_instance_valid(thief) and dispatch_call.arrested_count > 0)
		return
	var ride: Node3D = director.get_player_vehicle()
	var pilot: GetawayDriver = car.get_node_or_null("GetawayDriver") as GetawayDriver
	if thief.mode == Suspect.Mode.DRIVING and pilot != null and ride != null and ride.global_position.distance_to(car.global_position) < 8.5 and pilot.speed < 7.0:
		pilot.force_stop()
	if thief.arrestable.is_arrested():
		if chaser != null:
			director.office.sim.say(chaser, "CALL_S_UNIT_THANKS")
		finish(true)


func get_moving_things() -> Array[Node3D]:
	return [car]


func get_bot_action() -> Dictionary:
	if is_instance_valid(thief) and thief.mode == Suspect.Mode.DRIVING:
		return {"do": &"drive_after", "target": car}
	return {"do": &"arrest", "target": thief} if is_instance_valid(thief) and thief.is_at_large() else BOT_WAIT
