class_name Neighbourhood
extends Node
## Gives every loaded chunk its NeighbourhoodState and lets things change where the player does not see it: far away,
## behind his back, or at six in the morning (partA). Also the people of the street (more of them where it is quiet) and
## what the residents do for the police at every trust level.

const BEHIND_M: float = 28.0
const LOOK_DOT: float = 0.25
const RESIDENT_CALL_S: float = 45.0
const RESIDENT_REACH_M: float = 260.0
const RESIDENT_SHOW_S: float = 25.0
const RESIDENT_TRUST: int = 3
const TIP_TRUST: int = 2
const RESIDENT_MARKER: String = "st_resident_"

var link: StationLink = null
## Chunk coordinate -> its look. The state is a child of the chunk and goes away with it.
var states: Dictionary[Vector2i, NeighbourhoodState] = {}

var _left_s: float = 0.0
var _dawn: bool = false
var _resident_left_s: float = RESIDENT_CALL_S
var _shown_cars: Dictionary[StringName, float] = {}
var _people_district: int = -1
var _people_factor: float = -1.0


func setup(station_link: StationLink) -> void:
	link = station_link
	TimeWeather.hour_changed.connect(_on_hour)
	StationOps.state_loaded.connect(rebuild)


func _on_hour(hour: int) -> void:
	if hour == StationData.i(NeighbourhoodRules.get_data()["dawn_hour"]):
		_dawn = true
		_give_tips()


## Everything is looked at again from the start (a loaded game).
func rebuild() -> void:
	for coord: Vector2i in states.keys():
		if is_instance_valid(states[coord]):
			states[coord].queue_free()
	states.clear()


func _get_streamer() -> Node:
	return link.world.get(&"streamer") as Node if is_instance_valid(link.world) else null


func _process(delta: float) -> void:
	_build_one()
	_left_s -= delta
	if _left_s > 0.0:
		return
	_left_s = StationData.f(NeighbourhoodRules.get_data()["refresh_seconds"])
	_sync_chunks()
	var budget: int = StationData.i(NeighbourhoodRules.get_data()["items_per_refresh"])
	for state: NeighbourhoodState in states.values():
		budget -= state.refresh(can_change, budget if not _dawn else state.items.size())
		if budget <= 0 and not _dawn:
			break
	_dawn = false
	_update_people()
	_update_residents(_left_s)


## One square of street things a frame, so a new chunk or a dawn never stops the picture.
func _build_one() -> void:
	for state: Variant in states.values():
		if is_instance_valid(state) and (state as NeighbourhoodState).build_next(link.get_player_position()):
			return


## A new chunk gets its look at once; one per call, so a drive stays smooth.
func _sync_chunks() -> void:
	for coord: Vector2i in states.keys():
		if not is_instance_valid(states[coord]) or states[coord].is_queued_for_deletion():
			states.erase(coord)
	var streamer: Node = _get_streamer()
	if streamer == null or not streamer.get(&"loaded") is Dictionary:
		return
	var loaded: Dictionary = streamer.get(&"loaded")
	for coord: Vector2i in loaded:
		var chunk: Node3D = loaded[coord] as Node3D
		if chunk == null or states.has(coord):
			continue
		var layout: DistrictLayout = find_layout(coord)
		if layout == null:
			continue
		var state: NeighbourhoodState = NeighbourhoodState.new()
		chunk.add_child(state)
		state.setup(chunk, coord, layout, CrimeSystem.get_district_index(layout.district_id))
		states[coord] = state
		return


static func find_layout(coord: Vector2i) -> DistrictLayout:
	for layout: DistrictLayout in CameraSites.get_layouts():
		if layout.has_chunk(coord):
			return layout
	return null


## True when the player cannot see a thing change at [param at].
func can_change(at: Vector3) -> bool:
	var eye: Vector3 = link.get_player_position()
	var distance: float = eye.distance_to(at)
	if distance > StationData.f(NeighbourhoodRules.get_data()["hidden_distance_m"]) or link.is_in_station():
		return true
	var camera: Camera3D = get_viewport().get_camera_3d()
	var behind: bool = camera != null and (-camera.global_basis.z).dot((at - camera.global_position).normalized()) < LOOK_DOT
	return behind and (distance > BEHIND_M or _dawn)


# --- people -----------------------------------------------------------------------------------------------

func _update_people() -> void:
	var life: Node = link.world.get(&"life") as Node if is_instance_valid(link.world) else null
	if life == null or not &"people_factor" in life:
		return
	var district: int = get_player_district()
	var factor: float = NeighbourhoodRules.get_people_factor(district)
	if district != _people_district or absf(factor - _people_factor) > 0.02:
		_people_district = district
		_people_factor = factor
		life.set(&"people_factor", factor)


func get_player_district() -> int:
	var at: Vector3 = link.get_player_position()
	for layout: DistrictLayout in CameraSites.get_layouts():
		if layout.bounds.has_point(Vector2(at.x, at.z)):
			return CrimeSystem.get_district_index(layout.district_id)
	return 0


# --- trust ------------------------------------------------------------------------------------------------

## Trust 50 and more: every morning the residents show one more hot spot on the map.
func _give_tips() -> void:
	for district: int in Constants.DISTRICT_COUNT:
		if CrimeSystem.get_trust_tier(district) < TIP_TRUST or not TabletModel.is_district_open(district):
			continue
		for spot_id: StringName in StationOps.city.get_active_spots(district):
			if StationOps.city.reveal_spot(spot_id):
				StationOps.notice.emit("NOTICE_RESIDENT_TIP", {"spot": StationData.text(str(StationOps.city.get_spot(spot_id)["name_key"]))})
				break


## Trust 75 and more: people call the desk by themselves about a gang's car nearby; it shows on the map for a while.
func _update_residents(elapsed_s: float) -> void:
	for id: StringName in _shown_cars.keys():
		_shown_cars[id] -= elapsed_s
		var car: Dictionary = CameraSystem.vehicles.get(id, {})
		if _shown_cars[id] <= 0.0 or car.is_empty():
			MapMarkers.remove_marker(StringName(RESIDENT_MARKER + String(id)))
			_shown_cars.erase(id)
		else:
			MapMarkers.move_marker(StringName(RESIDENT_MARKER + String(id)), car["position"])
	_resident_left_s -= elapsed_s
	if _resident_left_s > 0.0 or CrimeSystem.get_trust_tier(get_player_district()) < RESIDENT_TRUST:
		return
	_resident_left_s = RESIDENT_CALL_S
	var life: Node = link.world.get(&"life") as Node if is_instance_valid(link.world) else null
	var traffic: TrafficManager = life.get(&"traffic") as TrafficManager if life != null else null
	if traffic == null:
		return
	var eye: Vector3 = link.get_player_position()
	for car: TrafficManager.Car in traffic.cars:
		if car.criminal and not _shown_cars.has(car.id) and car.node.global_position.distance_to(eye) < RESIDENT_REACH_M:
			_shown_cars[car.id] = RESIDENT_SHOW_S
			MapMarkers.add_marker(StringName(RESIDENT_MARKER + String(car.id)), MapLayers.KIND_MARKED_CAR, car.node.global_position)
			RadioSystem.say(&"dispatch", "RADIO_RESIDENT_CAR", RadioSystem.PRIORITY_NORMAL, {"plate": TabletText.ltr(car.plate)})
			return
