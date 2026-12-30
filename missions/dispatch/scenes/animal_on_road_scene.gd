extends CallScene
## Call 24: a cow or a big stray dog stands in the road. Stop the traffic, walk up slowly (running scares it), take it by
## the rope, and lead it to the farmer at the roadside. With Meir there Raam herds it by himself.

const SCARE_M: float = 6.0
const CALM_SPEED: float = 2.6
const ROAM_M: float = 13.0

var beast: Node3D = null
var legs: Array[Node3D] = []
var farmer: SceneActor = null
var rope: Interactable = null
var is_cow: bool = true
var led: bool = false
var stopped: bool = false
var stop_point: Interactable = null
var _last: Vector3 = Vector3.ZERO
var _phase: float = 0.0
var _flee: Vector3 = Vector3.ZERO


func build() -> void:
	trust_event = &"harm_prevented"
	is_cow = rng.randf() < 0.6
	beast = Node3D.new()
	beast.name = "Animal"
	add_child(beast)
	beast.global_position = road(0.0, -3.4)
	beast.rotation.y = dispatch_call.road_yaw + 1.2
	_build_beast()
	farmer = add_man(at(-7.0, -2.6), facing_yaw(at(-7.0, -2.6), road(0.0, -3.4)), old_man_look())
	farmer.set_rest_pose(HumanModel.Pose.SHOUT)
	_block_traffic(beast)


func _build_beast() -> void:
	var s: float = 1.0 if is_cow else 0.52
	var coat: Color = Color(0.36, 0.2, 0.1) if is_cow else Color(0.42, 0.34, 0.22)
	var body: Node3D = add_prop(Vector3.ZERO, 0.0, {&"coat": coat, &"white": Color(0.85, 0.82, 0.76), &"dark": Color(0.07, 0.05, 0.04)}, func(kit: VehicleMeshKit) -> void:
		kit.append_mesh(&"coat", CarShapeBuilder.rounded_box(Vector3(0.62, 0.72, 1.6) * s, 0.24 * s), Transform3D(Basis.IDENTITY, Vector3(0.0, 1.05, 0.0) * s))
		kit.append_mesh(&"white", CarShapeBuilder.rounded_box(Vector3(0.64, 0.34, 0.5) * s, 0.14 * s), Transform3D(Basis.IDENTITY, Vector3(0.0, 1.1, -0.35) * s))
		kit.append_mesh(&"coat", CarShapeBuilder.rounded_box(Vector3(0.32, 0.42, 0.7) * s, 0.14 * s), Transform3D(Basis(Vector3.RIGHT, -0.7), Vector3(0.0, 1.36, 0.92) * s))
		kit.append_mesh(&"coat", CarShapeBuilder.rounded_box(Vector3(0.28, 0.3, 0.56) * s, 0.11 * s), Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(0.0, 1.58, 1.3) * s))
		kit.append_mesh(&"dark", CarShapeBuilder.rounded_box(Vector3(0.22, 0.16, 0.12) * s, 0.05 * s), Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(0.0, 1.5, 1.57) * s))
		for side: float in [1.0, -1.0]:
			kit.append_mesh(&"coat", CarShapeBuilder.rounded_box(Vector3(0.22, 0.09, 0.05) * s, 0.02 * s), Transform3D(Basis(Vector3.BACK, 0.4 * side), Vector3(0.22 * side, 1.68, 1.12) * s))
			if is_cow:
				kit.add_box(&"white", Vector3(0.035, 0.18, 0.035), Transform3D(Basis(Vector3.BACK, -0.5 * side), Vector3(0.13 * side, 1.8, 1.18)))
		kit.add_box(&"dark", Vector3(0.04, 0.6, 0.04) * s, Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(0.0, 0.95, -0.86) * s)))
	body.reparent(beast, false)
	body.transform = Transform3D.IDENTITY
	for i: int in 4:
		var side: float = 1.0 if i % 2 == 0 else -1.0
		var leg: Node3D = add_prop(Vector3.ZERO, 0.0, {&"coat": coat, &"dark": Color(0.07, 0.05, 0.04)}, func(kit: VehicleMeshKit) -> void:
			kit.append_mesh(&"coat", CarShapeBuilder.rounded_box(Vector3(0.15, 0.78, 0.17) * s, 0.06 * s), Transform3D(Basis.IDENTITY, Vector3(0.0, -0.36, 0.0) * s))
			kit.add_box(&"dark", Vector3(0.13, 0.1, 0.15) * s, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.76, 0.0) * s)))
		leg.reparent(beast, false)
		leg.transform = Transform3D(Basis.IDENTITY, Vector3(0.2 * side, 0.81, 0.55 if i < 2 else -0.6) * s)
		legs.append(leg)


func arrive() -> void:
	speak("CALL_S_ANIMAL_FARMER")
	hint("CALL_H_ANIMAL_STOP")
	stop_point = add_point(road(-9.0, -3.4), "CALL_P_STOP_TRAFFIC", 2.0, func() -> void:
		stopped = true
		hint("CALL_H_ANIMAL_SLOW"))
	rope = add_point(beast.global_position, "CALL_P_ROPE", 1.5, _take, 2.8)


func _take() -> void:
	led = true
	hint("CALL_H_ANIMAL_LEAD")
	speak("CALL_S_ANIMAL_CALM", {}, &"meir")


func step(delta: float) -> void:
	super(delta)
	var goal: Vector3 = beast.global_position
	var speed: float = 1.7
	var man: Node3D = player()
	if led:
		var guide: Vector3 = farmer.global_position if for_unit or man == null else man.global_position
		if guide.distance_to(goal) > 2.2:
			goal = guide
	elif not for_unit and man != null and arrived and man.visible:
		var player_speed: float = man.global_position.distance_to(_last) / maxf(delta, 0.001)
		if player_speed > CALM_SPEED and player_speed < 20.0 and man.global_position.distance_to(beast.global_position) < SCARE_M:
			# A few steps along the road, never far: it gets tired and stands again.
			var along: Vector3 = road(1.0, 0.0) - road(0.0, 0.0)
			var way: float = signf((beast.global_position - man.global_position).dot(along))
			var from_start: float = (beast.global_position - road(0.0, 0.0)).dot(along)
			_flee = along * way * 4.0 if absf(from_start + way * 4.0) < ROAM_M else Vector3.ZERO
		if _flee.length() > 0.2:
			goal = beast.global_position + _flee
			speed = 3.4
			_flee = _flee.move_toward(Vector3.ZERO, delta * 3.4)
		_last = man.global_position
	var to: Vector3 = goal - beast.global_position
	to.y = 0.0
	if to.length() > 0.3:
		var dir: Vector3 = to.normalized()
		beast.rotation.y = lerp_angle(beast.rotation.y, atan2(dir.x, dir.z), minf(1.0, delta * 2.4))
		beast.global_position += dir * minf(speed * delta, to.length())
		_phase += delta * speed * 3.2
	for i: int in 4:
		legs[i].rotation.x = sin(_phase + (PI if i in [1, 2] else 0.0)) * (0.42 if to.length() > 0.3 else 0.0)
	if rope != null and is_instance_valid(rope):
		rope.global_position = beast.global_position + Vector3.UP * 0.9


func tick(_delta: float) -> void:
	if led and beast.global_position.distance_to(farmer.global_position) < 4.0 and not done:
		farmer.set_rest_pose(HumanModel.Pose.LOCOMOTION)
		speak("CALL_S_ANIMAL_THANKS")
		finish(true)


func unit_jobs() -> Array[Dictionary]:
	return [{"at": road(-9.0, -3.0), "s": 14.0, "pose": HumanModel.Pose.DIRECT_TRAFFIC, "face": road(-30.0, -3.4)},
			{"at": beast.global_position + Vector3(1.4, 0.0, 0.4), "s": 3.0, "face": beast.global_position, "then": _take},
			{"at": at(-6.0, -3.0), "s": 6.0, "face": at(-7.0, -2.6)}]


func get_bot_action() -> Dictionary:
	if not stopped:
		return {"do": &"interact", "target": stop_point}
	if not led:
		return {"do": &"interact", "target": rope, "slow": true}
	return {"do": &"walk", "at": farmer.global_position}
