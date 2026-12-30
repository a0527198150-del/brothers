extends CallScene
## Call 21: the traffic light of a crossing is out of order. Stand in the middle and direct the traffic by hand until the
## city technician has repaired it.

const DIRECT_S: float = 10.0

var light: TrafficLight = null
var spot: Interactable = null
var repair: ServiceVehicles.Job = null
var directing: bool = false
var fixed: bool = false
var _blink_s: float = 0.0


func build() -> void:
	trust_event = &"harm_prevented"
	light = director.find_light(origin())
	if light != null:
		light.set_out_of_order(true, false)


func arrive() -> void:
	hint("CALL_H_LIGHT")
	spot = add_point(origin() + Vector3(0.0, 0.0, 0.6), "CALL_P_DIRECT", DIRECT_S, _directed, 3.4)
	repair = call_service(ServiceVehicles.TECHNICIAN, origin() + Vector3(9.0, 0.0, 9.0), 9.0, _repaired)
	if not for_unit:
		RadioSystem.say(RadioSystem.DISPATCH_UNIT, "CALL_S_TECHNICIAN_COMES")


func step(delta: float) -> void:
	super(delta)
	if light == null or fixed:
		return
	# Out of order: yellow both ways, on and off.
	_blink_s += delta
	light.set_out_of_order(fmod(_blink_s, 1.0) < 0.5, directing)


func _directed() -> void:
	directing = true
	speak("CALL_S_LIGHT_GOOD", {}, &"rafi")
	if fixed:
		finish(true)
	else:
		hint("CALL_H_LIGHT_WAIT")


func _repaired() -> void:
	fixed = true
	_restore()
	RadioSystem.say(RadioSystem.DISPATCH_UNIT, "CALL_S_LIGHT_FIXED")
	if directing or for_unit:
		finish(true)


func _restore() -> void:
	if light != null and is_instance_valid(light):
		light.repair()
		light = null


func finish(success: bool) -> void:
	_restore()
	super(success)


func _exit_tree() -> void:
	_restore()


func unit_jobs() -> Array[Dictionary]:
	return [{"at": origin(), "s": 110.0, "pose": HumanModel.Pose.DIRECT_TRAFFIC, "face": origin() + Vector3(10.0, 0.0, 0.0), "then": _directed}]


func unit_step(agent: UnitAgent, delta: float) -> StringName:
	directing = _busy_jobs.size() > 0
	return super(agent, delta)


func get_bot_action() -> Dictionary:
	return {"do": &"interact", "target": spot} if spot != null and spot.enabled else BOT_WAIT
