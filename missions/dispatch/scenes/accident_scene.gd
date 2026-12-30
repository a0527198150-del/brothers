extends CallScene
## Call 10: two cars crashed, one or two men are hurt (sitting, holding an arm). Close the lane with cones, first aid, the
## ambulance, a photo of the scene, and direct the traffic until the ambulance has left.

var wounded: Array[SceneActor] = []
var cone_points: Array[Interactable] = []
var aid: Array[Interactable] = []
var photo: Interactable = null
var traffic_point: Interactable = null
var cones: int = 0
var helped: int = 0
var taken: int = 0
var photographed: bool = false
var directed: bool = false
var called: bool = false
var driver: SceneActor = null


func build() -> void:
	trust_event = &"harm_prevented"
	add_car(road(2.0, -1.0), dispatch_call.road_yaw + 0.5, TrafficCar.Variant.SEDAN, Color(0.62, 0.63, 0.66))
	add_car(road(-3.6, -2.4), dispatch_call.road_yaw - 0.35, TrafficCar.Variant.HATCHBACK, Color(0.2, 0.32, 0.2))
	add_prop(road(-0.6, -1.7), dispatch_call.road_yaw, {&"glass": Color(0.6, 0.68, 0.7), &"trim": Color(0.05, 0.05, 0.05)}, func(kit: VehicleMeshKit) -> void:
		for i: int in 16:
			kit.add_box(&"glass" if i % 4 != 0 else &"trim", Vector3(0.05 + 0.03 * float(i % 3), 0.012, 0.05), Transform3D(Basis(Vector3.UP, float(i) * 1.3), Vector3(sin(float(i) * 2.1) * 1.2, 0.012, cos(float(i) * 1.7) * 1.1))))
	var count: int = 1 + rng.randi_range(0, 1)
	for i: int in count:
		var man: SceneActor = add_man(road(1.5 - 5.0 * float(i), 1.9), dispatch_call.yaw + PI)
		man.set_rest_pose(HumanModel.Pose.SIT_WOUNDED)
		man.add_to_group(&"wounded_people")
		wounded.append(man)
	driver = add_man(road(-6.4, 1.6), facing_yaw(road(-6.4, 1.6), road(0.0, 0.0)))
	driver.set_rest_pose(HumanModel.Pose.TALK)


func arrive() -> void:
	speak("CALL_S_ACCIDENT_DRIVER")
	hint("CALL_H_ACCIDENT_CONES")
	cone_points.append(add_point(road(-11.0, -2.0), "CALL_P_CONES", 1.5, _cones.bind(-11.0)))
	cone_points.append(add_point(road(9.0, -2.0), "CALL_P_CONES", 1.5, _cones.bind(9.0)))
	for man: SceneActor in wounded:
		aid.append(add_talk(man, "CALL_P_FIRST_AID", _aid.bind(man), 4.0))
	_call_ambulance()


func _call_ambulance() -> void:
	if called:
		return
	called = true
	for i: int in wounded.size():
		var man: SceneActor = wounded[i]
		if i == 0:
			call_service(ServiceVehicles.AMBULANCE, man.global_position, 8.0, _taken)
	if services() != null and not for_unit:
		RadioSystem.say(RadioSystem.DISPATCH_UNIT, "CALL_S_AMBULANCE_COMES")


func _taken() -> void:
	for man: SceneActor in wounded:
		if is_instance_valid(man):
			man.queue_free()
			taken += 1
	wounded.clear()
	_check()


func _cones(along: float) -> void:
	cones += 1
	var points: PackedVector3Array = PackedVector3Array()
	for i: int in 4:
		points.append(road(along + 0.8 * float(i) * signf(-along), -3.6 + 1.5 * float(i)))
	add_child(RoadProps.make_cones(points))
	if cones == 2:
		hint("CALL_H_ACCIDENT_AID")
		photo = add_point(road(-1.0, -5.0), "CALL_P_PHOTO", 1.0, func() -> void:
			photographed = true
			_check())
		traffic_point = add_point(road(-13.5, -4.2), "CALL_P_DIRECT", 8.0, func() -> void:
			directed = true
			_check())
	_check()


func _aid(man: SceneActor) -> void:
	helped += 1
	speak("CALL_S_THANKS_WEAK")
	man.set_rest_pose(HumanModel.Pose.SIT_WOUNDED)
	if helped == 1:
		dispatch_call.add_incident(&"life_saved")
	_check()


func _check() -> void:
	if for_unit or done:
		return
	if cones >= 2 and photographed and directed and wounded.is_empty():
		speak("CALL_S_ROAD_CLEAR", {}, &"rafi")
		finish(true)
	elif cones >= 2:
		hint("CALL_H_ACCIDENT_REST" if helped > 0 else "CALL_H_ACCIDENT_AID")


func unit_jobs() -> Array[Dictionary]:
	return [{"at": road(-10.0, -1.0), "s": 3.0, "then": _cones.bind(-11.0)}, {"at": road(1.2, 2.6), "s": 8.0, "pose": HumanModel.Pose.KNEEL_WORK, "face": road(1.5, 1.9)},
			{"at": road(8.6, -1.0), "s": 3.0, "then": _cones.bind(9.0)}, {"at": road(-13.5, -3.6), "s": 26.0, "pose": HumanModel.Pose.DIRECT_TRAFFIC, "face": road(-30.0, -3.6)}]


func get_bot_action() -> Dictionary:
	for list: Array in [cone_points, aid]:
		for point: Variant in list:
			if is_instance_valid(point) and (point as Interactable).enabled:
				return {"do": &"interact", "target": point}
	for point: Interactable in [photo, traffic_point]:
		if point != null and point.enabled:
			return {"do": &"interact", "target": point}
	return BOT_WAIT
