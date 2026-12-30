class_name CityCameraFeed
extends Node
## The street as the cameras see it: hands the camera system the men near the player (the cars come from the traffic),
## tells it where the player is, and lends the meshes of the loaded street to the recordings. Also shows on the map
## the way of a man or a car that is followed, and keeps the clip of an arrest that was sent from the screen.

const HUMANS: StringName = &"human_models"
const STEP_S: float = 0.2
const PEOPLE_REACH_M: float = 230.0
const MAX_PEOPLE: int = 40
const TRACK_MARKER: StringName = &"st_track"

var link: StationLink = null

var _left_s: float = 0.0
var _known: Dictionary[StringName, bool] = {}


func setup(station_link: StationLink) -> void:
	link = station_link
	CameraBubble.loaded_street = _get_street_meshes
	StationOps.booking.record_added.connect(_on_arrest)
	CameraSystem.tracker.target_moved.connect(func(camera_id: StringName) -> void: _tell("CAM_TRACK_NEXT", {"camera": CameraSystem.get_screen_name(camera_id)}))
	CameraSystem.tracker.target_lost.connect(func(_camera_id: StringName, _at_h: float) -> void:
		if UIManager.get_top_screen() != &"":
			return
		StationOps.notice.emit("CAM_TRACK_LOST", {"camera": CameraSystem.get_screen_name(CameraSystem.tracker.camera_id), "time": TabletText.ltr(StationData.clock_text(CameraSystem.tracker.last_h))}))


func _exit_tree() -> void:
	CameraBubble.loaded_street = Callable()
	CameraSystem.viewer_position = Vector3.INF
	CameraSystem.people.clear()


func _tell(key: String, args: Dictionary) -> void:
	if UIManager.get_top_screen() == &"":
		StationOps.notice.emit(key, args)


func _process(delta: float) -> void:
	_left_s -= delta
	if _left_s > 0.0:
		return
	_left_s = STEP_S
	var at: Vector3 = link.get_player_position()
	CameraSystem.viewer_position = at
	_feed_people(at)
	_show_track()


func _feed_people(at: Vector3) -> void:
	var seen: Dictionary[StringName, bool] = {}
	if not CameraSystem.installed.is_empty() and not link.is_in_station():
		for node: Node in get_tree().get_nodes_in_group(HUMANS):
			var man: HumanModel = node as HumanModel
			if man == null or not man.is_visible_in_tree() or man.look == null or man.get_world_3d() != link.get_street_root().get_world_3d():
				continue
			if man.global_position.distance_squared_to(at) > PEOPLE_REACH_M * PEOPLE_REACH_M:
				continue
			var id: StringName = get_person_id(man)
			seen[id] = true
			CameraSystem.update_person(id, CameraPuppets.remember_look(man.look), man.global_position)
			if seen.size() >= MAX_PEOPLE:
				break
	for id: StringName in _known:
		if not seen.has(id):
			CameraSystem.remove_person(id)
	_known = seen


## Id of a man for the cameras: a suspect keeps his own, everybody else gets one for as long as he is on the street.
static func get_person_id(man: HumanModel) -> StringName:
	var owner_node: Node = man.get_parent()
	if owner_node != null and owner_node.is_in_group(&"suspects") and owner_node.get(&"suspect_id") != null:
		return owner_node.get(&"suspect_id")
	return StringName("man_%d" % man.get_instance_id())


func _show_track() -> void:
	var tracker: CameraTracker = CameraSystem.tracker
	if not tracker.is_following() or not CameraSystem.has_camera_room():
		MapMarkers.remove_marker(TRACK_MARKER)
		return
	MapMarkers.add_marker(TRACK_MARKER, MapLayers.KIND_MARKED_CAR, tracker.last_position)


## A suspect that was marked on the screen was arrested: the picture of it goes to the evidence store by itself.
func _on_arrest(record_id: int) -> void:
	var record: Dictionary = StationOps.booking.get_record(record_id)
	var tracker: CameraTracker = CameraSystem.tracker
	if tracker.is_following() and str(record.get("suspect_id", "")) == String(tracker.who):
		CameraSystem.save_clip(tracker.camera_id)
		tracker.stop()


## Visible meshes of the loaded chunks near a camera (CameraBubble shows them in the recording).
func _get_street_meshes(focus: Vector3, reach: float) -> Array[GeometryInstance3D]:
	var result: Array[GeometryInstance3D] = []
	var streamer: Node = link.world.get(&"streamer") as Node if is_instance_valid(link.world) else null
	if streamer == null or not streamer.get(&"loaded") is Dictionary:
		return result
	for chunk: Variant in (streamer.get(&"loaded") as Dictionary).values():
		if not chunk is Node:
			continue
		for node: Node in (chunk as Node).find_children("*", "GeometryInstance3D", true, false):
			var mesh: GeometryInstance3D = node as GeometryInstance3D
			if (mesh is MeshInstance3D or mesh is MultiMeshInstance3D) and mesh.layers & Constants.RENDER_LAYER_WORLD != 0:
				var box: AABB = mesh.global_transform * mesh.get_aabb()
				if box.grow(reach).has_point(focus):
					result.append(mesh)
	return result
