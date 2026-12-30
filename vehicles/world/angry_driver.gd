class_name AngryDriver
extends Node3D
## The driver of a car the player hit: gets out, shouts at the police with his arms, takes a picture, and after a while
## gets back in and drives on (partE). Never in the way of a bullet or a car: he stands at his own door.

const STAY_S: float = 14.0
const FAR_M: float = 45.0
const GESTURE_S: float = 2.4

var model: HumanModel = null
var vehicle: DrivableVehicle = null
var lead: Node3D = null
var _time: float = 0.0
var _wait_stop: float = 6.0
var _seated_who: int = 0


## Lets the driver of [param hit] out once the car stands.
static func get_out(hit: DrivableVehicle, who_hit: Node3D) -> AngryDriver:
	var man: AngryDriver = AngryDriver.new()
	man.vehicle = hit
	man.lead = who_hit
	hit.get_parent().add_child(man)
	return man


func _ready() -> void:
	visible = false


func _process(delta: float) -> void:
	if not is_instance_valid(vehicle):
		queue_free()
		return
	if model == null:
		_wait_stop -= delta
		if absf(vehicle.get_speed_mps()) < 0.4:
			_step_out()
		elif _wait_stop < 0.0:
			_done()
		return
	_time += delta
	if is_instance_valid(lead):
		var to: Vector3 = lead.global_position - global_position
		to.y = 0.0
		if to.length() > 0.5:
			global_basis = Basis.looking_at(to.normalized(), Vector3.UP)
		if to.length() > FAR_M:
			_time = STAY_S
	# Arms, then the camera of his phone.
	var beat: int = floori(_time / GESTURE_S) % 3
	model.set_pose(HumanModel.Pose.SHOUT if beat != 2 else HumanModel.Pose.STAND_WORK)
	if _time >= STAY_S:
		_step_in()


func _step_out() -> void:
	if not vehicle.is_seat_taken(0):
		_done()
		return
	_seated_who = vehicle.model.get_seat_who(0)
	vehicle.model.set_seat(0, false)
	vehicle.play_door_sound(true)
	model = HumanModel.new()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = vehicle.plate.hash()
	model.look = HumanLook.random_civilian(rng)
	add_child(model)
	global_position = vehicle.get_exit_position(0) - Vector3.UP * 0.2
	visible = true


func _step_in() -> void:
	vehicle.model.set_seat(0, true, _seated_who)
	vehicle.play_door_sound(false)
	var driver: RoadDriver = RoadDriver.of(vehicle)
	if driver != null and driver.behaviour is PullOverBehaviour:
		(driver.behaviour as PullOverBehaviour).release(driver)
	_done()


func _done() -> void:
	vehicle.remove_meta(&"was_hit")
	queue_free()
