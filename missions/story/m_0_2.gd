extends MissionScript
## 0.2 "תצפית": at sunset on the roof across from the warehouse on Street 9. Rafi's own binoculars, seven guards to
## count, a change of the guard every twenty game minutes, and a back way in with an old lock.

const SHIFT_S: float = 20.0 * 2.0
const SHIFT_WALK_S: float = 14.0
const ROOF_Y: float = 17.1
const WAREHOUSE_ROOF_Y: float = 8.7
const NO_WAREHOUSE: String = "not:loc_warehouse_st9_hall"
const NO_LOOKOUT: String = "not:loc_lookout_st9_landing"

var _shift_s: float = SHIFT_S * 0.5
var _is_swapped: bool = false


func define(b: MissionBuilder) -> MissionData:
	b.in_district(SOUTH).reward(400, 500).peaceful().starts_at(18.6).par(260.0)
	b.landmarks([&"warehouse_st9", &"lookout_st9"])
	b.goal(&"roof").goal(&"guards").goal(&"door").goal(&"report")
	b.bonus(&"all7").done_when(&"marked", "guard_", 7)
	b.bonus(&"shift").done_when(&"guard_shift_seen").hidden()

	b.step(&"stairs").go_to(&"street", 5.0).goal(&"roof")
	b.step(&"roof").go_to(&"roof_top", 3.0).goal(&"roof").marker(&"ladder")
	b.step(&"binoculars").talk(&"rafi")
	b.step(&"guards").mark(&"guard_", 6).goal(&"guards")
	b.step(&"door").spot(&"back_door").goal(&"door").opening(&"m02_look_west").closing(&"m02_back_door")
	b.step(&"report").command(&"rafi").goal(&"report").closing(&"m02_report")
	b.step(&"night").scene()
	return b.done()


func places() -> Dictionary:
	return {
		# Fire escape of the housing block: a real one in the enterable building, else the climb below.
		&"street": pos(Vector3(1447.2, 0.0, 2193.6), 0.0),
		&"ladder": spot("lookout_st9", "fire_escape").or_at(pos(Vector3(1446.0, 0.0, 2191.4))),
		&"foot": pos(Vector3(1446.0, 0.0, 2191.4), 0.0),
		&"landing_1": pos(Vector3(1449.4, 3.5, 2191.2)),
		&"landing_2": pos(Vector3(1446.0, 7.0, 2191.2)),
		&"landing_3": pos(Vector3(1449.4, 10.5, 2191.2)),
		&"landing_4": pos(Vector3(1446.0, 14.0, 2191.2)),
		&"landing_5": pos(Vector3(1449.4, ROOF_Y + 0.6, 2191.0)),
		&"roof_top": spot("lookout_st9", "edge", Vector3(-1.6, 0.0, 1.0)).or_at(pos(Vector3(1449.4, ROOF_Y, 2188.2), 180.0)),
		&"rafi_roof": spot("lookout_st9", "edge_rafi").or_at(pos(Vector3(1452.4, ROOF_Y, 2188.8), 180.0)),
		&"roof_west": pos(Vector3(1441.4, ROOF_Y, 2189.3), 180.0),
		&"roof_east": pos(Vector3(1460.6, ROOF_Y, 2189.3), 180.0),
		# The warehouse: front door, roof, the alley with the back way in, the bin in the shade.
		&"front_w": spot("warehouse_st9", "guard_front_1").or_at(pos(Vector3(1448.0, 0.0, 2212.3), 0.0)),
		&"front_e": spot("warehouse_st9", "guard_front_2").or_at(pos(Vector3(1462.0, 0.0, 2212.3), 0.0)),
		&"roof_w": spot("warehouse_st9", "guard_roof_1").or_at(pos(Vector3(1439.0, WAREHOUSE_ROOF_Y, 2221.0), 60.0)),
		&"roof_e": spot("warehouse_st9", "guard_roof_2").or_at(pos(Vector3(1470.0, WAREHOUSE_ROOF_Y, 2229.0), -20.0)),
		&"passage": near(&"loc_warehouse_st9_alley", Vector3(-0.4, 0.0, -12.8)).or_at(pos(Vector3(1424.5, 0.0, 2215.5), 0.0)),
		&"walk_w": pos(Vector3(1432.0, 0.0, 2211.0)),
		&"walk_e": pos(Vector3(1470.0, 0.0, 2211.0)),
		&"dumpster": pos(Vector3(1485.6, 0.0, 2219.5), 90.0),
		&"shade": spot("warehouse_st9", "guard_bin").or_at(pos(Vector3(1484.0, 0.0, 2217.6), 10.0)),
		&"gate": pos(Vector3(1424.5, 0.0, 2220.6), 0.0),
		&"gate_w": pos(Vector3(1421.4, 0.0, 2220.6)),
		&"gate_e": pos(Vector3(1427.6, 0.0, 2220.6)),
		&"lock": near(&"loc_warehouse_st9_alley", Vector3(-0.6, 1.2, -10.6)).or_at(pos(Vector3(1424.5, 1.1, 2220.4))),
	}


func cast() -> Array[CastEntry]:
	return [
		climb(&"fire_escape", [&"foot", &"landing_1", &"landing_2", &"landing_3", &"landing_4", &"landing_5", &"roof_top"]).only_if(NO_LOOKOUT),
		partner(&"rafi", &"rafi_roof").waits().looks_at(&"front_e"),
		guard(&"guard_front_1", &"front_w").only_warns().sees(4.0, 7.0),
		guard(&"guard_front_2", &"front_e").only_warns().sees(4.0, 7.0),
		guard(&"guard_roof_1", &"roof_w").only_warns(),
		guard(&"guard_roof_2", &"roof_e").only_warns(),
		guard(&"guard_in_1", &"passage").only_warns().sees(4.0, 7.0),
		guard(&"guard_in_2", &"walk_w").patrols([&"walk_w", &"walk_e"], 3.0).only_warns().sees(4.0, 7.0),
		guard(&"guard_in_3", &"shade").sits().only_warns().sees(3.0, 5.0),
		prop(&"dumpster", &"dumpster", &"dumpster").only_if(NO_WAREHOUSE),
		prop(&"gate_w", &"gate_w", &"fence").sized(Vector3(1.6, 1.9, 1.0)).only_if(NO_WAREHOUSE),
		prop(&"gate_e", &"gate_e", &"fence").sized(Vector3(1.6, 1.9, 1.0)).only_if(NO_WAREHOUSE),
		prop(&"gate_door", &"gate", &"door").sized(Vector3(1.4, 1.05, 1.0)).only_if(NO_WAREHOUSE),
		lamp(&"gate_lamp", &"gate", 7.0).moved(Vector3(0.0, 2.7, -0.3)).only_if(NO_WAREHOUSE),
		spot_target(&"back_door", &"lock", 1.4),
	]


func shots(_scene_id: StringName) -> Array[SceneShot]:
	return [
		# Over the edge at the lamps of the warehouse, then his face.
		shot(&"rafi_roof", &"front_e", 4.4).from(Vector3(-1.6, 1.9, 1.5)).at(Vector3(-1.0, 1.5, 0.0)).moves_to(Vector3(-0.2, 1.8, 2.4)).lens(44.0)
				.says(&"m02_night"),
		shot(&"rafi_roof", &"rafi", 4.0).from(Vector3(1.0, 1.7, 1.5)).at(Vector3(0.0, 1.55, 0.0)).lens(36.0).says(&"m02_father"),
	]


func on_step(step_id: StringName) -> void:
	if step_id in [&"guards", &"door"]:
		stage.lend(&"old_binoculars")
	if step_id == &"night":
		TimeWeather.set_hour(maxf(TimeWeather.hour, 20.5))
		stage.move_player(&"street")


func on_tick(delta: float) -> void:
	if MissionManager.step_index < 2:
		return
	_shift_s += delta
	if _shift_s >= SHIFT_S:
		_shift_s = 0.0
		_is_swapped = not _is_swapped
		if _is_swapped:
			stage.swap_guards(&"guard_front_1", &"passage", &"guard_in_1", &"front_w")
		else:
			stage.swap_guards(&"guard_front_1", &"front_w", &"guard_in_1", &"passage")
	elif _shift_s < SHIFT_WALK_S and stage.tools.is_open() and not MissionManager.was_event_seen(&"guard_shift_seen"):
		if stage.tools.is_watching(stage.actor(&"guard_front_1")) or stage.tools.is_watching(stage.actor(&"guard_in_1")):
			stage.report(&"guard_shift_seen")
			stage.dialogue(&"m02_shift")


func autoplay(bot: MissionBot, step_id: StringName) -> bool:
	match step_id:
		&"roof":
			await bot.walk_to_place(&"roof_top", 1.5)
			return true
		&"guards":
			# All seven, and the change of the guard before the sixth mark ends the step.
			await bot.walk_to_place(&"roof_east", 0.6, false)
			await bot.mark(&"guard_in_3")
			await bot.mark(&"guard_roof_2")
			await bot.walk_to_place(&"roof_west", 0.6, false)
			for id: StringName in [&"guard_in_1", &"guard_roof_1", &"guard_in_2"]:
				await bot.mark(id)
			while not MissionManager.was_event_seen(&"guard_shift_seen") and not bot.step_over():
				bot.look_at(stage.actor(&"guard_front_1").global_position + Vector3.UP)
				await bot.wait(0.3)
			await bot.mark(&"guard_front_1")
			await bot.mark(&"guard_front_2")
			return true
		&"door":
			await bot.mark(&"guard_front_2")
	return false
