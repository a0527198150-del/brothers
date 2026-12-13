extends TestCase
## CameraSystem: points, install / repair money and timing, breakage rule, one render per frame,
## crime-in-view calls, mission grants, plate reading from data, save round trip.

const CAMERA_SCRIPT: GDScript = preload("res://autoload/camera_system.gd")
const ECONOMY_SCRIPT: GDScript = preload("res://autoload/economy_system.gd")
const CRIME_SCRIPT: GDScript = preload("res://autoload/crime_system.gd")
const FREE_SOUTH: Array[StringName] = [&"south_station_entrance", &"south_grocery_corner", &"south_basketball_court", &"south_street_9"]
const BUY_SOUTH: StringName = &"south_rail_bridge"


## Clock stand-in with the TimeWeather fields CameraSystem reads.
class FakeTime:
	extends Node
	var day: int = 1
	var hour: float = 12.0
	var is_night: bool = false
	var rain_enabled: bool = false

	func get_minute_of_day() -> int:
		return int(hour * 60.0)


var cams: Node = null
var econ: Node = null
var crime: Node = null
var clock: FakeTime = null
var _missions_before: Array[StringName] = []


func before_each() -> void:
	_missions_before = MissionManager.completed_missions.duplicate()
	MissionManager.completed_missions.append(&"m_0_4")
	econ = ECONOMY_SCRIPT.new()
	add_child(econ)
	crime = CRIME_SCRIPT.new()
	add_child(crime)
	clock = FakeTime.new()
	add_child(clock)
	cams = CAMERA_SCRIPT.new()
	cams.economy = econ
	cams.crime_system = crime
	cams.time_weather = clock
	cams.processing_enabled = false
	add_child(cams)
	cams.call(&"reset_state")


func after_each() -> void:
	cams.free()
	econ.free()
	crime.free()
	clock.free()
	MissionManager.completed_missions = _missions_before
	RadioSystem.reset()
	SecurityCameraScreen.last_render_request_frame = -1


func _give_monitor_corner() -> void:
	assert_true(bool(econ.call(&"purchase", &"monitor_corner")), "monitor corner is handed out after 0.4")


func test_catalog_has_42_points_six_per_district() -> void:
	var points: Array = cams.get(&"points") as Array
	assert_eq(points.size(), 42, "42 camera points in the city")
	for district: int in Constants.DISTRICT_COUNT:
		var ids: Array[StringName] = cams.call(&"get_district_point_ids", district)
		assert_eq(ids.size(), 6, "6 points in district %d" % district)
	for camera_id: StringName in FREE_SOUTH:
		var point: CameraPoint = cams.call(&"get_point", camera_id) as CameraPoint
		assert_not_null(point, "mission 0.4 camera %s exists" % camera_id)
		assert_eq(point.free_from_mission, &"m_0_4")
		assert_true(point.full_data, "South Quarter points have full data")


func test_screen_name_has_district_number_and_place() -> void:
	var name_text: String = cams.call(&"get_screen_name", &"market_copper_street")
	assert_true(name_text.contains("3"), "market camera 3: " + name_text)
	if tr("CAM_SCREEN_NAME_FORMAT") == "CAM_SCREEN_NAME_FORMAT":
		return  # localization/parts/cameras.csv not merged into strings.csv yet
	assert_true(name_text.contains(" – "), "name uses the en dash format")
	assert_true(TestCase.has_hebrew_letter(name_text), "name is Hebrew: " + name_text)


func test_install_takes_money_only_when_the_hold_ends() -> void:
	_give_monitor_corner()
	var paid_values: Array[int] = []
	cams.connect(&"camera_installed", func(_id: StringName, paid: int) -> void: paid_values.append(paid))
	assert_true(bool(cams.call(&"begin_hold", BUY_SOUTH, &"install")), "hold starts")
	cams.call(&"tick", Constants.HOLD_CAMERA_INSTALL_S - 0.2)
	assert_eq(econ.get(&"station_funds"), 5000, "no money taken during the hold")
	assert_eq(cams.call(&"get_state", BUY_SOUTH), &"not_installed")
	cams.call(&"tick", 0.3)
	assert_eq(cams.call(&"get_state", BUY_SOUTH), &"installed", "installed after 10 s")
	assert_eq(econ.get(&"station_funds"), 4000, "$1,000 taken at the end")
	assert_eq(paid_values, [1000] as Array[int])


func test_cancelled_hold_pays_nothing() -> void:
	_give_monitor_corner()
	assert_true(bool(cams.call(&"begin_hold", BUY_SOUTH, &"install")))
	cams.call(&"tick", 5.0)
	cams.call(&"cancel_hold")
	cams.call(&"tick", 10.0)
	assert_eq(econ.get(&"station_funds"), 5000)
	assert_eq(cams.call(&"get_state", BUY_SOUTH), &"not_installed")


func test_install_needs_the_monitor_corner_and_money() -> void:
	assert_eq(cams.call(&"get_install_block_reason", BUY_SOUTH), &"item_required", "monitor corner first")
	assert_false(bool(cams.call(&"begin_hold", BUY_SOUTH, &"install")))
	_give_monitor_corner()
	econ.call(&"pay_expense", &"station", 4500, &"test")
	assert_eq(cams.call(&"get_install_block_reason", BUY_SOUTH), &"not_enough_money")


func test_closed_district_cannot_be_bought() -> void:
	_give_monitor_corner()
	assert_eq(cams.call(&"get_install_block_reason", &"harbor_pier_4"), &"district_closed", "harbor opens in chapter 3")


func test_repair_takes_20_seconds_and_200_dollars() -> void:
	_give_monitor_corner()
	assert_true(bool(cams.call(&"install_camera", FREE_SOUTH[0], true)), "free install")
	assert_eq(econ.get(&"station_funds"), 5000, "granted camera is free")
	assert_true(bool(cams.call(&"break_camera", FREE_SOUTH[0])))
	assert_false(bool(cams.call(&"is_working", FREE_SOUTH[0])))
	assert_true(bool(cams.call(&"begin_hold", FREE_SOUTH[0], &"repair")))
	cams.call(&"tick", Constants.HOLD_CAMERA_REPAIR_S - 0.2)
	assert_eq(cams.call(&"get_state", FREE_SOUTH[0]), &"broken", "still broken before 20 s")
	assert_eq(econ.get(&"station_funds"), 5000)
	cams.call(&"tick", 0.3)
	assert_eq(cams.call(&"get_state", FREE_SOUTH[0]), &"installed", "repaired after 20 s")
	assert_eq(econ.get(&"station_funds"), 4800, "$200 taken at the end")


func test_breakage_only_above_crime_50_and_not_in_the_first_day() -> void:
	cams.call(&"install_camera", FREE_SOUTH[0], true)
	crime.call(&"set_crime", 0, 50.0)
	assert_eq(cams.call(&"get_break_chance_per_hour", 0), 0.0, "crime 50: no breakage")
	assert_eq(cams.call(&"roll_breakage", 0, 9.0, 0.0, 0.0), &"", "nothing breaks at crime 50")
	crime.call(&"set_crime", 0, 80.0)
	assert_near(float(cams.call(&"get_break_chance_per_hour", 0)), 1.0 / 48.0, 0.0001, "one per two days")
	assert_eq(cams.call(&"roll_breakage", 0, 2.0, 0.0, 0.0), &"", "installed at day 1.5: safe at day 2.0")
	assert_eq(cams.call(&"roll_breakage", 0, 2.6, 0.5, 0.0), &"", "roll above the chance: no break")
	assert_eq(cams.call(&"roll_breakage", 0, 2.6, 0.0, 0.0), FREE_SOUTH[0], "breaks after one day")
	assert_eq(cams.call(&"get_state", FREE_SOUTH[0]), &"broken")


func test_breakage_averages_one_per_two_days() -> void:
	for camera_id: StringName in FREE_SOUTH:
		cams.call(&"install_camera", camera_id, true)
	crime.call(&"set_crime", 0, 85.0)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20261213
	var breaks: int = 0
	var days: int = 400
	for hour_index: int in days * 24:
		var now_days: float = 2.0 + float(hour_index) / 24.0
		var broken_id: StringName = cams.call(&"roll_breakage", 0, now_days, rng.randf(), rng.randf())
		if broken_id != &"":
			breaks += 1
			cams.call(&"repair_camera", broken_id, true)
	assert_true(breaks > 160 and breaks < 240, "about 200 breaks in 400 days, got %d" % breaks)


func test_one_camera_render_per_frame() -> void:
	assert_true(bool(cams.call(&"claim_render_frame", 1000)), "first render of the frame")
	assert_false(bool(cams.call(&"claim_render_frame", 1000)), "second render in the same frame refused")
	assert_true(bool(cams.call(&"claim_render_frame", 1001)), "next frame is free again")
	SecurityCameraScreen.last_render_request_frame = 1002
	assert_false(bool(cams.call(&"claim_render_frame", 1002)), "shared with the stage-0 camera screen")


func test_crime_near_a_working_camera_makes_one_call() -> void:
	cams.call(&"install_camera", FREE_SOUTH[0], true)
	cams.call(&"set_point_transform", FREE_SOUTH[0], Transform3D(Basis.IDENTITY, Vector3(0.0, 7.0, 0.0)))
	var alerts: Array[StringName] = []
	cams.connect(&"camera_alert", func(camera_id: StringName, _event_id: StringName) -> void: alerts.append(camera_id))
	cams.call(&"report_crime", &"far_crime", Vector3(100.0, 0.0, 0.0), 0, "CAM_WHAT_FIGHT")
	cams.call(&"report_crime", &"near_crime", Vector3(20.0, 0.0, 20.0), 0, "CAM_WHAT_CAR_BREAK_IN")
	cams.call(&"run_data_checks", 1.0)
	cams.call(&"run_data_checks", 1.0)
	var calls: Array = cams.get(&"calls") as Array
	assert_eq(calls.size(), 1, "only the near crime, once")
	assert_eq(alerts, [FREE_SOUTH[0]] as Array[StringName])
	var dispatch_call: Dictionary = calls[0] as Dictionary
	assert_true(str(dispatch_call["thumbnail_id"]).begins_with("thumb_south_station_entrance"), "thumbnail id")
	assert_true(int(dispatch_call["request_id"]) > 0, "dispatch request opened (Y / N)")
	cams.call(&"break_camera", FREE_SOUTH[0])
	cams.call(&"report_crime", &"near_crime_2", Vector3(5.0, 0.0, 5.0), 0, "CAM_WHAT_FIGHT")
	cams.call(&"run_data_checks", 1.0)
	assert_eq((cams.get(&"calls") as Array).size(), 1, "a broken camera sees nothing")


func test_mission_0_4_grants_the_four_south_cameras_for_free() -> void:
	var granted: Array[StringName] = cams.call(&"get_mission_cameras", &"m_0_4")
	for camera_id: StringName in FREE_SOUTH:
		assert_true(granted.has(camera_id), "0.4 grants " + camera_id)
	cams.call(&"_on_mission_started", &"m_0_4")
	assert_eq((cams.get(&"installed") as Array).size(), 0, "0.4 gives its cameras only at the end")
	assert_false(bool(econ.call(&"owns", &"monitor_corner")), "no monitor corner before the end of 0.4")
	cams.call(&"_on_mission_completed", &"m_0_4")
	assert_eq((cams.get(&"installed") as Array).size(), 4)
	assert_eq(econ.get(&"station_funds"), 5000, "no money for granted cameras")
	assert_true(bool(econ.call(&"owns", &"monitor_corner")), "the end of 0.4 hands out the monitor corner")
	assert_false(bool(cams.call(&"claim_monitor_corner")), "the monitor corner is handed out once")
	assert_eq(cams.call(&"get_install_block_reason", &"south_rail_bridge"), &"", "after 0.4 a camera can be bought")
	cams.call(&"_on_mission_started", &"m_2_2")
	assert_eq(cams.call(&"get_state", &"ind_mack_diner"), &"installed", "2.2 grants the diner camera at its start")


func test_plate_read_from_sample_data() -> void:
	var eye: Transform3D = Transform3D(Basis.from_euler(Vector3(deg_to_rad(-15.0), 0.0, 0.0)), Vector3(0.0, 6.0, 0.0))
	var screen: Vector2 = Vector2(Constants.CAMERA_LIVE_SIZE)
	cams.call(&"update_vehicle", &"car_near", "12-345-67", Vector3(0.0, 0.6, -14.0))
	cams.call(&"update_vehicle", &"car_far", "98-765-43", Vector3(8.0, 0.6, -40.0))
	cams.call(&"tick", 0.2)
	cams.call(&"tick", 0.2)
	var near_point: Vector2 = CAMERA_SCRIPT.project_point(eye, 62.0, screen, Vector3(0.0, 0.6, -14.0))
	assert_true(near_point.x > 0.0, "near car is in front of the camera")
	var near_rect: Rect2 = Rect2(near_point - Vector2(10.0, 6.0), Vector2(20.0, 12.0))
	var near: Dictionary = cams.call(&"read_plate_in_rect", &"south_station_entrance", eye, 62.0, 1.0, screen, near_rect)
	assert_eq(str(near.get("plate", "")), "12-345-67", "the car inside the rectangle")
	assert_true(bool(near.get("sharp", false)), "near and stopped: sharp")
	assert_true((cams.get(&"wanted_plates") as Array).has("12-345-67"), "sharp plate goes on the wanted list")
	var far_point: Vector2 = CAMERA_SCRIPT.project_point(eye, 62.0, screen, Vector3(8.0, 0.6, -40.0))
	var far_rect: Rect2 = Rect2(far_point - Vector2(6.0, 4.0), Vector2(12.0, 8.0))
	var far: Dictionary = cams.call(&"read_plate_in_rect", &"south_station_entrance", eye, 62.0, 1.0, screen, far_rect)
	assert_eq(str(far.get("plate", "")), "98-765-43")
	assert_false(bool(far.get("sharp", true)), "41 m at zoom x1 is blurry")
	var zoomed: Dictionary = cams.call(&"read_plate_in_rect", &"south_station_entrance", eye, 62.0 / 3.0, 3.0, screen, Rect2(Vector2(150.0, 80.0), Vector2(20.0, 20.0)))
	assert_true(zoomed.is_empty() or str(zoomed.get("plate", "")) != "", "zoomed read returns a car or nothing")
	assert_true(bool(cams.call(&"is_plate_sharp", 41.0, 0.0, 3.0)), "zoom x3 makes 41 m sharp")
	clock.is_night = true
	assert_false(bool(cams.call(&"is_plate_sharp", 15.0, 0.0, 1.0)), "night makes 15 m blurry at x1")
	cams.call(&"update_vehicle", &"car_near", "12-345-67", Vector3(0.0, 0.6, -9.0))
	cams.call(&"tick", 0.2)
	clock.is_night = false
	var moving_point: Vector2 = CAMERA_SCRIPT.project_point(eye, 62.0, screen, Vector3(0.0, 0.6, -9.0))
	var moving: Dictionary = cams.call(&"read_plate_in_rect", &"south_station_entrance", eye, 62.0, 1.0, screen, Rect2(moving_point - Vector2(8.0, 5.0), Vector2(16.0, 10.0)))
	assert_false(bool(moving.get("sharp", true)), "a car that moved 5 m in 0.2 s is blurry")
	var empty: Dictionary = cams.call(&"read_plate_in_rect", &"south_station_entrance", eye, 62.0, 1.0, screen, Rect2(Vector2(2.0, 2.0), Vector2(6.0, 6.0)))
	assert_true(empty.is_empty(), "no car in an empty corner")


func test_clip_keeps_the_last_20_seconds_as_data() -> void:
	cams.call(&"install_camera", FREE_SOUTH[1], true)
	cams.call(&"set_point_transform", FREE_SOUTH[1], Transform3D(Basis.IDENTITY, Vector3(0.0, 6.0, 0.0)))
	cams.call(&"update_vehicle", &"car_a", "11-111-11", Vector3(5.0, 0.6, -10.0))
	for i: int in 150:
		cams.call(&"tick", 0.2)
	var clip: Dictionary = cams.call(&"save_clip", FREE_SOUTH[1])
	assert_false(clip.is_empty())
	assert_true(int(clip["sample_count"]) >= 99 and int(clip["sample_count"]) <= 101, "20 s at 5 samples a second, got %d" % int(clip["sample_count"]))
	assert_true(FileAccess.file_exists(str(clip["file"])), "clip file written next to the saves")
	DirAccess.remove_absolute(str(clip["file"]))


func test_save_round_trip() -> void:
	for camera_id: StringName in FREE_SOUTH:
		cams.call(&"install_camera", camera_id, true)
	cams.call(&"break_camera", FREE_SOUTH[2])
	assert_true(bool(cams.call(&"pin_camera", FREE_SOUTH[1])))
	cams.call(&"add_wanted_plate", "55-123-88")
	cams.call(&"set_live_camera", FREE_SOUTH[3])
	var state: Dictionary = cams.call(&"get_save_state")
	var parsed: Variant = JSON.parse_string(JSON.stringify(state))
	assert_true(parsed is Dictionary, "JSON-safe section")
	var other: Node = CAMERA_SCRIPT.new()
	other.set(&"economy", econ)
	other.set(&"crime_system", crime)
	other.set(&"time_weather", clock)
	other.set(&"processing_enabled", false)
	add_child(other)
	other.call(&"apply_save_state", parsed as Dictionary)
	assert_eq((other.get(&"installed") as Array).size(), 4)
	assert_eq(other.call(&"get_state", FREE_SOUTH[2]), &"broken")
	assert_eq(other.call(&"get_state", FREE_SOUTH[0]), &"installed")
	assert_eq(other.get(&"pinned"), [FREE_SOUTH[1]] as Array[StringName])
	assert_true((other.get(&"wanted_plates") as Array).has("55-123-88"))
	assert_eq(other.get(&"live_camera"), FREE_SOUTH[3])
	assert_near(float((other.get(&"serviced_at") as Dictionary)[String(FREE_SOUTH[0])]), 1.5, 0.001, "install time kept")
	other.free()
