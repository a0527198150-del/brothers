extends MissionScript
## 1.4 "המרדף על הגגות": Noam knows where the tall collector of 1.2 sleeps: in the attic over the barber of Street 2. He
## jumps out of the window, and the chase goes over the roofs of the Old Market: planks, two jumps, a drain pipe, the
## glass roof (or the long way round it) and back along the river side to a roof without a way on. Meir drives below and
## says where he turns, and stands with Raam under the only ladder. Whoever does not give up catches him: after a minute
## and a half he is out of breath.

const HEAD_START_S: float = 1.6
const TIRED_AFTER_S: float = 90.0
## He keeps his lead while he has breath: metres between them -> his speed.
const NEAR_M: float = 9.0
const FAR_M: float = 24.0
const LOST_M: float = 38.0
const SPEED_NEAR: float = 6.3
const SPEED_RUN: float = 5.3
const SPEED_WAIT: float = 3.6
const SPEED_LOOKS_BACK: float = 1.4
const SPEED_TIRED: float = 3.3
const TEAM_POINTS: int = 50
const BAR_HZ: float = 2.2
const UNMARKED_GREY: Color = Color(0.32, 0.35, 0.39)

const WAY_FRONT: Array[StringName] = [&"roof_start", &"roof_middle", &"plank_west", &"gate_east", &"gate_west", &"^s1_east", &"s1_west",
	&"^s2_east", &"s2_west", &"^s3_east", &"s3_west", &"^s4_east", &"glass_south"]
const WAY_GLASS: Array[StringName] = [&"glass_north", &"n4_east"]
const WAY_RIVER: Array[StringName] = [&"^n3_west", &"n3_east", &"^n2_west", &"n2_east", &"n1_west", &"dead_end"]
## The officer's way round the glass, over the west wall.
const WAY_ROUND: Array[StringName] = [&"s4_west", &"s5_east", &"west_south", &"west_north", &"n5_east", &"n4_west", &"n4_east"]
const MEIR_WEST: Array[StringName] = [&"meir_1", &"meir_2"]
const MEIR_BACK: Array[StringName] = [&"meir_3", &"meir_4", &"meir_5", &"meir_6"]
const ROOF_SPOTS: Array[StringName] = [&"gate_east", &"gate_west", &"s1_east", &"s1_west", &"s2_east", &"s2_west", &"s3_east", &"s3_west", &"s4_east",
	&"s4_west", &"s5_east", &"west_south", &"west_north", &"n5_east", &"n4_west", &"glass_south", &"glass_north", &"n4_east", &"n3_west", &"n3_east",
	&"n2_west", &"n2_east", &"n1_west", &"dead_end"]
## What is said when he passes a place of his way.
const CALLS: Dictionary = {
	&"plank_west": &"m14_gate", &"s2_west": &"m14_alley", &"s3_west": &"m14_pipe", &"glass_south": &"m14_glass", &"n4_east": &"m14_north",
	&"n2_west": &"m14_river",
}

## He runs since this start (not kept: after a load or a retry he starts again from the place of the checkpoint).
var _is_on_his_way: bool = false


func define(b: MissionBuilder) -> MissionData:
	b.in_district(SOUTH).reward(900, 1000).arrest().hours(9.0, 18.0).weather(&"clear").par(420.0)
	b.landmarks([&"attic_st2", &"market_roofs"]).evidence(&"stolen_watch", &"snake", 6)
	b.offered_by_spy(&"noam", &"noam_spot").gives([&"franco_known"])
	b.goal(&"house").goal(&"catch").goal(&"watch")
	b.bonus(&"around", 150).kept_unless(&"glass_crossed")
	b.bonus(&"team", TEAM_POINTS).done_when(&"meir_blocks").hidden()

	b.step(&"drive").drive_to(&"street", 13.0).goal(&"house").opening(&"m14_way")
	b.step(&"barber").talk(&"barber").goal(&"house")
	b.step(&"stairs").go_to(&"attic_door", 2.2).goal(&"house").opening(&"m14_posts")
	b.step(&"attic").go_to(&"attic_in", 1.8).goal(&"house").no_checkpoint()
	b.step(&"window").say(&"m14_window").goal(&"catch")
	b.step(&"roofs").wait_for(&"reached", &"at_glass").goal(&"catch").context(&"chase").marker(&"collector").jump(&"tackled", &"cuff", "collector")
	b.step(&"glass").wait_for(&"reached", &"at_north").goal(&"catch").context(&"chase").marker(&"collector").jump(&"tackled", &"cuff", "collector")
	b.step(&"river").wait_for(&"reached", &"at_end").goal(&"catch").context(&"chase").marker(&"collector").jump(&"tackled", &"cuff", "collector")
	b.step(&"cuff").arrest(&"collector").goal(&"catch").no_checkpoint()
	b.step(&"breath").say(&"m14_breath").goal(&"watch").no_checkpoint()
	b.step(&"watch").collect(&"stolen_watch").goal(&"watch").closing(&"m14_watch")
	return b.done()


func places() -> Dictionary:
	var table: Dictionary = {
		&"noam_spot": spot("club", "steps").or_at(at(&"loc_club", Vector3(-3.0, 0.0, 1.0), 180.0)),
		&"street": pos(Vector3(1037.0, 0.0, 1622.0), 90.0),
		&"barber": pos(Vector3(1031.4, 0.16, 1617.7), 180.0),
		&"meir_post": pos(Vector3(1024.0, 0.16, 1618.0), 180.0),
		&"attic_door": spot("attic_st2", "stairs_top"),
		&"rafi_post": spot("attic_st2", "stairs_top", Vector3(0.5, 0.0, 0.5), 90.0),
		&"attic_in": spot("attic_st2", "attic", Vector3(1.4, 0.0, -0.8)),
		&"attic_light": spot("attic_st2", "attic", Vector3(-1.0, 2.2, 0.0)),
		&"bed": spot("attic_st2", "bed"),
		&"window": spot("attic_st2", "window", Vector3(0.0, 0.0, 0.9), 90.0),
		&"roof_start": spot("attic_st2", "roof_start"),
		&"roof_middle": spot("attic_st2", "roof_middle", Vector3(0.0, 0.0, 1.6)),
		&"plank_west": spot("attic_st2", "plank_end"),
		&"spill": spot("market_roofs", "s1_west", Vector3(4.5, 0.0, 0.0)),
		&"spill_2": spot("market_roofs", "n3_east", Vector3(-6.0, 0.0, -0.3)),
		&"last_stand": spot("market_roofs", "dead_end", Vector3(0.0, 0.0, 0.0), -90.0),
		&"meir_foot": spot("market_roofs", "escape_foot", Vector3(1.6, 0.0, 0.8), 90.0),
		&"raam_foot": spot("market_roofs", "escape_foot", Vector3(0.6, 0.0, -0.8), 90.0),
		# Meir's round: Street 2 west, back, and up the tailors' street through the gate.
		&"meir_car": pos(Vector3(1017.0, 0.0, 1622.6), 90.0),
		&"meir_1": pos(Vector3(985.0, 0.0, 1623.6)),
		&"meir_2": pos(Vector3(916.0, 0.0, 1623.6), 90.0),
		&"meir_3": pos(Vector3(924.0, 0.0, 1630.2)),
		&"meir_4": pos(Vector3(980.0, 0.0, 1630.6), -90.0),
		&"meir_5": pos(Vector3(991.6, 0.0, 1614.0)),
		&"meir_6": pos(Vector3(991.6, 0.0, 1566.0)),
	}
	for id: StringName in ROOF_SPOTS:
		table[id] = spot("market_roofs", String(id))
	return table


func cast() -> Array[CastEntry]:
	return [
		partner(&"rafi"),
		partner(&"meir"),
		person(&"barber", &"barber", &"shopkeeper").looks_at(&"player").to(&"stairs"),
		vehicle(&"meir_car", &"meir_car", &"unmarked_car").colored(UNMARKED_GREY),
		suspect(&"collector", &"window", &"tall_collector").from(&"attic").calm().runs(WAY_FRONT).speed(SPEED_RUN).with({"stamina": 900.0}),
		prop(&"spill_1", &"spill", &"crate").on_call(),
		prop(&"spill_2", &"spill", &"crate").moved(Vector3(0.4, 0.0, 2.1)).turned(24.0).on_call(),
		prop(&"spill_3", &"spill_2", &"crate").turned(12.0).on_call(),
		area(&"at_glass", &"glass_south", 8.5).during([&"roofs"]),
		area(&"at_north", &"n4_east", 6.5).during([&"glass"]),
		area(&"at_end", &"dead_end", 8.0).during([&"river"]),
		item(&"stolen_watch", &"last_stand", &"watch").on_call(),
	]


func on_start() -> void:
	_is_on_his_way = false


func on_step(step_id: StringName) -> void:
	match step_id:
		&"stairs":
			_posts()
		&"attic":
			_posts()
			stage.put(&"rafi", &"rafi_post")
		&"window":
			stage.order(&"rafi", Partner.ORDER_HOLD)
			stage.after(HEAD_START_S, _jump_out)
		&"roofs":
			_meir_drives(&"meir_car", MEIR_WEST)
			_goes_on(&"roof_start", _rest(WAY_FRONT, 1))
		&"glass":
			_meir_drives(&"meir_2", MEIR_BACK)
			_goes_on(&"glass_north", _rest(WAY_GLASS, 1))
		&"river":
			_meir_drives(&"meir_4", _rest(MEIR_BACK, 2))
			_goes_on(&"n3_west", _rest(WAY_RIVER, 1))
		&"cuff":
			if _is_at_end():
				_meir_waits_below()
			if not _is_on_his_way:
				# Back from a save: he sits where the officer had him.
				stage.put(&"collector", _nearest_spot(world.get_player_position()))
				stage.wake(&"collector", &"surrender")
		&"breath":
			stage.bring(&"rafi", 7.0)
			stage.order(&"rafi", Partner.ORDER_GUARD, &"", &"collector")
		&"watch":
			_drop_watch()


## Rafi comes along to the attic door, Meir waits on the street with the car.
func _posts() -> void:
	stage.order(&"rafi", Partner.ORDER_FOLLOW)
	stage.put(&"meir", &"meir_post")
	stage.order(&"meir", Partner.ORDER_HOLD)
	stage.dog().stay()


func _jump_out() -> void:
	if not _is_on_his_way:
		_run(WAY_FRONT)


## After a load or a retry he stands at a place in front of the officer and runs on from there.
func _goes_on(place: StringName, way: Array[StringName]) -> void:
	if _is_on_his_way:
		return
	stage.put(&"collector", place)
	_run(way)


## He runs along these places, then over the rest of his way.
func _run(way: Array[StringName]) -> void:
	_is_on_his_way = true
	var whole: Array[StringName] = way.duplicate()
	if way[-1] == &"glass_south":
		whole.append_array(WAY_GLASS)
	if way[-1] != &"dead_end":
		whole.append_array(WAY_RIVER)
	stage.run(&"collector", whole)


static func _rest(way: Array[StringName], from: int) -> Array[StringName]:
	return way.slice(from)


func _meir_drives(from: StringName, way: Array[StringName]) -> void:
	var car: Node3D = stage.actor(&"meir_car")
	var meir: Partner = world.people.meir
	if car == null:
		return
	if not _is_on_his_way and from != &"meir_car":
		_put_car(from)
	if meir.vehicle == null:
		meir.give_order(Partner.ORDER_BOARD, car.global_position, car)
	stage.dog().place_at(stage.place(&"raam_foot"))
	stage.dog().stay()
	var points: Array[Vector3] = []
	for id: StringName in way:
		points.append(stage.place_position(id))
	stage.vehicles.drive_route(&"meir_car", points, 38.0)


func on_event(event_id: StringName, subject_id: StringName) -> void:
	match event_id:
		&"route_point":
			_he_passes(StringName(String(subject_id).get_slice(":", 1)))
		&"glass_cracked":
			if not bool(vars.get("warned_glass", false)):
				vars["warned_glass"] = true
				stage.dialogue(&"m14_cracks", true)
		&"radio_command":
			if String(subject_id).begins_with("meir:") and _is_chasing() and not bool(vars.get("team", false)):
				vars["team"] = true
				stage.report(&"meir_blocks")
				stage.dialogue(&"m14_team", true)


func _he_passes(place: StringName) -> void:
	if CALLS.has(place):
		stage.dialogue(CALLS[place] as StringName, true)
	match place:
		&"s1_west":
			# He throws down what stands in his way.
			stage.spawn(&"spill_1")
			stage.spawn(&"spill_2")
		&"n3_east":
			stage.spawn(&"spill_3")
		&"dead_end":
			vars["end"] = true
			_meir_waits_below()
			stage.wake(&"collector", &"surrender")
			stage.dialogue(&"m14_end", true)


## Under the only ladder: Meir, the car across the street, and Raam who looks up.
func _meir_waits_below() -> void:
	var meir: Partner = world.people.meir
	if meir.vehicle != null:
		meir.leave_vehicle()
	stage.vehicles.stop(&"meir_car")
	_put_car(&"meir_6")
	stage.put(&"meir", &"meir_foot")
	stage.order(&"meir", Partner.ORDER_HOLD)
	stage.dog().place_at(stage.place(&"raam_foot"))
	stage.dog().stay()


## A car drives along its +Z, a place looks along -Z.
func _put_car(place: StringName) -> void:
	var at_place: Transform3D = stage.place(place)
	stage.actor(&"meir_car").global_transform = Transform3D(at_place.basis.rotated(Vector3.UP, PI), at_place.origin + Vector3.UP * 0.05)


func _nearest_spot(point: Vector3) -> StringName:
	var best: StringName = ROOF_SPOTS[0]
	for id: StringName in ROOF_SPOTS:
		if stage.place_position(id).distance_to(point) < stage.place_position(best).distance_to(point):
			best = id
	return best


## The watch falls out of his pocket where they stand.
func _drop_watch() -> void:
	var suspect: Node3D = stage.actor(&"collector")
	stage.spawn(&"stolen_watch")
	var watch: Node3D = stage.actor(&"stolen_watch")
	if watch != null and suspect != null:
		watch.global_position = suspect.global_position + suspect.global_basis.x * 0.9


func on_tick(delta: float) -> void:
	_flash()
	if not _is_chasing():
		return
	var suspect: Suspect = stage.actor(&"collector") as Suspect
	if suspect == null or suspect.mode != Suspect.Mode.FLEE_FOOT:
		return
	var run_s: float = float(vars.get("run_s", 0.0)) + delta
	vars["run_s"] = run_s
	var gap: float = suspect.global_position.distance_to(world.get_player_position())
	var speed: float = SPEED_NEAR if gap < NEAR_M else (SPEED_RUN if gap < FAR_M else (SPEED_WAIT if gap < LOST_M else SPEED_LOOKS_BACK))
	if run_s > TIRED_AFTER_S:
		speed = minf(speed, SPEED_TIRED)
		if not bool(vars.get("tired", false)):
			vars["tired"] = true
			stage.dialogue(&"m14_tired", true)
	suspect.config["flee_speed"] = speed
	if world.player.limp_left_s > 0.0 and not bool(vars.get("fell", false)):
		vars["fell"] = true
		stage.dialogue(&"m14_fell", true)


## The lamps of Meir's car behind the grille.
func _flash() -> void:
	var car: StageCar = stage.actor(&"meir_car") as StageCar
	if car == null or car.body == null or car.body.model == null or not (_is_chasing() or MissionManager.get_current_step_id() == &"cuff"):
		return
	var on: bool = fmod(Time.get_ticks_msec() * 0.001 * BAR_HZ, 1.0) < 0.5
	car.body.model.set_bar(Vector4(1.0, 0.0, 0.0, 1.0) if on else Vector4(0.0, 1.0, 1.0, 0.0))


func _is_chasing() -> bool:
	return MissionManager.get_current_step_id() in [&"roofs", &"glass", &"river"]


func _is_at_end() -> bool:
	return bool(vars.get("end", false))


func on_end(_success: bool) -> void:
	for partner_id: StringName in [&"rafi", &"meir"]:
		stage.order(partner_id, Partner.ORDER_FOLLOW)
	stage.dog().follow(world.people.meir)


func variants() -> Array[StringName]:
	return [&"glass", &"fall"]


func autoplay(bot: MissionBot, step_id: StringName) -> bool:
	var is_caught: Callable = func() -> bool: return bot.step_over()
	match step_id:
		&"roofs":
			await bot.run_course(_plain(WAY_FRONT), is_caught)
		&"glass":
			if bot.variant == &"glass":
				await bot.run_course([&"glass_south", &"glass_north", &"n4_east"] as Array[StringName], is_caught)
			elif bot.variant == &"fall":
				await _fall_through(bot)
				await bot.run_course([&"n4_east"] as Array[StringName], is_caught)
			else:
				await bot.run_course(WAY_ROUND, is_caught)
		&"river":
			if bot.variant == &"fall":
				bot.command(&"meir", &"follow_me")
			await bot.run_course(_plain(WAY_RIVER), is_caught)
		_:
			return false
	return true


## Straight across the glass until it gives way, then up the ladder of the hall.
func _fall_through(bot: MissionBot) -> void:
	var pane: Vector3 = stage.place_position(&"glass_south") + Vector3(-2.8, 0.0, -8.0)
	bot.look_at(pane)
	var fell: Callable = func() -> bool: return bot.player.global_position.y < stage.place_position(&"glass_south").y - 2.5
	Input.action_press(&"move_forward")
	await bot.until(func() -> bool: return bool(fell.call()) or bot.player.global_position.distance_to(pane) < 0.6, 12.0)
	Input.action_release(&"move_forward")
	await bot.until(fell, 6.0)
	await bot.wait(1.5)


static func _plain(way: Array[StringName]) -> Array[StringName]:
	var plain: Array[StringName] = []
	for place_id: StringName in way:
		plain.append(StringName(String(place_id).trim_prefix("^")))
	return plain
