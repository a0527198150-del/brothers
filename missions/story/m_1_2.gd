extends MissionScript
## 1.2 "הטיפ הראשון": the recording of last Thursday on the monitor wall, plain clothes, Shaul in his store room, the
## ambush. Two collectors come; the marked money has to change hands before anybody shouts. Eddie Walsh is taken on the
## spot, the tall one runs into the alley with Shalom's voice behind him, and gets away (he sleeps in an attic in 1.4).

const COME_AFTER_S: float = 7.0
const PAY_AFTER_S: float = 6.0
const PHOTO_WINDOW_S: float = 5.0
const EARLY_POINTS: int = -150
const TALL_SPEED: float = 7.0
const TALL_BREATH: float = 900.0
const WAY_ALLEY: Array[StringName] = [&"alley_in", &"alley_out", &"lane_end", &"across", &"gone"]
const WAY_CORNER: Array[StringName] = [&"corner_shop", &"lane_end", &"across", &"gone"]
const DOOR_X: float = 1528.0
const UNMARKED_GREY: Color = Color(0.32, 0.35, 0.39)


func define(b: MissionBuilder) -> MissionData:
	b.in_district(SOUTH).reward(850, 800).trust(10).arrest().on_weekday(MissionSchedule.THURSDAY).hours(16.0, 18.0)
	b.weather(&"cloudy").par(480.0).gives([&"shaul_tip_source", &"unlock_partner_rafi_1"]).landmarks([&"grocery"])
	b.goal(&"enter").goal(&"wait").goal(&"arrest").goal(&"money")
	b.bonus(&"photo").done_when(&"photographed", "money_handover")
	b.bonus(&"waited", 0).kept_unless(&"moved_too_early").hidden()
	b.evidence(&"marked_money", &"snake", 8, &"waited").evidence(&"handover_photo", &"snake", 4, &"photo")

	b.step(&"monitors").use(&"monitor_chair")
	b.step(&"recording").scene()
	b.step(&"clothes").use(&"wardrobe")
	b.step(&"grocery").drive_to(&"front", 12.0)
	b.step(&"shaul").talk(&"shaul")
	b.step(&"plan").say(&"m12_plan")
	b.step(&"inside").go_to(&"hide", 2.4).goal(&"enter")
	b.step(&"wait").wait_for(&"walk_done", &"eddie").goal(&"wait").jump(&"alerted", &"early")
	b.step(&"money").wait_for(&"money_handed_over").goal(&"wait").jump(&"alerted", &"early").then(&"arrest").no_checkpoint()
	b.step(&"early").say(&"m12_early").goal(&"arrest").score(EARLY_POINTS, "MISSION_1_2_SCORE_EARLY").no_checkpoint()
	b.step(&"arrest").arrest(&"eddie").goal(&"arrest").no_checkpoint()
	b.step(&"alley").chase(&"tall_man").goal(&"arrest").escape_ok().opening(&"m12_alley").on_radio().context(&"chase").no_checkpoint()
	b.step(&"lost").radio(&"m12_lost").goal(&"arrest")
	b.step(&"search").collect(&"marked_money").goal(&"money").only_when(_has_changed_hands)
	b.step(&"rafi").talk(&"rafi", &"m12_money").goal(&"money").only_when(_has_changed_hands)
	b.step(&"rafi_weak").talk(&"rafi", &"m12_weak").goal(&"money").only_when(_was_too_early)
	return b.done()


func places() -> Dictionary:
	return {
		&"wardrobe": at(&"loc_station_room_staff_room", Vector3(3.3, 0.0, -2.6), -90.0),
		# Street 3: the shop, the window across the street, the corner of Street 5.
		&"front": pos(Vector3(1535.0, 0.0, 1712.0)),
		&"shop_door": spot("grocery", "door", Vector3(0.0, 0.0, -0.3)).or_at(pos(Vector3(1533.5, 0.0, 1718.6), 180.0)),
		&"rafi_window": pos(Vector3(1531.0, 0.0, 1700.6), 180.0),
		&"meir_car": pos(Vector3(1551.6, 0.0, 1862.0), 0.0),
		&"meir_post": pos(Vector3(1547.0, 0.0, 1861.0), -90.0),
		# Inside. Without the real shop: a stall in front of the door.
		&"store": spot("grocery", "storeroom").or_at(pos(Vector3(1521.0, 0.0, 1744.5), 90.0)),
		&"counter": spot("grocery", "counter").or_at(pos(Vector3(1529.0, 0.0, 1719.2), 0.0)),
		&"stall": pos(Vector3(1529.0, 0.0, 1718.2), 0.0),
		&"handover": spot("grocery", "counter", Vector3(0.0, 1.12, -1.0)).or_at(pos(Vector3(1529.0, 1.05, 1718.0), 0.0)),
		&"customer": spot("grocery", "customer").or_at(pos(Vector3(1529.2, 0.0, 1716.9), 180.0)),
		&"beside": spot("grocery", "customer", Vector3(1.6, 0.0, 0.8)).or_at(pos(Vector3(1531.2, 0.0, 1716.6), 170.0)),
		&"hide": spot("grocery", "ambush").or_at(pos(Vector3(1537.5, 0.0, 1718.6), 90.0)),
		# The two men: from the corner of Liberty Avenue; the tall one stays outside as a lookout.
		&"corner_1": pos(Vector3(1557.0, 0.0, 1717.6), 90.0),
		&"corner_2": pos(Vector3(1558.6, 0.0, 1716.4), 90.0),
		&"walk_1": pos(Vector3(1546.0, 0.0, 1717.2)),
		&"walk_2": pos(Vector3(1547.6, 0.0, 1716.2)),
		&"lookout": pos(Vector3(1523.4, 0.0, 1717.0), 180.0),
		# His way out.
		&"alley_in": pos(Vector3(1520.5, 0.0, 1718.8)),
		&"alley_out": pos(Vector3(1520.5, 0.0, 1747.6)),
		&"corner_shop": pos(Vector3(1546.5, 0.0, 1722.0)),
		&"lane_end": pos(Vector3(1547.0, 0.0, 1749.5)),
		&"across": pos(Vector3(1577.0, 0.0, 1747.6)),
		&"gone": pos(Vector3(1610.0, 0.0, 1747.6)),
	}


func cast() -> Array[CastEntry]:
	return [
		use_point(&"wardrobe", &"wardrobe", "MISSION_1_2_PROMPT_CLOTHES", 1.5).with({"model": &"cabinet"}).to(&"clothes"),
		# The recording: the same two men, a week ago.
		person(&"last_1", &"corner_1", &"eddie").walks([&"walk_1", &"shop_door"]).during([&"recording"]),
		person(&"last_2", &"corner_2", &"tall_collector").walks([&"walk_2", &"shop_door"]).during([&"recording"]),
		partner(&"rafi"),
		partner(&"meir"),
		vehicle(&"unmarked", &"meir_car", &"sedan").colored(UNMARKED_GREY).from(&"inside"),
		prop(&"stall", &"stall", &"table").only_if("not:loc_grocery_counter").from(&"grocery"),
		person(&"shaul", &"store").from(&"grocery"),
		item(&"marked_bills", &"handover", &"envelope").during([&"money"]).on_call(),
		photo_target(&"money_handover", &"handover", 1.1).on_call(),
		suspect(&"eddie", &"corner_1", &"eddie").from(&"wait").gives_up().carries(["marked_money"]),
		suspect(&"tall_man", &"corner_2", &"tall_collector").from(&"wait").to(&"alley").calm().gets_away().speed(TALL_SPEED)
				.with({"stamina": TALL_BREATH}).runs(WAY_ALLEY),
	]


func shots(_scene_id: StringName) -> Array[SceneShot]:
	return [
		shot(&"front", &"walk_1", 5.0).on_camera(&"south_grocery_corner", "STAGE_CAMERA_LAST_THURSDAY").at(Vector3(-6.0, 0.6, 0.0)).says(&"m12_recording"),
		shot(&"front", &"last_1", 3.5).on_camera(&"south_grocery_corner", "STAGE_CAMERA_LAST_THURSDAY").at(Vector3(0.3, 1.5, 0.0)).lens(16.0)
				.says(&"m12_monitor"),
	]


func on_step(step_id: StringName) -> void:
	match step_id:
		&"recording":
			world.monitor_seat.close()
		&"grocery":
			stage.plain_clothes()
		&"inside":
			# Everybody to his post.
			stage.put(&"rafi", &"rafi_window")
			stage.order(&"rafi", Partner.ORDER_HOLD)
			stage.put(&"meir", &"meir_post")
			stage.order(&"meir", Partner.ORDER_HOLD)
			stage.dog().stay()
			stage.put(&"shaul", &"counter")
		&"wait":
			stage.after(COME_AFTER_S, _they_come)
		&"money":
			stage.dialogue(&"m12_eddie")
			stage.after(PAY_AFTER_S, _pay)
		&"arrest":
			stage.bring(&"rafi", 12.0)
		&"alley":
			stage.order(&"rafi", Partner.ORDER_GUARD, &"", &"eddie")
			# Into the alley; when he is still on the other side of the door, round the corner of the shop.
			stage.run(&"tall_man", WAY_ALLEY if stage.actor(&"tall_man").global_position.x < DOOR_X else WAY_CORNER)
		&"rafi", &"rafi_weak":
			stage.bring(&"rafi", 12.0)


func on_event(event_id: StringName, subject_id: StringName) -> void:
	match event_id:
		&"alerted":
			if not bool(vars.get("handed", false)):
				vars["early"] = true
				stage.report(&"moved_too_early")
		&"route_point":
			if subject_id == &"tall_man:lane_end":
				stage.dialogue(&"m12_guide", true)


func _they_come() -> void:
	stage.dialogue(&"m12_coming", true)
	stage.send(&"eddie", [&"walk_1", &"shop_door", &"customer"])
	stage.send(&"tall_man", [&"walk_2", &"shop_door", &"beside", &"lookout"])


## Shaul puts the marked bills on the counter and Eddie counts them: the camera has five seconds.
func _pay() -> void:
	if bool(vars.get("early", false)):
		return
	stage.spawn(&"marked_bills")
	stage.spawn(&"money_handover")
	stage.after(PHOTO_WINDOW_S, _take)


## Into Eddie's pocket: now there is a case.
func _take() -> void:
	stage.retire(&"marked_bills")
	stage.retire(&"money_handover")
	if bool(vars.get("early", false)):
		return
	vars["handed"] = true
	stage.report(&"money_handed_over")


func _has_changed_hands() -> bool:
	return bool(vars.get("handed", false))


func _was_too_early() -> bool:
	return not _has_changed_hands()


func variants() -> Array[StringName]:
	return [&"early"]


func autoplay(bot: MissionBot, step_id: StringName) -> bool:
	if step_id == &"money" and bot.variant == &"early":
		await bot.arrest(&"eddie", true)
		return true
	if step_id == &"money":
		# Camera up, wait for the hands to meet.
		await bot.until(func() -> bool: return stage.actor(&"money_handover") != null, PAY_AFTER_S + 6.0)
		if stage.actor(&"money_handover") != null:
			await bot.photo(&"money_handover")
		return true
	return false
