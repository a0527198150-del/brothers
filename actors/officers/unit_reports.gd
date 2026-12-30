class_name UnitReports
extends Node
## The radio life of the units (partD "reports", "independent reports and approval requests", "what makes it feel real"):
## a patrol sees something and asks for approval (Y / N, ten seconds; a disciplined crew asks once more and drives on, a
## crew without discipline acts alone), small talk between units, the dispatcher's briefing at eight in the morning with
## the night's calls and the spies' report, tired crews, and the little human moments of OfficerForce.
## [codeblock]
## reports.briefing_lines.append(func() -> Array: return [{"key": "SPY_NIGHT_REPORT", "args": {}}])   # spies area
## [/codeblock]

signal report_opened(unit: PoliceUnit, what: StringName)
signal report_finished(unit: PoliceUnit, what: StringName, ok: bool)
signal briefing_given(day: int)

const STOLEN_CAR: StringName = &"stolen_car"
const WANTED_MAN: StringName = &"wanted_man"
const OPEN_DOOR: StringName = &"open_door"
const CROWD: StringName = &"crowd"
const ACCIDENT: StringName = &"accident"
const GANG_KID: StringName = &"gang_kid"
const CRIMINAL_CAR: StringName = &"criminal_car"
## Weight by crime tier (0 "controlled by crime" .. 4 clean), day / night, skill that decides, danger and rewards.
const REPORTS: Dictionary = {
	STOLEN_CAR: {"tiers": [3.0, 3.0, 2.0, 0.6, 0.0], "day": 1.0, "night": 1.4, "skill": OfficerConfig.DRIVING, "hard": 4.0, "money": 150, "crime": -0.6, "trust": 0.0, "arrest": 1},
	WANTED_MAN: {"tiers": [2.0, 2.0, 1.4, 0.5, 0.0], "day": 1.0, "night": 1.0, "skill": OfficerConfig.FITNESS, "hard": 4.0, "money": 150, "crime": -0.6, "trust": 0.0, "arrest": 1},
	OPEN_DOOR: {"tiers": [2.0, 1.6, 1.2, 0.8, 0.2], "day": 0.5, "night": 1.6, "skill": OfficerConfig.INVESTIGATION, "hard": 3.0, "money": 50, "crime": -0.3, "trust": 0.5, "arrest": 0},
	CROWD: {"tiers": [2.0, 1.6, 1.2, 0.8, 0.3], "day": 1.4, "night": 0.7, "skill": OfficerConfig.DISCIPLINE, "hard": 3.0, "money": 50, "crime": -0.3, "trust": 0.5, "arrest": 0},
	ACCIDENT: {"tiers": [0.8, 0.8, 1.0, 1.2, 1.4], "day": 1.3, "night": 0.7, "skill": OfficerConfig.DISCIPLINE, "hard": 2.0, "money": 50, "crime": 0.0, "trust": 1.0, "arrest": 0},
	GANG_KID: {"tiers": [1.6, 1.4, 1.0, 0.4, 0.0], "day": 1.6, "night": 0.0, "skill": OfficerConfig.DISCIPLINE, "hard": 2.0, "money": 0, "crime": 0.0, "trust": 1.0, "arrest": 0},
	CRIMINAL_CAR: {"tiers": [2.4, 2.0, 1.2, 0.3, 0.0], "day": 0.8, "night": 1.6, "skill": OfficerConfig.DRIVING, "hard": 5.0, "money": 200, "crime": -0.8, "trust": 0.0, "arrest": 2},
}
const KIDS_HOME_HOUR: float = 19.5
const CHAT_COUNT: int = 8
const SMALL_NOTES: Array[String] = ["OFF_REP_KIDS_PLAY", "OFF_REP_CONE", "OFF_REP_CROSSING"]
const FIRST_REPORT_S: float = 60.0

var sim: UnitSim = null
var enabled: bool = true
## Callables giving more lines for the morning briefing (each returns Array of {key, args}): the spies' report.
var briefing_lines: Array[Callable] = []
var night_done: int = 0
var night_missed: int = 0
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _next_report_s: float = FIRST_REPORT_S
var _next_chat_s: float = 40.0
var _asked: Dictionary = {}
var _briefed_day: int = -1


func setup(unit_sim: UnitSim) -> void:
	sim = unit_sim
	rng.randomize()
	TimeWeather.hour_changed.connect(_on_hour)
	var force: OfficerForce = sim.force
	force.rest_requested.connect(_on_rest_requested)
	force.moment.connect(_on_moment)
	force.officer_arrived.connect(_on_arrived)
	force.officer_returned.connect(func(officer: Officer) -> void: _say_officer(officer, "OFF_MOMENT_BACK"))
	force.officer_ranked_up.connect(func(officer: Officer) -> void:
		_say_dispatch("OFF_MOMENT_RANK", {"officer": officer.get_full_name(), "rank": tr(officer.get_rank_name_key())}))
	force.officer_left.connect(func(officer: Officer) -> void: _say_dispatch("OFF_MOMENT_LEFT", {"officer": officer.get_full_name()}))
	force.officer_wounded.connect(_on_wounded)


func _process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	if not enabled or sim == null or not can_talk():
		return
	_next_report_s -= delta
	if _next_report_s <= 0.0:
		_next_report_s = sim.cfg.report_interval_s * rng.randf_range(0.6, 1.4)
		make_report()
	_next_chat_s -= delta
	if _next_chat_s <= 0.0:
		_next_chat_s = sim.cfg.chatter_interval_s * rng.randf_range(0.6, 1.5)
		chatter()


## Units keep the air free in a mission, a fight or a chase.
func can_talk() -> bool:
	return RadioSystem.context == &"normal" and not MissionManager.has_active_mission() and not RadioSystem.has_active_request()


# --- own reports -----------------------------------------------------------------------------------------------

## Units on a routine patrol.
func get_patrolling() -> Array[PoliceUnit]:
	var out: Array[PoliceUnit] = []
	for unit: PoliceUnit in sim.force.units:
		if unit.state == PoliceUnit.STATE_PATROL and unit.is_free() and unit.kind in [OfficerConfig.KIND_PATROL, OfficerConfig.KIND_MOTORCYCLE,
				OfficerConfig.KIND_K9]:
			out.append(unit)
	return out


## A patrol sees something now ([param what] fixes it). Returns what it reported (&"" = nothing).
func make_report(what: StringName = &"", by: PoliceUnit = null) -> StringName:
	var patrols: Array[PoliceUnit] = get_patrolling()
	if by == null and patrols.is_empty():
		return &""
	var unit: PoliceUnit = by if by != null else patrols[rng.randi_range(0, patrols.size() - 1)]
	var district: int = maxi(unit.home_district, 0)
	var tier: int = CrimeSystem.get_tier(district)
	if what == &"" and tier >= 2 and rng.randf() < 0.3:
		var quiet: String = "OFF_REP_BETTER" if rng.randf() < 0.5 or TimeWeather.is_night else SMALL_NOTES[rng.randi_range(0, SMALL_NOTES.size() - 1)]
		sim.say(unit, quiet)
		return &"note"
	if what == &"":
		what = pick_report(tier, TimeWeather.hour, TimeWeather.is_night)
	if what == &"":
		return &""
	var at: Vector3 = sim.routes.random_point(rng, unit.position, 30.0, 120.0)
	_ask(unit, what, at)
	return what


## Draws a report type for a crime [param tier] and the hour; &"" when nothing fits.
func pick_report(tier: int, hour: float, night: bool) -> StringName:
	var total: float = 0.0
	var weights: Dictionary = {}
	for id: StringName in REPORTS.keys():
		var row: Dictionary = REPORTS[id] as Dictionary
		if id == GANG_KID and (hour >= KIDS_HOME_HOUR or hour < 7.0):
			continue
		var weight: float = float((row["tiers"] as Array)[clampi(tier, 0, 4)]) * float(row["night"] if night else row["day"])
		if id == ACCIDENT and TimeWeather.rain_enabled:
			weight *= 2.5
		weights[id] = weight
		total += weight
	var roll: float = rng.randf() * total
	for id: Variant in weights.keys():
		roll -= float(weights[id])
		if roll <= 0.0 and float(weights[id]) > 0.0:
			return id as StringName
	return &""


func _ask(unit: PoliceUnit, what: StringName, at: Vector3) -> void:
	var discipline: int = sim.force.get_unit_skill(unit, OfficerConfig.DISCIPLINE)
	report_opened.emit(unit, what)
	RadioSystem.open_request(unit.id, "OFF_REP_%s" % String(what).to_upper(), {"player": RadioSystem.get_call_sign(RadioSystem.PLAYER_UNIT),
			"unit": unit.get_call_sign(), "place": sim.work.get_place(at)}, sim.cfg.request_timeout_s, func(_id: int, result: StringName) -> void:
		_on_answer(unit, what, at, result, discipline), discipline >= 6, true, false)


func _on_answer(unit: PoliceUnit, what: StringName, at: Vector3, result: StringName, discipline: int) -> void:
	if result == RadioSystem.RESULT_ACCEPTED:
		act_on(unit, what, at)
	elif result == RadioSystem.RESULT_TIMEOUT and discipline <= 3:
		sim.say(unit, "OFF_REP_ACTS")
		act_on(unit, what, at)
	else:
		report_finished.emit(unit, what, false)


## The unit goes there and settles it (time and skill; near the player it is seen).
func act_on(unit: PoliceUnit, what: StringName, at: Vector3) -> void:
	if not unit.is_free():
		return
	var row: Dictionary = REPORTS[what] as Dictionary
	var task: UnitTask = UnitTask.make(UnitTask.INVESTIGATE, at, what in [STOLEN_CAR, CRIMINAL_CAR, WANTED_MAN])
	task.data["work_s"] = 16.0
	task.data["at_once"] = true
	var ok: bool = rng.randf() < sim.work.get_chance(unit, row["skill"] as StringName, float(row["hard"]))
	task.data["done_key"] = "OFF_REP_DONE_%s" % String(what).to_upper() if ok else "OFF_REP_FAILED"
	task.data["effect"] = func(of_unit: PoliceUnit, _done: bool) -> void: _settle(of_unit, what, row, ok)
	sim.order(unit, task)


func _settle(unit: PoliceUnit, what: StringName, row: Dictionary, ok: bool) -> void:
	report_finished.emit(unit, what, ok)
	if not ok:
		return
	var district: int = maxi(unit.home_district, 0)
	if float(row["crime"]) != 0.0:
		CrimeSystem.change_crime(district, float(row["crime"]))
	if float(row["trust"]) != 0.0:
		CrimeSystem.change_trust(district, float(row["trust"]))
	if int(row["money"]) > 0:
		EconomySystem.award_fixed_station_income(int(row["money"]), &"unit_report")
	if int(row["arrest"]) > 0:
		sim.force.record_arrest(unit, int(row["arrest"]), true, sim.work.get_place(unit.position))
	else:
		for officer: Officer in sim.force.get_crew(unit):
			sim.force.add_xp(officer, 20)


# --- small talk --------------------------------------------------------------------------------------------------

## Two units (or the two men of one) talk for a moment. A pair that knows each other well is silent more often.
func chatter() -> void:
	var patrols: Array[PoliceUnit] = get_patrolling()
	if patrols.is_empty():
		return
	var a: PoliceUnit = patrols[rng.randi_range(0, patrols.size() - 1)]
	var b: PoliceUnit = patrols[rng.randi_range(0, patrols.size() - 1)]
	var index: int = rng.randi_range(1, CHAT_COUNT)
	if a == b:
		if a.officer_ids.size() < 2 or (sim.force.is_veteran(a) and rng.randf() < 0.7):
			return
		index = 3
	RadioSystem.say(a.id, "OFF_CHAT_%dA" % index, RadioSystem.PRIORITY_CHATTER)
	RadioSystem.say(b.id, "OFF_CHAT_%dB" % index, RadioSystem.PRIORITY_CHATTER)


# --- morning ------------------------------------------------------------------------------------------------------

func _on_hour(hour: int) -> void:
	if hour == sim.cfg.briefing_hour and _briefed_day != TimeWeather.day and not MissionManager.has_active_mission():
		_briefed_day = TimeWeather.day
		brief()


## Shalom's morning briefing: the night, the worst open districts with their patrols, hospital, weather, spies.
func brief() -> void:
	if sim.force.officers.is_empty() and RankSystem.rank < 2:
		return
	_say_dispatch("OFF_BRIEF_OPEN")
	if night_done + night_missed == 0:
		_say_dispatch("OFF_BRIEF_NIGHT_QUIET")
	else:
		_say_dispatch("OFF_BRIEF_NIGHT_BUSY", {"done": night_done, "missed": night_missed})
	night_done = 0
	night_missed = 0
	var open: Array[int] = []
	for district: int in CityPlan.DISTRICT_COUNT:
		if CameraSystem.is_district_open(district):
			open.append(district)
	open.sort_custom(func(a: int, b: int) -> bool: return CrimeSystem.get_crime(a) > CrimeSystem.get_crime(b))
	for district: int in open.slice(0, 2):
		var patrols: int = 0
		for unit: PoliceUnit in sim.force.units:
			patrols += 1 if unit.home_district == district and sim.force.has_crew(unit) else 0
		var key: String = "OFF_BRIEF_DISTRICT_NONE" if patrols == 0 else ("OFF_BRIEF_DISTRICT_ONE" if patrols == 1 else "OFF_BRIEF_DISTRICT")
		_say_dispatch(key, {"district": tr(CrimeSystem.get_district_name_key(district)), "tier": tr("OFF_TIER_%d" % CrimeSystem.get_tier(district)), "n": patrols})
	var in_hospital: int = sim.force.count_status(Officer.STATUS_HOSPITAL)
	if in_hospital > 0:
		_say_dispatch("OFF_BRIEF_HOSPITAL" if in_hospital > 1 else "OFF_BRIEF_HOSPITAL_ONE", {"n": in_hospital})
	if TimeWeather.rain_enabled:
		_say_dispatch("OFF_BRIEF_RAIN")
	for source: Callable in briefing_lines:
		if not source.is_valid():
			continue
		for line: Variant in source.call() as Array:
			_say_dispatch(str((line as Dictionary)["key"]), (line as Dictionary).get("args", {}) as Dictionary)
	_say_dispatch("OFF_BRIEF_CLOSE")
	briefing_given.emit(TimeWeather.day)


# --- people -------------------------------------------------------------------------------------------------------------

func _on_rest_requested(unit: PoliceUnit) -> void:
	if _asked.get(unit.id, -1) == TimeWeather.day or unit.squad != &"":
		return
	_asked[unit.id] = TimeWeather.day
	var tired: bool = UnitOutcomes.crew_energy(sim.force.get_crew(unit)) < sim.cfg.energy_low
	RadioSystem.open_request(unit.id, "OFF_REQ_BREAK" if tired else "OFF_REQ_REST", {"player": RadioSystem.get_call_sign(RadioSystem.PLAYER_UNIT),
			"unit": unit.get_call_sign()}, sim.cfg.request_timeout_s, func(_id: int, result: StringName) -> void:
		# No answer: they go anyway, a man must sleep.
		if result != RadioSystem.RESULT_DECLINED and unit.is_free():
			sim.order(unit, UnitTask.make(UnitTask.RETURN_STATION, OfficerForce.get_station_position())), false, true, false)


func _on_moment(officer: Officer, moment_id: StringName) -> void:
	match moment_id:
		&"day_off":
			RadioSystem.open_request(_speaker_of(officer), "OFF_REQ_DAY_OFF", {"officer": officer.get_full_name()}, 20.0,
					func(_id: int, result: StringName) -> void:
						if result == RadioSystem.RESULT_ACCEPTED:
							sim.force.give_day_off(officer)
							_say_officer(officer, "OFF_DAY_OFF_THANKS")
						elif result == RadioSystem.RESULT_DECLINED:
							sim.force.refuse_day_off(officer)
							_say_officer(officer, "OFF_DAY_OFF_NO"), false, false, false)
		&"transfer":
			RadioSystem.open_request(_speaker_of(officer), "OFF_REQ_TRANSFER", {"officer": officer.get_full_name()}, 20.0,
					func(_id: int, result: StringName) -> void:
						if result == RadioSystem.RESULT_ACCEPTED:
							_say_officer(officer, "OFF_TRANSFER_STAYS" if sim.force.persuade_to_stay(officer) else "OFF_TRANSFER_GOES")
						else:
							_say_officer(officer, "OFF_TRANSFER_GOES")
							sim.force.transfer_out(officer), false, false, false)
		&"birthday", &"gruff":
			_say_dispatch("OFF_MOMENT_%s" % String(moment_id).to_upper(), {"officer": officer.get_full_name()})
		_:
			_say_officer(officer, "OFF_MOMENT_%s" % String(moment_id).to_upper())


func _on_arrived(officer: Officer) -> void:
	_say_officer(officer, "OFF_MOMENT_INTRO")


func _on_wounded(officer: Officer, level: StringName) -> void:
	if level == &"bad":
		_say_dispatch("OFF_MOMENT_HOSPITAL", {"officer": officer.get_full_name(), "days": OfficerWords.days(officer.get_days_left(TimeWeather.day))})


func _speaker_of(officer: Officer) -> StringName:
	var unit: PoliceUnit = sim.force.get_unit_of(officer)
	return unit.id if unit != null else RadioSystem.DISPATCH_UNIT


func _say_officer(officer: Officer, key: String) -> void:
	RadioSystem.say(_speaker_of(officer), key, RadioSystem.PRIORITY_NORMAL, {"officer": officer.get_full_name(),
			"player": RadioSystem.get_call_sign(RadioSystem.PLAYER_UNIT)})


func _say_dispatch(key: String, args: Dictionary = {}) -> void:
	var full: Dictionary = args.duplicate()
	full["player"] = RadioSystem.get_call_sign(RadioSystem.PLAYER_UNIT)
	RadioSystem.say(RadioSystem.DISPATCH_UNIT, key, RadioSystem.PRIORITY_NORMAL, full)
