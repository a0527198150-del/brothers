extends MissionScript
## 1.6 "המסיבה של הכנופיה": Franco was invited tonight, and tells where. Across from the closed bowling hall there is an
## empty flat on floor 3: up the creaking stairs, no light, Rafi's directional microphone at the window. Men and cars
## arrive one after the other and are photographed; the last one is the man everybody waited for. His name is Marcus,
## and he says: the jewellery shop, on Tuesday. Who switches on his torch up there is seen from below.

const CREAK_MPS: float = 1.9
const CREAK_POINTS: int = -25
const LIGHT_POINTS: int = -25
const LIGHT_NOTICED_S: float = 0.7
const LIGHT_SEEN_S: float = 4.5
const ARRIVE_KMH: float = 24.0
const SECOND_CAR_S: float = 11.0
const ARRIVES_AT_LATEST_S: float = 24.0
## Small enough to need the zoom of the camera from up there.
const PLATE_M: float = 1.0
const LOT_Z: float = 2044.2
const LOT_Y: float = 0.16
const PARTY_OVER_S: float = 9.0
const STREET_7: float = 2037.0
const HALL: StringName = &"bowling_st7"
const FLAT: StringName = &"flat_st7"
const WINDOW_STEPS: Array[StringName] = [&"mic", &"faces", &"marcus", &"listen", &"who"]
const BEFORE_THE_DRIVE: Array[StringName] = [&"cell", &"press", &"tell", &"rafi"]
## What else the microphone finds between the hall and the street.
const OTHERS: Array[Dictionary] = [
	{"at": 0.12, "name": "MISSION_1_6_HEARD_FRIDGE"}, {"at": 0.4, "name": "MISSION_1_6_HEARD_MUSIC"}, {"at": 0.92, "name": "MISSION_1_6_HEARD_BALL"},
]
const LATE_OTHERS: Array[Dictionary] = [
	{"at": 0.1, "name": "MISSION_1_6_HEARD_MUSIC"}, {"at": 0.68, "name": "MISSION_1_6_HEARD_CAKE"}, {"at": 0.93, "name": "MISSION_1_6_HEARD_FRIDGE"},
]


func define(b: MissionBuilder) -> MissionData:
	b.in_district(SOUTH).reward(950, 1000).trust(5).night().weather(&"clear").peaceful().par(460.0)
	b.landmarks([HALL, FLAT]).gives([&"marcus_known", &"jewels_on_tuesday"])
	b.goal(&"lead").goal(&"flat").goal(&"faces").goal(&"marcus")
	b.bonus(&"cars", 150).done_when(&"photographed", "plate_", 5)
	b.bonus(&"quiet", 50).kept_unless(&"stairs_creaked").hidden()
	b.evidence(&"party_faces", &"snake", 6).evidence(&"party_plates", &"snake", 4, &"cars")

	b.step(&"cell").talk(&"franco").goal(&"lead")
	b.step(&"press").ask(&"franco").answer(&"book", &"", 25).answer(&"cake").answer(&"wait").goal(&"lead").no_checkpoint()
	b.step(&"tell").say(&"m16_tell").goal(&"lead")
	b.step(&"rafi").talk(&"rafi").goal(&"flat")
	b.step(&"drive").drive_to(&"street", 10.0).goal(&"flat").opening(&"m16_way")
	b.step(&"door").go_to(&"lobby", 2.2).goal(&"flat").opening(&"m16_posts")
	b.step(&"stairs").sneak_to(&"flat", 2.2).goal(&"flat")
	b.step(&"view").scene().goal(&"faces")
	b.step(&"mic").minigame_at(&"mic", &"microphone", {"talk": "m16_door", "at": 0.66, "drift": 0.0, "start": 0.05, "others": OTHERS}) \
			.goal(&"faces").fails_on(&"window_seen", "MISSION_1_6_FAIL_LIGHT")
	b.step(&"faces").photo(&"face_", 4).goal(&"faces").opening(&"m16_faces").fails_on(&"window_seen", "MISSION_1_6_FAIL_LIGHT").no_marker()
	b.step(&"marcus").photo(&"marcus").goal(&"marcus").opening(&"m16_last_car").fails_on(&"window_seen", "MISSION_1_6_FAIL_LIGHT").no_marker()
	b.step(&"listen").minigame_at(&"mic_again", &"microphone", {"talk": "m16_marcus", "at": 0.36, "drift": 0.13, "start": 0.7, "others": LATE_OTHERS,
			"notes": {1: "MISSION_1_6_NOTE_NAME", 5: "MISSION_1_6_NOTE_SHOP"}}).goal(&"marcus").fails_on(&"window_seen", "MISSION_1_6_FAIL_LIGHT")
	b.step(&"who").ask(&"rafi").answer(&"last", &"", 25).answer(&"door").answer(&"cake").goal(&"marcus").no_checkpoint()
	b.step(&"sure").say(&"m16_sure").goal(&"marcus")
	b.step(&"down").go_to(&"exit", 2.2).goal(&"marcus").opening(&"m16_down")
	return b.done()


func places() -> Dictionary:
	return {
		&"cell": at(&"loc_station_cells", Vector3(-1.9, 0.0, -3.5), 180.0),
		&"bars": at(&"loc_station_cells", Vector3(-1.9, 0.0, -1.7)),
		&"rafi_station": at(&"loc_station_room_staff_room", Vector3(0.6, 0.0, -1.4), 160.0),
		&"meir_station": at(&"loc_station_room_staff_room", Vector3(-1.2, 0.0, -2.0), 200.0),
		&"street": pos(Vector3(1587.0, 0.0, STREET_7 - 3.6), 90.0),
		# The house across: Meir and Raam in the lobby, the others upstairs.
		&"lobby": spot("flat_st7", "lobby"),
		&"exit": spot("flat_st7", "door"),
		&"meir_post": spot("flat_st7", "lobby", Vector3(1.0, 0.0, 2.2), 180.0),
		&"raam_post": spot("flat_st7", "lobby", Vector3(-0.2, 0.0, 2.4), 180.0),
		&"flat": spot("flat_st7", "flat"),
		&"window": spot("flat_st7", "window", Vector3(-0.25, 0.0, 0.3), 0.0),
		&"rafi_window": spot("flat_st7", "window_rafi", Vector3(-0.5, 0.0, -0.5), 0.0),
		&"door_in": spot("flat_st7", "flat", Vector3(0.6, 0.0, 0.2)),
		&"door_out": spot("flat_st7", "landing", Vector3(-0.5, 0.0, 0.6)),
		&"mic": spot("flat_st7", "window", Vector3(0.75, 0.0, 0.3), 0.0),
		# The hall: who stands before it, and where the cars stop.
		&"front": spot("bowling_st7", "street", Vector3(-4.0, 0.0, -4.0)),
		&"hall_door": spot("bowling_st7", "door"),
		&"face_1": spot("bowling_st7", "door", Vector3(-1.9, 0.0, 2.7), 170.0),
		&"face_2": spot("bowling_st7", "door", Vector3(1.6, 0.0, 2.8), -170.0),
		&"face_3": spot("bowling_st7", "door", Vector3(-4.6, 0.0, 3.6), 165.0),
		&"face_4": spot("bowling_st7", "door", Vector3(3.6, 0.0, 3.5), -160.0),
		&"marcus_at": spot("bowling_st7", "door", Vector3(-0.3, 0.0, 4.2), 180.0),
		&"lamp_door": spot("bowling_st7", "door", Vector3(-1.0, 3.9, 6.6)),
		&"lamp_lot": spot("bowling_st7", "car_4", Vector3(0.6, 4.4, 5.0)),
		&"lamp_far": spot("bowling_st7", "car_1", Vector3(1.4, 4.4, 5.0)),
		&"guest_1": spot("bowling_st7", "party_3"),
		&"guest_2": spot("bowling_st7", "party_4"),
		&"guest_3": spot("bowling_st7", "party_5"),
		&"guest_4": spot("bowling_st7", "inside", Vector3(-3.4, 0.0, -1.2), 90.0),
		&"arrive": pos(Vector3(1574.0, 0.0, STREET_7 + 3.6), -90.0),
		&"turn_3": spot("bowling_st7", "car_3", Vector3(1.6, 0.0, 9.6)),
		&"turn_4": spot("bowling_st7", "car_4", Vector3(1.6, 0.0, 9.6)),
		&"turn_5": spot("bowling_st7", "car_5", Vector3(1.6, 0.0, 9.6)),
		&"in_3": spot("bowling_st7", "car_3", Vector3(0.0, 0.0, 4.4)),
		&"in_4": spot("bowling_st7", "car_4", Vector3(0.0, 0.0, 4.4)),
		&"in_5": spot("bowling_st7", "car_5", Vector3(0.0, 0.0, 4.4)),
		&"car_1": spot("bowling_st7", "car_1"),
		&"car_2": spot("bowling_st7", "car_2"),
		&"car_3": spot("bowling_st7", "car_3"),
		&"car_4": spot("bowling_st7", "car_4"),
		&"car_5": spot("bowling_st7", "car_5"),
		&"plate_1": spot("bowling_st7", "car_1", Vector3(0.0, 0.6, 2.7)),
		&"plate_2": spot("bowling_st7", "car_2", Vector3(0.0, 0.6, 2.7)),
		&"plate_3": spot("bowling_st7", "car_3", Vector3(0.0, 0.6, 2.7)),
		&"plate_4": spot("bowling_st7", "car_4", Vector3(0.0, 0.6, 2.7)),
		&"plate_5": spot("bowling_st7", "car_5", Vector3(0.0, 0.6, 2.7)),
		&"out_3": spot("bowling_st7", "car_3", Vector3(1.5, 0.0, 1.4)),
		&"out_4": spot("bowling_st7", "car_4", Vector3(1.5, 0.0, 1.4)),
		&"out_5": spot("bowling_st7", "car_5", Vector3(1.5, 0.0, 1.4)),
	}


func cast() -> Array[CastEntry]:
	return [
		person(&"franco", &"cell", &"big_lou").to(&"tell"),
		partner(&"rafi", &"rafi_station").waits().to(&"rafi"),
		partner(&"meir", &"meir_station").waits().to(&"rafi"),
		prop(&"dish", &"mic", &"microphone_dish").solid(false).from(&"view"),
		use_point(&"mic", &"mic", "MISSION_1_6_PROMPT_MIC").moved(Vector3(0.0, 0.9, 0.0)).from(&"mic").to(&"mic"),
		use_point(&"mic_again", &"mic", "MISSION_1_6_PROMPT_MIC").moved(Vector3(0.0, 0.9, 0.0)).from(&"listen").to(&"listen"),
		person(&"face_1", &"face_1", &"snake_man").from(&"drive"),
		person(&"face_2", &"face_2", &"snake_man").from(&"drive"),
		person(&"face_3", &"out_3", &"snake_man").from(&"faces").on_call(),
		person(&"face_4", &"out_4", &"snake_man").from(&"faces").on_call(),
		person(&"marcus", &"out_5", &"marcus").from(&"marcus").on_call(),
		person(&"guest_1", &"guest_1", &"snake_man").from(&"drive").walks([&"guest_1", &"guest_4"] as Array[StringName], true, 4.0),
		person(&"guest_2", &"guest_2", &"snake_man").from(&"drive"),
		person(&"guest_3", &"guest_3", &"snake_man").from(&"drive"),
		lamp(&"lamp_door", &"lamp_door", 17.0).with({"energy": 11.0, "bulb": false}).from(&"drive"),
		lamp(&"lamp_lot", &"lamp_lot", 16.0).with({"energy": 6.0, "bulb": false}).from(&"drive"),
		lamp(&"lamp_far", &"lamp_far", 15.0).with({"energy": 5.0, "bulb": false}).from(&"drive"),
		lamp(&"moon", &"window", 5.0).moved(Vector3(0.0, 3.1, 1.4)).with({"energy": 0.7, "bulb": false, "color": Color(0.55, 0.66, 1.0)}).from(&"stairs").to(&"down"),
		vehicle(&"car_1", &"car_1", &"pickup").colored(Color(0.42, 0.16, 0.1)).from(&"drive"),
		vehicle(&"car_2", &"car_2", &"sedan").colored(Color(0.5, 0.48, 0.38)).from(&"drive"),
		vehicle(&"car_3", &"arrive", &"sedan").colored(Color(0.16, 0.25, 0.36)).from(&"faces").on_call(),
		vehicle(&"car_4", &"arrive", &"van").colored(Color(0.62, 0.62, 0.58)).from(&"faces").on_call(),
		vehicle(&"car_5", &"arrive", &"sedan").colored(Color(0.03, 0.03, 0.035)).from(&"marcus").on_call(),
		photo_target(&"plate_1", &"plate_1", PLATE_M).from(&"view"),
		photo_target(&"plate_2", &"plate_2", PLATE_M).from(&"view"),
		photo_target(&"plate_3", &"plate_3", PLATE_M).from(&"faces").on_call(),
		photo_target(&"plate_4", &"plate_4", PLATE_M).from(&"faces").on_call(),
		photo_target(&"plate_5", &"plate_5", PLATE_M).from(&"marcus").on_call(),
	]


func shots(_scene_id: StringName) -> Array[SceneShot]:
	return [
		shot(&"window", &"front", 5.0).from(Vector3(-0.1, 1.75, 0.0)).at(Vector3(6.0, 0.4, 0.0)).moves_to(Vector3(-0.2, 1.7, 0.35)).lens(58.0).says(&"m16_view"),
	]


func on_step(step_id: StringName) -> void:
	if not BEFORE_THE_DRIVE.has(step_id) and step_id != &"down":
		stage.set_landmark(HALL, &"party", true)
		stage.set_landmark(FLAT, &"lights:living", "off")
		stage.set_landmark(FLAT, &"lights:bedroom", "off")
	match step_id:
		&"cell":
			stage.fetch_car()
		&"drive":
			stage.order(&"rafi", Partner.ORDER_FOLLOW)
			stage.order(&"meir", Partner.ORDER_FOLLOW)
		&"stairs":
			_wait_below()
			_listen_to_the_stairs()
		&"view", &"mic", &"faces", &"marcus", &"listen", &"who", &"sure":
			_at_the_window(step_id)
		&"down":
			_party_ends()


## Meir and Raam keep the entrance of the house.
func _wait_below() -> void:
	stage.put(&"meir", &"meir_post")
	stage.order(&"meir", Partner.ORDER_HOLD)
	stage.dog().place_at(stage.place(&"raam_post"))
	stage.dog().stay()


func _listen_to_the_stairs() -> void:
	var house: Node3D = stage.landmark(FLAT)
	if house != null and house.has_signal(&"creaked") and not house.is_connected(&"creaked", _on_creak):
		house.connect(&"creaked", _on_creak)


## Rafi at the side of the window; after a load everybody who came already stands in his place again.
func _at_the_window(step_id: StringName) -> void:
	vars["light_s"] = 0.0
	if stage.is_restored():
		_wait_below()
		if stage.combat.is_there():
			stage.combat.gear.call(&"set_torch", false)
	var rafi: Node3D = stage.actor(&"rafi")
	if rafi != null and rafi.global_position.distance_to(stage.place_position(&"rafi_window")) > 1.5:
		stage.put(&"rafi", &"rafi_window")
	stage.order(&"rafi", Partner.ORDER_HOLD)
	var came: int = 5 if step_id in [&"listen", &"who", &"sure"] else 4 if step_id == &"marcus" else 0
	for number: int in [3, 4, 5]:
		if number <= came or bool(vars.get("parked_%d" % number, false)):
			_stands_there(number)
	match step_id:
		&"faces":
			_drives_up(3)
			stage.after(SECOND_CAR_S, _drives_up.bind(4))
		&"marcus":
			_drives_up(5)


func _guest_of(number: int) -> StringName:
	return &"marcus" if number == 5 else StringName("face_%d" % number)


## A car comes along Street 7 and turns into its place before the hall.
func _drives_up(number: int) -> void:
	if bool(vars.get("parked_%d" % number, false)):
		return
	var car: StringName = StringName("car_%d" % number)
	if stage.actor(car) == null:
		stage.spawn(car)
	var way: Array[Vector3] = []
	for point: String in ["turn_%d", "in_%d", "car_%d"]:
		way.append(stage.place_position(StringName(point % number)))
	stage.vehicles.drive_route(car, way, ARRIVE_KMH)
	stage.after(ARRIVES_AT_LATEST_S, _parked.bind(number))


## It stands: its man gets out and walks to the door.
func _parked(number: int) -> void:
	if bool(vars.get("parked_%d" % number, false)):
		return
	vars["parked_%d" % number] = true
	var car: StringName = StringName("car_%d" % number)
	stage.put(car, car)
	stage.spawn(StringName("plate_%d" % number))
	var guest: StringName = _guest_of(number)
	stage.spawn(guest)
	KitServices.play_at(world, "res://audio/sfx/car_door_close.wav", stage.place_position(car), 60.0)
	stage.send(guest, [&"marcus_at" if number == 5 else guest] as Array[StringName])


func _stands_there(number: int) -> void:
	var car: StringName = StringName("car_%d" % number)
	var guest: StringName = _guest_of(number)
	vars["parked_%d" % number] = true
	var is_new: bool = stage.actor(guest) == null
	for id: StringName in [car, StringName("plate_%d" % number), guest]:
		if stage.actor(id) == null:
			stage.spawn(id)
	if stage.actor(car).global_position.distance_to(stage.place_position(car)) > 1.0:
		stage.put(car, car)
	var post: StringName = &"marcus_at" if number == 5 else guest
	if (is_new or stage.is_restored()) and stage.actor(guest).global_position.distance_to(stage.place_position(post)) > 1.0:
		stage.put(guest, post)


## The men go in, and across the street the lights go out.
func _party_ends() -> void:
	stage.order(&"rafi", Partner.ORDER_FOLLOW)
	if stage.is_restored():
		_wait_below()
	for id: StringName in [&"marcus", &"face_1", &"face_2", &"face_3", &"face_4"]:
		if stage.actor(id) != null:
			stage.leave(id, [&"hall_door"] as Array[StringName])
	stage.after(PARTY_OVER_S, _lights_out)


func _lights_out() -> void:
	stage.set_landmark(HALL, &"party", false)
	for id: StringName in [&"lamp_door", &"lamp_lot", &"lamp_far"]:
		stage.set_light(id, false)


func on_event(event_id: StringName, subject_id: StringName) -> void:
	match event_id:
		&"drive_done":
			var car: String = String(subject_id)
			if car in ["car_3", "car_4", "car_5"]:
				_parked(car.right(1).to_int())
		&"walk_done":
			var who: StagePerson = stage.actor(subject_id) as StagePerson
			if who != null and MissionManager.get_current_step_id() != &"down" and subject_id in [&"face_3", &"face_4", &"marcus"]:
				who.set_facing_yaw(stage.place(&"marcus_at" if subject_id == &"marcus" else subject_id).basis.get_euler().y)
				if subject_id == &"marcus":
					_all_look_at_him()


func _all_look_at_him() -> void:
	for id: StringName in [&"face_1", &"face_2"]:
		(stage.actor(id) as StagePerson).face_point(stage.place_position(&"marcus_at"))


## A loose board on the stairs: only who hurries steps on it like that.
func _on_creak(_storey: int) -> void:
	if MissionManager.get_current_step_id() != &"stairs" or world.player.crouching or stage.player_speed() < CREAK_MPS or world.get_player_position().y < 1.0:
		return
	var count: int = int(vars.get("creaks", 0)) + 1
	vars["creaks"] = count
	match count:
		1:
			stage.report(&"stairs_creaked")
			stage.dialogue(&"m16_creak")
		2:
			stage.score(CREAK_POINTS, "MISSION_1_6_SCORE_CREAK")
			stage.dialogue(&"m16_cat")


func on_tick(delta: float) -> void:
	for number: int in [3, 4, 5]:
		# The kerb of the parking lot.
		var car: Node3D = stage.actor(StringName("car_%d" % number))
		if car != null:
			car.global_position.y = move_toward(car.global_position.y, LOT_Y if car.global_position.z > LOT_Z else 0.0, delta * 0.4)
	if WINDOW_STEPS.has(MissionManager.get_current_step_id()):
		_watch_the_light(delta)


## A torch in the dark window: somebody down there looks up. Off again quickly, and it was only a reflection.
func _watch_the_light(delta: float) -> void:
	var before: float = float(vars.get("light_s", 0.0))
	if stage.is_flashlight_on():
		var now: float = before + delta
		vars["light_s"] = now
		if before < LIGHT_NOTICED_S and now >= LIGHT_NOTICED_S:
			stage.dialogue(&"m16_light")
			(stage.actor(&"face_1") as StagePerson).face_point(stage.place_position(&"window"))
		elif before < LIGHT_SEEN_S and now >= LIGHT_SEEN_S:
			stage.report(&"window_seen")
		return
	vars["light_s"] = 0.0
	if before >= LIGHT_NOTICED_S and before < LIGHT_SEEN_S:
		vars["light_seen"] = true
		stage.score(LIGHT_POINTS, "MISSION_1_6_SCORE_LIGHT")
		stage.dialogue(&"m16_light_off")
		(stage.actor(&"face_1") as StagePerson).set_facing_yaw(stage.place(&"face_1").basis.get_euler().y)


func on_end(_success: bool) -> void:
	stage.set_landmark(HALL, &"party", false)
	for partner_id: StringName in [&"rafi", &"meir"]:
		stage.order(partner_id, Partner.ORDER_FOLLOW)
	stage.dog().follow(world.people.meir)


func variants() -> Array[StringName]:
	return [&"light", &"caught", &"creak"]


func autoplay(bot: MissionBot, step_id: StringName) -> bool:
	match step_id:
		&"cell":
			await bot.walk_to_place(&"bars", 0.5)
			await bot.press_at(stage.place_position(&"cell"))
			return true
		&"stairs":
			await bot.walk_to(stage.place_position(&"flat"), 1.5, true, bot.variant != &"creak")
			return true
		&"faces":
			await bot.walk_to_place(&"window", 0.25, false)
			if bot.variant == &"caught" and not bot.has_meta(&"was_caught"):
				bot.set_meta(&"was_caught", true)
				bot.may_fail = 1
				await bot.press_action(&"flashlight")
				await bot.wait(LIGHT_SEEN_S + 1.0)
				return true
			if bot.variant == &"light":
				await bot.press_action(&"flashlight")
				await bot.wait(1.6)
				await bot.press_action(&"flashlight")
				await bot.wait(1.0)
			for number: int in [1, 2, 3, 4]:
				var plate: StringName = StringName("plate_%d" % number)
				await bot.until(func() -> bool: return stage.actor(plate) != null, ARRIVES_AT_LATEST_S + SECOND_CAR_S)
				if bot.variant != &"creak":
					await bot.photo_from_here(plate)
				await bot.wait(3.0 if number > 2 else 0.2)
				await bot.photo_from_here(StringName("face_%d" % number))
			return true
		&"marcus":
			await bot.walk_to_place(&"window", 0.25, false)
			await bot.until(func() -> bool: return stage.actor(&"plate_5") != null, ARRIVES_AT_LATEST_S)
			if bot.variant != &"creak":
				await bot.photo_from_here(&"plate_5")
			await bot.wait(3.0)
			await bot.photo_from_here(&"marcus")
			return true
		&"down":
			await bot.walk_to_place(&"door_in", 0.4, false)
			await bot.walk_to_place(&"door_out", 0.4, false)
		&"who":
			bot.answers[&"who"] = &"door" if bot.variant == &"creak" else &"last"
	return false
