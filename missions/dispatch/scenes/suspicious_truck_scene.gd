extends CallScene
## Call 22: a truck without lights stands at a warehouse. Ask the driver for his papers, open the cargo doors: either the
## papers are fine, or the crates are smuggled goods and driver and helper try to run.

const TRUCK: StringName = &"box_truck"

var truck: Node3D = null
## Local z of the cargo doors.
var rear: float = -2.5
var driver: SceneActor = null
var guilty: bool = false
var papers: bool = false
var opened: bool = false
var doors: Interactable = null
var men: Array[Suspect] = []


func build() -> void:
	guilty = rng.randf() < 0.65
	truck = add_car(road(0.0, -0.6), dispatch_call.road_yaw, TRUCK, Color(0.3, 0.34, 0.3))
	rear = -get_half_length(TRUCK)
	driver = add_man(truck.global_transform * Vector3(-1.9, 0.0, 2.2), dispatch_call.road_yaw + PI)
	driver.set_rest_pose(HumanModel.Pose.LEAN)
	add_prop(truck.global_transform * Vector3(-1.9, 0.0, rear - 0.9), dispatch_call.road_yaw, {&"wood": Color(0.42, 0.31, 0.18), &"dark": Color(0.2, 0.14, 0.08)}, func(kit: VehicleMeshKit) -> void:
		for i: int in 3:
			var p: Vector3 = Vector3(0.75 * float(i % 2), 0.31 + 0.62 * float(i / 2), 0.1 * float(i))
			kit.add_box(&"wood", Vector3(0.68, 0.6, 0.6), Transform3D(Basis.IDENTITY, p))
			kit.add_box(&"dark", Vector3(0.7, 0.06, 0.62), Transform3D(Basis.IDENTITY, p + Vector3(0.0, 0.16, 0.0)))
			kit.add_box(&"dark", Vector3(0.7, 0.06, 0.62), Transform3D(Basis.IDENTITY, p + Vector3(0.0, -0.16, 0.0))))


func arrive() -> void:
	hint("CALL_H_TRUCK_PAPERS")
	add_talk(driver, "CALL_P_PAPERS", func() -> void:
		papers = true
		speak("CALL_S_TRUCK_BAD" if guilty else "CALL_S_TRUCK_GOOD")
		hint("CALL_H_TRUCK_CARGO"))
	doors = add_point(truck.global_transform * Vector3(0.0, 0.0, rear - 0.6), "CALL_P_CARGO", 3.0, _open)


func _open() -> void:
	opened = true
	if not guilty:
		speak("CALL_S_TRUCK_CLEAN", {}, &"rafi")
		finish(true)
		return
	speak("CALL_S_TRUCK_FOUND", {}, &"rafi")
	hint("CALL_H_TRUCK_ARREST")
	men.append(add_suspect(driver.global_position, {"look": driver.look, "courage": 0.35, "preferred_flight": &"foot", "archetype": &"smuggler", "may_shoot": false}) as Suspect)
	men.append(add_suspect(truck.global_transform * Vector3(1.7, 0.0, 1.2), {"courage": 0.25, "preferred_flight": &"foot", "archetype": &"thief", "may_shoot": false}) as Suspect)
	actors.erase(driver)
	driver.queue_free()


func tick(_delta: float) -> void:
	if not men.is_empty() and suspects_settled():
		finish(caught_any())


func unit_jobs() -> Array[Dictionary]:
	return [{"at": driver.global_position + Vector3(1.0, 0.0, 0.6), "s": 5.0, "pose": HumanModel.Pose.TALK, "face": driver.global_position},
			{"at": truck.global_transform * Vector3(0.0, 0.0, rear - 0.9), "s": 5.0, "face": truck.global_position, "then": _open}]


func get_bot_action() -> Dictionary:
	if not papers:
		return {"do": &"interact", "target": driver.talk}
	if not opened:
		return {"do": &"interact", "target": doors}
	for man: Suspect in men:
		if is_instance_valid(man) and man.is_at_large():
			return {"do": &"arrest", "target": man}
	return BOT_WAIT
