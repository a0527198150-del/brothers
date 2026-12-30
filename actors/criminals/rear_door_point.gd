class_name RearDoorPoint
extends Interactable
## The rear door of a police car (or the prisoner van) where an escorted, cuffed suspect is put in
## with E (partE §3.3 step 6). Added to a vehicle on demand by RearDoorPoint.ensure(vehicle);
## enabled only while someone is escorting a suspect. One seat in a police car, 6 in a van
## (vehicle in group "prisoner_van").

## A suspect was put in.
signal prisoner_loaded(prisoner: Node3D)

const NODE_NAME: String = "AIRearDoor"
const PROMPT_KEY: String = "AI_PROMPT_PUT_IN_CAR"
const VAN_GROUP: StringName = &"prisoner_van"
const CAR_CAPACITY: int = 1
const VAN_CAPACITY: int = 6
## Local position on the car (+Z is the front of our cars): right rear door.
const DOOR_OFFSET: Vector3 = Vector3(-1.15, 1.0, -0.6)

## How many prisoners fit.
var capacity: int = CAR_CAPACITY
## Prisoners inside (weak: freed ones are skipped).
var prisoners: Array[Node3D] = []
var _escorts: int = 0


## The door point of [param vehicle], made the first time.
static func ensure(vehicle: Node3D) -> RearDoorPoint:
	var existing: RearDoorPoint = vehicle.get_node_or_null(NODE_NAME) as RearDoorPoint
	if existing != null:
		return existing
	var door: RearDoorPoint = RearDoorPoint.new()
	door.name = NODE_NAME
	door.kind = Interactable.KIND_USE
	door.prompt_key = PROMPT_KEY
	door.range_m = 2.4
	door.target = vehicle
	door.position = DOOR_OFFSET
	door.capacity = VAN_CAPACITY if vehicle.is_in_group(VAN_GROUP) else CAR_CAPACITY
	var any: DrivableVehicle = vehicle as DrivableVehicle
	if any != null:
		door.capacity = any.get_prisoner_capacity()
		door.position = any.get_prisoner_door()
	door.enabled = false
	vehicle.add_child(door)
	return door


## Seats left.
func get_free_seats() -> int:
	_prune()
	return maxi(capacity - prisoners.size(), 0)


## A suspect is being walked here (+1) or not any more (-1). Enables the prompt while > 0.
func set_escort_active(active: bool) -> void:
	_escorts = maxi(_escorts + (1 if active else -1), 0)
	enabled = _escorts > 0 and get_free_seats() > 0


## Seats [param prisoner]. False when full.
func add_prisoner(prisoner: Node3D) -> bool:
	if get_free_seats() <= 0 or prisoners.has(prisoner):
		return false
	prisoners.append(prisoner)
	if target is DrivableVehicle:
		(target as DrivableVehicle).seat_person(prisoner, VehicleModel.Who.PRISONER, true)
	enabled = _escorts > 0 and get_free_seats() > 0
	prisoner_loaded.emit(prisoner)
	return true


## Takes [param prisoner] out (booking at the station).
func remove_prisoner(prisoner: Node3D) -> void:
	prisoners.erase(prisoner)
	if target is DrivableVehicle:
		(target as DrivableVehicle).release_person(prisoner)


func _prune() -> void:
	for i: int in range(prisoners.size() - 1, -1, -1):
		if not is_instance_valid(prisoners[i]):
			prisoners.remove_at(i)
