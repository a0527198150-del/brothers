extends CallScene
## Call 23: a boat without lights off the quay at night. Signal it with the torch from the edge (or let the marine unit
## bring it in): it comes to the quay; its skipper is checked and arrested when the hold is full of smuggled crates.

const OUT_M: float = 58.0
const COME_S: float = 16.0

var boat: Node3D = null
var skipper: Suspect = null
var signal_point: Interactable = null
var signalled: bool = false
var landed: bool = false
var start: Vector3 = Vector3.ZERO
var quay: Vector3 = Vector3.ZERO
var _come_s: float = 0.0


func build() -> void:
	var out: Vector3 = Vector3(sin(dispatch_call.yaw), 0.0, cos(dispatch_call.yaw))
	quay = origin() + out * 5.5
	start = origin() + out * OUT_M + out.cross(Vector3.UP) * 14.0
	start.y = CityPlan.WATER_Y + 0.1
	quay.y = CityPlan.WATER_Y + 0.1
	boat = add_prop(start, dispatch_call.yaw + PI * 0.4, {&"hull": Color(0.1, 0.13, 0.17), &"deck": Color(0.38, 0.27, 0.16), &"cabin": Color(0.6, 0.6, 0.58), &"glass": Color(0.05, 0.06, 0.07)}, func(kit: VehicleMeshKit) -> void:
		kit.append_mesh(&"hull", CarShapeBuilder.rounded_extrusion(PackedVector2Array([Vector2(3.6, 0.7), Vector2(2.6, -0.25), Vector2(-2.9, -0.3), Vector2(-3.1, 0.55)]), 1.15, 1.3, 0.12), Transform3D.IDENTITY)
		kit.append_mesh(&"deck", CarShapeBuilder.rounded_box(Vector3(2.1, 0.08, 5.6), 0.03), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.62, -0.1)))
		kit.append_mesh(&"cabin", CarShapeBuilder.rounded_box(Vector3(1.5, 1.35, 1.5), 0.08), Transform3D(Basis.IDENTITY, Vector3(0.0, 1.3, 0.6)))
		kit.add_box(&"glass", Vector3(1.3, 0.5, 0.05), Transform3D(Basis.IDENTITY, Vector3(0.0, 1.55, 1.36)))
		for i: int in 3:
			kit.add_box(&"deck", Vector3(0.6, 0.55, 0.6), Transform3D(Basis.IDENTITY, Vector3(-0.35 + 0.7 * float(i % 2), 0.93, -1.2 - 0.65 * float(i / 2)))))


func arrive() -> void:
	hint("CALL_H_BOAT_SIGNAL")
	partner_says("CALL_S_BOAT_PARTNER")
	signal_point = add_point(at(0.0, 1.5), "CALL_P_SIGNAL", 2.5, _signal, 3.4)
	if for_unit:
		_signal()


func _signal() -> void:
	signalled = true
	hint("CALL_H_BOAT_COMES")
	speak("CALL_S_BOAT_COMES", {}, &"rafi")


func step(delta: float) -> void:
	super(delta)
	if boat == null:
		return
	var goal: Vector3 = start
	if signalled:
		_come_s = minf(_come_s + delta, COME_S)
		goal = start.lerp(quay, smoothstep(0.0, 1.0, _come_s / COME_S))
	goal.y += 0.07 * sin(time_s * 1.3)
	var move: Vector3 = goal - boat.global_position
	if Vector2(move.x, move.z).length() > 0.02:
		boat.rotation.y = lerp_angle(boat.rotation.y, atan2(move.x, move.z), minf(1.0, delta * 1.2))
	boat.global_position = goal
	boat.rotation.z = 0.04 * sin(time_s * 0.9)


func tick(_delta: float) -> void:
	if signalled and not landed and _come_s >= COME_S:
		landed = true
		skipper = add_suspect(at(1.0, 1.2), {"courage": 0.3, "preferred_flight": &"foot", "archetype": &"smuggler", "may_shoot": false}) as Suspect
		hint("CALL_H_BOAT_ARREST")
		speak("CALL_S_BOAT_CRATES", {}, &"meir")
	if skipper != null and suspects_settled():
		finish(caught_any())


func unit_jobs() -> Array[Dictionary]:
	return [{"at": at(0.0, 1.2), "s": COME_S + 2.0, "pose": HumanModel.Pose.SHOUT, "face": start}]


func get_bot_action() -> Dictionary:
	if not signalled:
		return {"do": &"interact", "target": signal_point}
	return {"do": &"arrest", "target": skipper} if is_instance_valid(skipper) and skipper.is_at_large() else BOT_WAIT
