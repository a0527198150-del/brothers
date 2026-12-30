class_name UnitSpikeStrip
extends Node3D
## A spike strip laid across the road by a unit (partD "deploy spikes"): a suspect's car (group "suspect_vehicles", or a
## car that GetawayDriver drives) that crosses it loses its tyres: it slows to a crawl and stops soon after. Police cars
## and traffic are not harmed (traffic is stopped by the roadblock next to it).

signal hit(car: Node3D)

const WIDTH_M: float = 9.0
const DEPTH_M: float = 1.6
const FLAT_SPEED_MPS: float = 5.0
const STOP_AFTER_M: float = 45.0
const SUSPECT_GROUP: StringName = &"suspect_vehicles"

var width: float = WIDTH_M
var _hit: Array[int] = []


static func make(at: Vector3, road_yaw: float, strip_width: float = WIDTH_M) -> UnitSpikeStrip:
	var strip: UnitSpikeStrip = UnitSpikeStrip.new()
	strip.name = "SpikeStrip"
	strip.width = strip_width
	strip.position = at
	strip.rotation.y = road_yaw
	return strip


func _ready() -> void:
	add_to_group(&"spike_strips")
	var kit: VehicleMeshKit = VehicleMeshKit.new()
	kit.add_box(&"base", Vector3(width, 0.03, 0.32), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.02, 0.0)))
	var count: int = roundi(width / 0.16)
	for i: int in count:
		for row: float in [-0.08, 0.08]:
			var mesh: CylinderMesh = CylinderMesh.new()
			mesh.bottom_radius = 0.012
			mesh.top_radius = 0.001
			mesh.height = 0.07
			mesh.radial_segments = 4
			mesh.rings = 0
			kit.append_mesh(&"spike", mesh, Transform3D(Basis.IDENTITY, Vector3(-width * 0.5 + 0.16 * (float(i) + 0.5), 0.065, row)))
	var ids: Array[StringName] = []
	var part: MeshInstance3D = MeshInstance3D.new()
	part.mesh = kit.build({&"base": UnitVehicleModel._paint(Color(0.03, 0.03, 0.03), 0.8), &"spike": UnitVehicleModel._paint(Color(0.7, 0.72, 0.74), 0.3, 0.9)}, ids)
	part.visibility_range_end = 60.0
	add_child(part)


func _physics_process(_delta: float) -> void:
	check()


## Looks for a suspect's car on the strip (tests call it too). Returns the car that was hit now, or null.
func check() -> Node3D:
	for node: Node in get_tree().get_nodes_in_group(SUSPECT_GROUP) + get_tree().get_nodes_in_group(DrivableVehicle.GROUP):
		var car: Node3D = node as Node3D
		if car == null or _hit.has(car.get_instance_id()) or (car is DrivableVehicle and not _is_prey(car as DrivableVehicle)):
			continue
		var local: Vector3 = to_local(car.global_position)
		if absf(local.x) > width * 0.5 + 0.8 or absf(local.z) > DEPTH_M or absf(local.y) > 2.0:
			continue
		_hit.append(car.get_instance_id())
		flatten(car)
		hit.emit(car)
		return car
	return null


## A real car (vehicles area) the strip is meant for: neither the police's nor somebody's who only passes.
static func _is_prey(car: DrivableVehicle) -> bool:
	return not car.spec.is_police() and not car.carries_civilians()


## Takes the tyres of [param car]: its driver can only crawl on for a short way.
static func flatten(car: Node3D) -> void:
	var driver: GetawayDriver = car.get_node_or_null("GetawayDriver") as GetawayDriver
	if driver != null:
		driver.max_speed = FLAT_SPEED_MPS
		driver.speed = minf(driver.speed, FLAT_SPEED_MPS)
		driver.max_distance_m = driver.driven_m + STOP_AFTER_M * 4.0
		driver.flat_tyres_m = STOP_AFTER_M
	elif car is DrivableVehicle:
		for wheel: int in range(1, 5):
			(car as DrivableVehicle).damage.burst_tire(wheel)
