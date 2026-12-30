extends MissionScript
## 0.3 "הפריצה": at night into the gang's warehouse yard on Street 9. Orders to the partners, an old lock, guards taken
## from behind, Raam finds one who hides, the station's gear is here (with stickers of the headquarters), Buddy's van,
## and Eddie "Chips" Walsh who sees it all and gets away.

const VAN_COLOR: Color = Color(0.78, 0.76, 0.7)
const EDDIE_COLOR: Color = Color(0.16, 0.1, 0.12)
const GUARD_DAMAGE: float = 6.0
const GEAR_IN_HALL: Array[Vector3] = [Vector3(1.0, 1.38, 1.4), Vector3(1.0, 0.76, -0.9), Vector3(1.0, 0.76, 0.2), Vector3(0.1, 0.0, -1.7), Vector3(0.2, 0.0, 2.2)]
const GEAR_IN_YARD: Array[Vector3] = [Vector3(-1.9, 0.6, -1.2), Vector3(-0.5, 0.02, 0.3), Vector3(0.5, 0.0, -0.4), Vector3(1.6, 0.6, -1.4), Vector3(1.3, 0.0, 0.4)]


func define(b: MissionBuilder) -> MissionData:
	b.in_district(SOUTH).reward(400, 500).arrest().night().rest_after().par(540.0)
	b.gives([&"unlock_station_gear"]).landmarks([&"warehouse_st9"])
	b.goal(&"arrive").goal(&"orders").goal(&"enter").goal(&"guards").goal(&"gear").goal(&"load")
	b.bonus(&"unseen").kept_unless(&"detected")
	b.bonus(&"list").done_when(&"collected", "shipping_list")

	b.step(&"arrive").sneak_to(&"gate_front", 4.5).goal(&"arrive")
	b.step(&"order_meir").command(&"meir", &"wait_signal").goal(&"orders").context(&"stealth")
	b.step(&"order_rafi").command(&"rafi", &"pick_lock").goal(&"orders").context(&"stealth").marker(&"gate")
	b.step(&"lock").minigame(&"lock", {"pins": 3}).goal(&"enter").closing(&"m03_lock")
	b.step(&"guards").take_down(&"guard_in_", 3).goal(&"guards")
	b.step(&"hidden").take_down(&"guard_hidden").goal(&"guards").opening(&"m03_raam")
	b.step(&"gear").collect(&"gear_", 5).goal(&"gear").closing(&"m03_gear")
	b.step(&"load").use(&"van_doors").goal(&"load").opening(&"m03_load")
	b.step(&"eddie").scene()
	return b.done()


func places() -> Dictionary:
	return {
		# The way in: the warehouse's back door; without that building a gate in the passage beside it.
		&"gate_front": spot("warehouse_st9", "inside", Vector3(0.4, 0.0, -5.6), 180.0).or_at(pos(Vector3(1424.5, 0.0, 2216.5), 180.0)),
		&"meir_waits": spot("warehouse_st9", "inside", Vector3(3.4, 0.0, -5.4), 180.0).or_at(pos(Vector3(1421.2, 0.0, 2214.5), 180.0)),
		&"gate": spot("warehouse_st9", "inside", Vector3(0.0, 0.0, -4.0)).or_at(pos(Vector3(1424.5, 0.0, 2220.6), 0.0)),
		&"gate_w": pos(Vector3(1421.4, 0.0, 2220.6)),
		&"gate_e": pos(Vector3(1427.6, 0.0, 2220.6)),
		# The front (as seen from the roof in 0.2).
		&"front_w": spot("warehouse_st9", "guard_front_1").or_at(pos(Vector3(1448.0, 0.0, 2212.3), 0.0)),
		&"front_e": spot("warehouse_st9", "guard_front_2").or_at(pos(Vector3(1462.0, 0.0, 2212.3), 0.0)),
		# The hall: a round between the shelves, the front, the guard room, one who hides, the gear and the desk.
		&"round_1": spot("warehouse_st9", "guard_hall_1").or_at(pos(Vector3(1437.5, 0.0, 2251.0))),
		&"round_2": spot("warehouse_st9", "guard_hall_1", Vector3(-5.4, 0.0, -11.6)).or_at(pos(Vector3(1437.5, 0.0, 2268.0))),
		&"desk_guard": spot("warehouse_st9", "guard_hall_2").or_at(pos(Vector3(1467.5, 0.0, 2256.2), -90.0)),
		&"gear_guard": spot("warehouse_st9", "gear", Vector3(-2.6, 0.0, 3.0)).or_at(pos(Vector3(1484.0, 0.0, 2262.5), 180.0)),
		&"behind_box": spot("warehouse_st9", "hidden_guard").or_at(pos(Vector3(1455.0, 0.0, 2248.2), 180.0)),
		&"box_1": pos(Vector3(1431.5, 0.0, 2256.0)),
		&"box_2": pos(Vector3(1431.5, 0.0, 2263.0)),
		&"box_3": pos(Vector3(1444.0, 0.0, 2254.0)),
		&"box_4": pos(Vector3(1444.0, 0.0, 2264.5)),
		&"box_5": pos(Vector3(1455.0, 0.0, 2251.2), 90.0),
		&"box_6": pos(Vector3(1474.0, 0.0, 2250.0)),
		&"shelf_1": pos(Vector3(1451.0, 0.0, 2262.0), 90.0),
		&"shelf_2": pos(Vector3(1451.0, 0.0, 2266.0), 90.0),
		&"desk": pos(Vector3(1469.0, 0.0, 2256.2), 90.0),
		&"list": spot("warehouse_st9", "list", Vector3(-0.1, 0.8, -1.5)).or_at(pos(Vector3(1469.0, 0.78, 2256.0), 80.0)),
		&"lamp_desk": pos(Vector3(1469.0, 3.1, 2256.2)),
		&"lamp_gear": pos(Vector3(1481.0, 3.4, 2266.0)),
		&"breaker": spot("warehouse_st9", "inside", Vector3(-2.2, 0.0, -2.6), 180.0).or_at(pos(Vector3(1441.0, 0.0, 2246.5), 180.0)),
		&"gear": spot("warehouse_st9", "gear").or_at(pos(Vector3(1480.0, 0.0, 2267.0), 0.0)),
		# Buddy's van from Street 10, and Eddie's car.
		&"van_in": pos(Vector3(1502.0, 0.0, 2279.6), 90.0),
		&"van_turn": near(&"loc_warehouse_st9_yard_gate", Vector3(0.6, 0.0, 11.5)).or_at(pos(Vector3(1467.0, 0.0, 2278.0))),
		&"van_park": near(&"loc_warehouse_st9_yard_gate", Vector3(0.6, 0.0, -8.5)).or_at(pos(Vector3(1464.0, 0.0, 2264.0))),
		&"van_back": near(&"loc_warehouse_st9_yard_gate", Vector3(0.6, 0.0, -4.2)).or_at(pos(Vector3(1464.2, 0.0, 2270.3), 0.0)),
		&"buddy_van": near(&"loc_warehouse_st9_yard_gate", Vector3(-1.7, 0.0, -2.6), -60.0).or_at(pos(Vector3(1461.4, 0.0, 2269.4), -60.0)),
		&"eddie_in": pos(Vector3(1524.0, 0.0, 2279.6), 90.0),
		&"eddie_stop": pos(Vector3(1482.0, 0.0, 2279.6)),
		&"eddie_away": pos(Vector3(1340.0, 0.0, 2279.6)),
		&"look_road": pos(Vector3(1469.0, 0.0, 2272.0), 180.0),
	}


func cast() -> Array[CastEntry]:
	# On and beside the crates with the police stickers: the warehouse has its own.
	var gear: Array[Vector3] = GEAR_IN_HALL if has_place(&"loc_warehouse_st9_gear") else GEAR_IN_YARD
	var list: Array[CastEntry] = [
		partner(&"meir", &"meir_waits").waits().to(&"load"),
		partner(&"rafi"),
		guard(&"guard_front_1", &"front_w").sees(7.0, 14.0),
		guard(&"guard_front_2", &"front_e").sees(7.0, 14.0),
		guard(&"guard_in_1", &"round_1").patrols([&"round_1", &"round_2"], 5.0).sees(8.0),
		guard(&"guard_in_2", &"desk_guard").sleepy(),
		guard(&"guard_in_3", &"gear_guard").sees(8.0),
		guard(&"guard_hidden", &"behind_box").hidden(),
		item(&"shipping_list", &"list", &"papers"),
		use_point(&"breaker", &"breaker", "MISSION_0_3_PROMPT_BREAKER").with({"model": &"power_panel"}).always(),
		item(&"gear_guns", &"gear", &"gun_case").moved(gear[0]),
		item(&"gear_batons", &"gear", &"batons").moved(gear[1]),
		item(&"gear_cuffs", &"gear", &"cuffs_box").moved(gear[2]),
		item(&"gear_vests", &"gear", &"vests").moved(gear[3]),
		item(&"gear_radios", &"gear", &"radios").moved(gear[4]),
		vehicle(&"van", &"van_in", &"van").colored(VAN_COLOR).drives([&"van_turn", &"van_park"], 17.0).from(&"gear"),
		person(&"buddy", &"buddy_van").from(&"load"),
		use_point(&"van_doors", &"van_back", "MISSION_0_3_PROMPT_LOAD", 4.0).from(&"load"),
		vehicle(&"eddie_car", &"eddie_in", &"sedan").colored(EDDIE_COLOR).drives([&"eddie_stop"], 34.0).from(&"eddie"),
	]
	# Without the warehouse building the yard behind it is the store.
	var yard: Array[CastEntry] = [
		barrier(&"gate_door", &"gate", Vector3(1.5, 2.2, 0.2)).with({"model": &"door"}).to(&"lock"),
		prop(&"gate_w", &"gate_w", &"fence").sized(Vector3(1.6, 1.9, 1.0)),
		prop(&"gate_e", &"gate_e", &"fence").sized(Vector3(1.6, 1.9, 1.0)),
		lamp(&"gate_lamp", &"gate", 6.0).moved(Vector3(0.0, 2.7, 0.3)),
		prop(&"crate_gear_1", &"gear", &"crate_police").moved(Vector3(-1.9, 0.0, -1.2)),
		prop(&"crate_gear_2", &"gear", &"crate_police").moved(Vector3(1.6, 0.0, -1.4)).turned(20.0),
		prop(&"box_1", &"box_1", &"crates_stack"),
		prop(&"box_2", &"box_2", &"crates_stack").turned(40.0),
		prop(&"box_3", &"box_3", &"crates_stack").turned(80.0),
		prop(&"box_4", &"box_4", &"crates_stack"),
		prop(&"box_5", &"box_5", &"container"),
		prop(&"box_6", &"box_6", &"pallet"),
		prop(&"shelf_1", &"shelf_1", &"shelf"),
		prop(&"shelf_2", &"shelf_2", &"shelf"),
		prop(&"desk", &"desk", &"table"),
		lamp(&"lamp_desk", &"lamp_desk", 8.0),
		lamp(&"lamp_gear", &"lamp_gear", 8.0),
	]
	for entry: CastEntry in yard:
		list.append(entry.only_if("not:loc_warehouse_st9_hall"))
	for entry: CastEntry in list:
		if entry.kind == CastEntry.GUARD:
			entry.with({"melee_damage": GUARD_DAMAGE})
	return list


func shots(_scene_id: StringName) -> Array[SceneShot]:
	return [
		shot(&"look_road", &"eddie_car", 4.2).from(Vector3(-1.5, 1.7, -1.0)).at(Vector3(0.0, 0.8, 0.0)).lens(50.0).says(&"m03_eddie_1"),
		shot(&"eddie_stop", &"eddie_car", 3.6).from(Vector3(-5.0, 1.3, -4.2)).at(Vector3(0.0, 0.8, 0.0)).lens(48.0).says(&"m03_eddie_2")
				.does(func() -> void: stage.vehicles.drive_route(&"eddie_car", [stage.place_position(&"eddie_away")], 62.0)),
	]


func on_step(step_id: StringName) -> void:
	match step_id:
		&"guards":
			stage.order(&"rafi", Partner.ORDER_FOLLOW)
		&"hidden":
			# Meir and Raam come in; Raam has something in his nose.
			stage.bring(&"meir", 7.0)
			stage.dog().place_at(stage.meir_side())
			stage.dog().track(stage.actor(&"guard_hidden"))
		&"gear":
			stage.dog().follow(stage.actor(&"meir"))


func on_step_done(step_id: StringName) -> void:
	if step_id == &"lock":
		stage.open_barrier(&"gate_door")
		stage.set_landmark(&"warehouse_st9", &"door:back", "open")


func on_event(event_id: StringName, subject_id: StringName) -> void:
	if event_id == &"interacted" and subject_id == &"breaker":
		stage.set_light(&"lamp_desk", false)
		stage.set_light(&"lamp_gear", false)
		stage.set_landmark(&"warehouse_st9", &"lights", "off")


func autoplay(bot: MissionBot, step_id: StringName) -> bool:
	if step_id == &"gear" and not MissionManager.was_event_seen(&"collected", &"shipping_list"):
		await bot.use(&"shipping_list")
	return false
