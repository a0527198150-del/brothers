class_name FieldWork
extends Node
## Investigation in the street (partE §5): passers-by who saw what happened near a call or a hot spot, men who said
## "not here" and wait at a quiet place, and things left behind that go into an evidence bag.

const STEP_S: float = 0.6
const WITNESS_LIFE_S: float = 200.0
const WITNESS_FAR_M: float = 130.0
const WITNESSES_PER_SCENE: Array[int] = [1, 2]
const WITNESS_RADIUS_M: float = 13.0
const MEETING_NEAR_M: float = 70.0
const GANG_CRIME: float = 50.0

var link: StationLink = null
var witnesses: Array[StationPerson] = []
var boxes: Array[EvidenceBox] = []
## The man of the meeting that is near now (one at a time) and his meeting.
var meeting_man: StationPerson = null
var meeting: Dictionary = {}

var _step_left_s: float = 0.0
var _connected: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func setup(station_link: StationLink) -> void:
	link = station_link
	_rng.randomize()
	StationOps.city.hot_spot_cleaned.connect(func(spot_id: StringName, district: int) -> void: add_scene(StationOps.city.get_spot_position(spot_id), district))


func _process(delta: float) -> void:
	_step_left_s -= delta
	if _step_left_s > 0.0:
		return
	_step_left_s = STEP_S
	step()


func step() -> void:
	if not _connected and link.arrests != null and link.arrests.get_dispatch() != null:
		_connected = true
		link.arrests.get_dispatch().call_settled.connect(_on_call_settled)
	for witness: StationPerson in witnesses.duplicate():
		if not is_instance_valid(witness):
			witnesses.erase(witness)
		elif _may_go(witness):
			witnesses.erase(witness)
			witness.queue_free()
	_update_meeting()


func _may_go(person: StationPerson) -> bool:
	var distance: float = person.global_position.distance_to(link.get_player_position())
	if distance > WITNESS_FAR_M:
		return true
	if person.stay_s > 0.0:
		return false
	var eye: Camera3D = get_viewport().get_camera_3d()
	return distance > 18.0 and (eye == null or not eye.is_position_in_frustum(person.global_position + Vector3.UP))


# --- witnesses -------------------------------------------------------------------------------------

func _on_call_settled(dispatch_call: DispatchCall) -> void:
	if dispatch_call.talked_count > 0:
		return
	add_scene(dispatch_call.position, dispatch_call.district, {}, dispatch_call.escaped_count > 0)


## Something happened at [param at]: one or two men who saw it stand around for a few minutes. [param scene] = the true
## facts (see WitnessTalk.create). [param sure] = somebody certainly saw it (a man got away). Returns how many came.
func add_scene(at: Vector3, district: int, scene: Dictionary = {}, sure: bool = false) -> int:
	if TimeWeather.hour < 6.0 and not sure:
		return 0
	var made: int = 0
	for _n: int in _rng.randi_range(WITNESSES_PER_SCENE[0], WITNESSES_PER_SCENE[1]):
		var angle: float = _rng.randf() * TAU
		var place: Vector3 = link.find_free_spot(at + Vector3(cos(angle), 0.0, sin(angle)) * WITNESS_RADIUS_M, 7.0)
		if not place.is_finite():
			continue
		add_witness(place, district, _rng.randi_range(1, 99999), scene, at)
		made += 1
	return made


## A man to question at [param place]. Missions may call it (with force_talk in [param options] he does talk).
func add_witness(place: Vector3, district: int, seed_value: int, scene: Dictionary = {}, looks_at: Vector3 = Vector3.INF, options: Dictionary = {}) -> StationPerson:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var man: StationPerson = StationPerson.create(HumanLook.random_civilian(rng), "FIELD_ASK_WITNESS")
	man.name = "Witness"
	man.info = {"district": district, "seed": seed_value, "scene": scene, "force": StationData.b(options.get("force_talk", false))}
	link.get_street_root().add_child(man)
	var yaw: float = rng.randf() * TAU
	if looks_at.is_finite():
		yaw = atan2(place.x - looks_at.x, place.z - looks_at.z)
	man.place(place, yaw)
	man.stay_s = StationData.f(options.get("stay_s", WITNESS_LIFE_S))
	man.talk.interaction_completed.connect(func(_actor: Node) -> void: _ask(man))
	witnesses.append(man)
	return man


func _ask(man: StationPerson) -> void:
	man.talk.enabled = false
	var to_player: Vector3 = link.get_player_position() - man.global_position
	man.rest_yaw = atan2(-to_player.x, -to_player.z)
	var district: int = StationData.i(man.info["district"])
	var gang_near: bool = CrimeSystem.get_crime(district) >= GANG_CRIME
	CaseFiles.request_witness_talk(district, StationData.i(man.info["seed"]), StationData.dict(man.info["scene"]), gang_near, StationData.b(man.info["force"]))
	man.stay_s = 25.0


# --- meetings --------------------------------------------------------------------------------------

## The man who was afraid waits at the hour and the place he gave.
func _update_meeting() -> void:
	var now: float = StationData.now_hours()
	if meeting_man != null:
		if not is_instance_valid(meeting_man):
			meeting_man = null
		elif (not CaseFiles.meetings.has(meeting) or now > StationData.f(meeting["until_h"])) and _may_go(meeting_man):
			meeting_man.queue_free()
			meeting_man = null
		return
	for row: Dictionary in CaseFiles.meetings:
		if now < StationData.f(row["at_h"]) - 0.25:
			continue
		var place_id: StringName = StringName(str(row["location"]))
		if not link.has_location(place_id):
			continue
		var at: Vector3 = link.get_location(place_id)
		if at.distance_to(link.get_player_position()) > MEETING_NEAR_M:
			continue
		var free: Vector3 = link.find_free_spot(Vector3(at.x, CityPlan.ground_height(at.x, at.z), at.z), 10.0)
		if not free.is_finite():
			continue
		meeting = row
		meeting_man = add_witness(free, StationData.i(row["district"]), StationData.i(row["seed"]), {}, Vector3.INF, {"force_talk": true, "stay_s": INF})
		meeting_man.name = "MeetingWitness"
		witnesses.erase(meeting_man)
		meeting_man.talk.interaction_completed.connect(func(_actor: Node) -> void:
			CaseFiles.meetings.erase(meeting)
			meeting_man.stay_s = 20.0)
		return


# --- things left behind -----------------------------------------------------------------------------

## Leaves a piece of evidence of [param def_id] (data/cases/evidence.json) on the ground near [param at].
func drop_box(at: Vector3, def_id: StringName, district: int, info: Dictionary = {}) -> EvidenceBox:
	var full: Dictionary = info.duplicate()
	full["district"] = district
	if not full.has("quality"):
		full["quality"] = 75
	if not full.has("place_key"):
		full["place_key"] = CrimeSystem.get_district_name_key(district)
	var box: EvidenceBox = EvidenceBox.create(def_id, full)
	var ground: float = link.ground_at(at)
	link.get_street_root().add_child(box)
	box.global_position = Vector3(at.x, ground if not is_nan(ground) else at.y, at.z)
	box.taken.connect(func(_id: String) -> void: boxes.erase(box))
	boxes.append(box)
	return box
