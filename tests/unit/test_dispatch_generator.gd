extends TestCase
## Dispatch call generator: the 24 call types of partC and the 8 older ones, same seed -> same calls, weights by rank / crime tier /
## hour, places (lots, fronts, streets, Shalom's place lines), XP and money ranges, call rate.

const SETTINGS_PATH: String = "res://data/dispatch/dispatch_settings.tres"
const LAYOUT_PATH: String = "res://data/districts/layout/south_quarter_layout.tres"
## The table of partC, "24 call types", by its number.
const PLAN_IDS: Array[StringName] = [&"shoplifting", &"pickpocket", &"burglary", &"villa_burglary", &"car_theft", &"bag_snatch",
	&"street_fight", &"shots_heard", &"alarm", &"accident", &"reckless_driver", &"illegal_race", &"unit_needs_help", &"fire",
	&"lost_child", &"elderly_help", &"elder_scam", &"graffiti", &"night_noise", &"suspicious_object", &"broken_light",
	&"suspicious_truck", &"suspicious_boat", &"animal_on_road"]
const PLAN_XP: Array[int] = [50, 60, 150, 170, 120, 100, 100, 250, 100, 150, 100, 200, 200, 180, 120, 80, 150, 50, 50, 120, 70, 150, 180, 50]
const TYPE_IDS: Array[StringName] = [&"blocked_driveway", &"shoplifting", &"street_fight", &"car_theft", &"burglary",
	&"illegal_weapon", &"counterfeit_sale", &"smuggling_handoff", &"graffiti_kid", &"suspicious_vehicle",
	&"protection_money", &"store_robbery"]
## Middle of the South Quarter (near the station on Street 4).
const ORIGIN: Vector3 = Vector3(1599.0, 0.0, 1790.0)
const SUSPECT_TYPES: Array[StringName] = [&"petty", &"gang_member", &"armed_soldier"]

var settings: DispatchSettings = null
var layout: DistrictLayout = null


func before_each() -> void:
	settings = load(SETTINGS_PATH) as DispatchSettings
	layout = load(LAYOUT_PATH) as DistrictLayout


func _make(seed_value: int) -> DispatchGenerator:
	return DispatchGenerator.new(settings, layout, seed_value)


func test_all_call_types_load_with_plan_ranges() -> void:
	var generator: DispatchGenerator = _make(1)
	assert_eq(generator.types.size(), 32, "every type file loads")
	for i: int in PLAN_IDS.size():
		var row: DispatchCallType = generator.get_type(PLAN_IDS[i])
		if assert_not_null(row, "plan type %s" % PLAN_IDS[i]):
			assert_eq(row.number, i + 1, "%s has its number" % PLAN_IDS[i])
			assert_eq(row.xp_min, PLAN_XP[i], "%s XP" % PLAN_IDS[i])
			assert_true(row.priority >= 1 and row.priority <= 3)
			assert_eq(row.district_weights.size(), 7, "%s: 7 districts" % PLAN_IDS[i])
			if row.scene != &"":
				var scene: CallScene = CallScenes.make(row.scene)
				if assert_not_null(scene, "%s has a scene" % PLAN_IDS[i]):
					scene.free()
			else:
				assert_true(row.suspects_min >= 1, "%s has somebody to arrest" % PLAN_IDS[i])
	for call_type: DispatchCallType in generator.types:
		var type_id: StringName = call_type.id
		assert_true(call_type.xp_min >= 50 and call_type.xp_max <= 250 and call_type.xp_min <= call_type.xp_max, "%s XP in 50-250 (partE 8.2)" % type_id)
		assert_true(call_type.money_min >= 100 and call_type.money_max <= 400 and call_type.money_min <= call_type.money_max, "%s money in $100-$400" % type_id)
		assert_true(SUSPECT_TYPES.has(call_type.suspect_type) or (call_type.suspect_type == &"" and not call_type.is_crime), "%s suspect type is in the arrest table" % type_id)
		assert_eq(call_type.time_weights.size(), 4, "%s: 4 periods" % type_id)
		assert_eq(call_type.tier_weights.size(), 5, "%s: 5 crime tiers" % type_id)
		assert_true(call_type.time_limit_s > 0.0, "%s has a time limit" % type_id)
		assert_eq(call_type.partner_line_keys.size(), call_type.partner_speakers.size(), "%s partner lines have speakers" % type_id)
		for key: String in [call_type.name_key, call_type.announce_key, call_type.detail_key, call_type.camera_what_key]:
			assert_true(TestCase.has_hebrew_letter(tr(key)), "%s: %s is translated" % [type_id, key])
		for key: String in call_type.partner_line_keys:
			assert_true(TestCase.has_hebrew_letter(tr(key)), "%s: %s is translated" % [type_id, key])


func test_same_seed_same_calls() -> void:
	var first: DispatchGenerator = _make(4242)
	var second: DispatchGenerator = _make(4242)
	var other: DispatchGenerator = _make(777)
	var differs: bool = false
	for i: int in 25:
		var hour: float = float((i * 5) % 24)
		var a: DispatchCall = first.generate(ORIGIN, i % 4, hour, 5, 0)
		var b: DispatchCall = second.generate(ORIGIN, i % 4, hour, 5, 0)
		var c: DispatchCall = other.generate(ORIGIN, i % 4, hour, 5, 0)
		if not assert_not_null(a, "call %d" % i) or not assert_not_null(b):
			continue
		assert_eq(_signature(a), _signature(b), "call %d is the same with the same seed" % i)
		if c == null or _signature(a) != _signature(c):
			differs = true
	assert_true(differs, "another seed gives other calls")


func _signature(dispatch_call: DispatchCall) -> String:
	return "%s|%s|%s|%d|%d|%d|%s" % [dispatch_call.get_type_id(), dispatch_call.place_id, dispatch_call.street_id,
		dispatch_call.xp, dispatch_call.money, dispatch_call.suspects_count, dispatch_call.armed]


func test_weights_follow_rank_tier_and_hour() -> void:
	var generator: DispatchGenerator = _make(1)
	var rank_1: Dictionary = generator.get_weights(0, 12.0, 1)
	assert_false(rank_1.has(&"blocked_driveway"), "the scripted first call never comes at random")
	assert_eq(float(rank_1[&"illegal_weapon"]), 0.0, "no armed call before rank 3 (no vest, no pistol)")
	assert_eq(float(rank_1[&"store_robbery"]), 0.0)
	assert_eq(float(rank_1[&"smuggling_handoff"]), 0.0, "smuggling from rank 2")
	var rank_3: Dictionary = generator.get_weights(0, 12.0, 3)
	assert_true(float(rank_3[&"illegal_weapon"]) > 0.0, "armed calls from rank 3")
	assert_true(float(rank_3[&"store_robbery"]) > 0.0)
	var night: Dictionary = generator.get_weights(0, 22.0, 3)
	assert_eq(float(night[&"graffiti_kid"]), 0.0, "no boys in the street at night (19:30 rule)")
	assert_true(float(rank_3[&"graffiti_kid"]) > 0.0, "the spray-painting boy comes by day")
	assert_true(float(night[&"burglary"]) > float(rank_3[&"burglary"]), "burglaries are a night thing")
	var clean: Dictionary = generator.get_weights(4, 12.0, 20)
	for type_id: Variant in clean.keys():
		if float(clean[type_id]) > 0.0:
			var call_type: DispatchCallType = generator.get_type(type_id as StringName)
			assert_eq(call_type.armed_chance, 0.0, "a clean district has only light calls (%s)" % type_id)
	assert_true(float(clean[&"suspicious_vehicle"]) > 0.0, "a clean district still gets light calls")


func test_pick_type_never_picks_a_zero_weight() -> void:
	var generator: DispatchGenerator = _make(99)
	var weights: Dictionary = generator.get_weights(0, 22.0, 1)
	var seen: Dictionary = {}
	for i: int in 600:
		var call_type: DispatchCallType = generator.pick_type(0, 22.0, 1)
		if not assert_not_null(call_type):
			return
		seen[call_type.id] = int(seen.get(call_type.id, 0)) + 1
	for type_id: Variant in seen.keys():
		assert_true(float(weights[type_id]) > 0.0, "%s has weight" % type_id)
	var total: float = 0.0
	for type_id: Variant in weights.keys():
		total += float(weights[type_id])
	for type_id: Variant in weights.keys():
		if float(weights[type_id]) > total * 0.02:
			assert_true(seen.has(type_id), "%s comes up sometimes" % type_id)
	assert_true(int(seen.get(&"burglary", 0)) > int(seen.get(&"blocked_driveway", 0)), "weights shape the mix")


func test_places_are_fair_distance_with_street_names() -> void:
	var generator: DispatchGenerator = _make(31)
	for i: int in 40:
		var dispatch_call: DispatchCall = generator.generate(ORIGIN, 0, 14.0, 5, 0)
		if not assert_not_null(dispatch_call):
			continue
		var distance: float = Vector2(dispatch_call.position.x - ORIGIN.x, dispatch_call.position.z - ORIGIN.z).length()
		assert_true(distance >= settings.min_distance_m - 0.01 and distance <= settings.max_distance_m + 0.01, "place %d at %.0f m" % [i, distance])
		assert_false(String(dispatch_call.place_id).begins_with("lot_station"), "never at the station")
		assert_true(dispatch_call.street_id != &"", "place %d has a street" % i)
		var key: String = generator.get_place_key(dispatch_call.street_id, dispatch_call.cross_street_id)
		assert_true(TestCase.has_hebrew_letter(tr(key)), "Shalom has a line for %s" % key)
		var lot: Dictionary = layout.get_lot(dispatch_call.place_id)
		if not lot.is_empty():
			assert_true(dispatch_call.type.place_kinds.has(lot.get("kind", &"") as StringName) or lot.get("kind", &"") == &"building", "%s fits a %s" % [dispatch_call.place_id, dispatch_call.get_type_id()])


func test_lot_front_and_corner_key() -> void:
	var generator: DispatchGenerator = _make(1)
	var front: Dictionary = generator.lot_front(layout.get_lot(&"lot_grocery"))
	var position: Vector3 = front["position"] as Vector3
	assert_near(position.x, 1532.0, 0.01, "front centre")
	assert_near(position.z, 1718.5, 0.01, "the grocery faces north, 1.5 m in front of its edge")
	assert_eq(generator.get_place_key(&"street_6", &""), "DISPATCH_AT_STREET_6")
	assert_eq(generator.get_place_key(&"street_6", &"ave_liberty"), "DISPATCH_CORNER_STREET_6_AVE_LIBERTY")
	assert_eq(generator.get_place_key(&"ave_liberty", &"street_6"), "DISPATCH_CORNER_STREET_6_AVE_LIBERTY", "the street always comes first")
	var corner: Dictionary = generator.describe_place(Vector3(1600.0, 0.0, 1958.0))
	assert_eq(corner["street_id"], &"street_6")
	assert_eq(corner["cross_street_id"], &"ave_liberty")
	assert_eq(tr("DISPATCH_CORNER_STREET_6_AVE_LIBERTY").count("6"), 1, "the line names Street 6")


func test_xp_and_money_rolls_stay_in_range_and_round() -> void:
	var generator: DispatchGenerator = _make(5)
	for type_id: StringName in TYPE_IDS:
		var call_type: DispatchCallType = generator.get_type(type_id)
		for i: int in 15:
			var dispatch_call: DispatchCall = generator.make_call(call_type, generator.pick_place(call_type, ORIGIN), 10, 0)
			assert_true(dispatch_call.xp >= call_type.xp_min and dispatch_call.xp <= call_type.xp_max, "%s XP %d" % [type_id, dispatch_call.xp])
			assert_eq(dispatch_call.xp % settings.xp_round, 0, "%s XP rounded" % type_id)
			assert_true(dispatch_call.money >= call_type.money_min and dispatch_call.money <= call_type.money_max, "%s money" % type_id)
			assert_eq(dispatch_call.money % settings.money_round, 0, "%s money rounded" % type_id)
			assert_true(dispatch_call.suspects_count >= call_type.suspects_min and dispatch_call.suspects_count <= call_type.suspects_max)
			if call_type.kid_call:
				assert_false(dispatch_call.armed, "a boy's call is never armed")


func test_armed_only_from_rank_three() -> void:
	var generator: DispatchGenerator = _make(8)
	var robbery: DispatchCallType = generator.get_type(&"store_robbery")
	var armed_seen: bool = false
	for i: int in 30:
		var low: DispatchCall = generator.make_call(robbery, generator.pick_place(robbery, ORIGIN), 2, 0)
		assert_false(low.armed, "no weapon on a call before rank 3")
		var high: DispatchCall = generator.make_call(robbery, generator.pick_place(robbery, ORIGIN), 3, 0)
		armed_seen = armed_seen or high.armed
	assert_true(armed_seen, "robbers carry weapons sometimes from rank 3")


func test_call_rate_by_crime_and_night() -> void:
	var generator: DispatchGenerator = _make(3)
	for row: Array in [[90.0, 3.0], [60.0, 5.0], [35.0, 8.0], [10.0, 12.0], [0.0, 15.0]]:
		assert_near(generator.get_interval(float(row[0]), false), float(row[1]) * 60.0, 0.01, "crime %d: every %d minutes" % [int(row[0]), int(row[1])])
	assert_near(generator.get_interval(85.0, true), 120.0, 0.01, "x1.5 at night (partA)")
	assert_near(generator.get_interval(0.0, true), 900.0, 0.01, "a clean district is quiet at night too")
	for i: int in 20:
		var interval: float = generator.next_interval(85.0, false)
		assert_true(interval >= 180.0 * (1.0 - settings.interval_jitter) - 0.01 and interval <= 180.0 * (1.0 + settings.interval_jitter) + 0.01, "interval %.1f" % interval)


## The district and weather columns of the table.
func test_weights_follow_district_and_weather() -> void:
	var generator: DispatchGenerator = _make(1)
	var south: Dictionary = generator.get_weights(0, 23.0, 10, 0)
	var hill: Dictionary = generator.get_weights(0, 23.0, 10, 5)
	assert_eq(float(south[&"villa_burglary"]), 0.0, "villas only on the hill")
	assert_true(float(hill[&"villa_burglary"]) > 0.0)
	assert_true(float(generator.get_weights(0, 23.0, 10, 6)[&"illegal_race"]) > float(south[&"illegal_race"]) * 3.0, "races in the outskirts")
	var dry: Dictionary = generator.get_weights(2, 14.0, 10, 0)
	var wet: Dictionary = generator.get_weights(2, 14.0, 10, 0, true)
	assert_near(float(wet[&"accident"]), float(dry[&"accident"]) * 3.0, 0.001, "three times the accidents in the rain")
	assert_true(float(wet[&"fire"]) < float(dry[&"fire"]), "less fire in the rain")
	var harbor: Dictionary = generator.get_weights(0, 23.0, 10, 3)
	assert_eq(float(harbor[&"suspicious_boat"]) > 0.0, not generator.find_quays().is_empty(), "boats only where there is a quay")
	generator.blocked_types.append(&"unit_needs_help")
	assert_eq(float(generator.get_weights(0, 23.0, 10, 0)[&"unit_needs_help"]), 0.0, "no unit in trouble without units")


func test_tutorial_call_is_street_6_without_suspects() -> void:
	var generator: DispatchGenerator = _make(1)
	var dispatch_call: DispatchCall = generator.make_tutorial_call(0, ORIGIN)
	if not assert_not_null(dispatch_call):
		return
	assert_eq(dispatch_call.get_type_id(), &"blocked_driveway")
	assert_eq(dispatch_call.street_id, &"street_6")
	assert_eq(dispatch_call.suspects_count, 0)
	assert_eq(dispatch_call.source, DispatchCall.SOURCE_TUTORIAL)
	assert_false(dispatch_call.armed)
