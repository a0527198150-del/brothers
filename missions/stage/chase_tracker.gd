class_name ChaseTracker
extends RefCounted
## Who gets away and who does not (partC general rules): a running suspect nobody sees for LOST_AFTER_S seconds is
## "lost": a search circle opens at the last place he was seen and grows; when he was outside it (or unseen) for
## ESCAPE_S seconds he has escaped. Seen again: the circle closes. The map and the HUD show the circle.

const LOST_AFTER_S: float = 5.0
const ESCAPE_S: float = 30.0
const SEE_M: float = 75.0
const PARTNER_SEE_M: float = 30.0
const CIRCLE_START_M: float = 45.0
const CIRCLE_MAX_M: float = 140.0
const CIRCLE_GROW: float = 3.2
const CHECK_S: float = 0.2
const VERY_FAR_M: float = 220.0

var stage: MissionStage = null
## The open search circle: { "id", "center": Vector3, "radius": float, "left_s": float }, {} when none.
var circle: Dictionary = {}

## suspect id -> { "seen_at": Vector3, "unseen_s": float, "out_s": float }
var _tracks: Dictionary[StringName, Dictionary] = {}
var _check_s: float = 0.0


func _init(owner_stage: MissionStage) -> void:
	stage = owner_stage


func reset() -> void:
	_tracks.clear()
	circle = {}
	MapMarkers.clear_circle(&"stage_search")


## True while the suspect is out of sight.
func is_lost(id: StringName) -> bool:
	return _tracks.has(id) and float(_tracks[id]["unseen_s"]) >= LOST_AFTER_S


func tick(delta: float) -> void:
	_check_s -= delta
	if _check_s > 0.0:
		return
	_check_s = CHECK_S
	var shown: StringName = &""
	for node: Node3D in stage.get_children_actors():
		var suspect: Suspect = node as Suspect
		if suspect == null:
			continue
		var id: StringName = suspect.suspect_id
		if not suspect.is_at_large() or not suspect.mode in [Suspect.Mode.FLEE_FOOT, Suspect.Mode.DRIVING, Suspect.Mode.TO_CAR]:
			_tracks.erase(id)
			continue
		_track(id, suspect)
		if is_lost(id) and _tracks.has(id):
			shown = id
	_show_circle(shown)


func _track(id: StringName, suspect: Suspect) -> void:
	if not _tracks.has(id):
		_tracks[id] = {"seen_at": suspect.global_position, "unseen_s": 0.0, "out_s": 0.0}
	var track: Dictionary = _tracks[id]
	if _is_seen(suspect):
		track["seen_at"] = suspect.global_position
		track["unseen_s"] = 0.0
		track["out_s"] = 0.0
		return
	track["unseen_s"] = float(track["unseen_s"]) + CHECK_S
	if float(track["unseen_s"]) < LOST_AFTER_S:
		return
	track["out_s"] = float(track["out_s"]) + CHECK_S
	if float(track["out_s"]) >= ESCAPE_S or suspect.global_position.distance_to(stage.world.get_player_position()) > VERY_FAR_M:
		_tracks.erase(id)
		suspect.escape_now()


func _is_seen(suspect: Suspect) -> bool:
	var at: Vector3 = suspect.global_position + Vector3.UP * 1.2
	var eye: Vector3 = stage.world.get_player_position() + Vector3.UP * 1.6
	var distance: float = eye.distance_to(at)
	if distance <= SEE_M and (distance < 12.0 or _is_open(eye, at, suspect)):
		return true
	for partner: Partner in [stage.people.rafi, stage.people.meir]:
		if partner.vehicle == null and partner.global_position.distance_to(at) <= PARTNER_SEE_M \
				and _is_open(partner.global_position + Vector3.UP * 1.6, at, suspect):
			return true
	return false


## Only walls hide him (the car he sits in and the player's own car do not).
func _is_open(from: Vector3, to: Vector3, suspect: Suspect) -> bool:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, Constants.PHYSICS_LAYER_WORLD)
	return suspect.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _show_circle(id: StringName) -> void:
	if id == &"":
		if not circle.is_empty():
			circle = {}
			MapMarkers.clear_circle(&"stage_search")
			stage.toast("STAGE_SUSPECT_SEEN")
		return
	if circle.is_empty():
		stage.toast("STAGE_SUSPECT_LOST")
	var track: Dictionary = _tracks[id]
	circle = {
		"id": id,
		"center": track["seen_at"],
		"radius": minf(CIRCLE_START_M + CIRCLE_GROW * float(track["out_s"]), CIRCLE_MAX_M),
		"left_s": maxf(0.0, ESCAPE_S - float(track["out_s"])),
	}
	MapMarkers.set_circle(&"stage_search", circle["center"] as Vector3, float(circle["radius"]))
