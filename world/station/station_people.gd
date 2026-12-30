class_name StationPeople
extends Node
## The men one sees in the station: prisoners behind the bars (as many as sit there, with the faces of their booking
## photos), arrested men waiting on the bench by the counter, and visitors who come in, pin a note and go.
## Everything is taken from StationOps; far from the station nobody is built.

const NEAR_M: float = 45.0
const REFRESH_S: float = 0.6
const F: float = StationBuilding.FLOOR_Y
## Places in the two cells (local): benches first, then standing.
const CELL_SPOTS: Array[Vector3] = [Vector3(-11.75, F, -21.2), Vector3(-7.0, F, -21.2), Vector3(-10.35, F, -21.2), Vector3(-8.4, F, -21.2),
	Vector3(-12.2, F, -19.4), Vector3(-6.6, F, -19.3), Vector3(-9.9, F, -19.9), Vector3(-8.9, F, -19.0)]
const CELL_BENCH_SPOTS: int = 4
const WAIT_SPOTS: Array[Vector3] = [Vector3(-3.7, F, -1.72), Vector3(-2.9, F, -1.72), Vector3(-2.1, F, -1.72)]
const DOOR_OUT: Vector3 = Vector3(0.0, 0.3, 2.6)
const DOOR_IN: Vector3 = Vector3(0.0, F, -1.7)
const NOTES_AT: Vector3 = Vector3(3.9, F, -2.5)
const COUNTER_AT: Vector3 = Vector3(0.4, F, -3.45)
const VISIT_WRITE_S: float = 14.0
const VISIT_COUNTER_S: float = 40.0
const VISITORS_MAX: int = 2

var link: StationLink = null
var prisoners: Dictionary[int, StationPerson] = {}
var waiting: Dictionary[int, StationPerson] = {}
var visitors: Array[StationPerson] = []

var _refresh_left_s: float = 0.0


func setup(station_link: StationLink) -> void:
	link = station_link
	StationOps.visitors.note_added.connect(_on_note_added)


func _process(delta: float) -> void:
	_refresh_left_s -= delta
	if _refresh_left_s > 0.0:
		return
	_refresh_left_s = REFRESH_S
	refresh()


func is_near() -> bool:
	var station: Node3D = link.get_station()
	return station != null and station.global_position.distance_to(link.get_player_position()) < NEAR_M


## Brings the figures in line with the books. At most one new man per call (no hitch when the player walks in).
func refresh() -> void:
	var near: bool = is_near()
	_sync(prisoners, StationOps.booking.get_in_stage(BookingOffice.STAGE_CELL) if near else [], CELL_SPOTS, true)
	_sync(waiting, StationOps.booking.get_in_stage(BookingOffice.STAGE_DESK) if near else [], WAIT_SPOTS, false)
	for visitor: StationPerson in visitors.duplicate():
		_update_visitor(visitor, near)


func _sync(shown: Dictionary[int, StationPerson], records: Array, spots: Array[Vector3], in_cell: bool) -> void:
	var wanted: Array[int] = []
	for record: Dictionary in records.slice(0, spots.size()):
		wanted.append(StationData.i(record["id"]))
	for id: int in shown.keys():
		if not wanted.has(id):
			shown[id].queue_free()
			shown.erase(id)
	for id: int in wanted:
		if shown.has(id):
			continue
		var used: Array[int] = []
		for person: StationPerson in shown.values():
			used.append(StationData.i(person.info["spot"]))
		var spot: int = 0
		while used.has(spot):
			spot += 1
		var man: StationPerson = StationPerson.create(BookingLooks.get_look(StationOps.booking.get_record(id)))
		man.name = "Prisoner_%d" % id
		man.info = {"spot": spot, "record": id}
		link.get_station().add_child(man)
		_place_local(man, spots[spot], 0.0 if not in_cell else PI + 0.35 * float(spot % 3 - 1), HumanModel.Pose.SIT_BENCH if not in_cell or spot < CELL_BENCH_SPOTS else HumanModel.Pose.LOCOMOTION)
		shown[id] = man
		return


func _place_local(person: StationPerson, local: Vector3, local_yaw: float, pose: HumanModel.Pose) -> void:
	var station: Node3D = link.get_station()
	person.place(station.to_global(local), local_yaw, pose)


# --- visitors --------------------------------------------------------------------------------------

## A neighbour comes in, walks to the board, pins his note, asks something at the counter and goes home.
func _on_note_added(note: Dictionary) -> void:
	if not is_near() or visitors.size() >= VISITORS_MAX:
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = StationData.i(note["look_seed"])
	var man: StationPerson = StationPerson.create(HumanLook.random_civilian(rng), "TERMINAL_TALK")
	man.name = "Visitor"
	man.info = {"phase": &"in", "text_key": str(note["text_key"])}
	man.talk.interaction_completed.connect(func(_actor: Node) -> void: man.say(StationData.text(str(note["text_key"]))))
	link.get_station().add_child(man)
	_place_local(man, DOOR_OUT, 0.0, HumanModel.Pose.LOCOMOTION)
	_walk_local(man, [DOOR_IN, NOTES_AT], -PI * 0.5, HumanModel.Pose.STAND_WORK)
	visitors.append(man)


func _walk_local(person: StationPerson, points: Array[Vector3], local_yaw: float, pose: HumanModel.Pose) -> void:
	var world_points: Array[Vector3] = []
	for point: Vector3 in points:
		world_points.append(link.get_station().to_global(point))
	person.walk(world_points, local_yaw, pose)
	person.stay_s = INF


func _update_visitor(man: StationPerson, near: bool) -> void:
	if not near:
		visitors.erase(man)
		man.queue_free()
		return
	if man.is_walking():
		return
	match man.info["phase"]:
		&"in":
			man.info["phase"] = &"writes"
			man.stay_s = VISIT_WRITE_S
		&"writes":
			if man.stay_s <= 0.0:
				man.info["phase"] = &"counter"
				_walk_local(man, [COUNTER_AT], 0.0, HumanModel.Pose.LOCOMOTION)
		&"counter":
			man.info["phase"] = &"asks"
			man.stay_s = VISIT_COUNTER_S
		&"asks":
			if man.stay_s <= 0.0:
				man.info["phase"] = &"out"
				_walk_local(man, [DOOR_IN, DOOR_OUT, DOOR_OUT + Vector3(4.0, 0.0, 1.5)], NAN, HumanModel.Pose.LOCOMOTION)
		&"out":
			visitors.erase(man)
			man.queue_free()
