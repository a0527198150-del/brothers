class_name CallScene
extends Node3D
## Base of a dispatch call's scene (partC "24 call types"): the people and things at the place, what the player does there
## step by step, and how a patrol unit does the same job. The director makes it near the place, calls step(), and closes
## the call when is_done(). Everything is placed from the call's position and road direction, so a scene works in every
## district. Its own nodes hang under it and go with it; suspects are tracked by the director.
##
## A scene overrides build(), arrive(), tick(delta) and unit_jobs(). Steps for the play-test bot: get_bot_action().

signal finished(ok: bool)

## Cars of the street brake for nodes in this group (TrafficManager).
const TRAFFIC_HAZARDS: StringName = &"traffic_hazards"

const LEAVE_M: float = 120.0
## The step of the scene (the hint names it) wins the E key over an arrested man kneeling beside it, by this many metres.
const POINT_PRIORITY_M: float = 1.0

## BOT actions: {"do": &"interact", "target": Interactable} (press or hold), {"do": &"go", "at": Vector3},
## {"do": &"arrest", "target": Suspect}, {"do": &"shout"}, {"do": &"wait"}, {"do": &"drive_after", "target": Node3D}.
const BOT_WAIT: Dictionary = {"do": &"wait"}

var director: DispatchDirector = null
var dispatch_call: DispatchCall = null
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
## A patrol unit handles it (no prompts for the player).
var for_unit: bool = false
var arrived: bool = false
var done: bool = false
var ok: bool = false
var time_s: float = 0.0
## Trust the district gives for a good end (set in build()): &"property_returned" +3, &"harm_prevented" +2.
var trust_event: StringName = &""
## Suspects of this scene (the director counts their arrests).
var suspects: Array[Node3D] = []
var actors: Array[SceneActor] = []

var _points: Array[Interactable] = []
var _jobs: Array[Dictionary] = []
var _jobs_ready: bool = false
var _busy_jobs: Dictionary = {}
var _job_s: float = 0.0


## Called by the director right after new().
func setup(of_director: DispatchDirector, of_call: DispatchCall, unit_mode: bool) -> void:
	director = of_director
	dispatch_call = of_call
	for_unit = unit_mode
	rng.seed = of_call.id * 7919 + 13
	name = "CallScene_%d" % of_call.id


# --- for scenes to override --------------------------------------------------------------------------------------

## Makes the people and things (the player is about 160 m away).
func build() -> void:
	pass


## The player (or the unit) is there.
func arrive() -> void:
	pass


## Every frame after arrive().
func tick(_delta: float) -> void:
	pass


## What a unit's officers do here, in order: [{at: Vector3, s: float, pose: HumanModel.Pose, face: Vector3, then: Callable}].
func unit_jobs() -> Array[Dictionary]:
	return []


## True while a unit that finished its jobs still has to wait for somebody (a messenger on his way, a technician).
func unit_waits() -> bool:
	return false


## Cars that may take the call far away from its place (the call stays open while the player is near one of them).
func get_moving_things() -> Array[Node3D]:
	return []


## The next thing a player would do (play tests).
func get_bot_action() -> Dictionary:
	return BOT_WAIT


# --- run by the director --------------------------------------------------------------------------------------------

func begin() -> void:
	if arrived:
		return
	arrived = true
	arrive()


func step(delta: float) -> void:
	if done:
		return
	time_s += delta
	if arrived:
		tick(delta)


func is_done() -> bool:
	return done


## Ends the scene: [param success] = the job is done.
func finish(success: bool) -> void:
	if done:
		return
	done = true
	ok = success
	if success and trust_event != &"":
		dispatch_call.solved_trust.append(trust_event)
	hint("")
	for point: Interactable in _points:
		if is_instance_valid(point):
			point.enabled = false
	finished.emit(success)


## Works off unit_jobs() with the crew of [param agent], then arrests what suspects are left. &"busy", &"done", &"lost".
func unit_step(agent: UnitAgent, delta: float) -> StringName:
	if done:
		return &"done" if ok else &"lost"
	if not _jobs_ready:
		_jobs_ready = true
		_jobs = unit_jobs()
	step(delta)
	_job_s += delta
	var fit: Array[UnitOfficer] = agent.get_fit()
	for man: UnitOfficer in fit:
		var id: int = man.get_instance_id()
		if _busy_jobs.has(id):
			var running: Dictionary = _busy_jobs[id] as Dictionary
			if man.order == UnitOfficer.ORDER_WORK and _job_s < float(running["until"]):
				continue
			_busy_jobs.erase(id)
			if running.get("then") is Callable and (running["then"] as Callable).is_valid():
				(running["then"] as Callable).call()
		if done:
			return &"done" if ok else &"lost"
		if not _jobs.is_empty():
			var job: Dictionary = _jobs.pop_front() as Dictionary
			job["until"] = _job_s + float(job.get("s", 4.0)) + 25.0
			_busy_jobs[id] = job
			man.work_at(job["at"] as Vector3, float(job.get("s", 4.0)), int(job.get("pose", HumanModel.Pose.STAND_WORK)), job.get("face", Vector3.ZERO) as Vector3)
	if not _jobs.is_empty() or not _busy_jobs.is_empty():
		return &"busy"
	var open: bool = false
	for node: Node3D in suspects:
		open = open or (is_instance_valid(node) and node is Suspect and not (node as Suspect).arrestable.is_arrested())
	if open:
		return agent.arrest(suspects)
	if unit_waits():
		return &"busy"
	if not done:
		finish(true)
	return &"done"


# --- places ------------------------------------------------------------------------------------------------------------

func origin() -> Vector3:
	return dispatch_call.position


## A point in the frame of the place: [param side] along the pavement, [param out] towards the street.
func at(side: float, out: float) -> Vector3:
	var facing: Vector3 = Vector3(sin(dispatch_call.yaw), 0.0, cos(dispatch_call.yaw))
	return origin() + facing * out + facing.cross(Vector3.UP) * side


## A point in the frame of the road: [param along] in driving direction, [param right] towards the kerb.
func road(along: float, right: float) -> Vector3:
	var forward: Vector3 = Vector3(sin(dispatch_call.road_yaw), 0.0, cos(dispatch_call.road_yaw))
	return origin() + forward * along + forward.cross(Vector3.UP) * right


func facing_yaw(from: Vector3, to: Vector3) -> float:
	return atan2(-(to.x - from.x), -(to.z - from.z))


func player() -> Node3D:
	return get_tree().get_first_node_in_group(&"player") as Node3D if is_inside_tree() else null


func player_distance(point: Vector3) -> float:
	return director.distance_to_player(point)


# --- people and things -----------------------------------------------------------------------------------------------------

func add_man(where: Vector3, yaw: float, look: HumanLook = null) -> SceneActor:
	var actor: SceneActor = SceneActor.create(look if look != null else HumanLook.random_civilian(rng), where, yaw)
	add_child(actor)
	actors.append(actor)
	return actor


func add_boy(where: Vector3, yaw: float) -> SceneActor:
	var actor: SceneActor = SceneActor.create(HumanLook.random_boy(rng), where, yaw, true)
	add_child(actor)
	actors.append(actor)
	return actor


func old_man_look() -> HumanLook:
	var look: HumanLook = HumanLook.random_civilian(rng)
	look.hair_color = Color(0.82, 0.82, 0.8)
	look.beard = HumanLook.Beard.SHORT
	look.hat = HumanLook.Hat.FLAT_CAP
	look.height_m = 1.69
	look.has_jacket = true
	look.jacket_color = Color(0.32, 0.28, 0.22)
	return look


## A place to press or hold E. [param then] runs once; the point switches itself off.
func add_point(where: Vector3, prompt_key: String, hold_s: float, then: Callable, range_m: float = 2.6) -> Interactable:
	var point: Interactable = Interactable.new()
	point.kind = Interactable.KIND_USE
	point.prompt_key = prompt_key
	point.hold_seconds = hold_s
	point.range_m = range_m
	point.priority = POINT_PRIORITY_M
	add_child(point)
	point.global_position = where + Vector3.UP * 0.9
	point.target = point
	_points.append(point)
	point.enabled = not for_unit
	point.interaction_completed.connect(func(_by: Node) -> void:
		if not point.enabled:
			return
		point.enabled = false
		then.call())
	return point


## E = a word with [param actor]; [param then] runs once.
func add_talk(actor: SceneActor, prompt_key: String, then: Callable, hold_s: float = 0.0) -> Interactable:
	var point: Interactable = actor.add_talk(prompt_key, hold_s)
	point.priority = POINT_PRIORITY_M
	point.enabled = not for_unit
	_points.append(point)
	actor.talked.connect(func(_actor: SceneActor, _by: Node) -> void:
		if not point.enabled:
			return
		point.enabled = false
		then.call(), CONNECT_ONE_SHOT)
	return point


## A car as scenery (parked, crashed): [param type] of VehicleCatalog. A body the player can't walk through; the child
## "Car" is the model, get_half_length() tells where its rear is.
func add_car(where: Vector3, yaw: float, type: StringName = &"sedan", paint: Color = Color(0.4, 0.42, 0.46)) -> Node3D:
	var holder: StaticBody3D = StaticBody3D.new()
	holder.collision_layer = Constants.PHYSICS_LAYER_VEHICLES
	holder.collision_mask = 0
	var car: TrafficCar = TrafficCar.new()
	car.name = "Car"
	car.vehicle_type = type
	car.paint_color = paint
	holder.add_child(car)
	car.set_people(0)
	var spec: VehicleSpec = VehicleCatalog.get_spec(type)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(spec.width, spec.height, spec.length)
	shape.shape = box
	shape.position = Vector3(0.0, spec.height * 0.5 + 0.1, 0.0)
	holder.add_child(shape)
	add_child(holder)
	holder.global_transform = Transform3D(Basis(Vector3.UP, yaw), where)
	_block_traffic(holder)
	return holder


static func get_half_length(type: StringName) -> float:
	return VehicleCatalog.get_spec(type).length * 0.5


func _block_traffic(node: Node3D) -> void:
	node.add_to_group(TRAFFIC_HAZARDS)


## A suspect of the call at [param where]; the director counts him. [param more]: SuspectConfig keys on top.
func add_suspect(where: Vector3, more: Dictionary = {}, armed: bool = false) -> Node3D:
	var suspect: Node3D = director.spawn_scene_suspect(dispatch_call, suspects.size(), where, armed, more, for_unit)
	if suspect != null:
		suspects.append(suspect)
	return suspect


## True when every suspect of the scene is arrested or gone.
func suspects_settled() -> bool:
	for node: Node3D in suspects:
		if is_instance_valid(node) and node is Suspect and (node as Suspect).is_at_large():
			return false
	return true


func caught_any() -> bool:
	for node: Node3D in suspects:
		if is_instance_valid(node) and node is Suspect and (node as Suspect).arrestable.is_arrested():
			return true
	return false


# --- words ---------------------------------------------------------------------------------------------------------------------

## What to do now (on the call card).
func hint(key: String, args: Dictionary = {}) -> void:
	dispatch_call.hint_key = key
	dispatch_call.hint_args = args
	if director != null:
		director.calls_changed.emit()


## Someone at the place says something (subtitle and log, no radio filter).
func speak(key: String, args: Dictionary = {}, speaker: StringName = &"resident") -> void:
	if for_unit:
		return
	RadioSystem.say(speaker, key, RadioSystem.PRIORITY_NORMAL, args, RadioSystem.CHANNEL_VOICE)


func partner_says(key: String, who: StringName = &"rafi") -> void:
	speak(key, {}, who)


func services() -> ServiceVehicles:
	return director.office.services if director.office != null else null


## Sends a city service; without the officers' world the job is simply done after a while.
func call_service(kind: StringName, where: Vector3, work_s: float, then: Callable, on_arrive: Callable = Callable()) -> ServiceVehicles.Job:
	var fleet: ServiceVehicles = services()
	if fleet == null:
		if on_arrive.is_valid():
			on_arrive.call()
		then.call()
		return null
	return fleet.send(kind, where, work_s, then, on_arrive)


# --- small meshes ------------------------------------------------------------------------------------------------------------------

## A box-built prop from [param build] (Callable(VehicleMeshKit)) with [param colors] id -> Color.
func add_prop(where: Vector3, yaw: float, colors: Dictionary, build_mesh: Callable) -> Node3D:
	var kit: VehicleMeshKit = VehicleMeshKit.new()
	build_mesh.call(kit)
	var mats: Dictionary[StringName, Material] = {}
	for id: Variant in colors.keys():
		mats[id as StringName] = UnitVehicleModel._paint(colors[id] as Color, 0.6)
	var ids: Array[StringName] = []
	var part: MeshInstance3D = MeshInstance3D.new()
	part.mesh = kit.build(mats, ids)
	part.visibility_range_end = 80.0
	add_child(part)
	part.global_transform = Transform3D(Basis(Vector3.UP, yaw), where)
	return part
