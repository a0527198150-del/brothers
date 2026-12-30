class_name Swimmer
extends Node3D
## A person in the water: bobs with the waves, drifts with the current, waves for help. He never drowns: he waits
## until a life ring reaches him (LifeRing), holds it, is pulled to the boat and climbs aboard; or a boat crew takes
## him out by itself (recover_after). Mission "man overboard", tour passengers, somebody who missed a jump.

signal grabbed_ring(ring: LifeRing)
## He is on board; [param boat] took him in.
signal rescued(swimmer: Swimmer, boat: Boat)

enum State { WAITING, ON_RING, CLIMBING, DONE }

const GROUP: StringName = &"swimmers"
const FLOAT_BELOW_M: float = 1.32
const REACH_M: float = 1.8
const PULL_SPEED: float = 1.7
const CLIMB_S: float = 1.6
const DRIFT_SHARE: float = 0.8

## Who it is: a HumanModel or an actor with one. Empty = a harbour worker.
@export var person: Node3D
@export var look_seed: int = 11
@export var swimmer_id: StringName = &"swimmer"

var state: int = State.WAITING
var ring: LifeRing = null
var boat: Boat = null
var _t: float = 0.0
var _climb_s: float = 0.0
var _auto_s: float = -1.0
var _auto_boat: Boat = null
var _auto_done: Callable = Callable()
var _climb_from: Vector3 = Vector3.ZERO


func _ready() -> void:
	add_to_group(GROUP)
	if person == null:
		person = BoatPeople.make_fisherman(look_seed)
	if person.get_parent() == null:
		add_child(person)
	elif person.get_parent() != self:
		person.reparent(self, false)
	person.position = Vector3(0.0, -FLOAT_BELOW_M, 0.0)
	person.rotation = Vector3.ZERO
	_t = float(look_seed) * 0.37
	_follow_water()


func _physics_process(delta: float) -> void:
	_t += delta
	match state:
		State.WAITING:
			var flow: Vector3 = WaterProbe.get_flow(global_position.x, global_position.z)
			global_position += flow * DRIFT_SHARE * delta
			_follow_water()
			PersonPose.swim(person, _t)
			if _auto_s > 0.0:
				_auto_s -= delta
				if _auto_s <= 0.0:
					_recovered_by_crew()
		State.ON_RING:
			_pull(delta)
		State.CLIMBING:
			_climb(delta)


func _follow_water() -> void:
	global_position.y = WaterProbe.get_height(global_position.x, global_position.z)


## A ring lies in the water within reach: he takes it.
func grab(new_ring: LifeRing) -> bool:
	if state != State.WAITING or new_ring == null:
		return false
	ring = new_ring
	boat = new_ring.boat
	state = State.ON_RING
	PersonPose.hold_ring(person)
	grabbed_ring.emit(ring)
	return true


func can_reach(point: Vector3) -> bool:
	return Vector2(point.x - global_position.x, point.z - global_position.z).length() <= REACH_M


## The boat's crew (AI boats) or the wash of time brings him back: used for tour passengers.
func recover_after(by: Boat, seconds: float, done: Callable = Callable()) -> void:
	_auto_boat = by
	_auto_s = seconds
	_auto_done = done


func _recovered_by_crew() -> void:
	var p: Node3D = person
	state = State.DONE
	if is_instance_valid(_auto_boat):
		remove_child(p)
		if _auto_done.is_valid():
			_auto_done.call(p)
		else:
			_auto_boat.seat_person(_auto_boat.get_free_seat(), p, true)
		rescued.emit(self, _auto_boat)
	queue_free()


## Pulled in on the line while the boat is slow (a fast boat only drags the ring along).
func _pull(delta: float) -> void:
	if not is_instance_valid(boat):
		state = State.WAITING
		return
	var gate: Vector3 = boat.to_global(Vector3(signf(boat.to_local(global_position).x) * (boat.spec.beam_m * 0.5 + 0.35), 0.0, -boat.spec.length_m * 0.22))
	var to: Vector3 = gate - global_position
	to.y = 0.0
	var speed: float = PULL_SPEED if absf(boat.get_speed_kmh()) < 8.0 else 0.0
	global_position += to.normalized() * minf(speed * delta, to.length()) + boat.get_velocity_now() * delta * 0.9
	_follow_water()
	if to.length() > 0.05:
		rotation.y = atan2(-to.x, -to.z)
	if is_instance_valid(ring):
		ring.global_position = global_position + global_basis * Vector3(0.0, 0.05, -0.42)
	if to.length() < 0.35:
		state = State.CLIMBING
		_climb_s = 0.0
		_climb_from = boat.to_local(global_position)


func _climb(delta: float) -> void:
	_climb_s += delta
	var u: float = clampf(_climb_s / CLIMB_S, 0.0, 1.0)
	var seat: int = boat.get_free_seat()
	var target: Vector3 = boat.spec.seats[seat] if seat >= 0 else Vector3(0.0, boat.spec.deck_y, -boat.spec.length_m * 0.3)
	var over: Vector3 = _climb_from.lerp(target + Vector3.UP * FLOAT_BELOW_M, u)
	over.y += sin(u * PI) * 0.7
	global_position = boat.to_global(over)
	PersonPose.climb(person, u * 3.0)
	if u >= 1.0:
		_come_aboard(seat)


func _come_aboard(seat: int) -> void:
	state = State.DONE
	if is_instance_valid(ring):
		ring.stow()
	if seat >= 0:
		boat.seat_person(seat, person)
	rescued.emit(self, boat)
	queue_free()
