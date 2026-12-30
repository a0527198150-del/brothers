class_name StageVehicles
extends RefCounted
## The cast vehicles of a mission: builds them, drives them along routes, puts suspects at the wheel. The vehicles area
## connects better models and driving here (build(), drive_towards(), stop()).

const TURN_RATE: float = 1.5
const ACCELERATION: float = 4.0
const BRAKE: float = 9.0
const REACH_M: float = 5.0
const AHEAD_M: float = 9.0
const MS_PER_KMH: float = 1.0 / 3.6
## A fleeing driver gives up when his car stands this near to the police.
const DEFAULT_COLORS: Array[Color] = [Color(0.12, 0.13, 0.15), Color(0.42, 0.1, 0.09), Color(0.18, 0.24, 0.34),
	Color(0.55, 0.55, 0.52), Color(0.2, 0.26, 0.17)]

var stage: MissionStage = null
## vehicle id -> { "route": Array[Vector3], "index": int, "kmh": float, "loop": bool, "speed": float, "auto": bool }
var _drives: Dictionary = {}


func _init(owner_stage: MissionStage) -> void:
	stage = owner_stage


## Makes the vehicle of a cast entry at its place. Boats use the same body until the boats area brings its own.
func build(entry: CastEntry, at: Transform3D) -> Node3D:
	var car: StageCar = StageCar.new()
	var color: Color = entry.params.get("color", DEFAULT_COLORS[absi(hash(entry.id)) % DEFAULT_COLORS.size()]) as Color
	car.setup(entry.id, entry.model, color)
	car.wobble_deg = float(entry.params.get("wobble", 0.0))
	car.range_m = float(entry.params.get("breaks_after_m", INF))
	# Places look along -Z, cars drive along +Z.
	car.transform = Transform3D(at.basis.rotated(Vector3.UP, PI), at.origin)
	return car


## Called once the vehicle stands: starts its route, its driver.
func started(entry: CastEntry, car: Node3D) -> void:
	if entry.params.has("driver"):
		stage.seat_driver(entry, car)
		if bool(entry.params.get("flee", false)):
			flee(entry.id)
			return
	if entry.params.has("route") and not bool(entry.params.get("waits", false)) and not bool(entry.params.get("flee", false)) and entry.behaviour != &"tail":
		drive_route(entry.id, _points(entry.params["route"] as Array), float(entry.params.get("kmh", 35.0)), bool(entry.params.get("loop", false)))
		# It comes driving into the picture, not from a standstill.
		_drives[entry.id]["speed"] = float(entry.params.get("kmh", 35.0)) * MS_PER_KMH * 0.8


func ended(vehicle_id: StringName) -> void:
	_drives.erase(vehicle_id)


## Drives along points by itself.
func drive_route(vehicle_id: StringName, points: Array[Vector3], kmh: float, loop: bool = false) -> void:
	# On the move it keeps its speed.
	var speed: float = float((_drives[vehicle_id] as Dictionary)["speed"]) if _drives.has(vehicle_id) else 0.0
	_drives[vehicle_id] = {"route": points, "index": 0, "kmh": kmh, "loop": loop, "speed": speed, "auto": true}


## One frame of driving to a point (the tail behaviour).
func drive_towards(vehicle_id: StringName, point: Vector3, kmh: float) -> void:
	var points: Array[Vector3] = [point]
	if _drives.has(vehicle_id):
		_drives[vehicle_id]["route"] = points
		_drives[vehicle_id]["index"] = 0
		_drives[vehicle_id]["kmh"] = kmh
	else:
		drive_route(vehicle_id, points, kmh)
		_drives[vehicle_id]["auto"] = false


## Brakes to a stop.
func stop(vehicle_id: StringName) -> void:
	if _drives.has(vehicle_id):
		_drives[vehicle_id]["kmh"] = 0.0


## The driver of the vehicle flees from the police with it (along its route when it has one).
func flee(vehicle_id: StringName) -> void:
	var entry: CastEntry = stage.get_entry(vehicle_id)
	var car: Node3D = stage.actor(vehicle_id)
	if entry == null or car == null or not entry.params.has("driver"):
		return
	_drives.erase(vehicle_id)
	var suspect: Suspect = stage.actor(entry.params["driver"] as StringName) as Suspect
	if suspect == null:
		return
	suspect.set_physics_process(true)
	if not suspect.arrestable.is_in_group(ArrestableComponent.GROUP):
		suspect.arrestable.add_to_group(ArrestableComponent.GROUP)
	suspect.config["route"] = _points(entry.params.get("route", []) as Array)
	suspect.drive_off_in(car)
	var driver: GetawayDriver = suspect.get_driver()
	if driver != null:
		driver.max_speed = float(entry.params.get("kmh", 47.0)) * MS_PER_KMH
		driver.max_distance_m = INF


func tick(delta: float) -> void:
	for vehicle_id: StringName in _drives.keys():
		var car: StageCar = stage.actor(vehicle_id) as StageCar
		if car == null:
			_drives.erase(vehicle_id)
			continue
		_drive(vehicle_id, car, _drives[vehicle_id] as Dictionary, delta)
	# A car that breaks down stops its fleeing driver.
	for node: Node in stage.get_children_actors():
		var broken: StageCar = node as StageCar
		if broken != null and broken.range_m <= 0.0:
			broken.range_m = INF
			for child: Node in broken.get_children():
				var driver: GetawayDriver = child as GetawayDriver
				if driver != null and driver.active:
					driver.active = false
					stage.report(&"car_broke_down", broken.car_id)
					driver.stopped.emit(&"blocked")


func _drive(vehicle_id: StringName, car: StageCar, drive: Dictionary, delta: float) -> void:
	var route: Array[Vector3] = drive["route"] as Array[Vector3]
	var index: int = drive["index"]
	if index >= route.size():
		return
	var to_point: Vector3 = route[index] - car.global_position
	to_point.y = 0.0
	if to_point.length() <= REACH_M and bool(drive["auto"]):
		index += 1
		if index >= route.size() and bool(drive["loop"]):
			index = 0
		drive["index"] = index
		if index >= route.size():
			_drives.erase(vehicle_id)
			car.body.set_brake_lights(true)
			stage.report(&"drive_done", vehicle_id)
		return
	var forward: Vector3 = car.global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var wanted: Vector3 = to_point.normalized() if to_point.length() > 0.1 else forward
	var angle: float = forward.signed_angle_to(wanted, Vector3.UP)
	forward = forward.rotated(Vector3.UP, clampf(angle, -TURN_RATE * delta, TURN_RATE * delta))
	var target_speed: float = float(drive["kmh"]) * MS_PER_KMH
	if absf(angle) > 0.5:
		target_speed = minf(target_speed, 5.0)
	if _is_blocked(car, forward):
		target_speed = 0.0
	var speed: float = drive["speed"]
	speed = move_toward(speed, target_speed, (ACCELERATION if target_speed > speed else BRAKE) * delta)
	drive["speed"] = speed
	car.body.set_brake_lights(target_speed < speed - 0.2)
	car.look_at(car.global_position - forward, Vector3.UP)
	if speed > 0.01:
		car.move_and_collide(forward * speed * delta)


func _is_blocked(car: StageCar, forward: Vector3) -> bool:
	var from: Vector3 = car.global_position + Vector3.UP * 0.8 + forward * 2.4
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + forward * AHEAD_M * 0.7,
			Constants.PHYSICS_LAYER_VEHICLES | Constants.PHYSICS_LAYER_CHARACTERS)
	query.exclude = [car.get_rid()]
	return not car.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _points(route: Array) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for item: Variant in route:
		points.append(stage.place_position(StringName(str(item))))
	return points
