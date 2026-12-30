extends MissionScript
## 1.1 "המוסך הנטוש" (opens chapter 1): an empty board with one dark figure; then Street 11: boys with spray cans who run
## home, an engine that is still warm, fresh tyre tracks, three men who take a stolen car apart. One gets away in it with
## a loose wheel. Rafi finds the black notebook.

const SCRATCH_AFTER_S: float = 50.0
const CAR_RANGE_M: float = 620.0
## The roller gate needs so long until a car fits under it.
const GATE_S: float = 1.6
const GARAGE: StringName = &"loc_garage_st11_getaway_car"
const NO_GARAGE: String = "not:loc_garage_st11_getaway_car"
const WAY_FROM_LANE: Array[StringName] = [&"way_1", &"way_2", &"way_3", &"way_4", &"way_5", &"way_6", &"way_7", &"way_8"]
const WAY_FROM_GATE: Array[StringName] = [&"out_1", &"out_2", &"out_3", &"out_4", &"out_5", &"out_6", &"out_7", &"out_8", &"out_2"]
const RUST: Color = Color(0.45, 0.26, 0.16)
const STOLEN_BLUE: Color = Color(0.16, 0.24, 0.42)


func define(b: MissionBuilder) -> MissionData:
	b.in_district(SOUTH).reward(800, 700).arrest().hours(7.0, 19.0).no_intro().weather(&"cloudy").par(520.0)
	b.evidence(&"black_notebook", &"snake", 12).landmarks([&"garage_st11"])
	b.goal(&"arrive").goal(&"scene").goal(&"arrest").goal(&"chase").goal(&"notebook")
	b.bonus(&"chassis").done_when(&"photographed", "chassis").kept_unless(&"chassis_scratched")

	b.step(&"opening").scene()
	b.step(&"arrive").drive_to(&"front", 13.0).goal(&"arrive").opening(&"m11_intro").on_radio()
	b.step(&"engine").use(&"wreck_hood").goal(&"scene").opening(&"m11_kids").closing(&"m11_engine")
	b.step(&"tracks").spot(&"tracks").goal(&"scene").closing(&"m11_tracks")
	b.step(&"inside").go_to(&"lane_in", 3.0).goal(&"scene").closing(&"m11_inside")
	b.step(&"arrest").arrest(&"garage_suspect_", 2).goal(&"arrest").escape_ok()
	b.step(&"chase").chase_car(&"garage_driver").goal(&"chase").opening(&"m11_chase").on_radio().context(&"chase")
	b.step(&"notebook").collect(&"black_notebook").goal(&"notebook").closing(&"m11_notebook")
	return b.done()


func places() -> Dictionary:
	return {
		# The board in the staff room.
		&"player_room": at(&"loc_station_room_staff_room", Vector3(-1.4, 0.0, -0.9), -20.0),
		&"board": at(&"loc_station_room_staff_room", Vector3(-0.4, 0.0, -4.3), 180.0),
		&"rafi_board": at(&"loc_station_room_staff_room", Vector3(-1.9, 0.0, -3.6), -40.0),
		&"meir_board": at(&"loc_station_room_staff_room", Vector3(1.5, 0.0, -3.4), 30.0),
		# The garage on Street 11, its yard and the lane behind it.
		&"front": near(&"loc_garage_st11_door", Vector3(-5.0, 0.0, -7.2), 180.0).or_at(pos(Vector3(1330.0, 0.0, 2371.0), 180.0)),
		&"boys": spot("garage_st11", "kids_wall").or_at(pos(Vector3(1318.0, 0.0, 2377.2), 180.0)),
		&"home_1": pos(Vector3(1395.0, 0.0, 2374.6)),
		&"home_2": pos(Vector3(1440.0, 0.0, 2361.0)),
		&"wreck": pos(Vector3(1343.0, 0.0, 2383.0), 200.0),
		&"wreck_front": pos(Vector3(1343.9, 0.0, 2385.6), 0.0),
		# The marks lead round the house to the side door of the garage (without that building: to the lane behind).
		&"tracks": spot("garage_st11", "alley").or_at(pos(Vector3(1343.4, 0.0, 2394.5), 0.0)),
		&"lane_in": spot("garage_st11", "store", Vector3(-1.0, 0.0, 0.5)).or_at(pos(Vector3(1343.0, 0.0, 2403.0), 90.0)),
		&"stolen": pos(Vector3(1331.0, 0.0, 2404.5), 80.0),
		&"stolen_hood": spot("garage_st11", "worker_1").or_at(pos(Vector3(1328.0, 0.0, 2403.2), -110.0)),
		&"stolen_door": spot("garage_st11", "worker_2").or_at(pos(Vector3(1332.0, 0.0, 2407.0), 10.0)),
		&"chassis": spot("garage_st11", "chassis", Vector3(-0.4, 0.9, -0.6)).or_at(pos(Vector3(1329.3, 0.75, 2404.8))),
		&"getaway": spot("garage_st11", "getaway_car").or_at(pos(Vector3(1318.5, 0.0, 2404.0), 90.0)),
		&"parts": pos(Vector3(1336.5, 0.0, 2407.8), 0.0),
		&"notebook": spot("garage_st11", "notebook", Vector3(0.0, 0.85, 0.0)).or_at(pos(Vector3(1337.2, 0.62, 2400.6), 20.0)),
		&"crate": pos(Vector3(1337.2, 0.0, 2400.6), 20.0),
		# The way of the car: Avenue, Street 10, back to Street 11.
		&"way_1": pos(Vector3(1303.6, 0.0, 2400.0)),
		&"way_2": pos(Vector3(1303.6, 0.0, 2294.0)),
		&"way_3": pos(Vector3(1316.0, 0.0, 2286.4)),
		&"way_4": pos(Vector3(1545.0, 0.0, 2286.4)),
		&"way_5": pos(Vector3(1556.4, 0.0, 2297.0)),
		&"way_6": pos(Vector3(1556.4, 0.0, 2355.0)),
		&"way_7": pos(Vector3(1545.0, 0.0, 2361.6)),
		&"way_8": pos(Vector3(1312.0, 0.0, 2361.6)),
		# Out of the gate of the real garage: Street 11 east, Liberty Avenue north, Street 10 west, back.
		&"out_1": pos(Vector3(1330.6, 0.0, 2372.6)),
		&"out_2": pos(Vector3(1337.0, 0.0, 2368.6)),
		&"out_3": pos(Vector3(1548.0, 0.0, 2368.4)),
		&"out_4": pos(Vector3(1563.6, 0.0, 2353.0)),
		&"out_5": pos(Vector3(1563.6, 0.0, 2296.0)),
		&"out_6": pos(Vector3(1548.0, 0.0, 2279.6)),
		&"out_7": pos(Vector3(1314.0, 0.0, 2279.6)),
		&"out_8": pos(Vector3(1296.4, 0.0, 2296.0)),
	}


func cast() -> Array[CastEntry]:
	var way: Array[StringName] = WAY_FROM_GATE if has_place(GARAGE) else WAY_FROM_LANE
	return [
		prop(&"board", &"board", &"cork_board").solid(false),
		partner(&"rafi", &"rafi_board").looks_at(&"board"),
		partner(&"meir", &"meir_board").looks_at(&"board"),
		kid(&"boy_1", &"boys", &"gang_kid").moved(Vector3(-0.8, 0.0, 0.0)).pose(&"work").from(&"arrive").to(&"tracks"),
		kid(&"boy_2", &"boys", &"gang_kid").moved(Vector3(1.0, 0.0, 0.2)).pose(&"work").from(&"arrive").to(&"tracks"),
		vehicle(&"wreck", &"wreck", &"sedan").colored(RUST),
		prop(&"wreck_nose", &"wreck", &"open_hood").solid(false),
		use_point(&"wreck_hood", &"wreck_front", "MISSION_1_1_PROMPT_ENGINE"),
		prop(&"tires", &"wreck", &"tires").moved(Vector3(2.4, 0.0, 1.4)),
		prop(&"tracks_mark", &"tracks", &"tire_tracks").solid(false).only_if(NO_GARAGE),
		spot_target(&"tracks", &"tracks", 2.0).from(&"tracks"),
		vehicle(&"stolen_car", &"stolen", &"sedan").colored(STOLEN_BLUE).from(&"arrive").only_if(NO_GARAGE),
		photo_target(&"chassis", &"chassis", 1.2).from(&"tracks"),
		prop(&"parts_1", &"parts", &"toolbox").from(&"arrive").only_if(NO_GARAGE),
		prop(&"parts_2", &"parts", &"tires").moved(Vector3(1.2, 0.0, 0.2)).from(&"arrive").only_if(NO_GARAGE),
		prop(&"crate", &"crate", &"crate").from(&"arrive").only_if(NO_GARAGE),
		suspect(&"garage_suspect_1", &"stolen_hood", &"snake_man").from(&"tracks").pose(&"work").calm(),
		suspect(&"garage_suspect_2", &"stolen_door", &"snake_man").from(&"tracks").pose(&"work").calm(),
		vehicle(&"getaway_car", &"getaway", &"sedan").colored(RUST).driven_by(&"garage_driver", &"snake_man").broken(CAR_RANGE_M).from(&"tracks")
				.waits_to_flee(way, 44.0).after_stop(&"surrender"),
		item(&"black_notebook", &"notebook", &"notebook").from(&"notebook"),
	]


func shots(_scene_id: StringName) -> Array[SceneShot]:
	return [
		shot(&"front", &"front", 4.5).from(Vector3(24.0, 9.0, -9.0)).at(Vector3(-8.0, 2.0, 14.0)).moves_to(Vector3(17.0, 7.0, -8.0)).lens(52.0)
				.title("STAGE_CHAPTER_1", "STAGE_CHAPTER_1_SUB").fades_in(),
		shot(&"board", &"board", 3.0).from(Vector3(1.4, 1.7, 2.9)).at(Vector3(0.0, 1.45, 0.0)).moves_to(Vector3(1.0, 1.65, 2.4)).lens(54.0).says(&"m11_board"),
		shot(&"board", &"board", 3.0).from(Vector3(0.15, 1.62, 1.35)).at(Vector3(0.0, 1.6, 0.0)).moves_to(Vector3(0.05, 1.62, 0.95)).lens(40.0),
	]


func on_step(step_id: StringName) -> void:
	match step_id:
		&"opening":
			stage.fetch_car()
			stage.move_player(&"player_room")
		&"arrive":
			stage.order(&"rafi", Partner.ORDER_FOLLOW)
			stage.order(&"meir", Partner.ORDER_FOLLOW)
		&"engine":
			# "They are boys. Let them go."
			stage.leave(&"boy_1", [&"home_1"], true)
			stage.leave(&"boy_2", [&"home_2"], true)
		&"arrest":
			stage.wake(&"garage_suspect_1", &"react")
			stage.wake(&"garage_suspect_2", &"run")
			stage.after(SCRATCH_AFTER_S, _scratch)
		&"chase":
			stage.set_landmark(&"garage_st11", &"door:gate", "open")
			stage.after(GATE_S if has_place(GARAGE) else 0.0, stage.vehicles.flee.bind(&"getaway_car"))


## The man at the door gets to the number of the car when nobody has a picture of it yet.
func _scratch() -> void:
	if not MissionManager.was_event_seen(&"photographed", &"chassis"):
		stage.report(&"chassis_scratched")


func autoplay(bot: MissionBot, step_id: StringName) -> bool:
	if step_id == &"arrest" and not MissionManager.was_event_seen(&"photographed", &"chassis"):
		await bot.photo(&"chassis")
	return false
