class_name HotSpotField
extends Node
## The hot spots in the street (partA: 3-5 in every district): two or three men hang around at a known corner until
## the player clears it once and for all. Known spots only (a report, a red thread, Jimmy, a talk), or a spot he walks
## into by himself. The last man in handcuffs = crime -4 and a box they left behind.

const SCAN_S: float = 0.7
const SPREAD_M: float = 2.4
const ARCHETYPES: Array[StringName] = [&"gang_member", &"thief", &"gang_member"]
## Kind of spot -> what the men are charged with, and the evidence in the box they leave.
const KINDS: Dictionary[StringName, Dictionary] = {
	&"corner": {"charges": ["protection", "assault"], "evidence": &"ledger"},
	&"exchange": {"charges": ["theft", "forgery"], "evidence": &"fake_bill"},
	&"chop_shop": {"charges": ["car_theft"], "evidence": &"plate"},
	&"lookout": {"charges": ["protection"], "evidence": &"phone"},
	&"stash": {"charges": ["smuggling", "weapon"], "evidence": &"stolen_goods"},
}
const XP_SOURCE: StringName = &"open_world"
const REWARD_XP: int = 100

var link: StationLink = null
## The spot that is in the street now: {"id", "men": Array[Suspect], "center", "records" (arrested), "announced"}.
var active: Dictionary = {}

var _scan_left_s: float = 0.0
## Spots where everybody got away: they come back the next day.
var _empty_until_day: Dictionary[StringName, int] = {}


func setup(station_link: StationLink) -> void:
	link = station_link


func _process(delta: float) -> void:
	_scan_left_s -= delta
	if _scan_left_s > 0.0:
		return
	_scan_left_s = SCAN_S
	step()


func step() -> void:
	if not active.is_empty():
		_check_active()
		return
	if MissionManager.has_active_mission() or not MissionManager.is_completed(StationTerminals.OPEN_AFTER):
		return
	var at: Vector3 = link.get_player_position()
	var data: Dictionary = StationData.read(CityChange.DATA_PATH)
	for spot_id: StringName in StationOps.city.get_spot_ids():
		if StationOps.city.is_spot_cleaned(spot_id) or StationData.i(_empty_until_day.get(spot_id, 0)) > TimeWeather.day:
			continue
		var spot: Vector3 = StationOps.city.get_spot_position(spot_id)
		var distance: float = Vector2(spot.x - at.x, spot.z - at.z).length()
		if _check_lie(spot_id, distance, StationData.f(data["active_radius_m"])):
			continue
		if distance < StationData.f(data["spawn_radius_m"]) and not _has_open_lie(spot_id) and not _is_seen(spot, distance):
			spawn(spot_id)
			return


## Nobody pops up in front of the camera.
func _is_seen(at: Vector3, distance: float) -> bool:
	var eye: Camera3D = get_viewport().get_camera_3d()
	return eye != null and distance < 70.0 and eye.is_position_in_frustum(at + Vector3.UP)


func _has_open_lie(spot_id: StringName) -> bool:
	var tip: Dictionary = CaseFiles.informant.find_tip(spot_id)
	return not tip.is_empty() and not StationData.b(tip["true"]) and not StationData.b(tip["checked"])


## Jimmy sent him to an empty corner: he finds out when he stands there.
func _check_lie(spot_id: StringName, distance: float, radius: float) -> bool:
	if not _has_open_lie(spot_id) or distance > radius * 0.5:
		return false
	CaseFiles.informant.check_tip(CaseFiles.informant.find_tip(spot_id))
	StationOps.notice.emit("HOTSPOT_NOBODY", {})
	return true


## Puts the men of a spot into the street. False when nothing is loaded there.
func spawn(spot_id: StringName) -> bool:
	var spot: Dictionary = StationOps.city.get_spot(spot_id)
	var center: Vector3 = link.find_free_spot(StationOps.city.get_spot_position(spot_id))
	if not center.is_finite() or not link.world.has_method(&"spawn_suspect"):
		return false
	var kind: Dictionary = KINDS[StringName(str(spot["kind"]))]
	var men: Array[Suspect] = []
	var count: int = StationData.i(spot["men"])
	for index: int in count:
		var angle: float = TAU * float(index) / float(count) + 0.4
		var side: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
		var at: Vector3 = link.find_free_spot(center + side * SPREAD_M * 0.6)
		var man: Suspect = link.world.call(&"spawn_suspect", {
			"name": "HotSpot_%s_%d" % [spot_id, index], "position": at if at.is_finite() else center, "yaw": atan2(side.x, side.z),
			"archetype": ARCHETYPES[index % ARCHETYPES.size()], "armed": false, "may_shoot": false, "home_district": StationData.i(spot["district"]),
			"look_seed": absi(hash("%s_%d" % [spot_id, index])) % 100000 + 1, "report_to_mission": false, "flee_area_center": center, "flee_area_radius": 90.0,
			"arrest_info": {"charges": kind["charges"], "district": StationData.i(spot["district"])},
		}) as Suspect
		if man == null:
			continue
		men.append(man)
		var dispatch: DispatchDirector = link.arrests.get_dispatch() if link.arrests != null else null
		if dispatch != null:
			dispatch.register_open_world_suspect(man, &"gang_member", StationData.i(spot["district"]))
	if men.is_empty():
		return false
	active = {"id": spot_id, "men": men, "center": center, "records": {}, "announced": false}
	return true


func _check_active() -> void:
	var records: Dictionary = active["records"]
	var open: int = 0
	var near: bool = false
	var at: Vector3 = link.get_player_position()
	for man: Variant in active["men"]:
		if not is_instance_valid(man):
			continue
		var suspect: Suspect = man
		if ArrestFlow.get_record_of(suspect) > 0:
			records[ArrestFlow.get_record_of(suspect)] = true
		elif suspect.mode != Suspect.Mode.ESCAPED:
			open += 1
			near = near or suspect.global_position.distance_to(at) < 45.0
	var arrested: int = records.size()
	var spot_id: StringName = active["id"]
	if near and not bool(active["announced"]):
		active["announced"] = true
		StationOps.city.reveal_spot(spot_id)
		StationOps.notice.emit("HOTSPOT_FOUND", {"name_key": str(StationOps.city.get_spot(spot_id)["name_key"])})
	if open > 0:
		var center: Vector3 = active["center"]
		if center.distance_to(at) > StationData.f(StationData.read(CityChange.DATA_PATH)["spawn_radius_m"]) * 1.8 and arrested == 0:
			_remove_men()
		return
	if arrested > 0:
		_clean(spot_id, active["center"])
	else:
		_empty_until_day[spot_id] = TimeWeather.day + 1
		StationOps.notice.emit("HOTSPOT_ESCAPED", {})
		_remove_men()
	active = {}


func _remove_men() -> void:
	for man: Variant in active["men"]:
		if is_instance_valid(man) and ArrestFlow.get_record_of(man) == 0:
			(man as Node).queue_free()
	active = {}


func _clean(spot_id: StringName, center: Vector3) -> void:
	var spot: Dictionary = StationOps.city.get_spot(spot_id)
	if not StationOps.city.clean_spot(spot_id):
		return
	RankSystem.add_xp(XP_SOURCE, REWARD_XP)
	StationOps.notice.emit("HOTSPOT_CLEANED", {"name_key": str(spot["name_key"]), "district_key": CrimeSystem.get_district_name_key(StationData.i(spot["district"]))})
	RadioSystem.say(&"dispatch", "RADIO_HOTSPOT_CLEAN", RadioSystem.PRIORITY_NORMAL)
	link.field.drop_box(center, KINDS[StringName(str(spot["kind"]))]["evidence"], StationData.i(spot["district"]))
