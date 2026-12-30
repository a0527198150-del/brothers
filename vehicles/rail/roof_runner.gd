class_name RoofRunner
extends Node
## Runs a suspect along the roofs of a FreightTrain (mission 2.5): over the running boards, jumping from car to car,
## ducking under low beams, waiting at the end of the train. Works on any CharacterBody3D with a HumanModel; the
## actor's own brain rests meanwhile. Stops the moment his ArrestableComponent says he is down, cuffed or gives up.

signal jumped(from_car: int, to_car: int)
signal reached_end
signal caught

const GRAVITY: float = 9.8
const DUCK_AHEAD_S: float = 0.9
const LOOK_BACK_S: float = 2.5

var actor: CharacterBody3D = null
var train: FreightTrain = null
var speed: float = 4.3
## Runs to this car (index in the train) and stops there; -1 = to the last one.
var goal_car: int = -1
## Way along the train: +1 = away from the engine.
var toward_tail: float = 1.0
var running: bool = false
var car_index: int = 1
## Place along the train, metres behind the engine's front.
var along: float = 0.0
var _side: float = 0.0
var _height: float = 0.0
var _fall: float = 0.0
var _airborne: bool = false
var _t: float = 0.0


## Puts [param who] on the roof of car [param from_car] and lets him run.
static func start(who: CharacterBody3D, on: FreightTrain, from_car: int, run_speed: float = 4.3, to_car: int = -1) -> RoofRunner:
	var r: RoofRunner = RoofRunner.new()
	r.name = "RoofRunner"
	r.actor = who
	r.train = on
	r.car_index = clampi(from_car, 1, on.cars.size() - 1)
	r.goal_car = to_car if to_car >= 0 else on.cars.size() - 1
	r.toward_tail = 1.0 if r.goal_car >= r.car_index else -1.0
	r.speed = run_speed
	r.process_physics_priority = -40
	on.add_child(r)
	r._begin()
	return r


func _begin() -> void:
	along = train._offsets[car_index]
	_height = train.cars[car_index].get_roof_height()
	actor.set_physics_process(false)
	running = true
	_apply(0.0)
	train.cars[car_index].ride.add_rider(actor)


func _physics_process(delta: float) -> void:
	if actor == null or not is_instance_valid(actor):
		queue_free()
		return
	_t += delta
	var arrest: ArrestableComponent = actor.get(&"arrestable") as ArrestableComponent
	if arrest != null and arrest.state in [ArrestableComponent.State.DOWN, ArrestableComponent.State.CUFFED, ArrestableComponent.State.KNEELING, ArrestableComponent.State.SURRENDERED]:
		if running:
			running = false
			_apply(0.0)
			caught.emit()
			_release()
		return
	if not running:
		_apply(delta)
		return
	var v: float = speed
	along += toward_tail * v * delta
	_follow_cars(delta)
	_duck()
	if _done():
		running = false
		reached_end.emit()
	_apply(delta)


func _done() -> bool:
	var stop: float = train._offsets[goal_car] + toward_tail * (train.cars[goal_car].get_length() * 0.5 - 1.2)
	return (along - stop) * toward_tail >= 0.0


## Which car is under him, and the hop over the gap.
func _follow_cars(delta: float) -> void:
	var under: int = -1
	for i: int in train.cars.size():
		if absf(along - train._offsets[i]) <= train.cars[i].get_length() * 0.5:
			under = i
			break
	var ground: float = train.cars[under].get_roof_height() if under >= 0 else -10.0
	if not _airborne:
		var edge: float = train._offsets[car_index] + toward_tail * train.cars[car_index].get_length() * 0.5
		if (along - (edge - toward_tail * 0.35)) * toward_tail >= 0.0 and car_index != goal_car:
			var next: int = car_index + int(toward_tail)
			_airborne = true
			var rise: float = train.cars[next].get_roof_height() - _height
			_fall = 2.9 + maxf(0.0, rise) * 2.4
			jumped.emit(car_index, next)
			car_index = next
	else:
		_fall -= GRAVITY * delta
		_height += _fall * delta
		if under == car_index and _height <= ground:
			_height = ground
			_airborne = false
			_fall = 0.0


func _duck() -> void:
	var s: float = train.head_s - train.direction * along
	var ducking: bool = false
	for beam: OverheadBeam in train.beams:
		var gap: float = (beam.s - s) * train.direction
		if gap > -1.0 and gap < maxf(train.speed, 1.0) * DUCK_AHEAD_S + 1.0:
			ducking = true
	if ducking:
		actor.set_meta(&"ducking", true)
	elif actor.has_meta(&"ducking"):
		actor.remove_meta(&"ducking")
	var m: HumanModel = PersonPose.model_of(actor)
	if m != null:
		m.crouching = ducking


func _apply(_delta: float) -> void:
	var car: RailCar = train.cars[car_index]
	var local_z: float = -(along - train._offsets[car_index])
	# The car's frame is right for the hop too: neighbours are nearly in line.
	actor.global_position = car.to_global(Vector3(_side, _height, local_z))
	actor.velocity = Vector3.ZERO
	var heading: Vector3 = -car.global_basis.z * toward_tail
	var yaw: float = atan2(-heading.x, -heading.z)
	if actor.has_method(&"set_facing_yaw"):
		actor.call(&"set_facing_yaw", yaw)
	else:
		actor.set(&"_facing_yaw", yaw)
		var m: HumanModel = PersonPose.model_of(actor)
		if m != null:
			m.rotation.y = yaw - actor.rotation.y
	var model: HumanModel = PersonPose.model_of(actor)
	if model != null:
		model.move_speed = speed if running else 0.0
		if running:
			model.set_pose(HumanModel.Pose.LOCOMOTION)


## Gives him back to his own brain (he keeps riding on the roof).
func _release() -> void:
	actor.set_physics_process(true)
	if actor.has_meta(&"ducking"):
		actor.remove_meta(&"ducking")
	queue_free()


func stop() -> void:
	running = false
