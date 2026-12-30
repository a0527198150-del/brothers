extends StationTestCase
## The camera room (rank 12): a day's recording made again from data, following through it, automatic plates, the watching
## officer, crews that mount and mend cameras, clips as evidence, mission cameras, and the monitor wall's keys.

const WALL_SCENE: PackedScene = preload("res://ui/monitors/monitor_wall.tscn")
const SOUTH: Array[StringName] = [&"south_station_entrance", &"south_grocery_corner", &"south_basketball_court", &"south_street_9"]
const SHOP: StringName = &"south_grocery_corner"

var wall: MonitorWall = null


func before_each() -> void:
	super()
	StationOps.reset_state()
	CameraSystem.reset_state()
	CameraSystem.processing_enabled = false
	CameraSystem.people.clear()
	CameraSystem.vehicles.clear()
	CameraSystem.point_transforms.clear()
	CameraSystem.grant_cameras(SOUTH)
	TimeWeather.day = 3
	TimeWeather.set_hour(14.0)
	SecurityCameraScreen.last_render_request_frame = -1


func after_each() -> void:
	if wall != null:
		wall.close()
		wall.free()
		wall = null
	for action: StringName in [&"wall_rewind", &"wall_forward"]:
		Input.action_release(action)
	CameraSystem.reset_state()
	CameraSystem.processing_enabled = true
	CameraSystem.viewer_position = Vector3.INF
	CameraSystem.point_transforms.clear()
	CameraSystem.vehicles.clear()
	CameraSystem.people.clear()
	RadioSystem.reset()
	super()


func _give_room() -> void:
	EconomySystem.owned_items[&"camera_room"] = 1


func _open_wall() -> void:
	wall = WALL_SCENE.instantiate() as MonitorWall
	add_child(wall)
	wall.open()
	wall.select_slot(1)
	wall.enlarge()
	await get_tree().process_frame


func test_the_same_hour_always_looks_the_same() -> void:
	var at_h: float = StationData.now_hours() - 5.3
	var first: Array[Dictionary] = CameraSystem.recorder.get_entities(SHOP, at_h)
	CameraSystem.recorder.get_entities(SHOP, at_h - 7.0)
	var again: Array[Dictionary] = CameraSystem.recorder.get_entities(SHOP, at_h)
	assert_eq(str(again), str(first), "an hour that nobody recorded is made again from its number")
	var cars: int = 0
	var men: int = 0
	var most: int = 0
	for step: int in 60:
		var seen: Array[Dictionary] = CameraSystem.recorder.get_entities(SHOP, StationData.now_hours() - 6.0 + float(step) * 0.02)
		var here: int = 0
		for entity: Dictionary in seen:
			if entity["kind"] == CameraRecorder.KIND_CAR:
				cars += 1
				here += 1
				assert_eq(str(entity["plate"]).length() >= 6, true, "every car has a plate")
			else:
				men += 1
		most = maxi(most, here)
	assert_true(cars > 10 and men > 30, "the street of a day is alive: cars %d, men %d" % [cars, men])
	assert_true(most <= Constants.CAMERA_BUBBLE_MOVING_CARS, "never more than the camera may show")


func test_night_is_quieter_than_day() -> void:
	var counts: Array[int] = [0, 0]
	for index: int in 2:
		for step: int in 80:
			counts[index] += CameraSystem.recorder.get_entities(SHOP, StationData.hours_at(3, 13.0 if index == 0 else 2.0) + float(step) * 0.02).size()
	assert_true(counts[1] * 2 < counts[0], "night %d, day %d" % [counts[1], counts[0]])


func test_real_street_is_recorded_and_played_back() -> void:
	_give_room()
	CameraSystem.set_point_transform(SHOP, CameraSystem.get_point_transform(SHOP))
	var eye: Vector3 = CameraSystem.get_point_position(SHOP)
	CameraSystem.viewer_position = eye
	TimeWeather.set_clock_paused(true)
	var start_h: float = StationData.now_hours()
	for tick: int in 60:
		TimeWeather.hour = 14.0 + float(tick) / 600.0
		CameraSystem.update_vehicle(&"car_1", "4ABC123", eye + Vector3(float(tick) * 2.0 - 40.0, 0.0, 12.0))
		CameraSystem.update_person(&"thief", 77, eye + Vector3(5.0, 0.0, 10.0 + float(tick) * 0.3))
		CameraSystem.record_sample()
	var shown: Array[Dictionary] = CameraSystem.recorder.get_entities(SHOP, start_h + 30.0 / 600.0)
	assert_eq(shown.size(), 2, "the car and the man, nobody invented")
	for entity: Dictionary in shown:
		if entity["kind"] == CameraRecorder.KIND_CAR:
			assert_near((entity["pos"] as Vector3).x, eye.x + 20.0, 2.1, "the car is where it was")
			assert_near(float(entity["speed"]), 10.0, 0.6, "2 m in a fifth of a second")
		else:
			assert_eq(entity["look"], 77, "the man keeps his look")
	assert_eq(CameraSystem.recorder.tracks.size(), 2, "one track each")
	assert_true(CameraSystem.samples.size() <= 101, "the raw samples stay short with the room too")
	CameraSystem.recorder.prune(start_h + 25.0)
	assert_eq(CameraSystem.recorder.tracks.size(), 0, "a day later it is forgotten")


func test_recording_of_a_whole_day_stays_small() -> void:
	_give_room()
	CameraSystem.set_point_transform(SHOP, CameraSystem.get_point_transform(SHOP))
	var eye: Vector3 = CameraSystem.get_point_position(SHOP)
	var things: Array[Dictionary] = []
	for index: int in 12:
		things.append({"kind": CameraRecorder.KIND_CAR, "who": StringName("c%d" % index), "look": index, "plate": "1AAA111", "pos": eye + Vector3(float(index), 0.0, 8.0)})
	CameraSystem.recorder.keep_h = CameraRecorder.HOURS_KEPT
	# An hour of the street (600 samples of 12 cars), then the size of a full day of it.
	for tick: int in 600:
		CameraSystem.recorder.record(70.0 + float(tick) / 600.0, things, [SHOP] as Array[StringName])
	var floats: int = 0
	for track: CameraRecorder.Track in CameraSystem.recorder.tracks:
		floats += track.points.size()
	assert_true(floats * 4 * 24 < 10 * 1024 * 1024, "a day of 12 cars: %d bytes" % (floats * 4 * 24))


func test_wall_runs_back_and_on_with_the_keys() -> void:
	await _open_wall()
	Input.action_press(&"wall_rewind")
	wall._process_enlarged(0.5)
	assert_false(wall.is_playing_back(), "no recording without the camera room")
	_give_room()
	for _step: int in 12:
		wall._process_enlarged(0.1)
	Input.action_release(&"wall_rewind")
	assert_true(wall.is_playing_back(), "R runs it back")
	var back_h: float = StationData.now_hours() - wall.play_h
	assert_true(back_h > 0.05, "went back %.2f hours" % back_h)
	Input.action_press(&"wall_rewind")
	for _step: int in 260:
		wall._process_enlarged(0.1)
	Input.action_release(&"wall_rewind")
	assert_near(StationData.now_hours() - wall.play_h, 24.0, 0.1, "a game day and not more")
	assert_true(wall.timeline.visible, "the time line is under the picture")
	assert_true(wall.zoom_view._state_label.text.contains(tr("CAM_AGO_HOURS").split("{")[0]), "the corner says how long ago")
	wall.seek(StationData.now_hours() - 3.0)
	var before: float = wall.play_h
	wall._process_enlarged(1.0)
	assert_near(wall.play_h - before, 1.0 / 120.0, 0.0005, "then it plays at the pace of the day")
	await _key(KEY_SPACE)
	assert_true(wall.paused, "Space stops it")
	before = wall.play_h
	wall._process_enlarged(1.0)
	assert_near(wall.play_h, before, 0.00001, "a stopped picture stands")
	await _key(KEY_LEFT)
	assert_near((before - wall.play_h) * 600.0, 1.0, 0.01, "the arrow steps one picture back")
	wall.go_live()
	assert_false(wall.is_playing_back(), "back to live")


func _key(code: Key) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	await get_tree().process_frame
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	await get_tree().process_frame


func test_a_planted_scene_is_found_cut_and_becomes_evidence() -> void:
	_give_room()
	var at_h: float = StationData.now_hours() - 11.0
	var entries: Array[Dictionary] = [{"kind": "car", "plate": "4KDR291", "lane": 0, "speed": 9.0, "stop_s": 8.0}, {"kind": "person", "look": 4431, "who": "bagman", "lane": 0, "delay_s": 3.0}]
	CameraSystem.recorder.plant_scene(&"night_van", SHOP, at_h, entries, "CAM_MARK_WANTED")
	var seen: Array[StringName] = []
	CameraSystem.recorder.scene_seen.connect(func(id: StringName, _camera: StringName) -> void: seen.append(id))
	await _open_wall()
	wall.seek(at_h - 1.0)
	assert_true(seen.is_empty(), "an hour before there is nothing to see")
	wall.seek(at_h + 0.02)
	assert_eq(seen, [&"night_van"] as Array[StringName], "the moment is found")
	assert_eq(CameraSystem.recorder.get_marks(SHOP).size(), 1, "and marked on the time line")
	var clip: Dictionary = wall.save_clip()
	assert_eq(int(clip["seconds"]), 30, "Z cuts thirty seconds around the moment")
	assert_eq(str(clip["scene"]), "night_van", "the clip knows what it shows")
	assert_near(float(clip["from_h"]) + 15.0 / 120.0, at_h + 0.02, 0.001, "around that moment, not now")
	var plates: Dictionary[String, bool] = {}
	for frame: Array in clip["frames"]:
		for row: Array in frame:
			plates[str(row[3])] = true
	assert_true(plates.has("4KDR291"), "the van is in the frames")
	assert_eq(CaseFiles.evidence.find(EvidenceStore.KIND_CLIP).size(), 1, "the clip lies in the evidence store")
	wall.close()
	var host: Control = Control.new()
	add_child(host)
	var player: ClipPlayer = ClipPlayer.open_on(host, int(clip["id"]))
	assert_not_null(player, "the clip plays again")
	await get_tree().process_frame
	player.step(3)
	assert_true(player.paused and is_equal_approx(player.position_f, 3.0) or player.position_f > 2.0, "stepping stops it")
	assert_true(ClipPlayer.is_showing())
	await _key(KEY_ESCAPE)
	assert_false(ClipPlayer.is_showing(), "Esc closes it")
	host.queue_free()


func test_a_clip_is_read_again_from_its_file() -> void:
	var clip: Dictionary = CameraSystem.save_clip(SHOP)
	var state: Dictionary = JSON.parse_string(JSON.stringify(CameraSystem.get_save_state()))
	CameraSystem.reset_state()
	CameraSystem.apply_save_state(state)
	var loaded: Dictionary = CameraSystem.get_clip(int(clip["id"]))
	assert_eq((loaded["frames"] as Array).size(), (clip["frames"] as Array).size(), "all the pictures came back")


func test_following_from_camera_to_camera() -> void:
	_give_room()
	var from: Vector3 = CameraSystem.get_point_position(SOUTH[0])
	var to: Vector3 = CameraSystem.get_point_position(SOUTH[3])
	CameraSystem.update_vehicle(&"van", "4KDR291", from + Vector3(8.0, 0.0, 8.0))
	var moved: Array[StringName] = []
	var lost: Array[StringName] = []
	var on_moved: Callable = func(id: StringName) -> void: moved.append(id)
	var on_lost: Callable = func(id: StringName, _h: float) -> void: lost.append(id)
	CameraSystem.tracker.target_moved.connect(on_moved)
	CameraSystem.tracker.target_lost.connect(on_lost)
	await _open_wall()
	wall.select_slot(0)
	CameraSystem.tracker.follow(&"van", CameraRecorder.KIND_CAR, SOUTH[0])
	CameraSystem.run_data_checks(1.0)
	assert_true(moved.is_empty(), "he is still in this picture")
	CameraSystem.update_vehicle(&"van", "4KDR291", Vector3(-4000.0, 0.0, -4000.0))
	for _second: int in 5:
		CameraSystem.run_data_checks(1.0)
	assert_eq(lost, [SOUTH[0]] as Array[StringName], "no camera on his way: lost")
	assert_true(CameraSystem.tracker.get_lost_text().contains(CameraSystem.get_screen_name(SOUTH[0])), "with the last place")
	CameraSystem.update_vehicle(&"van", "4KDR291", to + Vector3(6.0, 0.0, 6.0))
	CameraSystem.run_data_checks(1.0)
	assert_eq(moved, [SOUTH[3]] as Array[StringName], "the next camera that sees him")
	assert_eq(wall.get_selected_camera(), SOUTH[3], "and its screen lights up by itself")
	CameraSystem.tracker.target_moved.disconnect(on_moved)
	CameraSystem.tracker.target_lost.disconnect(on_lost)


func test_following_back_through_the_recording() -> void:
	_give_room()
	var at_h: float = StationData.now_hours() - 4.0
	CameraSystem.recorder.plant_scene(&"first", SOUTH[3], at_h - 1.0, [{"kind": "person", "who": "runner", "look": 5, "lane": 0}] as Array[Dictionary])
	CameraSystem.recorder.plant_scene(&"second", SHOP, at_h, [{"kind": "person", "who": "runner", "look": 5, "lane": 0}] as Array[Dictionary])
	await _open_wall()
	wall.seek(at_h + 0.05)
	wall.replay.show_moment(wall.play_h)
	wall.replay_target = &"runner"
	wall.replay_backwards = true
	wall._follow_replay_target()
	assert_eq(wall.get_selected_camera(), SHOP, "he is in the picture")
	wall.seek(at_h - 0.02)
	wall.replay.show_moment(wall.play_h)
	wall._follow_replay_target()
	assert_eq(wall.get_selected_camera(), SOUTH[3], "where did he come from: the camera on street nine")
	assert_true(wall.play_h < at_h, "at the end of his way there")


func test_plates_are_read_by_themselves_only_with_the_room() -> void:
	var at: Vector3 = CameraSystem.get_point_position(SHOP) + Vector3(5.0, 0.0, 5.0)
	CaseFiles.plates.report_stolen("7ZED001")
	var alerts: Array[String] = []
	var on_spotted: Callable = func(_id: StringName, plate: String) -> void: alerts.append(plate)
	CameraSystem.plate_spotted.connect(on_spotted)
	CameraSystem.update_vehicle(&"a", "7ZED001", at)
	CameraSystem.update_vehicle(&"b", "1CLN234", at)
	CameraSystem.run_data_checks(1.0)
	assert_true(alerts.is_empty(), "nobody reads plates before the room")
	_give_room()
	for step: int in 8:
		CameraSystem.tick(0.2)
		CameraSystem.update_vehicle(&"a", "7ZED001", at + Vector3(0.0, 0.0, -float(step)))
	CameraSystem.run_data_checks(1.0)
	assert_eq(alerts, ["7ZED001"] as Array[String], "the stolen car, once, and not the clean one")
	assert_true(CameraSystem.wanted_plates.has("7ZED001"), "and it is wanted from now on")
	assert_eq(CameraSites.get_direction_key(CameraSystem._get_way_of(&"a")), "WITNESS_DIRECTION_1", "it drives north")
	CameraSystem.plate_spotted.disconnect(on_spotted)


func test_the_watching_officer_asks_before_he_sends() -> void:
	_give_room()
	var watcher: CameraWatcher = CameraSystem.watcher
	watcher.set_seed(3)
	watcher.officer_id = 4
	watcher.officer_name = "x"
	watcher.skill = 10
	assert_true(watcher.get_chance(true) > watcher.get_chance(false), "more to see at night")
	var results: Dictionary[StringName, int] = {}
	var on_closed: Callable = func(_id: StringName, result: StringName) -> void: results[result] = results.get(result, 0) + 1
	watcher.case_closed.connect(on_closed)
	var crime: float = CrimeSystem.get_crime(0)
	for round_: int in 24:
		watcher.notice(SHOP, round_ % 6 + 1)
		assert_true(RadioSystem.has_active_request(), "he waits for Y or N")
		RadioSystem.answer_request(round_ < 12)
		watcher.tick(StationData.now_hours() + 1.0)
		assert_true(watcher.case.is_empty(), "the case is over")
		RadioSystem.reset()
	watcher.case_closed.disconnect(on_closed)
	assert_true(results.get(&"prevented", 0) >= 5, "most of the trips help: %s" % str(results))
	assert_true(results.get(&"happened", 0) >= 2, "a no may become a call")
	assert_near(CrimeSystem.get_crime(0), crime + CameraWatcher.CRIME_DROP * float(results[&"prevented"]), 0.01, "every prevented crime counts a little")
	watcher.release()
	watcher.on_hour()
	assert_true(watcher.case.is_empty(), "an empty chair sees nothing")


func test_a_crew_mounts_and_mends() -> void:
	give_money(5000)
	EconomySystem.owned_items[&"monitor_corner"] = 1
	var free: StringName = &"south_rail_bridge"
	var before: int = EconomySystem.station_funds
	assert_true(CameraCrew.send(free), "sent")
	assert_false(CameraCrew.send(free), "not twice")
	assert_eq(EconomySystem.station_funds, before, "nothing is paid yet")
	StationOps.camera_crew.tick(StationData.now_hours() + 0.1)
	assert_eq(CameraSystem.get_state(free), CameraSystem.STATE_NOT_INSTALLED, "they are on the way")
	StationOps.camera_crew.tick(StationData.now_hours() + 2.0)
	assert_eq(CameraSystem.get_state(free), CameraSystem.STATE_INSTALLED, "it works")
	assert_eq(EconomySystem.station_funds, before - 1000, "$1,000 at the end")
	CameraSystem.break_camera(free)
	assert_true(CameraCrew.send(free))
	StationOps.camera_crew.tick(StationData.now_hours() + 2.0)
	assert_true(CameraSystem.is_working(free), "mended")
	assert_eq(EconomySystem.station_funds, before - 1200, "$200 for a repair")


func test_missions_get_working_cameras_for_free() -> void:
	CameraSystem.break_camera(SHOP)
	var before: int = EconomySystem.station_funds
	for mission: StringName in [&"m_2_2", &"m_4_6", &"m_4_7", &"m_5_4"]:
		var cameras: Array[StringName] = CameraSystem.grant_mission_cameras(mission)
		assert_false(cameras.is_empty(), "%s needs cameras" % mission)
		for id: StringName in cameras:
			assert_true(CameraSystem.is_working(id), "%s works" % id)
	CameraSystem.break_camera(&"ind_mack_diner")
	CameraSystem.grant_mission_cameras(&"m_2_2")
	assert_true(CameraSystem.is_working(&"ind_mack_diner"), "a broken one is mended for the mission")
	assert_eq(EconomySystem.station_funds, before, "and nobody pays")


func test_cameras_break_in_every_district() -> void:
	for point: CameraPoint in CameraSystem.points:
		CameraSystem.install_camera(point.id, true)
	for district: int in Constants.DISTRICT_COUNT:
		CrimeSystem.crime[district] = 80.0
		var broken: StringName = CameraSystem.roll_breakage(district, CameraSystem.get_game_days() + 3.0, 0.0, 0.5)
		assert_true(broken != &"", "district %d" % district)
		assert_eq(CameraSystem.get_point(broken).district, district)
	await _open_wall()
	assert_eq(wall.pages.size(), Constants.DISTRICT_COUNT, "a page for every district")
	for page: int in wall.pages.size():
		wall.return_to_grid()
		wall.go_to_page(page)
		assert_eq(wall.slot_ids.size(), Constants.CAMERA_WALL_SCREENS, "6 places and 3 pinned")
		assert_true(wall.get_selected_camera() != &"", "a working one is chosen")
