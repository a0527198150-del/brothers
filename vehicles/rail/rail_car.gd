class_name RailCar
extends Node3D
## One freight car or the engine on a RailTrack: rides on two bogies, sways in curves, nods over the joints. The
## body is solid and walkable; whoever stands on it rides along (RideFrame), ladders lead up from the ground and
## from lower cars. Placed by its train with [method place].

const SWAY_PER_CURVE: float = 0.0085
const SWAY_MAX: float = 0.05
const JOLT_M: float = 0.012
const RAIL_JOINT_M: float = 12.0
const LADDER_RANGE_M: float = 1.7

var kind: StringName = RailCarBuilder.BOX
var variant: int = 0
var index: int = 0
var track: RailTrack = null
## Distance of the middle of the car along the track.
var s: float = 0.0
## +1 = the car's front looks along +s.
var facing: float = 1.0
var speed: float = 0.0
var body: StaticBody3D = null
var ride: RideFrame = null
var bogies: Array[MeshInstance3D] = []
var ladders: Array[RailLadder] = []
var _half_bogie: float = 4.3


static func create(new_kind: StringName, new_variant: int, new_index: int) -> RailCar:
	var car: RailCar = RailCar.new()
	car.kind = new_kind
	car.variant = new_variant
	car.index = new_index
	car.name = "Car%d_%s" % [new_index, new_kind]
	return car


func _ready() -> void:
	_half_bogie = float(RailCarBuilder.SPECS[kind]["bogie"])
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = RailCarBuilder.get_mesh(kind, variant)
	add_child(mi)
	for i: int in 2:
		var bogie: MeshInstance3D = MeshInstance3D.new()
		bogie.name = "Bogie%d" % i
		bogie.mesh = RailCarBuilder.get_bogie_mesh()
		bogie.top_level = true
		bogie.visibility_range_end = 160.0
		bogie.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bogie)
		bogies.append(bogie)
	# A static body that is moved: it is where it is drawn in the same step, and it never pushes anybody by itself.
	body = StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES
	body.collision_mask = 0
	body.set_meta(&"rail_car", self)
	RailCarBuilder.add_collision(body, kind, variant)
	add_child(body)
	ride = RideFrame.new()
	ride.name = "Ride"
	ride.body = self
	var h: float = RailCarBuilder.get_length(kind) * 0.5
	ride.bounds = AABB(Vector3(-1.7, FLOOR_FROM, -h - 0.6), Vector3(3.4, 7.2, h * 2.0 + 1.2))
	add_child(ride)
	for l: Array in RailCarBuilder.ladders(kind):
		var ladder: RailLadder = RailLadder.new()
		ladder.car = self
		ladder.foot = l[0]
		ladder.top = l[1]
		ladder.face_yaw = l[2]
		add_child(ladder)
		ladders.append(ladder)


const FLOOR_FROM: float = 1.0


func get_length() -> float:
	return RailCarBuilder.get_length(kind)


func get_roof_height() -> float:
	return RailCarBuilder.get_roof(kind)


## Puts the car at [param at_s] on the track, moving with [param v] (m/s along +s).
func place(at_s: float, v: float) -> void:
	s = at_s
	speed = v
	var a: Vector3 = track.sample(s + _half_bogie * facing)
	var b: Vector3 = track.sample(s - _half_bogie * facing)
	var f: Vector3 = (a - b).normalized()
	var left: Vector3 = Vector3.UP.cross(f).normalized()
	var up: Vector3 = f.cross(left)
	var curve: float = track.curvature(s) * facing
	var sway: float = clampf(-curve * v * v * SWAY_PER_CURVE, -SWAY_MAX, SWAY_MAX) \
			+ sin(s * 0.23 + float(index)) * 0.006 * clampf(absf(v) / 8.0, 0.0, 1.0)
	var basis: Basis = Basis(left, up, f).rotated(f, -track.bank(s) * facing + sway)
	var phase: float = fposmod(s, RAIL_JOINT_M) / RAIL_JOINT_M
	var jolt: float = JOLT_M * exp(-phase * 14.0) * clampf(absf(v) / 6.0, 0.0, 1.0)
	global_transform = Transform3D(basis, (a + b) * 0.5 + up * jolt)
	if is_inside_tree():
		bogies[0].global_transform = track.get_transform(s + _half_bogie * facing)
		bogies[1].global_transform = track.get_transform(s - _half_bogie * facing)


## Local point on the roof (z along the car, -1..1 of its half length).
func roof_point(along: float, side: float = 0.0) -> Vector3:
	return to_global(Vector3(side, get_roof_height() + 0.02, along * (get_length() * 0.5 - 0.5)))
