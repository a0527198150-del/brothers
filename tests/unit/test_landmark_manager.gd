extends TestCase
## LandmarkManager: builds what is near, frees what is far, keeps what a mission asked for, remembers switches and
## doors over unloading and in the save, registers the spots as locations; the ground is open over the cellars in the real
## district and nowhere else.

const GAME_WORLD_SCENE: String = "res://world/game/game_world.tscn"

var _manager: LandmarkManager
var _world: GameWorld


func before_each() -> void:
	GameState.set_flag(LandmarkManager.FLAG, {})


func after_each() -> void:
	if _manager != null:
		remove_child(_manager)
		_manager.free()
		_manager = null
	if _world != null:
		remove_child(_world)
		_world.free()
		_world = null
	GameState.set_flag(LandmarkManager.FLAG, {})
	MissionManager.reset()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _make(threaded: bool = false) -> LandmarkManager:
	_manager = LandmarkManager.new()
	_manager.threaded = threaded
	add_child(_manager)
	_manager.setup(LandmarksSouthQuarter.ENTRIES)
	return _manager


## Updates until the landmark is dressed (threaded builds take some frames).
func _settle(m: LandmarkManager, at: Vector3, id: StringName, frames: int = 400) -> int:
	for k: int in frames:
		m.update(at)
		var lm: Landmark = m.get_landmark(id)
		if lm != null and lm.is_dressed:
			return k
		await get_tree().process_frame
	return -1


func test_builds_near_and_frees_far() -> void:
	var m: LandmarkManager = _make()
	var grocery: Vector3 = LandmarksSouthQuarter.get_entry(&"grocery")["position"]
	assert_true(await _settle(m, grocery + Vector3(60.0, 0.0, 0.0), &"grocery") >= 0, "near: it is built")
	assert_true(m.get_landmark(&"house_st11") == null, "the far house is not")
	m.update(grocery + Vector3(LandmarkManager.BUILD_M + 50.0, 0.0, 0.0))
	assert_not_null(m.get_landmark(&"grocery"), "still there between the two distances")
	var freed: Array[StringName] = []
	m.landmark_freed.connect(func(id: StringName) -> void: freed.append(id))
	m.update(grocery + Vector3(-2000.0, 0.0, -2000.0))
	await get_tree().process_frame
	assert_true(m.get_landmark(&"grocery") == null and freed.has(&"grocery"), "far away it is gone")


func test_threaded_build_takes_no_long_frame() -> void:
	var m: LandmarkManager = _make(true)
	var at: Vector3 = (LandmarksSouthQuarter.get_entry(&"garage_st11")["position"] as Vector3) + Vector3(120.0, 0.0, 0.0)
	var worst: int = 0
	var done: bool = false
	for k: int in 400:
		var t0: int = Time.get_ticks_usec()
		m._process(0.3)
		m.update(at)
		worst = maxi(worst, Time.get_ticks_usec() - t0)
		var lm: Landmark = m.get_landmark(&"garage_st11")
		if lm != null and lm.is_dressed:
			done = true
			break
		await get_tree().process_frame
	assert_true(done, "built by the worker")
	assert_true(worst < 40000, "longest step on the main thread %.1f ms" % (float(worst) / 1000.0))


func test_require_and_release() -> void:
	var m: LandmarkManager = _make()
	var lm: Landmark = m.require(&"attic_st2", true)
	assert_true(lm != null and lm.is_dressed, "there at once")
	m.update(Vector3(9000.0, 0.0, 9000.0))
	assert_not_null(m.get_landmark(&"attic_st2"), "a required place stays, however far")
	m.release(&"attic_st2")
	m.update(Vector3(9000.0, 0.0, 9000.0))
	assert_true(m.get_landmark(&"attic_st2") == null, "released and far: gone")


func test_states_survive_unloading_and_the_save() -> void:
	var m: LandmarkManager = _make()
	m.set_state(&"garage_st11", &"door:gate", "open")
	assert_eq(m.get_state(&"garage_st11", &"door:gate"), "open", "known while it is not built")
	var lm: Landmark = m.require(&"garage_st11", true)
	assert_true(lm.get_door(&"gate").is_open(), "applied when it is built")
	lm.get_door(&"gate").close()
	for k: int in 90:
		if lm.get_door(&"gate").open_ratio <= 0.0:
			break
		await get_tree().physics_frame
	lm.set_state(&"lights", "off")
	m.release(&"garage_st11")
	m.update(Vector3(9000.0, 0.0, 9000.0))
	assert_eq(m.get_state(&"garage_st11", &"door:gate"), "closed", "what happened to the door is remembered")
	# A save is JSON: the flag has to survive it.
	var text: String = JSON.stringify(GameState.get_flag(LandmarkManager.FLAG, {}))
	remove_child(m)
	m.free()
	_manager = null
	GameState.set_flag(LandmarkManager.FLAG, JSON.parse_string(text))
	var again: LandmarkManager = _make()
	assert_eq(again.get_state(&"garage_st11", &"lights"), "off", "loaded")
	var lm2: Landmark = again.require(&"garage_st11", true)
	assert_false(lm2.get_door(&"gate").is_open(), "the door as he left it")
	again.reset_states(&"garage_st11")
	assert_eq(again.get_state(&"garage_st11", &"lights"), null, "reset for a replay")


func test_spots_in_the_world() -> void:
	var m: LandmarkManager = _make()
	var xf: Transform3D = m.get_spot(&"grocery", &"door")
	assert_true(xf.origin.distance_to(LandmarksSouthQuarter.get_entry(&"grocery")["position"]) < 5.0, "door in front of the shop: %s" % xf.origin)
	assert_eq(m.landmark_at(m.get_spot(&"warehouse_st9", &"hall").origin), &"warehouse_st9", "which place is this")
	assert_eq(m.landmark_at(Vector3(5.0, 0.0, 5.0)), &"", "nowhere")


func _spawn_world() -> GameWorld:
	MissionManager.reset()
	_world = (load(GAME_WORLD_SCENE) as PackedScene).instantiate() as GameWorld
	_world.show_briefing = false
	_world.enable_autosave = false
	_world.capture_mouse = false
	_world.with_life = false
	_world.restore_saved_state = false
	_world.record_world_state = false
	add_child(_world)
	return _world


func test_world_has_the_places_and_their_locations() -> void:
	var w: GameWorld = _spawn_world()
	await get_tree().physics_frame
	var m: LandmarkManager = LandmarkManager.find(get_tree())
	assert_not_null(m, "the world brings a LandmarkManager")
	assert_eq(m.get_ids().size(), LandmarksSouthQuarter.ENTRIES.size() + LandmarksOldMarket.ENTRIES.size(), "all places of the city's districts")
	for id: StringName in [&"loc_grocery", &"loc_warehouse_st9_back", &"loc_roof_st9", &"loc_garage_st11_inside", &"loc_warehouse_st9_office", &"loc_house_st11_boss_room", &"loc_station_basement",
			&"loc_station_room_office"]:
		assert_true(MissionManager.get_location_position(id) != Vector3.ZERO, "location %s" % id)
	var back: Vector3 = MissionManager.get_location_position(&"loc_warehouse_st9_back")
	assert_true(back.distance_to(m.get_spot(&"warehouse_st9", &"back").origin) < 3.0, "the old id points at the new back door")
	assert_true(w.station.get_room_point(StationBuilding.ROOM_POWER).y < -2.0, "the fuse box is in the basement")


## Height of the first solid thing under a world point (from just above the street), or INF.
func _ground_under(p: Vector3) -> float:
	var hit: Dictionary = _world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, 0.12, p.z), Vector3(p.x, -8.0, p.z), Constants.PHYSICS_LAYER_WORLD))
	return (hit["position"] as Vector3).y if not hit.is_empty() else INF


func test_cellars_are_open_and_the_street_is_solid() -> void:
	var w: GameWorld = _spawn_world()
	await get_tree().physics_frame
	w.station.finish_wings()
	var m: LandmarkManager = LandmarkManager.find(get_tree())
	w.player.set_physics_process(false)
	w.player.global_position = m.get_spot(&"house_st11", &"stakeout").origin + Vector3.UP
	m.require(&"house_st11", true)
	for k: int in 240:
		await get_tree().process_frame
		if _ground_under(m.get_spot(&"house_st11", &"door").origin + Vector3(0.0, 0.0, 9.0)) > -1.0 and _ground_under(m.get_spot(&"house_st11", &"door").origin + Vector3(0.0, 0.0, 9.0)) < 1.0:
			break
	await get_tree().physics_frame
	var stair_foot: Vector3 = m.get_spot(&"house_st11", &"cellar").origin
	assert_true(_open_column(m, &"house_st11"), "no ground plate cuts through the cellar (%s)" % stair_foot)
	var street: Vector3 = m.get_spot(&"house_st11", &"stakeout").origin + Vector3(0.0, 0.0, 2.0)
	assert_true(absf(_ground_under(street)) < 0.3, "the sidewalk in front is solid: %.2f" % _ground_under(street))


## Rays from the cellar's floor up to just under the ground storey: nothing of the chunk (ground plates) may be hit.
func _open_column(m: LandmarkManager, id: StringName) -> bool:
	var script: GDScript = load(str(LandmarksSouthQuarter.get_entry(id)["script"])) as GDScript
	var xf: Transform3D = LandmarksSouthQuarter.entry_transform(LandmarksSouthQuarter.get_entry(id))
	var lm: Landmark = m.get_landmark(id)
	for hole: Rect2 in script.call(&"get_ground_holes") as Array[Rect2]:
		for f: Vector2 in [Vector2(0.2, 0.2), Vector2(0.5, 0.5), Vector2(0.8, 0.8), Vector2(0.2, 0.8)]:
			var p: Vector2 = hole.position + hole.size * f
			var a: Vector3 = xf * Vector3(p.x, 0.1, p.y)
			var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(a, a + Vector3.DOWN * 0.6, Constants.PHYSICS_LAYER_WORLD)
			q.hit_from_inside = true
			var hit: Dictionary = _world.get_world_3d().direct_space_state.intersect_ray(q)
			if not hit.is_empty() and not lm.is_ancestor_of(hit["collider"] as Node):
				return false
	return true
