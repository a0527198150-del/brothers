extends MissionScript
## 0.1 "יום ראשון": the bus, the empty station and the photo on the wall; Meir's tour, the empty weapons locker; the
## first call: a thief runs from Shaul's grocery over the court fence; cuffs from home, and a glass of water.

const BUS_COLOR: Color = Color(0.93, 0.69, 0.13)
const FENCE_PARTS: int = 6
const FENCE_STEP_M: float = 6.66
const THIEF_SPEED: float = 4.75
const WATER_POINTS: int = 50


func define(b: MissionBuilder) -> MissionData:
	b.in_district(SOUTH).reward(300, 500).arrest().any_time().par(420.0)
	b.goal(&"tour").goal(&"team").goal(&"locker").goal(&"catch").goal(&"cuff")
	b.bonus(&"street5").kept_unless(&"crossed_street_5")

	b.step(&"opening").scene()
	b.step(&"enter").go_to(&"lobby", 3.6).goal(&"tour")
	b.step(&"meir").talk(&"meir").goal(&"team")
	b.step(&"staff").go_to(&"loc_station_staff_room", 3.0).goal(&"tour").closing(&"m01_staff_room")
	b.step(&"cells").go_to(&"loc_station_cells", 3.0).goal(&"tour").closing(&"m01_cells")
	b.step(&"garage").talk(&"buddy", &"m01_buddy").goal(&"tour")
	b.step(&"rafi").talk(&"rafi").goal(&"team")
	b.step(&"locker").use(&"weapons_locker").goal(&"locker").closing(&"m01_locker")
	b.step(&"radio").radio(&"m01_call").goal(&"catch").no_checkpoint()
	b.step(&"grocery").go_to(&"loc_grocery", 11.0).goal(&"catch").closing(&"m01_shaul")
	b.step(&"chase").chase(&"thief", 1, true).goal(&"catch").context(&"chase")
	b.step(&"meir_cuffs").say(&"m01_cuffs").goal(&"cuff").no_checkpoint()
	b.step(&"cuff").arrest(&"thief").goal(&"cuff").closing(&"m01_rights")
	b.step(&"water").yes_no(&"thief", &"m01_water_given")
	return b.done()


func places() -> Dictionary:
	var table: Dictionary = {
		# The street in front of the station.
		&"bus_stop": pos(Vector3(1594.0, 0.0, 1787.6), 90.0),
		&"bus_away": pos(Vector3(1470.0, 0.0, 1787.6)),
		&"across": pos(Vector3(1586.0, 0.0, 1799.0)),
		&"outside": at(&"loc_station_door", Vector3(0.0, 0.0, 3.2)),
		# The station.
		&"lobby": at(&"loc_station_room_lobby"),
		&"meir_lobby": at(&"loc_station_room_lobby", Vector3(-1.4, 0.0, -1.6), 160.0),
		&"photo_wall": at(&"loc_station_room_lobby", Vector3(3.6, 1.35, -1.3), 90.0),
		&"rafi_files": at(&"loc_station_room_staff_room", Vector3(-2.6, 0.0, -1.3), -90.0),
		&"files": at(&"loc_station_room_staff_room", Vector3(-1.45, 0.8, -1.3), 90.0),
		# Graves's office: a small set under the ground.
		&"office": pos(Vector3(1599.0, -40.0, 1780.0), 180.0),
		&"office_floor": pos(Vector3(1599.0, -40.4, 1780.0)),
		&"office_chair": pos(Vector3(1599.0, -40.0, 1779.75), 180.0),
		&"office_board": pos(Vector3(1599.62, -39.22, 1780.3), 180.0),
		# The chase: alley beside the grocery, back lane, Liberty Avenue, Street 5, the court.
		&"shop_door": at(&"loc_grocery", Vector3(0.0, 0.0, 0.6), 200.0),
		&"shaul_door": at(&"loc_grocery", Vector3(1.5, 0.0, 0.7), 60.0),
		&"alley_in": pos(Vector3(1520.5, 0.0, 1718.8)),
		&"alley_out": pos(Vector3(1520.5, 0.0, 1748.5)),
		&"lane_end": pos(Vector3(1551.5, 0.0, 1749.5)),
		&"liberty_4": pos(Vector3(1552.0, 0.0, 1786.0)),
		&"liberty_5": pos(Vector3(1551.0, 0.0, 1863.0)),
		&"street_5": pos(Vector3(1538.0, 0.0, 1880.5)),
		&"fence_out": pos(Vector3(1434.0, 0.0, 1884.6)),
		&"fence_in": pos(Vector3(1432.0, 0.0, 1888.2)),
		&"court_far": pos(Vector3(1412.0, 0.0, 1908.0)),
	}
	for i: int in FENCE_PARTS:
		table[StringName("fence_%d" % i)] = pos(Vector3(1403.35 + float(i) * FENCE_STEP_M, 0.0, 1886.2))
	return table


func cast() -> Array[CastEntry]:
	var list: Array[CastEntry] = [
		vehicle(&"bus", &"bus_stop", &"bus").colored(BUS_COLOR).drives([&"bus_away"], 16.0).to(&"opening"),
		prop(&"office", &"office", &"office_set").solid(false).to(&"opening"),
		prop(&"board", &"office_board", &"chessboard").to(&"opening"),
		lamp(&"office_lamp", &"office_board", 4.5).moved(Vector3(1.4, 0.75, -0.6)).to(&"opening"),
		barrier(&"office_floor", &"office_floor", Vector3(6.0, 0.4, 4.0)).to(&"opening"),
		person(&"graves", &"office_chair").sits().to(&"opening"),
		prop(&"father_photo", &"photo_wall", &"photo").solid(false).sized(Vector3(2.2, 2.2, 1.6)),
		partner(&"meir", &"meir_lobby").waits(),
		partner(&"rafi", &"rafi_files").waits(),
		prop(&"files_1", &"files", &"folder").solid(false),
		prop(&"files_2", &"files", &"folder").moved(Vector3(0.45, 0.0, -0.1)).turned(24.0).solid(false),
		suspect(&"thief", &"shop_door").from(&"grocery").calm().carries(["cash_box"]).speed(THIEF_SPEED)
				.runs([&"alley_in", &"alley_out", &"lane_end", &"liberty_4", &"liberty_5", &"street_5", &"fence_out", &"^fence_in", &"court_far"]),
		person(&"shaul", &"shaul_door").from(&"grocery").to(&"chase").looks_at(&"thief"),
	]
	for i: int in FENCE_PARTS:
		list.append(prop(StringName("fence_%d" % i), StringName("fence_%d" % i), &"fence").sized(Vector3(2.22, 1.0, 1.0)).from(&"grocery"))
	return list


func shots(_scene_id: StringName) -> Array[SceneShot]:
	return [
		shot(&"across", &"bus_stop", 5.0).from(Vector3(-3.0, 1.5, 0.0)).at(Vector3(4.0, 3.6, 0.0)).moves_to(Vector3(-1.0, 1.8, -0.6)).lens(58.0)
				.title("GAME_TITLE", "STAGE_CHAPTER_0").fades_in(),
		shot(&"outside", &"outside", 4.0).from(Vector3(-1.9, 1.6, 3.6)).at(Vector3(0.4, 3.3, -3.0)).moves_to(Vector3(-1.4, 1.6, 2.7)).lens(58.0),
		shot(&"office", &"graves", 3.0).from(Vector3(0.25, 1.42, 2.1)).at(Vector3(0.2, 1.15, 0.0)).moves_to(Vector3(0.2, 1.4, 1.75)).lens(44.0)
				.says(&"m01_graves", &"phone"),
		shot(&"photo_wall", &"photo_wall", 4.5).from(Vector3(-2.3, 0.35, 0.5)).at(Vector3(0.0, 0.3, 0.0)).moves_to(Vector3(-0.95, 0.32, 0.05)).lens(40.0),
	]


func on_step(step_id: StringName) -> void:
	match step_id:
		&"opening":
			stage.move_player(&"outside")
		&"staff":
			stage.order(&"meir", Partner.ORDER_FOLLOW)
		&"radio":
			# "It's yours. Run, I'm behind you."
			stage.order(&"meir", Partner.ORDER_HOLD)
			stage.dog().stay()
		&"chase":
			stage.wake(&"thief", &"run")
		&"meir_cuffs":
			stage.bring(&"meir")


func on_event(event_id: StringName, subject_id: StringName) -> void:
	match event_id:
		&"route_point":
			if subject_id == &"thief:street_5":
				stage.report(&"crossed_street_5")
			elif subject_id == &"thief:fence_out":
				stage.dialogue(&"m01_chase", true)
		&"choice_yes":
			stage.score(WATER_POINTS, "STAGE_SCORE_CHOICE")
