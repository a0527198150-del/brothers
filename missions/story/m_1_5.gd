extends MissionScript
## 1.5 "חנות המשכון": the tall collector sits in the cell and talks: his watches went to Franco. In plain clothes, with a
## watch of Rafi's that has a mark inside, the player sells it without a question asked, is shown the shelf in the back
## and compares its numbers with the list of complaints. Then he gives the sign; Franco runs for the book of his
## purchases and wants to drown it in the sink. Every owner gets his thing back, and says thank you himself.

const DROWN_S: float = 15.0
const WET_POINTS: int = -100
const SUSPECT_POINTS: int = -25
const RUN_SPEED: float = 5.0
## So near to him at the sink he gives up.
const CAUGHT_M: float = 2.6
const BAR_HZ: float = 2.2
const ENOUGH: int = 3
const UNMARKED_GREY: Color = Color(0.32, 0.35, 0.39)
const DEALER: StringName = &"dealer"
const TO_THE_SINK: Array[StringName] = [&"goods_door", &"till", &"wash_door", &"wash", &"sink"]
## What stands on the shelf. The numbers that are not on the list look alike; the camera has no complaint yet (spy_3).
const GOODS: Array[Dictionary] = [
	{"id": "watch", "kind": "pocket_watch", "serial": "3071", "listed": true, "name": "MISSION_1_5_THING_WATCH", "owner": "MISSION_1_5_OWNER_WATCH"},
	{"id": "radio_2", "kind": "radio", "serial": "7720", "listed": false, "name": "MISSION_1_5_THING_RADIO", "owner": ""},
	{"id": "drill", "kind": "drill", "serial": "8824", "listed": true, "name": "MISSION_1_5_THING_DRILL", "owner": "MISSION_1_5_OWNER_DRILL"},
	{"id": "camera", "kind": "camera", "serial": "1188", "listed": false, "name": "MISSION_1_5_THING_CAMERA", "owner": ""},
	{"id": "trumpet", "kind": "trumpet", "serial": "5518", "listed": true, "name": "MISSION_1_5_THING_TRUMPET", "owner": "MISSION_1_5_OWNER_TRUMPET"},
	{"id": "laptop", "kind": "laptop", "serial": "6630", "listed": true, "name": "MISSION_1_5_THING_LAPTOP", "owner": "MISSION_1_5_OWNER_LAPTOP"},
	{"id": "drill_2", "kind": "drill", "serial": "8842", "listed": false, "name": "MISSION_1_5_THING_DRILL", "owner": ""},
	{"id": "radio", "kind": "radio", "serial": "7702", "listed": true, "name": "MISSION_1_5_THING_RADIO", "owner": "MISSION_1_5_OWNER_RADIO"},
	{"id": "watch_2", "kind": "pocket_watch", "serial": "3017", "listed": false, "name": "MISSION_1_5_THING_WATCH", "owner": ""},
	{"id": "glasses", "kind": "field_glasses", "serial": "1946", "listed": true, "name": "MISSION_1_5_THING_GLASSES", "owner": "MISSION_1_5_OWNER_GLASSES"},
]


func define(b: MissionBuilder) -> MissionData:
	b.in_district(MARKET).reward(950, 1000).trust(5).arrest().hours(9.0, 17.0).weather(&"clear").par(420.0)
	b.landmarks([&"pawn_shop"]).gives([&"unlock_partner_rafi_2", &"camera_without_owner"])
	b.goal(&"lead").goal(&"sell").goal(&"goods").goal(&"franco")
	b.bonus(&"all_six", 150).done_when(&"item_matched", "", 6)
	b.bonus(&"dry", 0).kept_unless(&"book_got_wet").hidden()
	b.evidence(&"franco_book", &"snake", 6).evidence(&"franco_book_whole", &"snake", 4, &"dry")

	b.step(&"cell").talk(&"collector").goal(&"lead")
	b.step(&"press").ask(&"collector").answer(&"stamp", &"", 25).answer(&"others").answer(&"water").goal(&"lead").no_checkpoint()
	b.step(&"confess").say(&"m15_confess").goal(&"lead")
	b.step(&"rafi").talk(&"rafi").goal(&"sell")
	b.step(&"clothes").use(&"wardrobe").goal(&"sell")
	b.step(&"drive").drive_to(&"street", 12.0).goal(&"sell").opening(&"m15_way")
	b.step(&"door").go_to(&"door", 1.8).goal(&"sell").opening(&"m15_posts").on_radio()
	b.step(&"enter").go_to(&"customer", 1.6).goal(&"sell").no_checkpoint()
	b.step(&"franco").talk(DEALER).goal(&"sell").no_checkpoint()
	b.step(&"price").ask(DEALER).answer(&"matter", &"bought", 25).answer(&"found", &"bought").answer(&"receipt", &"doubt").goal(&"sell").no_checkpoint()
	b.step(&"doubt").say(&"m15_doubt").then(&"price").goal(&"sell").no_checkpoint()
	b.step(&"bought").say(&"m15_bought").goal(&"sell")
	b.step(&"follow").go_to(&"shelf", 1.8).goal(&"goods")
	b.step(&"goods").minigame_at(&"shelf_point", &"serials", {"items": GOODS, "enough": ENOUGH}).goal(&"goods")
	b.step(&"sign").say(&"m15_sign").goal(&"franco")
	b.step(&"sink").arrest(&"franco").goal(&"franco").limit(DROWN_S, "MISSION_1_5_FAIL_BOOK").on_fail(&"wet").context(&"chase").then(&"book").no_checkpoint()
	b.step(&"wet").say(&"m15_wet").goal(&"franco").score(WET_POINTS, "MISSION_1_5_SCORE_WET").no_checkpoint()
	b.step(&"cuff").arrest(&"franco").goal(&"franco").no_checkpoint()
	b.step(&"book").collect(&"franco_book").goal(&"franco").closing(&"m15_book")
	b.step(&"owners").scene()
	return b.done()


func places() -> Dictionary:
	return {
		&"cell": at(&"loc_station_cells", Vector3(-1.9, 0.0, -3.5), 180.0),
		&"bars": at(&"loc_station_cells", Vector3(-1.9, 0.0, -1.7)),
		&"rafi_station": at(&"loc_station_room_staff_room", Vector3(0.6, 0.0, -1.4), 160.0),
		&"meir_station": at(&"loc_station_room_staff_room", Vector3(-1.2, 0.0, -2.0), 200.0),
		&"wardrobe": at(&"loc_station_room_staff_room", Vector3(3.3, 0.0, -2.6), -90.0),
		&"street": pos(Vector3(516.0, 0.0, 1952.0), 90.0),
		&"door": spot("pawn_shop", "door"),
		&"customer": spot("pawn_shop", "customer"),
		&"seller": spot("pawn_shop", "seller", Vector3.ZERO, 180.0),
		&"till": spot("pawn_shop", "till"),
		&"passage": spot("pawn_shop", "passage"),
		&"goods_door": spot("pawn_shop", "goods_door"),
		&"goods_in": spot("pawn_shop", "goods_in"),
		&"shelf": spot("pawn_shop", "shelf"),
		&"shelf_front": spot("pawn_shop", "shelf", Vector3(0.0, 1.1, -0.9), 180.0),
		&"host": spot("pawn_shop", "goods_host", Vector3.ZERO, 70.0),
		&"wash_door": spot("pawn_shop", "wash_door"),
		&"wash": spot("pawn_shop", "wash"),
		&"sink": spot("pawn_shop", "sink", Vector3.ZERO, 90.0),
		&"book": spot("pawn_shop", "sink", Vector3(-0.72, 0.9, 0.0), 90.0),
		&"rafi_post": pos(Vector3(505.0, 0.16, 1963.4), 0.0),
		&"meir_post": spot("pawn_shop", "back_door", Vector3(1.0, 0.0, -0.6), 0.0),
		&"raam_post": spot("pawn_shop", "back_door", Vector3(-0.4, 0.0, -0.8), 0.0),
		&"car_far": pos(Vector3(590.0, 0.0, 1951.6), 90.0),
		&"car_near": pos(Vector3(507.0, 0.0, 1951.6), 90.0),
		# The lobby on the next morning.
		&"desk": at(&"loc_station_room_lobby", Vector3(0.0, 0.0, 0.6), 180.0),
		&"owner_1": at(&"loc_station_room_lobby", Vector3(-2.4, 0.0, 0.9), -15.0),
		&"owner_2": at(&"loc_station_room_lobby", Vector3(-0.8, 0.0, 1.5), 0.0),
		&"owner_3": at(&"loc_station_room_lobby", Vector3(1.0, 0.0, 0.4), 15.0),
		&"lobby": at(&"loc_station_room_lobby"),
	}


func cast() -> Array[CastEntry]:
	return [
		person(&"collector", &"cell", &"tall_collector").to(&"confess"),
		partner(&"rafi", &"rafi_station").waits().to(&"clothes"),
		partner(&"meir", &"meir_station").waits().to(&"clothes"),
		use_point(&"wardrobe", &"wardrobe", "MISSION_1_5_PROMPT_CLOTHES", 1.5).with({"model": &"cabinet"}).to(&"clothes"),
		person(DEALER, &"seller", &"big_lou").looks_at(&"player").from(&"drive").to(&"goods"),
		use_point(&"shelf_point", &"shelf_front", "MISSION_1_5_PROMPT_SHELF").from(&"goods").to(&"goods"),
		suspect(&"franco", &"goods_in", &"big_lou").from(&"sign").calm().speed(RUN_SPEED).runs(TO_THE_SINK)
				.with({"stamina": 900.0, "arrest_info": {"interrogation": "franco", "charges": ["theft"]}}),
		vehicle(&"police_in", &"car_far", &"unmarked_car").colored(UNMARKED_GREY).from(&"sign"),
		item(&"franco_book", &"book", &"notebook").from(&"sink").to(&"book"),
		person(&"owner_watch", &"owner_1", &"old_watchmaker").during([&"owners"]),
		person(&"owner_trumpet", &"owner_2", &"musician").during([&"owners"]),
		person(&"owner_drill", &"owner_3", &"carpenter").during([&"owners"]),
	]


func shots(_scene_id: StringName) -> Array[SceneShot]:
	return [
		shot(&"owner_1", &"owner_watch", 3.6).from(Vector3(1.3, 1.65, -2.2)).at(Vector3(0.0, 1.45, 0.0)).moves_to(Vector3(1.1, 1.62, -1.8)).lens(40.0)
				.title("MISSION_1_5_SCENE_TITLE", "MISSION_1_5_SCENE_SUB").fades_in().says(&"m15_owner_watch"),
		shot(&"owner_3", &"owner_drill", 3.0).from(Vector3(-1.2, 1.7, -2.0)).at(Vector3(0.0, 1.45, 0.0)).moves_to(Vector3(-1.0, 1.66, -1.7)).lens(40.0).says(&"m15_owner_drill"),
		shot(&"owner_2", &"owner_trumpet", 3.4).from(Vector3(0.7, 1.6, -1.9)).at(Vector3(0.0, 1.5, 0.0)).moves_to(Vector3(0.5, 1.6, -1.6)).lens(38.0).says(&"m15_owner_trumpet"),
	]


func on_step(step_id: StringName) -> void:
	match step_id:
		&"cell":
			stage.fetch_car()
		&"drive":
			stage.plain_clothes()
			stage.order(&"rafi", Partner.ORDER_FOLLOW)
			stage.order(&"meir", Partner.ORDER_FOLLOW)
		&"door", &"enter", &"franco", &"bought":
			_posts()
		&"follow":
			_shows_the_back()
		&"goods":
			stage.put(DEALER, &"host")
		&"sign":
			stage.vehicles.drive_route(&"police_in", [stage.place_position(&"car_near")] as Array[Vector3], 42.0)
		&"sink":
			vars["at_sink"] = false
			stage.run(&"franco", TO_THE_SINK)
			stage.dialogue(&"m15_run")
		&"wet":
			stage.wake(&"franco", &"surrender")
		&"book":
			_book_fell()
			stage.bring(&"rafi", 6.0)


## Rafi across the street, Meir and Raam at the back door: nobody leaves this shop by mistake.
func _posts() -> void:
	stage.put(&"rafi", &"rafi_post")
	stage.order(&"rafi", Partner.ORDER_HOLD)
	stage.put(&"meir", &"meir_post")
	stage.order(&"meir", Partner.ORDER_HOLD)
	stage.dog().place_at(stage.place(&"raam_post"))
	stage.dog().stay()


## Franco goes ahead through the passage of his counter into the room behind.
func _shows_the_back() -> void:
	stage.set_landmark(&"pawn_shop", &"door:goods", "open")
	stage.send(DEALER, [&"goods_door", &"goods_in", &"host"])


func on_event(event_id: StringName, subject_id: StringName) -> void:
	match event_id:
		&"dealer_suspects":
			stage.score(SUSPECT_POINTS, "MISSION_1_5_SCORE_LOOKED")
		&"route_point":
			if subject_id == &"franco:sink":
				_drowns_it()


## He stands at the sink with the book under the tap until somebody stops him.
func _drowns_it() -> void:
	var franco: Suspect = stage.actor(&"franco") as Suspect
	if franco == null or not franco.is_at_large():
		return
	vars["at_sink"] = true
	var at_the_tap: Vector3 = stage.place_position(&"sink")
	franco.flee_point_provider = func(_from: Vector3, _threat: Vector3) -> Vector3: return at_the_tap
	franco.knows_his_way = true
	franco.face_point(stage.place_position(&"book"))
	stage.dialogue(&"m15_tap")


## He was stopped on the way: the book lies where he let it go.
func _book_fell() -> void:
	var franco: Node3D = stage.actor(&"franco")
	var book: Node3D = stage.actor(&"franco_book")
	if bool(vars.get("at_sink", false)) or franco == null or book == null:
		return
	book.global_position = franco.global_position + franco.global_basis.x * 0.8


func on_step_done(step_id: StringName) -> void:
	if step_id == &"wet":
		stage.report(&"book_got_wet")


func on_tick(_delta: float) -> void:
	var franco: Suspect = stage.actor(&"franco") as Suspect
	if franco != null and bool(vars.get("at_sink", false)) and MissionManager.get_current_step_id() == &"sink" \
			and franco.mode == Suspect.Mode.FLEE_FOOT and franco.global_position.distance_to(world.get_player_position()) < CAUGHT_M:
		stage.wake(&"franco", &"surrender")
	var car: StageCar = stage.actor(&"police_in") as StageCar
	if car == null or car.body == null or car.body.model == null:
		return
	var on: bool = fmod(Time.get_ticks_msec() * 0.001 * BAR_HZ, 1.0) < 0.5
	car.body.model.set_bar(Vector4(1.0, 0.0, 0.0, 1.0) if on else Vector4(0.0, 1.0, 1.0, 0.0))


func on_end(_success: bool) -> void:
	for partner_id: StringName in [&"rafi", &"meir"]:
		stage.order(partner_id, Partner.ORDER_FOLLOW)
	stage.dog().follow(world.people.meir)


func variants() -> Array[StringName]:
	return [&"three", &"wet", &"late"]


func autoplay(bot: MissionBot, step_id: StringName) -> bool:
	match step_id:
		&"cell":
			# Through the bars.
			await bot.walk_to_place(&"bars", 0.5)
			await bot.press_at(stage.place_position(&"cell"))
			return true
		&"price":
			# The first time a wrong word, then a better one.
			bot.answers[&"price"] = &"receipt" if bot.variant == &"three" and not bool(vars.get("tried", false)) else &"matter"
			vars["tried"] = true
		&"goods":
			if bot.variant == &"three":
				await bot.use(&"shelf_point")
				await bot.frames(4)
				var game: SerialsMinigame = stage.get_minigame() as SerialsMinigame
				if game == null:
					return false
				game.choose(1)
				while game.found.size() < ENOUGH:
					game.solve_step()
					await bot.frames(3)
				game.leave()
				return true
		&"sink":
			if bot.variant == &"late":
				# He gets to the sink; one can still stop him there.
				await bot.until(func() -> bool: return bool(vars.get("at_sink", false)), DROWN_S)
			elif bot.variant == &"wet":
				await bot.wait(DROWN_S + 1.0)
				return true
	return false
