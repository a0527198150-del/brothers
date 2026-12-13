extends TestCase
## The enterable station: it builds (exterior, rooms, collision, lights), its interaction points exist, the
## monitor chair opens the camera wall only when the corner is connected, the slice places it on the street
## (plot cleared, player in the lobby facing Rafi, tour rooms inside) and mission 0.1 still completes there.

const SLICE_SCENE: String = "res://world/slice/slice_main.tscn"
const MAX_STATION_SURFACES: int = 60

var _station: StationBuilding
var _slice: SliceMain


func before_each() -> void:
	_station = null
	_slice = null
	EconomySystem.reset_state()


func after_each() -> void:
	if _station != null:
		remove_child(_station)
		_station.queue_free()
		_station = null
	if _slice != null:
		remove_child(_slice)
		_slice.queue_free()
		_slice = null
	Engine.time_scale = 1.0
	MissionManager.reset()
	RadioSystem.reset()
	EconomySystem.reset_state()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _spawn_station() -> StationBuilding:
	_station = StationBuilding.new()
	add_child(_station)
	return _station


func _spawn_slice() -> SliceMain:
	MissionManager.reset()
	_slice = (load(SLICE_SCENE) as PackedScene).instantiate() as SliceMain
	_slice.show_briefing = false
	_slice.enable_autosave = false
	_slice.capture_mouse = false
	add_child(_slice)
	return _slice


## The corner is handed out at the end of mission 0.4 (CameraSystem.claim_monitor_corner needs 0.4 done).
func _unlock_monitor_corner() -> bool:
	if not MissionManager.completed_missions.has(&"m_0_4"):
		MissionManager.completed_missions.append(&"m_0_4")
	return CameraSystem.claim_monitor_corner()


func test_station_builds_rooms_collision_and_lights() -> void:
	var station: StationBuilding = _spawn_station()
	await get_tree().process_frame
	assert_not_null(station.exterior, "exterior (PoliceStationBuilder)")
	assert_not_null(station.get_node_or_null(^"Exterior/StationSign"), "station sign over the entrance")
	assert_not_null(station.get_node_or_null(^"Exterior/Emblem"), "emblem plaque")
	assert_not_null(station.get_node_or_null(^"Interior"), "interior shell")
	assert_not_null(station.get_node_or_null(^"Furniture"), "furniture")
	assert_true(station.collision.get_child_count() > 20, "collision boxes: %d" % station.collision.get_child_count())
	assert_eq(station.lights.size(), 5, "few interior lights")
	for light: OmniLight3D in station.lights:
		assert_false(light.shadow_enabled, "no shadows for point lights")
	var surfaces: int = 0
	for child: Node in station.get_children():
		var mi: MeshInstance3D = child as MeshInstance3D
		if mi != null and mi.mesh != null:
			surfaces += mi.mesh.get_surface_count()
	assert_true(surfaces <= MAX_STATION_SURFACES, "station mesh surfaces (draw calls) %d" % surfaces)
	for room: StringName in StationBuilding.ROOM_POINTS.keys():
		var p: Vector3 = station.get_room_point(room)
		assert_near(p.y, StationBuilding.FLOOR_Y, 0.01, "room point on the floor: %s" % room)


func test_interaction_points_exist() -> void:
	var station: StationBuilding = _spawn_station()
	await get_tree().process_frame
	assert_not_null(station.monitor_seat, "monitor chair")
	assert_not_null(station.weapons_locker, "weapons locker")
	assert_true(station.monitor_seat.is_in_group(Interactable.GROUP), "chair is an interactable")
	assert_true(station.weapons_locker.is_in_group(Interactable.GROUP), "locker is an interactable")
	var chair_to_screens: float = station.monitor_seat.position.distance_to(StationBuilding.SCREENS_CENTER)
	assert_true(chair_to_screens < 2.0, "chair next to the screens: %.2f" % chair_to_screens)


func test_run_down_flag_brightens() -> void:
	var station: StationBuilding = _spawn_station()
	await get_tree().process_frame
	assert_true(station.run_down, "chapter 0 starts run-down")
	var dim: float = station.lights[0].light_energy
	station.set_run_down(false)
	assert_true(station.lights[0].light_energy > dim, "restored lights are brighter")
	assert_false((station.get_node(^"Clutter") as MeshInstance3D).visible, "no boxes after restoration")
	station.set_run_down(true)
	assert_near(station.lights[0].light_energy, dim, 0.001, "run-down again")


func test_monitor_chair_locked_does_not_open_the_wall() -> void:
	var slice: SliceMain = _spawn_slice()
	await get_tree().physics_frame
	assert_false(slice.monitor_seat.is_unlocked(), "corner not connected at a new game")
	assert_eq(slice.station.monitor_seat.prompt_key, "STATION_PROMPT_MONITORS_OFFLINE", "chair says not connected")
	var label: Label3D = slice.station.get_node_or_null(^"Label_STATION_MONITORS_OFFLINE") as Label3D
	assert_true(label != null and label.visible, "not-connected note on the screens")
	var blocked: Array[bool] = [false]
	slice.monitor_seat.blocked.connect(func() -> void: blocked[0] = true)
	slice.player.interaction_completed.emit(slice.station.monitor_seat)
	assert_true(blocked[0], "blocked signal")
	assert_false(slice.monitor_seat.is_open(), "wall stays closed")
	assert_true(slice.player.input_enabled, "player keeps control")


func test_monitor_chair_unlocked_opens_and_closes_the_wall() -> void:
	var slice: SliceMain = _spawn_slice()
	await get_tree().physics_frame
	assert_true(_unlock_monitor_corner(), "monitor corner handed out")
	slice.monitor_seat.refresh_unlocked()
	assert_eq(slice.station.monitor_seat.prompt_key, "STATION_PROMPT_MONITORS", "chair says sit down")
	slice.player.interaction_completed.emit(slice.station.monitor_seat)
	assert_true(slice.monitor_seat.is_open(), "wall open")
	assert_false(slice.player.input_enabled, "player controls off while sitting")
	assert_true(slice.monitor_seat.blocks_pause(), "Esc belongs to the wall")
	await get_tree().process_frame
	slice.monitor_seat.close()
	assert_false(slice.monitor_seat.is_open(), "wall closed")
	assert_true(slice.player.input_enabled, "player controls back after standing up")


func test_slice_places_station_and_starts_in_lobby() -> void:
	var slice: SliceMain = _spawn_slice()
	await get_tree().physics_frame
	assert_not_null(slice.station, "station in the slice")
	var plot: Rect2 = slice.station.get_footprint_world()
	var buildings: Node = slice.street.get_node(^"Buildings")
	for child: Node in buildings.get_children():
		var b: Node3D = child as Node3D
		if b != null and b.name.begins_with("Building"):
			assert_false(plot.has_point(Vector2(b.position.x, b.position.z + 1.0)), "no street building on the plot: %s" % b.name)
	var lobby: Vector3 = slice.station.get_room_point(StationBuilding.ROOM_LOBBY)
	assert_true(slice.player.global_position.distance_to(lobby) < 4.0, "player starts in the lobby")
	var to_rafi: Vector3 = slice.director.rafi.global_position - slice.player.global_position
	var facing: Vector3 = -slice.player.global_transform.basis.z
	assert_true(Vector2(facing.x, facing.z).dot(Vector2(to_rafi.x, to_rafi.z).normalized()) > 0.7, "player faces Rafi")
	var staff: Vector3 = MissionManager.get_location_position(&"loc_station_staff_room")
	assert_true(plot.has_point(Vector2(staff.x, staff.z)), "staff room is inside the station")
	var garage: Vector3 = MissionManager.get_location_position(&"loc_station_garage")
	assert_true(plot.has_point(Vector2(garage.x, garage.z)), "garage is inside the station")
	assert_eq(slice.director.locker, slice.station.weapons_locker, "0.1 uses the armory's weapons locker")
	assert_null_label(slice)


func assert_null_label(slice: SliceMain) -> void:
	assert_true(slice.director.get_node_or_null(^"StationLabel") == null, "no stand-in 'station' label")


func test_player_stands_on_the_station_floor() -> void:
	var slice: SliceMain = _spawn_slice()
	for k: int in 30:
		await get_tree().physics_frame
	var y: float = slice.player.global_position.y
	assert_true(y > StationBuilding.FLOOR_Y - 0.2 and y < StationBuilding.FLOOR_Y + 0.6, "officer on the lobby floor: y %.2f" % y)


func test_mission_0_1_demo_completes_in_the_station() -> void:
	var slice: SliceMain = _spawn_slice()
	await get_tree().physics_frame
	var done: Array[bool] = [false, false]
	slice.director.demo_finished.connect(func(completed: bool) -> void:
		done[0] = true
		done[1] = completed)
	slice.fast = true
	Engine.time_scale = 3.0
	slice.director.run_demo()
	var frames: int = 0
	while not done[0] and frames < 6000:
		if RadioSystem.is_busy():
			RadioSystem.skip_all()
		await get_tree().physics_frame
		frames += 1
	assert_true(done[0], "demo finished (frames %d)" % frames)
	assert_true(done[1], "0.1 completed")
	assert_true(MissionManager.is_completed(Mission01Director.MISSION_ID), "0.1 marked completed")


func _esc() -> InputEventAction:
	var ev: InputEventAction = InputEventAction.new()
	ev.action = &"pause"
	ev.pressed = true
	return ev


func test_esc_at_the_wall_stands_up_not_pause() -> void:
	var slice: SliceMain = _spawn_slice()
	await get_tree().physics_frame
	assert_true(_unlock_monitor_corner(), "monitor corner handed out")
	slice.player.interaction_completed.emit(slice.station.monitor_seat)
	assert_true(slice.monitor_seat.is_open(), "wall open")
	slice._input(_esc())
	assert_false(slice.pause_menu.is_open(), "Esc at the wall does not open the pause menu")
	assert_false(get_tree().paused, "tree running")
	slice.monitor_seat.close()
	for k: int in 4:
		await get_tree().process_frame
	slice._input(_esc())
	assert_true(slice.pause_menu.is_open(), "Esc after standing up opens the pause menu")
	slice.pause_menu.close()
	assert_false(get_tree().paused, "pause menu closed, tree running")
