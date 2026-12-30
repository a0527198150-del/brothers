class_name VehicleSpec
extends Resource
## Everything about one type of land vehicle (partE §6.8, partD "סוכנות רכב"): what it is, how it is built, how it
## drives, who sits where, what it costs. One file per type in res://data/vehicles/<id>.tres (written by
## vehicles/tools/build_vehicle_data.gd); read through VehicleCatalog.

## Kinds of vehicles (they behave differently in traffic and in the driver AI).
const KIND_CAR: StringName = &"car"
const KIND_HEAVY: StringName = &"heavy"
const KIND_BUS: StringName = &"bus"
const KIND_MOTORCYCLE: StringName = &"motorcycle"
const KIND_BICYCLE: StringName = &"bicycle"
const KIND_SLOW: StringName = &"slow"

@export var id: StringName = &""
@export var name_key: String = ""
@export var kind: StringName = KIND_CAR
## police, civil, service (ambulance, fire engine, garbage truck...) or criminal.
@export var group: StringName = &"civil"
## Body shape (VehicleBodies builds the mesh from it).
@export var body: StringName = &"sedan"

@export_group("Size")
@export var length: float = 4.85
@export var width: float = 1.85
@export var height: float = 1.46
## Axle positions along the car (first = front) and the wheel centres' x per axle.
@export var axle_z: PackedFloat32Array = PackedFloat32Array([1.46, -1.36])
@export var track: float = 0.79
@export var wheel_radius: float = 0.34
@export var wheel_width: float = 0.23
@export var dual_rear: bool = false
## Solid boxes of the body (car space).
@export var boxes: Array[AABB] = []

@export_group("People")
## Head centre of every seat; seat 0 is the driver. Seats beyond it: front passenger, then the back.
@export var seats: PackedVector3Array = PackedVector3Array()
## Seats that hold prisoners (indexes into seats).
@export var prisoner_seats: PackedInt32Array = PackedInt32Array()
## The rider sits in the open (motorcycle, bicycle, tractor, forklift).
@export var open: bool = false

@export_group("Rules")
## Ratings 1-10 of the plan's table (speed / control / durability).
@export var speed_rating: int = 5
@export var control_rating: int = 5
@export var durability_rating: int = 5
## Damage taken is multiplied by this (0.2 = armoured).
@export var damage_factor: float = 1.0
@export var bullet_proof: bool = false
## Shop item in data/economy/vehicle_prices.tres ("" = not for sale).
@export var price_item: StringName = &""
@export var rank_required: int = 1
## Price used for repair costs (10 % per damage stage).
@export var repair_value: int = 6000
@export var has_siren: bool = false
## Marked police car: criminals notice it, lookouts whistle.
@export var marked_police: bool = false
## How fast suspicion rises when it tails somebody (0.5 = unmarked).
@export var tail_factor: float = 1.0
## The player may drive it (buses are not taken).
@export var player_may_drive: bool = true
## Grip multiplier on dirt, gravel and grass relative to an ordinary car (off-roaders > 1).
@export var offroad_factor: float = 1.0

@export_group("Look")
@export var paint_a: Color = Color(0.5, 0.5, 0.52)
@export var paint_b: Color = Color(0.92, 0.93, 0.94)
@export var metallic: float = 0.35
## Paints of the traffic (empty = always paint_a).
@export var palette: PackedColorArray = PackedColorArray()
## Share in ordinary traffic, per district (CrimeSystem order, 7 values).
@export var traffic_share: PackedFloat32Array = PackedFloat32Array()
## Game hours it is on the street (from, to); (0, 24) = always.
@export var traffic_hours: Vector2 = Vector2(0.0, 24.0)
@export var engine_pitch: float = 1.0

@export_group("Driving")
@export var tuning: VehicleTuning


func seat_count() -> int:
	return seats.size()


## Distance between the first and the last axle.
func wheelbase() -> float:
	return axle_z[0] - axle_z[axle_z.size() - 1] if axle_z.size() > 1 else length * 0.55


func is_police() -> bool:
	return group == &"police"


## Seats for officers (all seats that are not for prisoners).
func officer_seats() -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for i: int in seats.size():
		if not prisoner_seats.has(i):
			out.append(i)
	return out
