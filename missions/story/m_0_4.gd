extends MissionScript
## 0.4 "התחנה חוזרת לחיים": cables in the power panel, the lights go on floor by floor and the street stops to look; the
## armory, Shalom on the air, the wall of monitors, and Buddy starts the old patrol car. The town is open.

const PANEL_M: float = 11.3
const PANEL_ROOM: StringName = &"loc_station_room_power_panel"
const FLOOR_S: float = 1.0
const WINDOW_Z: float = 1780.07
const WARM: Color = Color(1.0, 0.86, 0.6)
const COURT_HOUR: float = 19.3


func define(b: MissionBuilder) -> MissionData:
	b.in_district(SOUTH).reward(500, 500).any_time().starts_at(18.3).peaceful().par(420.0)
	b.gives([&"unlock_chapter_1", &"unlock_open_world", &"unlock_dispatch_calls", &"unlock_monitor_corner"])
	b.cameras([&"south_station_entrance", &"south_grocery_corner", &"south_basketball_court", &"south_street_9"])
	b.goal(&"power").goal(&"armory").goal(&"dispatch").goal(&"locker").goal(&"monitors").goal(&"cruiser")
	b.bonus(&"fast")

	b.step(&"basement").go_to(&"panel_front", 2.6).goal(&"power")
	b.step(&"panel").minigame_at(&"power_panel", &"cable", {"cables": 5}).goal(&"power")
	b.step(&"lights").scene()
	b.step(&"armory").buy(&"armory").goal(&"armory")
	b.step(&"dispatch").radio(&"m04_dispatch").goal(&"dispatch")
	b.step(&"locker").use(&"gear_locker").goal(&"locker").closing(&"m04_locker")
	b.step(&"monitors").use(&"monitor_chair").goal(&"monitors").closing(&"m04_monitors").on_radio()
	b.step(&"watch").wait_for(&"monitor_closed").goal(&"monitors")
	b.step(&"cruiser").wait_for(&"vehicle_entered", &"police_car").goal(&"cruiser").closing(&"m04_cruiser").marker(&"police_car")
	b.step(&"call").wait_for(&"call_accepted").goal(&"cruiser").opening(&"m04_first_call").on_radio().fast(60.0, &"fast")
	b.step(&"ending").scene()
	return b.done()


func places() -> Dictionary:
	return {
		# The fuse box: the real room in the basement, else a panel on the wall of the old corridor.
		&"panel": at(PANEL_ROOM, Vector3(-0.8, 0.0, 0.0), -90.0).or_at(at(&"loc_station_basement", Vector3(PANEL_M, 0.0, -0.1), 90.0)),
		&"panel_front": at(PANEL_ROOM, Vector3.ZERO, 90.0).or_at(at(&"loc_station_basement", Vector3(PANEL_M - 1.3, 0.0, 0.0), -90.0)),
		&"buddy_panel": at(PANEL_ROOM, Vector3(0.9, 0.0, 0.7), 100.0).or_at(at(&"loc_station_basement", Vector3(PANEL_M - 1.9, 0.0, -0.55), -110.0)),
		&"locker": at(&"loc_station_room_locker_room", Vector3(1.6, 0.0, 0.6), 180.0),
		&"buddy_car": at(&"loc_station_garage", Vector3(-0.2, 0.0, -6.0), 180.0),
		# The front of the station and who looks at it.
		&"front": pos(Vector3(1599.0, 0.0, WINDOW_Z), 180.0),
		&"front_view": pos(Vector3(1587.0, 0.0, 1800.6)),
		&"shaul_street": pos(Vector3(1576.0, 0.0, 1799.4), -55.0),
		&"boy_1": pos(Vector3(1427.0, 0.0, 1893.0), -110.0),
		&"boy_2": pos(Vector3(1423.8, 0.0, 1894.6), -120.0),
		&"ball": pos(Vector3(1425.6, 0.0, 1892.6)),
		&"above": pos(Vector3(1573.0, 0.0, 1792.0)),
	}


func cast() -> Array[CastEntry]:
	var list: Array[CastEntry] = [
		person(&"buddy", &"buddy_panel"),
		use_point(&"power_panel", &"panel", "MISSION_0_4_PROMPT_PANEL").with({"model": &"none" if has_place(PANEL_ROOM) else &"power_panel"}),
		use_point(&"gear_locker", &"locker", "MISSION_0_4_PROMPT_LOCKER", 1.5).with({"model": &"cabinet"}),
		person(&"shaul", &"shaul_street").during([&"lights"]).looks_at(&"front"),
		kid(&"boy_1", &"boy_1", &"yoni").during([&"lights"]),
		kid(&"boy_2", &"boy_2", &"shmulik").during([&"lights"]),
		item(&"ball", &"ball", &"basketball").during([&"lights"]),
	]
	if _has_floors():
		return list
	# One lamp entry per floor: its windows and a light that falls on the wall.
	for floor_index: int in 3:
		var windows: Array[Vector3] = []
		for k: int in 7:
			if k == 3:
				continue
			var x: float = (float(k) - 3.0) * 3.714
			windows.append(Vector3(x, 2.2 if floor_index == 0 else 4.6 + (float(floor_index) - 1.0) * 3.6 + 1.8, 0.0))
		list.append(lamp(StringName("floor_%d" % floor_index), &"front", 13.0, false).from(&"lights").colored(WARM)
				.with({"windows": windows, "light_at": Vector3(0.0, 2.4 + 3.6 * float(floor_index), -3.0), "energy": 1.3}))
	return list


func shots(scene_id: StringName) -> Array[SceneShot]:
	if scene_id == &"ending":
		return [
			shot(&"above", &"front", 7.0).from(Vector3(0.0, 6.0, 0.0)).at(Vector3(0.0, 6.0, 0.0)).moves_to(Vector3(-7.0, 13.0, 2.0)).lens(52.0)
					.says(&"m04_ending", &"radio"),
			shot(&"above", &"front", 4.6).from(Vector3(-7.0, 13.0, 2.0)).at(Vector3(0.0, 6.0, 0.0)).moves_to(Vector3(-11.0, 17.0, 3.0)).lens(52.0)
					.title("STAGE_CHAPTER_1", "STAGE_CHAPTER_1_SUB"),
		]
	return [
		shot(&"front_view", &"front", 4.6).from(Vector3(0.0, 2.2, 0.0)).at(Vector3(0.0, 5.2, 0.0)).moves_to(Vector3(3.0, 2.4, -1.2)).lens(58.0)
				.says(&"m04_lights").does(_lights_on),
		shot(&"shaul_street", &"shaul", 2.6).from(Vector3(1.6, 1.6, -1.9)).at(Vector3(0.0, 1.5, 0.0)).lens(38.0),
		shot(&"ball", &"boy_1", 3.2).from(Vector3(2.8, 1.35, -2.2)).at(Vector3(-1.0, 1.0, 0.6)).lens(46.0),
	]


func _lights_on() -> void:
	if _has_floors():
		for storey: int in range(-1, 3):
			stage.after(0.8 + FLOOR_S * float(storey + 1), world.station.call.bind(&"set_floor_power", storey, true))
		stage.after(1.0 + FLOOR_S * 4.0, world.station.set_run_down.bind(false))
		return
	world.station.set_run_down(false)
	for floor_index: int in 3:
		stage.after(0.8 + FLOOR_S * float(floor_index), stage.set_light.bind(StringName("floor_%d" % floor_index), true))


## The station with real upper floors lights them itself.
func _has_floors() -> bool:
	return world != null and world.station.has_method(&"set_floor_power")


func on_start() -> void:
	if stage.is_restored() and MissionManager.step_index > data_index(&"lights"):
		world.station.set_run_down(false)


func on_step(step_id: StringName) -> void:
	match step_id:
		&"lights":
			# Dusk: the lights are to be seen, and the boys are still at the court.
			TimeWeather.set_hour(maxf(TimeWeather.hour, COURT_HOUR))
		&"monitors":
			# The corner works from now on: four cameras, free.
			EconomySystem.give_item(&"monitor_corner")
			CameraSystem.grant_cameras(stage.data.cameras_granted)
			world.monitor_seat.refresh_unlocked()
		&"cruiser":
			stage.put(&"buddy", &"buddy_car")
		&"ending":
			TimeWeather.set_hour(maxf(TimeWeather.hour, 20.7))
	if stage.data.find_step(step_id) > stage.data.find_step(&"lights"):
		world.station.set_run_down(false)
		for floor_index: int in 3:
			stage.set_light(StringName("floor_%d" % floor_index), true)


func data_index(step_id: StringName) -> int:
	return stage.data.find_step(step_id)


func autoplay(bot: MissionBot, step_id: StringName) -> bool:
	match step_id:
		&"watch":
			await bot.wait(0.5)
			world.monitor_seat.close()
			return true
		&"cruiser":
			await bot.enter_car()
			return true
		&"call":
			await bot.wait(1.5)
			if RadioSystem.has_active_request():
				RadioSystem.answer_request(true)
			return true
	return false
