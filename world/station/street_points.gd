class_name StreetPoints
extends Node
## Fixed places in the street: Jimmy's corner at night, coach Gavriel in front of the youth club by day, and the poles
## of the security cameras (hold E to mount one or to repair it).

const STEP_S: float = 0.8
const NEAR_M: float = 75.0
const CAMERA_NEAR_M: float = 55.0
const CAMERA_RANGE_M: float = 3.0
const CLUB_LOCATION: StringName = &"loc_club"
const CLUB_AFTER: StringName = &"m_1_3"
const CLUB_FROM_H: float = 8.0
const CLUB_TO_H: float = 19.5
## id of the corner -> place, district (partA: behind the covered market; partB: he works in both quarters).
const JIMMY_CORNERS: Array[Dictionary] = [
	{"at": Vector3(1291.0, 0.0, 2374.0), "district": 0},
	{"at": Vector3(752.0, 0.0, 1736.0), "district": 1},
]

var link: StationLink = null
var jimmy: StationPerson = null
var gavriel: StationPerson = null
## camera id -> the point at the foot of its pole.
var poles: Dictionary[StringName, Interactable] = {}
var heads: CameraHeads = null

var _step_left_s: float = 0.0


func setup(station_link: StationLink) -> void:
	link = station_link
	heads = CameraHeads.new()
	heads.name = "CameraHeads"
	link.get_street_root().add_child.call_deferred(heads)


func _process(delta: float) -> void:
	_step_left_s -= delta
	if _step_left_s > 0.0:
		return
	_step_left_s = STEP_S
	step()


func step() -> void:
	var at: Vector3 = link.get_player_position()
	_update_jimmy(at)
	_update_club(at)
	_update_poles(at)
	if heads.is_inside_tree():
		heads.refresh(at)


# --- Jimmy -----------------------------------------------------------------------------------------

func _update_jimmy(at: Vector3) -> void:
	var there: bool = CaseFiles.informant.is_there() and MissionManager.is_completed(StationTerminals.OPEN_AFTER) and not MissionManager.has_active_mission()
	if is_instance_valid(jimmy):
		if not there or jimmy.global_position.distance_to(at) > NEAR_M * 1.4:
			jimmy.queue_free()
			jimmy = null
		return
	jimmy = null
	if not there:
		return
	for corner: Dictionary in JIMMY_CORNERS:
		if (corner["at"] as Vector3).distance_to(at) > NEAR_M:
			continue
		var place: Vector3 = link.find_free_spot(corner["at"])
		if not place.is_finite():
			continue
		jimmy = StationPerson.create(PeopleLooks.jimmy(), "FIELD_TALK_JIMMY")
		jimmy.name = "Jimmy"
		link.get_street_root().add_child(jimmy)
		jimmy.place(place, 0.6)
		var district: int = corner["district"]
		jimmy.talk.interaction_completed.connect(func(_actor: Node) -> void: link.open_screen(&"informant", {"district": district}))
		return


# --- the club ----------------------------------------------------------------------------------------

func _update_club(at: Vector3) -> void:
	var there: bool = MissionManager.is_completed(CLUB_AFTER) and TimeWeather.hour >= CLUB_FROM_H and TimeWeather.hour < CLUB_TO_H and link.has_location(CLUB_LOCATION)
	var club: Vector3 = link.get_location(CLUB_LOCATION)
	if is_instance_valid(gavriel):
		if not there or gavriel.global_position.distance_to(at) > NEAR_M * 1.4:
			gavriel.queue_free()
			gavriel = null
		return
	gavriel = null
	if not there or club.distance_to(at) > NEAR_M:
		return
	var place: Vector3 = link.find_free_spot(Vector3(club.x, CityPlan.ground_height(club.x, club.z), club.z))
	if not place.is_finite():
		return
	gavriel = StationPerson.create(PeopleLooks.gavriel(), "FIELD_TALK_GAVRIEL")
	gavriel.name = "Gavriel"
	link.get_street_root().add_child(gavriel)
	gavriel.place(place, PI)
	gavriel.talk.interaction_completed.connect(func(_actor: Node) -> void: link.open_screen(&"club"))


# --- camera poles --------------------------------------------------------------------------------------

func _update_poles(at: Vector3) -> void:
	for point: CameraPoint in CameraSystem.points:
		var camera_id: StringName = point.id
		var known: bool = CameraSystem.has_world_pose(camera_id)
		var near: bool = known and CameraSystem.get_point_position(camera_id).distance_to(at) < CAMERA_NEAR_M
		if not near:
			if poles.has(camera_id):
				poles[camera_id].queue_free()
				poles.erase(camera_id)
			continue
		if not poles.has(camera_id):
			_make_pole(camera_id)
		_update_pole(camera_id)


func _make_pole(camera_id: StringName) -> void:
	var head: Vector3 = CameraSystem.get_point_position(camera_id)
	var ground: float = link.ground_at(head, -0.6)
	var item: Interactable = Interactable.new()
	item.name = "CameraPole_%s" % camera_id
	item.range_m = CAMERA_RANGE_M
	item.target = self
	item.interaction_started.connect(func(_actor: Node) -> void: _say_price(camera_id))
	item.interaction_completed.connect(func(_actor: Node) -> void: _work_done(camera_id))
	link.get_street_root().add_child(item)
	item.global_position = Vector3(head.x, (ground if not is_nan(ground) else head.y - 5.0) + 1.1, head.z)
	poles[camera_id] = item


func _update_pole(camera_id: StringName) -> void:
	var item: Interactable = poles[camera_id]
	var state: StringName = CameraSystem.get_state(camera_id)
	match state:
		CameraSystem.STATE_BROKEN:
			item.kind = Interactable.KIND_REPAIR
			item.prompt_key = "FIELD_REPAIR_CAMERA"
			item.enabled = CameraSystem.get_repair_block_reason(camera_id) == &""
		CameraSystem.STATE_INSTALLED:
			item.enabled = false
		_:
			item.kind = Interactable.KIND_INSTALL_CAMERA
			item.prompt_key = "FIELD_INSTALL_CAMERA"
			item.enabled = CameraSystem.get_install_block_reason(camera_id) == &""


func _say_price(camera_id: StringName) -> void:
	var repair: bool = CameraSystem.get_state(camera_id) == CameraSystem.STATE_BROKEN
	StationOps.notice.emit("FIELD_CAMERA_PRICE", {"name": CameraSystem.get_screen_name(camera_id), "price": TabletText.money_ltr(CameraSystem.get_repair_price() if repair else CameraSystem.get_install_price())})


## The hold is over: only now the money is paid.
func _work_done(camera_id: StringName) -> void:
	var broken: bool = CameraSystem.get_state(camera_id) == CameraSystem.STATE_BROKEN
	if CameraSystem.repair_camera(camera_id, false) if broken else CameraSystem.install_camera(camera_id, false):
		StationOps.notice.emit("FIELD_CAMERA_REPAIRED" if broken else "FIELD_CAMERA_INSTALLED", {"name": CameraSystem.get_screen_name(camera_id)})
	_update_pole(camera_id)
