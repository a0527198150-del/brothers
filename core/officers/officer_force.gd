class_name OfficerForce
extends RefCounted
## The station's officers and units (partD "recruiting and training officers", "the officers and the radio"): the academy
## list, hiring and the free officers of each rank, quotas, pay, officer ranks and skill points, mood, energy and shifts,
## training and courses, specialties, wounds with days off, units with their vehicles and home districts (CrimeSystem
## patrols), statistics and the small moments. Data only and shared by the whole game:
##     var force: OfficerForce = OfficerForce.shared()
##     force.hire(candidate_id)            # $2,000 from the station fund, arrives tomorrow morning
##     force.assign_district(unit_id, 0)   # patrols the South Quarter from now on
## Runs on TimeWeather's hours; SaveSystem saves it (section "officers"). OfficerWorld shows it in the world.

signal roster_changed
signal units_changed
signal candidates_changed
signal officer_arrived(officer: Officer)
signal officer_ranked_up(officer: Officer)
signal officer_wounded(officer: Officer, level: StringName)
signal officer_returned(officer: Officer)
signal officer_left(officer: Officer)
signal training_point(officer: Officer, skill: StringName)
signal course_finished(officer: Officer)
## A unit is tired or on duty too long and asks to go back to the station.
signal rest_requested(unit: PoliceUnit)
## A small human moment: birthday, day_off (a question), thanks, treat, transfer (a question), gruff, clue, find.
signal moment(officer: Officer, moment_id: StringName)

const STATE_VERSION: int = 1
const RECRUIT_ITEM: StringName = &"officer_recruit"
const LEGACY_FLAG: StringName = &"tablet_officer_roster"
const BLOCK_NO_QUOTA: StringName = &"no_quota_yet"
const BLOCK_QUOTA_FULL: StringName = &"quota_full"
const BLOCK_NOT_ON_LIST: StringName = &"not_on_list"
const BLOCK_NO_FREE_PICK: StringName = &"no_free_pick"
const BLOCK_NO_ROOM: StringName = &"no_room"
const BLOCK_NO_VEHICLE: StringName = &"no_vehicle"
const BLOCK_RANK: StringName = &"rank_too_low"
const BLOCK_SKILL: StringName = &"skill_too_low"
const BLOCK_BUSY: StringName = &"busy"
const BLOCK_MAX: StringName = &"skill_max"
const BLOCK_DONE: StringName = &"already_done"
const BLOCK_MONEY: StringName = &"not_enough_money"
const MORNING_HOUR: int = 7
const BIRTHDAY_CYCLE: int = 28
const MAX_CATCH_UP_HOURS: int = 72
const NO_SMALL_TALK_HOURS: int = 3

static var _shared: OfficerForce = null

var cfg: OfficerConfig = OfficerConfig.shared()
var officers: Array[Officer] = []
var candidates: Array[Officer] = []
var units: Array[PoliceUnit] = []
## Officers lent by the district HQ for one operation (SquadController): never on the roster, the payroll or in a save.
var loaned: Array[Officer] = []
var _next_loaned_id: int = -100
## Free officers already taken (picked or sent).
var free_taken: int = 0
var free_waiting_since: int = -1
var list_week: int = -1
var academy_seed: int = 1
var next_id: int = 1
## Districts whose clean-up already cheered the officers.
var last_hour_index: int = -1
var rng: RandomNumberGenerator = RandomNumberGenerator.new()


## The one roster of the game (created on first use, follows the clock and the other systems).
static func shared() -> OfficerForce:
	if _shared == null:
		_shared = OfficerForce.new()
		_shared._connect_systems()
	return _shared


func _init() -> void:
	rng.randomize()
	academy_seed = rng.randi_range(1, 1 << 30)


func _connect_systems() -> void:
	TimeWeather.hour_changed.connect(_on_hour_changed)
	RankSystem.rank_up.connect(func(_rank: int) -> void: sync_rank())
	CrimeSystem.district_cleaned.connect(func(_district: int) -> void: change_all_moods(&"district_cleaned"))
	last_hour_index = _hour_index()


## New game: nobody hired, a new academy list.
func reset_state() -> void:
	officers.clear()
	candidates.clear()
	units.clear()
	free_taken = 0
	free_waiting_since = -1
	list_week = -1
	next_id = 1
	academy_seed = rng.randi_range(1, 1 << 30)
	last_hour_index = _hour_index()
	sync_payroll()
	sync_patrols()
	roster_changed.emit()
	units_changed.emit()


# --- Looking things up ---------------------------------------------------------------------------------------

func get_officer(officer_id: int) -> Officer:
	for officer: Officer in officers:
		if officer.id == officer_id:
			return officer
	for officer: Officer in loaned:
		if officer.id == officer_id:
			return officer
	return null


## The officer of a node / radio id "officer_<n>", or null.
func get_officer_by_node_id(node_id: StringName) -> Officer:
	return get_officer(String(node_id).trim_prefix("officer_").to_int()) if String(node_id).begins_with("officer_") else null


func get_candidate(candidate_id: int) -> Officer:
	for officer: Officer in candidates:
		if officer.id == candidate_id:
			return officer
	return null


func get_unit(unit_id: StringName) -> PoliceUnit:
	for unit: PoliceUnit in units:
		if unit.id == unit_id:
			return unit
	return null


func get_unit_of(officer: Officer) -> PoliceUnit:
	return get_unit(officer.unit_id) if officer != null and officer.unit_id != &"" else null


## The men of [param unit] who work today.
func get_crew(unit: PoliceUnit) -> Array[Officer]:
	var crew: Array[Officer] = []
	for officer_id: int in unit.officer_ids:
		var officer: Officer = get_officer(officer_id)
		if officer != null and officer.is_available():
			crew.append(officer)
	return crew


func get_unit_skill(unit: PoliceUnit, skill: StringName) -> int:
	return UnitOutcomes.crew_skill(cfg, get_crew(unit), skill, is_veteran(unit))


## Two men who rode together for ten shifts.
func is_veteran(unit: PoliceUnit) -> bool:
	var crew: Array[Officer] = get_crew(unit)
	if crew.size() < 2:
		return false
	return int(crew[0].shifts_with.get(crew[1].id, 0)) >= cfg.veteran_pair_shifts


func get_quota() -> int:
	return RankSystem.get_officer_cap(RankSystem.rank)


## Free officers every rank up to [param rank_number] gives together (partD quota table).
static func free_officers_through(rank_number: int) -> int:
	var total: int = 0
	for r: int in range(1, rank_number + 1):
		total += RankSystem.get_free_officers_at(r)
	return total


## Free officers the ranks so far gave and nobody picked yet.
func get_free_picks() -> int:
	return maxi(mini(free_officers_through(RankSystem.rank), get_quota()) - free_taken, 0)


func count_status(status: StringName) -> int:
	return officers.filter(func(o: Officer) -> bool: return o.status == status).size()


## Units free for an order, nearest to [param at] first. [param kinds] empty = every land unit.
func get_free_units(at: Vector3, kinds: Array[StringName] = []) -> Array[PoliceUnit]:
	var out: Array[PoliceUnit] = []
	for unit: PoliceUnit in units:
		if not unit.is_free() or not has_crew(unit):
			continue
		if kinds.is_empty():
			if unit.kind in [OfficerConfig.KIND_SEA, OfficerConfig.KIND_AIR, OfficerConfig.KIND_DRONE, OfficerConfig.KIND_SPECIAL]:
				continue
		elif not kinds.has(unit.kind):
			continue
		out.append(unit)
	out.sort_custom(func(a: PoliceUnit, b: PoliceUnit) -> bool:
		return a.position.distance_squared_to(at) < b.position.distance_squared_to(at))
	return out


func has_crew(unit: PoliceUnit) -> bool:
	return get_crew(unit).size() >= int(cfg.kind_row(unit.kind).get("min_crew", 1))


# --- Academy list and hiring -------------------------------------------------------------------------------------

## Makes the list of the present week when it is not made yet, and drops stars whose days are over.
func refresh_list(day: int = TimeWeather.day) -> void:
	var week: int = floori(float(maxi(day, 1) - 1) / float(cfg.list_period_days))
	if week != list_week:
		list_week = week
		candidates.clear()
		var list_rng: RandomNumberGenerator = RandomNumberGenerator.new()
		list_rng.seed = hash([academy_seed, week])
		var clean: int = 0
		for i: int in CrimeSystem.cleaned.size():
			clean += 1 if CrimeSystem.cleaned[i] else 0
		for i: int in cfg.list_size(RankSystem.rank):
			candidates.append(_make_candidate(list_rng, day, clean))
		candidates_changed.emit()
		return
	var before: int = candidates.size()
	candidates = candidates.filter(func(o: Officer) -> bool: return o.leaves_list_day <= 0 or o.leaves_list_day >= day)
	if candidates.size() != before:
		candidates_changed.emit()


func _make_candidate(list_rng: RandomNumberGenerator, day: int, clean_districts: int) -> Officer:
	var o: Officer = Officer.new()
	o.id = next_id
	next_id += 1
	_pick_name(o, list_rng)
	o.age = list_rng.randi_range(cfg.age.x, cfg.age.y)
	o.look_seed = list_rng.randi_range(1, 1 << 24)
	o.trait_id = OfficerConfig.TRAITS[list_rng.randi_range(0, OfficerConfig.TRAITS.size() - 1)]
	o.motto = list_rng.randi_range(1, Officer.MOTTOS)
	o.birthday = list_rng.randi_range(0, BIRTHDAY_CYCLE - 1)
	o.mood = cfg.mood_start
	o.star = list_rng.randf() < cfg.star_chance
	var total: int = list_rng.randi_range(cfg.skill_sum.x, cfg.skill_sum.y) + clean_districts * cfg.skill_sum_per_clean_district
	var cap: int = cfg.candidate_skill_cap
	if o.star:
		total += cfg.star_bonus_sum
		cap = cfg.skill_max - 1
		o.leaves_list_day = day + cfg.star_days - 1
	total = clampi(total, OfficerConfig.SKILLS.size() * 2, OfficerConfig.SKILLS.size() * cap)
	var strong: StringName = OfficerConfig.SKILLS[list_rng.randi_range(0, OfficerConfig.SKILLS.size() - 1)]
	for skill: StringName in OfficerConfig.SKILLS:
		o.skills[skill] = 2
	var left: int = total - OfficerConfig.SKILLS.size() * 2
	while left > 0:
		var skill: StringName = strong if list_rng.randf() < 0.32 else OfficerConfig.SKILLS[list_rng.randi_range(0, 4)]
		if o.get_skill(skill) >= cap:
			strong = OfficerConfig.SKILLS[list_rng.randi_range(0, 4)]
			continue
		o.skills[skill] = o.get_skill(skill) + 1
		left -= 1
	o.preferred_kind = _preferred_kind(o)
	return o


func _preferred_kind(o: Officer) -> StringName:
	var best: StringName = OfficerConfig.DISCIPLINE
	for skill: StringName in OfficerConfig.SKILLS:
		if o.get_skill(skill) > o.get_skill(best):
			best = skill
	match best:
		OfficerConfig.DRIVING:
			return OfficerConfig.KIND_MOTORCYCLE if o.look_seed % 3 > 0 else OfficerConfig.KIND_SEA
		OfficerConfig.FITNESS:
			return OfficerConfig.KIND_K9
		OfficerConfig.INVESTIGATION:
			return OfficerConfig.KIND_DETECTIVE if o.look_seed % 3 > 0 else OfficerConfig.KIND_DRONE
		OfficerConfig.SHOOTING:
			return OfficerConfig.KIND_SPECIAL
	return OfficerConfig.KIND_PATROL


func _pick_name(o: Officer, list_rng: RandomNumberGenerator) -> void:
	for attempt: int in 200:
		o.first = list_rng.randi_range(1, Officer.FIRST_NAMES)
		o.last = list_rng.randi_range(1, Officer.LAST_NAMES)
		var taken: bool = false
		for other: Officer in officers + candidates:
			# No two officers share a family name on the radio while there are enough names.
			if other.last == o.last and (attempt < 120 or other.first == o.first):
				taken = true
				break
		if not taken:
			return


## Why candidate [param candidate_id] can't be hired now (&"" = he can). [param free]: as a free officer of the rank.
func get_hire_block_reason(candidate_id: int, free: bool = false) -> StringName:
	if get_quota() <= 0:
		return BLOCK_NO_QUOTA
	if officers.size() >= get_quota():
		return BLOCK_QUOTA_FULL
	if candidate_id > 0 and get_candidate(candidate_id) == null:
		return BLOCK_NOT_ON_LIST
	if free:
		return &"" if get_free_picks() > 0 else BLOCK_NO_FREE_PICK
	# Places the rank gives for free are kept for the free officers.
	if officers.size() + get_free_picks() >= get_quota():
		return BLOCK_QUOTA_FULL
	return EconomySystem.get_purchase_block_reason(RECRUIT_ITEM)


## Takes a candidate from the list: $2,000 (or free with [param free]). He arrives the next morning with a bag on his
## shoulder. Returns the officer or null.
func hire(candidate_id: int, free: bool = false, day: int = TimeWeather.day) -> Officer:
	if get_hire_block_reason(candidate_id, free) != &"":
		return null
	if not free and not EconomySystem.purchase(RECRUIT_ITEM):
		return null
	var officer: Officer = get_candidate(candidate_id)
	candidates.erase(officer)
	officer.free_pick = free
	officer.leaves_list_day = 0
	officer.status = Officer.STATUS_ARRIVING
	officer.joined_day = day
	officer.until_day = day + 1
	officers.append(officer)
	if free:
		free_taken += 1
		free_waiting_since = day if get_free_picks() > 0 else -1
	officer.log_event(day, TimeWeather.get_minute_of_day(), "OFF_LOG_HIRED_FREE" if free else "OFF_LOG_HIRED")
	sync_payroll()
	candidates_changed.emit()
	roster_changed.emit()
	return officer


## The new rank's free officers wait on the list; after a few days the academy picks for you.
func sync_rank(day: int = TimeWeather.day) -> void:
	refresh_list(day)
	if get_free_picks() > 0 and free_waiting_since < 0:
		free_waiting_since = day
	roster_changed.emit()


## Moves an officer to another station (partD: he isn't fired, he says a warm goodbye). His place is free again.
func transfer_out(officer: Officer) -> void:
	if officer == null or not officers.has(officer):
		return
	remove_from_unit(officer)
	officers.erase(officer)
	sync_payroll()
	officer_left.emit(officer)
	roster_changed.emit()


func sync_payroll() -> void:
	EconomySystem.paid_officers = count_paid()


## Officers on the payroll ($100 a day each, from the morning they arrive; the partners are paid by the city).
func count_paid() -> int:
	return officers.size() - count_status(Officer.STATUS_ARRIVING)


# --- XP, ranks, mood ---------------------------------------------------------------------------------------------

## Adds officer XP; a new rank gives +10 mood and a skill point the player spends (spend_point).
func add_xp(officer: Officer, amount: int) -> void:
	if officer == null or amount <= 0:
		return
	officer.xp += amount
	var new_rank: int = cfg.officer_rank_for_xp(officer.xp)
	while officer.rank < new_rank:
		officer.rank += 1
		officer.skill_points += cfg.rank_skill_points[officer.rank - 1]
		officer.change_mood(int(cfg.mood_events[&"rank_up"]))
		officer.log_event(TimeWeather.day, TimeWeather.get_minute_of_day(), "OFF_LOG_RANK", {"rank_key": officer.get_rank_name_key()})
		officer_ranked_up.emit(officer)
		roster_changed.emit()


## Puts a skill point of his last promotion into [param skill].
func spend_point(officer: Officer, skill: StringName) -> bool:
	if officer == null or officer.skill_points <= 0 or officer.get_skill(skill) >= cfg.skill_max:
		return false
	officer.skill_points -= 1
	officer.add_skill(skill, 1)
	roster_changed.emit()
	return true


func change_mood(officer: Officer, event_id: StringName) -> void:
	officer.change_mood(int(cfg.mood_events.get(event_id, 0)))


func change_unit_mood(unit: PoliceUnit, event_id: StringName) -> void:
	for officer: Officer in get_crew(unit):
		change_mood(officer, event_id)


func change_all_moods(event_id: StringName) -> void:
	for officer: Officer in officers:
		change_mood(officer, event_id)
	roster_changed.emit()


## "Well done" on the radio: +5, once a game hour for each man. Returns how many it cheered.
func praise(unit: PoliceUnit) -> int:
	var count: int = 0
	var hour: int = _hour_index()
	for officer: Officer in get_crew(unit):
		if hour - officer.praised_at < 1:
			continue
		officer.praised_at = hour
		change_mood(officer, &"praise")
		officer.log_event(TimeWeather.day, TimeWeather.get_minute_of_day(), "OFF_LOG_PRAISE")
		count += 1
	return count


## A unit arrested [param count] men. [param place]: text of the place for the history.
func record_arrest(unit: PoliceUnit, count: int, clean: bool, place: String = "") -> void:
	unit.arrests += count
	for officer: Officer in get_crew(unit):
		officer.add_stat(&"arrests", count)
		if clean:
			officer.add_stat(&"clean_arrests", count)
		officer.log_event(TimeWeather.day, TimeWeather.get_minute_of_day(), "OFF_LOG_ARREST_CLEAN" if clean else "OFF_LOG_ARREST",
				{"place": place})
		add_xp(officer, cfg.xp_arrest * count)


func record_chase(unit: PoliceUnit) -> void:
	for officer: Officer in get_crew(unit):
		officer.add_stat(&"chases")
		add_xp(officer, cfg.xp_chase)
		officer.change_energy(-4.0)


func record_call(unit: PoliceUnit, xp: int, ok: bool, name_key: String, place: String = "") -> void:
	for officer: Officer in get_crew(unit):
		officer.add_stat(&"calls")
		add_xp(officer, xp if ok else roundi(float(xp) * 0.3))
		officer.log_event(TimeWeather.day, TimeWeather.get_minute_of_day(), "OFF_LOG_CALL_OK" if ok else "OFF_LOG_CALL_BAD",
				{"call_key": name_key, "place": place})


## Everyone in [param unit_ids] took part in a mission ([param share] 0..1 of 100-300 XP).
func record_mission(unit_ids: Array[StringName], share: float, ok: bool) -> void:
	for unit_id: StringName in unit_ids:
		var unit: PoliceUnit = get_unit(unit_id)
		if unit == null:
			continue
		for officer: Officer in get_crew(unit):
			officer.add_stat(&"missions")
			add_xp(officer, roundi(lerpf(float(cfg.xp_mission.x), float(cfg.xp_mission.y), clampf(share, 0.0, 1.0))))
			change_mood(officer, &"mission_success" if ok else &"order_failed")


# --- Training ------------------------------------------------------------------------------------------------------

func get_training_block_reason(officer: Officer, skill: StringName) -> StringName:
	if officer == null or not officer.is_available():
		return BLOCK_BUSY
	if officer.get_skill(skill) >= cfg.skill_max:
		return BLOCK_MAX
	var room: StringName = cfg.training_rooms.get(skill, &"") as StringName
	return &"" if room == &"" or EconomySystem.owns(room) else BLOCK_NO_ROOM


## Trains instead of patrolling, shift after shift, until he gains a point (or stop_training).
func start_training(officer: Officer, skill: StringName) -> bool:
	if get_training_block_reason(officer, skill) != &"":
		return false
	if officer.training_skill != skill:
		officer.training_progress = 0.0
	officer.training_skill = skill
	officer.training_hours = 0
	officer.status = Officer.STATUS_TRAINING
	_crew_changed(officer)
	return true


func stop_training(officer: Officer) -> void:
	if officer.status == Officer.STATUS_TRAINING:
		officer.status = Officer.STATUS_READY
		_crew_changed(officer)


func get_course_block_reason(officer: Officer, skill: StringName) -> StringName:
	if officer == null or not officer.is_available():
		return BLOCK_BUSY
	if officer.courses.has(skill):
		return BLOCK_DONE
	if officer.get_skill(skill) >= cfg.skill_max:
		return BLOCK_MAX
	return &"" if EconomySystem.station_funds >= cfg.course_price else BLOCK_MONEY


## Outside course: $1,500, three days away, +2 in one skill, once per skill.
func send_to_course(officer: Officer, skill: StringName, day: int = TimeWeather.day) -> bool:
	if get_course_block_reason(officer, skill) != &"":
		return false
	if not EconomySystem.pay_expense(EconomySystem.WALLET_STATION, cfg.course_price, &"officer_course"):
		return false
	officer.course_skill = skill
	officer.courses.append(skill)
	officer.status = Officer.STATUS_COURSE
	officer.until_day = day + cfg.course_days
	_crew_changed(officer)
	return true


func get_specialty_block_reason(officer: Officer, kind: StringName) -> StringName:
	if officer == null or not officer.is_available():
		return BLOCK_BUSY
	if officer.specialty == kind:
		return BLOCK_DONE
	var row: Dictionary = cfg.kind_row(kind)
	if kind == OfficerConfig.KIND_AIR or RankSystem.rank < int(row.get("rank", 99)):
		return BLOCK_RANK
	if officer.get_skill(row.get("skill", OfficerConfig.DISCIPLINE) as StringName) < int(row.get("min_skill", 0)):
		return BLOCK_SKILL
	return &"" if EconomySystem.station_funds >= cfg.specialty_price else BLOCK_MONEY


## Specialty course for a unit type (two days); then he can join that kind of unit.
func learn_specialty(officer: Officer, kind: StringName, day: int = TimeWeather.day) -> bool:
	if get_specialty_block_reason(officer, kind) != &"":
		return false
	if not EconomySystem.pay_expense(EconomySystem.WALLET_STATION, cfg.specialty_price, &"officer_course"):
		return false
	officer.learning_specialty = kind
	officer.status = Officer.STATUS_COURSE
	officer.until_day = day + cfg.specialty_days
	remove_from_unit(officer)
	_crew_changed(officer)
	return true


# --- Wounded, days off ----------------------------------------------------------------------------------------------

## An officer is hurt (never dies): hospital for 1 / 3 / 7 days by level, difficulty and the station clinic. His partner's
## mood drops. Returns the days off (0 = back the same day).
func wound_officer(officer: Officer, level: StringName, day: int = TimeWeather.day) -> int:
	if officer == null or officer.status == Officer.STATUS_HOSPITAL:
		return 0
	var days: int = UnitOutcomes.wound_days(cfg, level, GameState.difficulty, EconomySystem.owns(&"clinic"))
	officer.wound_level = level
	officer.add_stat(&"wounds")
	officer.log_event(day, TimeWeather.get_minute_of_day(), "OFF_LOG_WOUNDED", {"level_key": "OFF_WOUND_" + String(level).to_upper()})
	officer.change_energy(-30.0)
	var unit: PoliceUnit = get_unit_of(officer)
	if unit != null:
		for other: Officer in get_crew(unit):
			if other != officer:
				change_mood(other, &"partner_wounded")
	if days > 0:
		officer.status = Officer.STATUS_HOSPITAL
		officer.until_day = day + days
	officer_wounded.emit(officer, level)
	_crew_changed(officer)
	return days


## The player visits (or phones) an officer in the hospital: +10 (+5) mood, once a day.
func visit_hospital(officer: Officer, by_phone: bool = false, day: int = TimeWeather.day) -> bool:
	if officer == null or officer.status != Officer.STATUS_HOSPITAL or officer.visited_day == day:
		return false
	officer.visited_day = day
	change_mood(officer, &"hospital_call" if by_phone else &"hospital_visit")
	roster_changed.emit()
	return true


func give_day_off(officer: Officer, day: int = TimeWeather.day) -> void:
	officer.status = Officer.STATUS_DAY_OFF
	officer.until_day = day + 1
	change_mood(officer, &"day_off")
	_crew_changed(officer)


func refuse_day_off(officer: Officer) -> void:
	change_mood(officer, &"day_off_refused")


## A treat from the player in the station kitchen (partD: +3 to +5).
func give_treat(officer: Officer) -> void:
	change_mood(officer, &"treat")


# --- Units ----------------------------------------------------------------------------------------------------------------

## Owned vehicles of [param kind] that no unit uses, best first; patrol always has the loaner.
func get_free_vehicles(kind: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for item: Variant in cfg.kind_row(kind).get("items", []) as Array:
		var item_id: StringName = StringName(str(item))
		var used: int = units.filter(func(u: PoliceUnit) -> bool: return u.vehicle == item_id).size()
		if EconomySystem.get_owned_count(item_id) > used or (item_id == &"helicopter" and RankSystem.is_unlocked(&"helicopter") and used == 0):
			out.append(item_id)
	if kind == OfficerConfig.KIND_PATROL:
		out.append(OfficerConfig.VEHICLE_LOANER)
	return out


func get_unit_block_reason(kind: StringName, crew: Array[Officer]) -> StringName:
	var row: Dictionary = cfg.kind_row(kind)
	if row.is_empty() or RankSystem.rank < int(row["rank"]):
		return BLOCK_RANK
	var room: StringName = row["room"] as StringName
	if room != &"" and not EconomySystem.owns(room):
		return BLOCK_NO_ROOM
	if get_free_vehicles(kind).is_empty():
		return BLOCK_NO_VEHICLE
	if crew.size() < int(row["min_crew"]):
		return BLOCK_BUSY
	for officer: Officer in crew:
		if kind != OfficerConfig.KIND_PATROL and officer.specialty != kind:
			return BLOCK_SKILL
	return &""


## A new unit of [param kind] with [param crew] (taken from their old units). Null when something is missing.
func create_unit(kind: StringName, crew: Array[Officer], vehicle: StringName = &"") -> PoliceUnit:
	if get_unit_block_reason(kind, crew) != &"":
		return null
	var unit: PoliceUnit = PoliceUnit.new()
	unit.kind = kind
	unit.number = _next_number(kind)
	unit.id = StringName("unit_%d" % unit.number)
	var free: Array[StringName] = get_free_vehicles(kind)
	unit.vehicle = vehicle if free.has(vehicle) else free[0]
	unit.position = get_station_position()
	units.append(unit)
	for officer: Officer in crew:
		put_in_unit(officer, unit)
	if crew.is_empty():
		unit.set_state(PoliceUnit.STATE_STATION)
	units_changed.emit()
	return unit


## A unit lent for one operation: [param size] men with skills around [param level]. Give it back with return_loaned().
func add_loaned_unit(kind: StringName, size: int, level: int = 6) -> PoliceUnit:
	var unit: PoliceUnit = PoliceUnit.new()
	unit.kind = kind
	unit.number = _next_number(kind)
	unit.id = StringName("unit_%d" % unit.number)
	unit.loaned = true
	unit.position = get_station_position()
	for i: int in size:
		var officer: Officer = _make_candidate(rng, TimeWeather.day, 0)
		_next_loaned_id -= 1
		officer.id = _next_loaned_id
		officer.status = Officer.STATUS_READY
		officer.unit_id = unit.id
		officer.mood = 75
		for skill: StringName in OfficerConfig.SKILLS:
			officer.skills[skill] = clampi(level + rng.randi_range(-1, 1), 1, cfg.skill_max)
		loaned.append(officer)
		unit.officer_ids.append(officer.id)
	units.append(unit)
	units_changed.emit()
	return unit


## One lent unit drove home: it is gone from the roster.
func remove_loaned(unit: PoliceUnit) -> void:
	if unit == null or not unit.loaned:
		return
	units.erase(unit)
	loaned = loaned.filter(func(o: Officer) -> bool: return not unit.officer_ids.has(o.id))
	units_changed.emit()


## Sends every lent unit back to the HQ.
func return_loaned() -> void:
	for unit: PoliceUnit in units.duplicate():
		if unit.loaned:
			units.erase(unit)
	loaned.clear()
	units_changed.emit()


func _next_number(kind: StringName) -> int:
	var range_row: Array = cfg.kind_row(kind)["numbers"] as Array
	var used: Array[int] = []
	for unit: PoliceUnit in units:
		used.append(unit.number)
	for n: int in range(int(range_row[0]), int(range_row[1]) + 1):
		if not used.has(n):
			return n
	var n2: int = int(range_row[2])
	while used.has(n2):
		n2 += 1
	return n2


## Moves [param officer] into [param unit] when there is a place (specialty units need the specialty).
func put_in_unit(officer: Officer, unit: PoliceUnit) -> bool:
	if officer == null or unit == null or officer.unit_id == unit.id:
		return false
	if unit.officer_ids.size() >= int(cfg.kind_row(unit.kind).get("crew", 2)):
		return false
	if unit.kind != OfficerConfig.KIND_PATROL and officer.specialty != unit.kind:
		return false
	remove_from_unit(officer)
	unit.officer_ids.append(officer.id)
	officer.unit_id = unit.id
	_crew_changed(officer)
	return true


## Takes him out of his unit; an empty unit is closed.
func remove_from_unit(officer: Officer) -> void:
	var unit: PoliceUnit = get_unit_of(officer)
	officer.unit_id = &""
	if unit == null:
		return
	unit.officer_ids.erase(officer.id)
	if unit.officer_ids.is_empty() and unit.kind != OfficerConfig.KIND_AIR:
		disband_unit(unit)
	else:
		_update_unit_state(unit)
	units_changed.emit()


func disband_unit(unit: PoliceUnit) -> void:
	if unit == null or not units.has(unit):
		return
	for officer_id: int in unit.officer_ids:
		var officer: Officer = get_officer(officer_id)
		if officer != null:
			officer.unit_id = &""
	unit.officer_ids.clear()
	unit.set_state(PoliceUnit.STATE_OUT)
	units.erase(unit)
	sync_patrols()
	units_changed.emit()


## Gives a unit another vehicle of its kind.
func set_vehicle(unit: PoliceUnit, vehicle: StringName) -> bool:
	if unit == null or not get_free_vehicles(unit.kind).has(vehicle):
		return false
	unit.vehicle = vehicle
	unit.damage = 0
	units_changed.emit()
	return true


## Station equipment the units can take (owned items that do something for them).
func get_kit_items() -> Array[StringName]:
	var out: Array[StringName] = []
	for item: Variant in cfg.kit_effects.keys():
		if EconomySystem.owns(item as StringName):
			out.append(item as StringName)
	return out


## Puts [param item] into the unit's car or takes it out. False: not owned, or the car is full.
func toggle_kit(unit: PoliceUnit, item: StringName) -> bool:
	if unit == null:
		return false
	if unit.kit.has(item):
		unit.kit.erase(item)
	elif not cfg.kit_effects.has(item) or not EconomySystem.owns(item) or unit.kit.size() >= cfg.kit_slots:
		return false
	else:
		unit.kit.append(item)
	units_changed.emit()
	return true


## Posts a unit in a district (-1 = reserve at the station). It patrols there by itself, answers its calls and lowers
## the crime meter day by day (CrimeSystem.add_patrol_unit).
func assign_district(unit_id: StringName, district: int) -> bool:
	var unit: PoliceUnit = get_unit(unit_id)
	if unit == null or str(cfg.kind_row(unit.kind).get("crime_type", "")).is_empty():
		return false
	unit.home_district = clampi(district, PoliceUnit.NO_DISTRICT, CrimeSystem.districts.size() - 1)
	if unit.task != null and unit.task.is_routine():
		unit.task = null
	sync_patrols()
	units_changed.emit()
	return true


## CrimeSystem's patrol list = the posted units that have a crew.
func sync_patrols() -> void:
	for district: int in CrimeSystem.patrol_units.size():
		CrimeSystem.patrol_units[district].clear()
	for unit: PoliceUnit in units:
		if unit.home_district >= 0 and has_crew(unit):
			CrimeSystem.add_patrol_unit(unit.home_district, StringName(str(cfg.kind_row(unit.kind).get("crime_type", ""))))


## Puts every ready officer without a unit into a patrol pair (fills the open places first). Called when men arrive, so
## the player may ignore the list and still have working units.
func auto_form_units() -> void:
	for officer: Officer in officers:
		if officer.unit_id != &"" or not officer.is_available() or officer.specialty != OfficerConfig.KIND_PATROL:
			continue
		var placed: bool = false
		for unit: PoliceUnit in units:
			if unit.kind == OfficerConfig.KIND_PATROL and put_in_unit(officer, unit):
				placed = true
				break
		if not placed:
			var crew: Array[Officer] = [officer]
			var unit: PoliceUnit = create_unit(OfficerConfig.KIND_PATROL, crew)
			if unit != null:
				assign_district(unit.id, get_default_district())
	_sync_air_unit()


## The helicopter crew comes with the helicopter (rank 17) and is outside the quota.
func _sync_air_unit() -> void:
	if RankSystem.rank < int(cfg.kind_row(OfficerConfig.KIND_AIR)["rank"]):
		return
	for unit: PoliceUnit in units:
		if unit.kind == OfficerConfig.KIND_AIR:
			return
	var nobody: Array[Officer] = []
	create_unit(OfficerConfig.KIND_AIR, nobody)


## Open district with the highest crime and the fewest patrols.
func get_default_district() -> int:
	var best: int = 0
	var best_score: float = -INF
	for district: int in CrimeSystem.districts.size():
		if not CameraSystem.is_district_open(district):
			continue
		var score: float = CrimeSystem.get_crime(district) - 30.0 * float(CrimeSystem.patrol_units[district].size())
		if score > best_score:
			best_score = score
			best = district
	return best


static func get_station_position() -> Vector3:
	for id: StringName in [&"loc_station_garage", &"loc_station_door"]:
		if MissionManager.has_location(id):
			var p: Vector3 = MissionManager.get_location_position(id)
			return Vector3(p.x, 0.0, p.z)
	return Vector3(1599.0, 0.0, 1781.0)


func _crew_changed(officer: Officer) -> void:
	var unit: PoliceUnit = get_unit_of(officer)
	if unit != null:
		_update_unit_state(unit)
	sync_payroll()
	sync_patrols()
	roster_changed.emit()
	units_changed.emit()


func _update_unit_state(unit: PoliceUnit) -> void:
	if not has_crew(unit):
		unit.set_state(PoliceUnit.STATE_OUT)
	elif unit.state == PoliceUnit.STATE_OUT:
		unit.set_state(PoliceUnit.STATE_STATION)
		unit.position = get_station_position()
		unit.task = null


## The unit goes home to rest (or rests where it stands when it is at the station).
func rest_unit(unit: PoliceUnit) -> void:
	unit.resting = true
	unit.asked_rest = false
	unit.task = null if unit.state == PoliceUnit.STATE_STATION else UnitTask.make(UnitTask.RETURN_STATION, get_station_position())
	units_changed.emit()


# --- The clock ------------------------------------------------------------------------------------------------------------

static func _hour_index() -> int:
	return TimeWeather.day * 24 + floori(TimeWeather.hour)


func _on_hour_changed(_hour: int) -> void:
	var now: int = _hour_index()
	if last_hour_index < 0 or now < last_hour_index:
		last_hour_index = now
		return
	var steps: int = mini(now - last_hour_index, MAX_CATCH_UP_HOURS)
	for i: int in steps:
		var index: int = now - steps + i + 1
		process_hour(floori(float(index) / 24.0), index % 24)
	last_hour_index = now


## One game hour for everybody (also used to catch up after a jump of the clock).
func process_hour(day: int, hour: int) -> void:
	if hour == MORNING_HOUR:
		process_morning(day)
	if hour == 0:
		process_day_end(day - 1)
	var gym: bool = EconomySystem.owns(&"gym")
	var changed: bool = false
	for officer: Officer in officers:
		match officer.status:
			Officer.STATUS_TRAINING:
				changed = _train_hour(officer, day) or changed
			Officer.STATUS_READY:
				var unit: PoliceUnit = get_unit_of(officer)
				if unit != null and is_on_street(unit):
					officer.change_energy(-cfg.energy_per_hour)
					officer.duty_hours += 1.0
					if officer.duty_hours > cfg.shift_max_hours:
						change_mood(officer, &"long_shift_hour")
				else:
					officer.change_energy(cfg.energy_rest_per_hour * (cfg.energy_gym_factor if gym else 1.0))
					officer.duty_hours = maxf(officer.duty_hours - 2.0, 0.0)
	for unit: PoliceUnit in units:
		_unit_hour(unit)
	if changed:
		roster_changed.emit()


func is_on_street(unit: PoliceUnit) -> bool:
	return unit.state != PoliceUnit.STATE_STATION and unit.state != PoliceUnit.STATE_OUT


func _unit_hour(unit: PoliceUnit) -> void:
	var crew: Array[Officer] = get_crew(unit)
	if crew.is_empty():
		return
	if is_on_street(unit):
		unit.shift_hours += 1.0
		if crew.size() >= 2 and int(unit.shift_hours) % cfg.pair_shift_hours == 0:
			for a: Officer in crew:
				for b: Officer in crew:
					if a != b:
						a.shifts_with[b.id] = int(a.shifts_with.get(b.id, 0)) + 1
		var tired: bool = unit.shift_hours >= cfg.shift_max_hours or UnitOutcomes.crew_energy(crew) < cfg.energy_low
		if tired and not unit.asked_rest and not unit.resting and (unit.task == null or unit.task.is_routine()):
			unit.asked_rest = true
			rest_requested.emit(unit)
			if rest_requested.get_connections().is_empty():
				rest_unit(unit)
		elif tired and unit.asked_rest and int(unit.shift_hours) % NO_SMALL_TALK_HOURS == 0:
			unit.asked_rest = false
	else:
		unit.shift_hours = maxf(unit.shift_hours - 3.0, 0.0)
		if unit.resting and UnitOutcomes.crew_energy(crew) >= cfg.energy_ready:
			unit.resting = false
			unit.asked_rest = false
			unit.shift_hours = 0.0
			units_changed.emit()


func _train_hour(officer: Officer, day: int) -> bool:
	officer.change_energy(-cfg.training_energy_per_hour)
	officer.training_hours += 1
	if officer.training_hours < cfg.training_shift_hours:
		return false
	officer.training_hours = 0
	add_xp(officer, cfg.xp_training_shift)
	var boost_item: StringName = cfg.training_boost_items.get(officer.training_skill, &"") as StringName
	var boosted: bool = boost_item != &"" and EconomySystem.owns(boost_item)
	officer.training_progress += UnitOutcomes.training_step(cfg, officer.get_skill(officer.training_skill), boosted)
	if officer.training_progress >= 0.999:
		officer.training_progress = 0.0
		officer.add_skill(officer.training_skill, 1)
		officer.log_event(day, TimeWeather.get_minute_of_day(), "OFF_LOG_TRAINED", {"skill_key": OfficerConfig.skill_name_key(officer.training_skill)})
		training_point.emit(officer, officer.training_skill)
		officer.status = Officer.STATUS_READY
		_crew_changed(officer)
	elif officer.energy < cfg.energy_low:
		officer.status = Officer.STATUS_READY
		_crew_changed(officer)
	return true


## 07:00: men arrive, leave the hospital, come back from courses; the new list; the free officers nobody picked.
func process_morning(day: int) -> void:
	refresh_list(day)
	var arrived: Array[Officer] = []
	for officer: Officer in officers:
		if officer.until_day > day:
			continue
		match officer.status:
			Officer.STATUS_ARRIVING:
				officer.status = Officer.STATUS_READY
				arrived.append(officer)
			Officer.STATUS_HOSPITAL:
				officer.status = Officer.STATUS_READY
				officer.wound_level = &""
				officer.energy = Officer.ENERGY_MAX
				officer.log_event(day, MORNING_HOUR * 60, "OFF_LOG_BACK")
				officer_returned.emit(officer)
			Officer.STATUS_COURSE:
				officer.status = Officer.STATUS_READY
				if officer.learning_specialty != &"":
					officer.specialty = officer.learning_specialty
					officer.learning_specialty = &""
				elif officer.course_skill != &"":
					officer.add_skill(officer.course_skill, cfg.course_points)
					officer.course_skill = &""
				officer.log_event(day, MORNING_HOUR * 60, "OFF_LOG_COURSE")
				course_finished.emit(officer)
			Officer.STATUS_DAY_OFF:
				officer.status = Officer.STATUS_READY
				officer.energy = Officer.ENERGY_MAX
			_:
				continue
		_crew_changed(officer)
	sync_payroll()
	auto_form_units()
	for officer: Officer in arrived:
		officer_arrived.emit(officer)
	if get_free_picks() > 0:
		if free_waiting_since < 0:
			free_waiting_since = day
		elif day - free_waiting_since >= cfg.free_pick_auto_days:
			_auto_pick(day)
	_morning_moments(day)
	roster_changed.emit()


func _auto_pick(day: int) -> void:
	while get_free_picks() > 0 and not candidates.is_empty():
		var best: Officer = candidates[0]
		for candidate: Officer in candidates:
			if candidate.get_skill_sum() > best.get_skill_sum():
				best = candidate
		if hire(best.id, true, day) == null:
			return


## At most two small moments a morning.
func _morning_moments(day: int) -> void:
	var told: int = 0
	for officer: Officer in officers:
		if told >= 2:
			return
		if not officer.is_available():
			continue
		var roll: float = rng.randf()
		if day > officer.joined_day + 1 and day % BIRTHDAY_CYCLE == officer.birthday:
			change_mood(officer, &"birthday")
			moment.emit(officer, &"birthday")
			told += 1
		elif officer.zero_mood_days >= cfg.transfer_after_zero_days:
			moment.emit(officer, &"transfer")
			told += 1
		elif officer.mood < 45 and roll < 0.25:
			moment.emit(officer, &"day_off")
			told += 1
		elif officer.mood > 85 and roll < 0.12:
			moment.emit(officer, &"thanks")
			told += 1
		elif roll > 0.96:
			moment.emit(officer, &"treat")
			told += 1


## Midnight: a quiet patrol day gives XP, moods drift, debt, trust from disciplined patrols, rough men, finds.
func process_day_end(_day: int) -> void:
	var debt: bool = EconomySystem.station_funds < 0
	for officer: Officer in officers:
		var base: int = cfg.mood_base + (cfg.mood_base_bonus if officer.rank >= cfg.mood_base_rank else 0)
		if officer.mood > base:
			officer.mood = maxi(officer.mood - cfg.mood_drift_per_day, base)
		elif officer.mood < base and officer.mood > 0:
			officer.mood = mini(officer.mood + cfg.mood_drift_per_day, base)
		if debt:
			change_mood(officer, &"station_debt_day")
		officer.zero_mood_days = officer.zero_mood_days + 1 if officer.mood <= 0 else 0
	for unit: PoliceUnit in units:
		if unit.home_district < 0 or not has_crew(unit):
			continue
		var crew: Array[Officer] = get_crew(unit)
		CrimeSystem.record_activity(unit.home_district)
		var rough: bool = false
		for officer: Officer in crew:
			officer.add_stat(&"patrol_days")
			add_xp(officer, cfg.xp_quiet_patrol_day)
			rough = rough or (officer.get_skill(OfficerConfig.DISCIPLINE) <= 3 and officer.mood < cfg.mood_low)
		if rough:
			CrimeSystem.change_trust(unit.home_district, -1.0)
			moment.emit(crew[0], &"gruff")
		elif unit.kind == OfficerConfig.KIND_PATROL and get_unit_skill(unit, OfficerConfig.DISCIPLINE) >= 5:
			CrimeSystem.change_trust(unit.home_district, 1.0)
		if unit.kind == OfficerConfig.KIND_K9 and rng.randf() < 0.4:
			EconomySystem.add_income(EconomySystem.WALLET_STATION, rng.randi_range(2, 6) * 50, &"k9_find")
			moment.emit(crew[0], &"find")
		elif unit.kind == OfficerConfig.KIND_DETECTIVE and _day % 7 == 0:
			GameState.set_flag(&"detective_clues", int(GameState.get_flag(&"detective_clues", 0)) + 1)
			moment.emit(crew[0], &"clue")


## The player talks a man out of leaving (partD): works when he was treated well. Returns true when he stays.
func persuade_to_stay(officer: Officer) -> bool:
	var chance: float = 0.45 + 0.05 * float(officer.rank) + (0.2 if officer.praised_at > 0 else 0.0)
	officer.zero_mood_days = 0
	if rng.randf() < chance:
		change_mood(officer, &"persuaded")
		roster_changed.emit()
		return true
	transfer_out(officer)
	return false


# --- Save ----------------------------------------------------------------------------------------------------------------------

func get_save_state() -> Dictionary:
	return {
		"state_version": STATE_VERSION, "next_id": next_id, "free_taken": free_taken, "free_since": free_waiting_since,
		"week": list_week, "seed": academy_seed,
		"officers": officers.map(func(o: Officer) -> Dictionary: return o.get_state()),
		"candidates": candidates.map(func(o: Officer) -> Dictionary: return o.get_state()),
		"units": units.filter(func(u: PoliceUnit) -> bool: return not u.loaned).map(func(u: PoliceUnit) -> Dictionary: return u.get_state()),
	}


## Restores the roster. {} (a save from before the officers system) starts empty and takes over the old tablet list.
func apply_save_state(state: Dictionary) -> void:
	officers.clear()
	candidates.clear()
	units.clear()
	next_id = maxi(1, int(state.get("next_id", 1)))
	free_taken = int(state.get("free_taken", 0))
	free_waiting_since = int(state.get("free_since", -1))
	list_week = int(state.get("week", -1))
	academy_seed = int(state.get("seed", academy_seed))
	for item: Variant in state.get("officers", []) as Array:
		officers.append(Officer.from_state(item as Dictionary))
	for item: Variant in state.get("candidates", []) as Array:
		candidates.append(Officer.from_state(item as Dictionary))
	for item: Variant in state.get("units", []) as Array:
		units.append(PoliceUnit.from_state(item as Dictionary))
	if state.is_empty():
		_import_legacy()
	last_hour_index = _hour_index()
	sync_payroll()
	sync_patrols()
	candidates_changed.emit()
	roster_changed.emit()
	units_changed.emit()


func _import_legacy() -> void:
	var old: Variant = GameState.get_flag(LEGACY_FLAG, {})
	if not old is Dictionary:
		return
	for item: Variant in (old as Dictionary).get("officers", []) as Array:
		var row: Dictionary = item as Dictionary
		var list_rng: RandomNumberGenerator = RandomNumberGenerator.new()
		list_rng.seed = hash([academy_seed, int(row.get("id", 0))])
		var officer: Officer = _make_candidate(list_rng, TimeWeather.day, 0)
		officer.joined_day = int(row.get("joined_day", 1))
		officer.star = false
		officer.leaves_list_day = 0
		officer.free_pick = str(row.get("source", "")) == "free"
		free_taken += 1 if officer.free_pick else 0
		officers.append(officer)
	auto_form_units()
