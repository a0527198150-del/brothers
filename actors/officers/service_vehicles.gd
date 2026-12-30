class_name ServiceVehicles
extends Node
## City services that come when the police call them (partD "special requests", partC calls): the ambulance of Dr. Levi's
## hospital, the tow truck ($150), the fire engine, the city technician and the bomb expert's van. A service drives in
## from ~200 m by road (lights and siren for emergencies), its men get out, do their job at the place and drive away.
## Without roads or a player near it all happens as data after the same time.
## [codeblock]
## services.send(ServiceVehicles.AMBULANCE, wounded.global_position, 9.0, func() -> void: wounded.queue_free())
## [/codeblock]

signal service_arrived(kind: StringName, world_position: Vector3)
signal service_done(kind: StringName, world_position: Vector3)

const AMBULANCE: StringName = UnitVehicleModel.AMBULANCE
const TOW_TRUCK: StringName = UnitVehicleModel.TOW_TRUCK
const FIRE_ENGINE: StringName = UnitVehicleModel.FIRE_ENGINE
const TECHNICIAN: StringName = UnitVehicleModel.TECHNICIAN
const EXPERT: StringName = UnitVehicleModel.EXPERT_VAN
## Real seconds until the service is at the place [min, max] (partD: ambulance 1-2 minutes, tow about 2).
const ARRIVAL_S: Dictionary = {AMBULANCE: Vector2(55.0, 95.0), TOW_TRUCK: Vector2(80.0, 120.0), FIRE_ENGINE: Vector2(45.0, 80.0),
		TECHNICIAN: Vector2(60.0, 90.0), EXPERT: Vector2(50.0, 80.0)}
const SPEED: Dictionary = {AMBULANCE: 17.0, TOW_TRUCK: 11.0, FIRE_ENGINE: 14.0, TECHNICIAN: 11.5, EXPERT: 14.0}
const CREW: Dictionary = {AMBULANCE: 2, TOW_TRUCK: 1, FIRE_ENGINE: 3, TECHNICIAN: 1, EXPERT: 2}
const TOW_PRICE: int = 150
const TOW_SOURCE: StringName = &"tow"
const SPAWN_M: Vector2 = Vector2(150.0, 240.0)
const NEAR_PLAYER_M: float = 220.0
const LEAVE_M: float = 170.0
const FAR_WORK_S: float = 12.0
const OUTFIT: Dictionary = {AMBULANCE: [Color(0.88, 0.4, 0.08), Color(0.12, 0.14, 0.22)], TOW_TRUCK: [Color(0.75, 0.6, 0.1), Color(0.15, 0.15, 0.17)],
		FIRE_ENGINE: [Color(0.16, 0.15, 0.13), Color(0.15, 0.14, 0.12)], TECHNICIAN: [Color(0.9, 0.45, 0.06), Color(0.2, 0.2, 0.24)],
		EXPERT: [Color(0.17, 0.24, 0.2), Color(0.12, 0.15, 0.13)]}

## A service on its way or at work.
class Job:
	var kind: StringName = &""
	var position: Vector3 = Vector3.ZERO
	var left_s: float = 60.0
	var work_s: float = 8.0
	var on_done: Callable = Callable()
	var on_arrive: Callable = Callable()
	var patient: WeakRef = null
	var phase: StringName = &"wait"
	var car: UnitVehicle = null
	var crew: Array[SceneActor] = []
	var pose: int = HumanModel.Pose.KNEEL_WORK
	var face: Vector3 = Vector3.INF
	var phase_s: float = 0.0
	var stay: bool = false

var sim: UnitSim = null
var world_root: Node3D = null
var jobs: Array[Job] = []
var rng: RandomNumberGenerator = RandomNumberGenerator.new()


func setup(unit_sim: UnitSim) -> void:
	sim = unit_sim
	world_root = sim.world_root
	sim.set_meta(&"services", self)
	rng.randomize()


## Sends [param kind] to [param at]; [param on_done] is called when its men finished there. Returns the job.
func send(kind: StringName, at: Vector3, work_s: float, on_done: Callable = Callable(), on_arrive: Callable = Callable()) -> Job:
	var job: Job = Job.new()
	job.kind = kind
	job.position = at
	job.work_s = work_s
	job.on_done = on_done
	job.on_arrive = on_arrive
	var time: Vector2 = ARRIVAL_S.get(kind, Vector2(60.0, 90.0)) as Vector2
	job.left_s = rng.randf_range(time.x, time.y)
	if kind != AMBULANCE and kind != EXPERT:
		job.pose = HumanModel.Pose.STAND_WORK
	jobs.append(job)
	return job


## Seconds until the job's vehicle is there (for "a minute and a half").
func get_eta(job: Job) -> float:
	return maxf(job.left_s, 0.0)


## The ambulance for [param patient] (officer, suspect, civilian; may be null): takes him away, then [param on_done].
func send_ambulance(at: Vector3, patient: Node3D = null, on_done: Callable = Callable()) -> Job:
	for job: Job in jobs:
		if job.kind == AMBULANCE and job.phase == &"wait" and job.position.distance_to(at) < 25.0 and patient == null:
			return job
	var ambulance: Job = send(AMBULANCE, at, 9.0, on_done)
	ambulance.patient = weakref(patient) if patient != null else null
	RadioSystem.say(RadioSystem.DISPATCH_UNIT, "OFF_AMBULANCE_ETA", RadioSystem.PRIORITY_URGENT,
			{"player": RadioSystem.get_call_sign(RadioSystem.PLAYER_UNIT), "time": OfficerWords.minutes(ambulance.left_s)})
	return ambulance


## The tow truck for [param target] (a car): $150 from the station. A unit that is stuck near it is freed too.
func send_tow(target: Node3D, at: Vector3) -> bool:
	if not EconomySystem.pay_expense(EconomySystem.WALLET_STATION, TOW_PRICE, TOW_SOURCE, true):
		RadioSystem.say(RadioSystem.DISPATCH_UNIT, "OFF_TOW_NO_MONEY", RadioSystem.PRIORITY_URGENT)
		return false
	var weak: WeakRef = weakref(target) if target != null else null
	var job: Job = send(TOW_TRUCK, at, 10.0, func() -> void: _towed(weak, at))
	RadioSystem.say(RadioSystem.DISPATCH_UNIT, "OFF_TOW_ETA", RadioSystem.PRIORITY_URGENT, {"time": OfficerWords.minutes(job.left_s)})
	return true


func _towed(weak: WeakRef, at: Vector3) -> void:
	var node: Node3D = weak.get_ref() as Node3D if weak != null else null
	for unit: PoliceUnit in sim.force.units:
		if unit.stuck_s > 0.0 and unit.position.distance_to(at) < 60.0:
			unit.stuck_s = 0.0
	if node == null or not is_instance_valid(node) or node is UnitVehicle or node is PoliceCar:
		return
	if sim.traffic != null:
		for car: TrafficManager.Car in sim.traffic.cars.duplicate():
			if car.node == node:
				sim.traffic.despawn_car(car)
				RadioSystem.say(RadioSystem.DISPATCH_UNIT, "OFF_TOWED", RadioSystem.PRIORITY_NORMAL)
				return
	node.queue_free()
	RadioSystem.say(RadioSystem.DISPATCH_UNIT, "OFF_TOWED", RadioSystem.PRIORITY_NORMAL)


func _physics_process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	for job: Job in jobs.duplicate():
		_tick_job(job, delta)


func _tick_job(job: Job, delta: float) -> void:
	job.phase_s += delta
	match job.phase:
		&"wait":
			job.left_s -= delta
			var drive_s: float = 200.0 / maxf(float(SPEED.get(job.kind, 12.0)) * 0.7, 1.0)
			if job.left_s <= drive_s and _is_near_player(job.position) and world_root != null and sim.routes.graph != null and not sim.data_only:
				_spawn(job)
			elif job.left_s <= 0.0:
				_set_phase(job, &"far_work")
				if job.on_arrive.is_valid():
					job.on_arrive.call()
				service_arrived.emit(job.kind, job.position)
		&"far_work":
			if job.phase_s > FAR_WORK_S:
				_finish_work(job)
				jobs.erase(job)
		&"drive":
			# A closed road must not leave a wounded man waiting for ever.
			job.left_s -= delta
			if job.left_s < -60.0 and job.car.driving:
				job.car.driving = false
				_on_arrived(job)
		&"work":
			_tick_work(job)
		&"back":
			var all_in: bool = true
			for man: SceneActor in job.crew:
				if not is_instance_valid(man):
					continue
				if man.is_walking() and job.phase_s < 14.0:
					all_in = false
				else:
					man.visible = false
			if all_in:
				_drive_away(job)
		&"leave":
			var player: Vector3 = sim.get_player_position()
			if player == Vector3.INF or job.car.global_position.distance_to(player) > LEAVE_M or not job.car.driving or job.phase_s > 90.0:
				_remove(job)


func _is_near_player(at: Vector3) -> bool:
	var player: Vector3 = sim.get_player_position()
	return player != Vector3.INF and player.distance_to(at) < NEAR_PLAYER_M


func _set_phase(job: Job, phase: StringName) -> void:
	job.phase = phase
	job.phase_s = 0.0


func _spawn(job: Job) -> void:
	var from: Vector3 = sim.routes.random_point(rng, job.position, SPAWN_M.x, SPAWN_M.y)
	for attempt: int in 6:
		if not sim.is_in_view(from):
			break
		from = sim.routes.random_point(rng, job.position, SPAWN_M.x, SPAWN_M.y)
	job.car = UnitVehicle.create(job.kind, false)
	job.car.name = "Service_%s" % String(job.kind)
	job.car.unit_id = job.kind
	job.car.routes = sim.routes
	job.car.traffic = sim.traffic
	world_root.add_child(job.car)
	job.car.place(sim.routes.snap_to_road(from))
	if sim.traffic != null:
		sim.traffic.emergency_vehicles.append(job.car)
	var emergency: bool = job.kind in [AMBULANCE, FIRE_ENGINE, EXPERT]
	job.car.set_siren(emergency or job.kind == TOW_TRUCK or job.kind == TECHNICIAN, PoliceCar.SirenTone.WAIL if emergency else PoliceCar.SirenTone.LIGHTS_ONLY)
	job.car.arrived.connect(func(_car: UnitVehicle) -> void: _on_arrived(job))
	job.car.drive(sim.routes.find_route(from, job.position), float(SPEED.get(job.kind, 12.0)))
	_set_phase(job, &"drive")


func _on_arrived(job: Job) -> void:
	if job.phase != &"drive":
		return
	job.car.set_siren(true, PoliceCar.SirenTone.LIGHTS_ONLY)
	_set_phase(job, &"work")
	if job.on_arrive.is_valid():
		job.on_arrive.call()
	service_arrived.emit(job.kind, job.position)
	var count: int = int(CREW.get(job.kind, 1))
	for i: int in count:
		var side: float = 1.0 if i % 2 == 0 else -1.0
		var door: Vector3 = job.car.global_transform * Vector3((job.car.model.half_width + 0.6) * side, 0.1, 1.2 - 1.6 * float(i / 2))
		var man: SceneActor = SceneActor.create(crew_look(job.kind, rng), door, job.car.global_rotation.y)
		man.walk_speed = 2.6
		man.name = "ServiceMan%d" % i
		world_root.add_child(man)
		job.crew.append(man)
		var out: Vector3 = (job.car.global_position - job.position)
		out.y = 0.0
		out = out.normalized() if out.length() > 0.5 else Vector3.BACK
		man.set_rest_pose(job.pose)
		man.walk_to(job.position + out.rotated(Vector3.UP, 0.9 * side * (0.6 + float(i / 2))) * 1.0)


func _tick_work(job: Job) -> void:
	var there: bool = true
	for man: SceneActor in job.crew:
		if man.is_walking():
			there = false
		else:
			man.face(job.face if job.face != Vector3.INF else job.position)
	if not there and job.phase_s < 16.0:
		return
	if job.phase_s < 4.0 + job.work_s or job.stay:
		return
	_finish_work(job)
	_set_phase(job, &"back")
	for man: SceneActor in job.crew:
		man.set_rest_pose(HumanModel.Pose.LOCOMOTION)
		man.walk_to(job.car.global_transform * Vector3(job.car.model.half_width + 0.6, 0.0, 0.6), 2.4)


## Ends a job that waits with [member Job.stay] (the scene decides when, e.g. the fire is out).
func release(job: Job) -> void:
	job.stay = false


func _finish_work(job: Job) -> void:
	var patient: Node3D = job.patient.get_ref() as Node3D if job.patient != null else null
	if job.on_done.is_valid():
		job.on_done.call()
	if patient != null and is_instance_valid(patient) and not patient.is_queued_for_deletion():
		patient.queue_free()
	service_done.emit(job.kind, job.position)


func _drive_away(job: Job) -> void:
	for man: SceneActor in job.crew:
		if is_instance_valid(man):
			man.queue_free()
	job.crew.clear()
	_set_phase(job, &"leave")
	job.car.set_siren(job.kind == AMBULANCE, PoliceCar.SirenTone.WAIL)
	var away: Vector3 = sim.routes.random_point(rng, job.position, SPAWN_M.x, SPAWN_M.y)
	job.car.drive(sim.routes.find_route(job.car.global_position, away, job.car.get_facing()), float(SPEED.get(job.kind, 12.0)))


func _remove(job: Job) -> void:
	for man: SceneActor in job.crew:
		if is_instance_valid(man):
			man.queue_free()
	if job.car != null and is_instance_valid(job.car):
		job.car.queue_free()
	jobs.erase(job)


## Clothes of a service's men.
static func crew_look(kind: StringName, look_rng: RandomNumberGenerator) -> HumanLook:
	var look: HumanLook = HumanLook.random_civilian(look_rng)
	look.age = HumanLook.Age.ADULT
	look.outfit = HumanLook.Outfit.CIVILIAN
	var colors: Array = OUTFIT.get(kind, [Color(0.3, 0.3, 0.35), Color(0.2, 0.2, 0.24)]) as Array
	look.shirt_color = colors[0] as Color
	look.pants_color = colors[1] as Color
	look.has_jacket = kind != TECHNICIAN and kind != TOW_TRUCK
	look.jacket_color = colors[0] as Color
	look.long_sleeves = true
	return look
