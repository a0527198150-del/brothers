extends Node
## CrimeSystem (autoload): crime meter and trust meter per district (both 0..100), the crime floor,
## crime tiers, the daily drift, criminal-car counts. Holds numbers per district index
## (0 .. Constants.DISTRICT_COUNT - 1, order of data/districts/crime_config.tres).
## Rules (CLAUDE.md §7.3, partA crime meter): crime never rises above the district's start value; while
## the district's mafia head is free it never drops below the floor (35); after the head's arrest the
## floor is gone and at the next morning step the district drops to 0 ("cleaned", once); a cleaned
## district never rises above 10. A clean arrest in a dispatch call or the open world lowers crime x1.5.
## Crime progress (data/economy/crime_progress.tres): every finished mission (not a replay) removes its
## number once, and every dispatch call removes its call type's number (apply_call_progress).

@warning_ignore_start("unused_signal")
signal crime_changed(district: int, value: float)
signal trust_changed(district: int, value: float)
signal district_cleaned(district: int)
@warning_ignore_restore("unused_signal")
## The crime tier of a district changed (0 = controlled ... 4 = clean).
signal tier_changed(district: int, old_tier: int, new_tier: int)
## A mafia head was arrested; his districts will be cleaned at the next morning step.
signal boss_arrested(boss_id: StringName)

const CONFIG_PATH: String = "res://data/districts/crime_config.tres"
## Crime removed per mission and per dispatch call type.
const CRIME_PROGRESS_PATH: String = "res://data/economy/crime_progress.tres"
## Format of this system's section in the save file (2: missions whose crime progress was applied).
const STATE_VERSION: int = 2
const TIER_CONTROLLED: int = 0
const TIER_DANGEROUS: int = 1
const TIER_RECOVERING: int = 2
const TIER_ALMOST_CLEAN: int = 3
const TIER_CLEAN: int = 4

## Crime meter per district, 0 .. 100.
var crime: Array[float] = []
## Trust meter per district, 0 .. 100.
var trust: Array[float] = []
## True while the district's mafia head is free (not arrested yet), per district.
var boss_free: Array[bool] = []
## True once the district reached 0 and became "clean" (the grant and XP were given), per district.
var cleaned: Array[bool] = []
## True when the head was arrested and the district waits for the morning step, per district.
var pending_clean: Array[bool] = []
## Police activity (calls, arrests, patrol) seen today, per district.
var activity_today: Array[bool] = []
## Crime already removed today by the player's own patrol (positive), per district.
var patrol_removed_today: Array[float] = []
## Patrol units posted per district: an Array of unit type ids (&"cruiser", &"motorcycle", &"k9",
## &"detectives") for each district.
var patrol_units: Array[Array] = []
## Rules and the seven districts.
var config: CrimeConfig = null
var districts: Array[DistrictData] = []
## Crime removed per mission / per dispatch call type.
var progress: CrimeProgress = null
## Missions whose crime progress was already applied (each mission lowers crime once).
var progress_missions: Array[StringName] = []


func _init() -> void:
	config = load(CONFIG_PATH) as CrimeConfig
	if config != null:
		for path: String in config.district_paths:
			var district: DistrictData = load(path) as DistrictData
			if district == null:
				push_error("CrimeSystem: missing district %s" % path)
				continue
			districts.append(district)
	progress = load(CRIME_PROGRESS_PATH) as CrimeProgress
	if progress == null:
		push_warning("CrimeSystem: missing %s, missions and calls use the defaults" % CRIME_PROGRESS_PATH)
		progress = CrimeProgress.new()
	reset_state()


func _ready() -> void:
	var time_weather: Node = get_node_or_null(^"/root/TimeWeather")
	if time_weather == null:
		return
	if time_weather.has_signal(&"hour_changed"):
		time_weather.connect(&"hour_changed", _on_hour_changed)
	if time_weather.has_signal(&"day_changed"):
		time_weather.connect(&"day_changed", _on_day_changed)
	var missions: Node = get_node_or_null(^"/root/MissionManager")
	if missions != null and missions.has_signal(&"mission_completed"):
		missions.connect(&"mission_completed", _on_mission_completed)


## Back to a new game: start values of every district. No signals.
func reset_state() -> void:
	var count: int = Constants.DISTRICT_COUNT
	crime.resize(count)
	trust.resize(count)
	boss_free.resize(count)
	cleaned.resize(count)
	pending_clean.resize(count)
	activity_today.resize(count)
	patrol_removed_today.resize(count)
	patrol_units.resize(count)
	for i: int in count:
		var data: DistrictData = get_district_data(i)
		crime[i] = data.start_crime if data != null else 0.0
		trust[i] = data.start_trust if data != null else 0.0
		boss_free[i] = true
		cleaned[i] = false
		pending_clean[i] = false
		activity_today[i] = false
		patrol_removed_today[i] = 0.0
		patrol_units[i] = []
	progress_missions.clear()


# --- queries -------------------------------------------------------------------------------------

## The DistrictData of [param district], or null.
func get_district_data(district: int) -> DistrictData:
	if district < 0 or district >= districts.size():
		return null
	return districts[district]


## Index of the district with [param district_id] (-1 when unknown).
func get_district_index(district_id: StringName) -> int:
	for data: DistrictData in districts:
		if data.district_id == district_id:
			return data.index
	return -1


## Translation key of the district name.
func get_district_name_key(district: int) -> String:
	var data: DistrictData = get_district_data(district)
	return data.name_key if data != null else ""


## Crime 0..100 of [param district].
func get_crime(district: int) -> float:
	return crime[district] if _valid(district) else 0.0


## Trust 0..100 of [param district].
func get_trust(district: int) -> float:
	return trust[district] if _valid(district) else 0.0


## Lowest crime the district may have now: the floor (35) while its mafia head is free, else 0.
func get_crime_min(district: int) -> float:
	return config.crime_floor if _valid(district) and boss_free[district] else 0.0


## Highest crime the district may have now: its start value, or 10 once it was cleaned.
func get_crime_max(district: int) -> float:
	if not _valid(district):
		return 0.0
	if cleaned[district]:
		return config.cleaned_crime_cap
	var data: DistrictData = get_district_data(district)
	return data.start_crime if data != null else config.meter_max


## Tier of a crime value: TIER_CONTROLLED (75-100), TIER_DANGEROUS (50-74), TIER_RECOVERING (25-49),
## TIER_ALMOST_CLEAN (1-24, i.e. above 0 and below 25), TIER_CLEAN (0).
func get_tier_for_value(value: float) -> int:
	if value <= 0.0:
		return TIER_CLEAN
	# The last tier (clean) is only exactly 0; anything above 0 is at least "almost clean".
	for i: int in config.tier_min_crime.size() - 1:
		if value >= config.tier_min_crime[i]:
			return i
	return TIER_ALMOST_CLEAN


## Crime tier of [param district].
func get_tier(district: int) -> int:
	return get_tier_for_value(get_crime(district))


## Tier id (&"controlled", &"dangerous", &"recovering", &"almost_clean", &"clean").
func get_tier_id(tier: int) -> StringName:
	return config.tier_ids[clampi(tier, 0, config.tier_ids.size() - 1)]


## Translation key of the tier name shown on the crime meter.
func get_tier_name_key(tier: int) -> String:
	return config.tier_name_keys[clampi(tier, 0, config.tier_name_keys.size() - 1)]


## Color of the tier (red, orange, yellow, green, green).
func get_tier_color(tier: int) -> Color:
	return config.tier_colors[clampi(tier, 0, config.tier_colors.size() - 1)]


## Trust tier of a trust value: 0 suspicious (0-24), 1 careful (25-49), 2 cooperative (50-74),
## 3 with you (75-100).
func get_trust_tier_for_value(value: float) -> int:
	var result: int = 0
	for i: int in config.trust_tier_min.size():
		if value >= config.trust_tier_min[i]:
			result = i
	return result


## Trust tier of [param district].
func get_trust_tier(district: int) -> int:
	return get_trust_tier_for_value(get_trust(district))


## Translation key of a trust tier.
func get_trust_tier_name_key(tier: int) -> String:
	return config.trust_tier_name_keys[clampi(tier, 0, config.trust_tier_name_keys.size() - 1)]


## Max criminal cars for a crime value: ceil(crime x 0.08) by day, ceil(crime x 0.12) by night, never
## more than half of the traffic cap of [param quality_level] (Constants.QUALITY_TRAFFIC_CAP x
## Constants.CRIMINAL_CARS_MAX_FRACTION), and 0 at crime 0.
func compute_criminal_car_count(crime_value: float, is_night: bool, quality_level: int) -> int:
	if crime_value <= 0.0:
		return 0
	var factor: float = config.criminal_cars_night_factor if is_night else config.criminal_cars_day_factor
	# A tiny epsilon keeps float noise (e.g. 100 x 0.08 = 8.0000001) from adding a car.
	var wanted: int = ceili(crime_value * factor - 0.0001)
	var level: int = clampi(quality_level, 0, Constants.QUALITY_TRAFFIC_CAP.size() - 1)
	var cap: int = floori(_to_float(Constants.QUALITY_TRAFFIC_CAP[level]) * Constants.CRIMINAL_CARS_MAX_FRACTION)
	return clampi(wanted, 0, cap)


## Max criminal cars around the player in [param district] now.
func get_criminal_car_count(district: int, is_night: bool, quality_level: int) -> int:
	return compute_criminal_car_count(get_crime(district), is_night, quality_level)


# --- changes -------------------------------------------------------------------------------------

## Sets the crime of [param district] inside the allowed range (floor / start value / cleaned cap).
## Emits crime_changed and tier_changed; a tier that improves raises trust (+5). Returns the new value.
func set_crime(district: int, value: float) -> float:
	if not _valid(district):
		return 0.0
	var old_value: float = crime[district]
	var new_value: float = clampf(value, get_crime_min(district), get_crime_max(district))
	if is_equal_approx(old_value, new_value):
		return old_value
	crime[district] = new_value
	crime_changed.emit(district, new_value)
	var old_tier: int = get_tier_for_value(old_value)
	var new_tier: int = get_tier_for_value(new_value)
	if new_tier != old_tier:
		tier_changed.emit(district, old_tier, new_tier)
		if new_tier > old_tier:
			change_trust(district, _to_float(config.trust_event_deltas.get(&"crime_tier_improved", 0.0)) * _to_float(new_tier - old_tier))
	return new_value


## Changes the crime of [param district] by [param delta] (clamped by the rules). Returns the new value.
func change_crime(district: int, delta: float) -> float:
	if not _valid(district):
		return 0.0
	if delta < 0.0:
		activity_today[district] = true
	return set_crime(district, crime[district] + delta)


## Applies a crime event from crime_config.tres: &"call_unanswered" (+2), &"crime_succeeded" (+3),
## &"criminal_car_escaped" (+1), &"idle_day" (+2), &"criminal_car_stopped" (-2),
## &"hotspot_cleared" (-4), &"player_patrol_hour" (-1, at most -3 a day). For the variable events
## &"dispatch_arrest" (-1..-3), &"side_mission" (-3..-6) and &"story_mission" (-5..-12) pass
## [param amount] (clamped to the range; 0 = the mildest). [param clean_arrest] with an arrest event
## multiplies a reduction by 1.5. Returns the change actually applied.
func apply_event(district: int, event_id: StringName, amount: float = 0.0, clean_arrest: bool = false) -> float:
	if not _valid(district):
		return 0.0
	var delta: float = 0.0
	if config.event_ranges.has(event_id):
		var bounds: Vector2 = config.event_ranges[event_id]
		delta = bounds.y if is_zero_approx(amount) else clampf(amount, bounds.x, bounds.y)
	elif config.event_deltas.has(event_id):
		delta = _to_float(config.event_deltas[event_id])
	else:
		push_warning("CrimeSystem: unknown crime event %s" % event_id)
		return 0.0
	if event_id == &"player_patrol_hour":
		var room: float = maxf(config.player_patrol_daily_max - patrol_removed_today[district], 0.0)
		delta = maxf(delta, -room)
		patrol_removed_today[district] += -delta
		activity_today[district] = true
	if clean_arrest and delta < 0.0 and (event_id == &"dispatch_arrest" or event_id == &"criminal_car_stopped"):
		delta *= config.clean_arrest_crime_multiplier
	var before: float = crime[district]
	change_crime(district, delta)
	return crime[district] - before


## Crime change of an arrest of [param suspect_type] (partE §4.3: petty -0.5, gang member -1,
## armed soldier -2). [param context] is &"dispatch", &"open_world" or &"mission"; a clean arrest
## multiplies the reduction by 1.5 only in a dispatch call or the open world. A clean arrest also
## raises trust (+1). Returns the change applied.
func apply_arrest(district: int, suspect_type: StringName, context: StringName, clean_arrest: bool) -> float:
	if not _valid(district):
		return 0.0
	var rewards: ArrestRewardTable = load(EconomyTables.ARREST_REWARDS_PATH) as ArrestRewardTable
	var row: ArrestRewardData = rewards.find(suspect_type) if rewards != null else null
	if row == null:
		push_warning("CrimeSystem: unknown suspect type %s" % suspect_type)
		return 0.0
	var delta: float = row.crime_delta
	if clean_arrest and config.clean_bonus_contexts.has(context):
		delta *= config.clean_arrest_crime_multiplier
	if clean_arrest:
		apply_trust_event(district, &"clean_arrest")
	var before: float = crime[district]
	change_crime(district, delta)
	return crime[district] - before


## Crime progress of a finished mission: removes the mission's number from crime_progress.tres (its
## own number, or the story / side default) once per mission, through the partA event
## [param event_id] (&"story_mission" -5..-12, &"side_mission" -3..-6). Returns the change applied
## (0 when the mission was already counted).
func apply_mission_progress(mission_id: StringName, district: int, event_id: StringName = &"story_mission", xp_source: StringName = &"story") -> float:
	if not _valid(district) or progress_missions.has(mission_id):
		return 0.0
	progress_missions.append(mission_id)
	var drop: float = progress.get_mission_drop(mission_id, xp_source)
	if is_zero_approx(drop):
		return 0.0
	return apply_event(district, event_id, -drop)


## Crime progress of a finished dispatch call of [param call_type_id] in [param district]: its number
## from crime_progress.tres through the &"dispatch_arrest" event (-1..-3), x1.5 when [param clean].
## Returns the change applied.
func apply_call_progress(district: int, call_type_id: StringName, clean: bool) -> float:
	if not _valid(district):
		return 0.0
	var drop: float = progress.get_call_drop(call_type_id)
	if is_zero_approx(drop):
		record_activity(district)
		return 0.0
	return apply_event(district, &"dispatch_arrest", -drop, clean)


## Marks police activity in [param district] today (stops the idle-day rise).
func record_activity(district: int) -> void:
	if _valid(district):
		activity_today[district] = true


## Posts a patrol unit of [param unit_type] in [param district].
func add_patrol_unit(district: int, unit_type: StringName) -> bool:
	if not _valid(district) or not config.patrol_unit_daily_deltas.has(unit_type):
		return false
	patrol_units[district].append(unit_type)
	return true


## Takes one patrol unit of [param unit_type] off [param district].
func remove_patrol_unit(district: int, unit_type: StringName) -> bool:
	if not _valid(district) or not patrol_units[district].has(unit_type):
		return false
	patrol_units[district].erase(unit_type)
	return true


## Daily crime change of the patrol units in [param district]: full for the first three units,
## half from the fourth on (strongest units count first).
func compute_patrol_delta(district: int) -> float:
	if not _valid(district):
		return 0.0
	var values: Array[float] = []
	for unit_type: Variant in patrol_units[district]:
		values.append(_to_float(config.patrol_unit_daily_deltas.get(unit_type, 0.0)))
	values.sort()
	var total: float = 0.0
	for i: int in values.size():
		total += values[i] if i < config.patrol_units_full_count else values[i] * config.patrol_unit_extra_share
	return total


## Changes trust of [param district] by [param delta] (0..100). Returns the new value.
func change_trust(district: int, delta: float) -> float:
	if not _valid(district):
		return 0.0
	var new_value: float = clampf(trust[district] + delta, 0.0, config.meter_max)
	if not is_equal_approx(new_value, trust[district]):
		trust[district] = new_value
		trust_changed.emit(district, new_value)
	return trust[district]


## Applies a trust event from crime_config.tres (e.g. &"fast_response" +1, &"pedestrian_hit" -5).
## Variable events (&"resident_side_mission" +3..+5, &"civilian_car_hit_chase" -1..-5) take
## [param amount] (0 = the mildest). Returns the new trust.
func apply_trust_event(district: int, event_id: StringName, amount: float = 0.0) -> float:
	var delta: float = 0.0
	if config.trust_event_ranges.has(event_id):
		var bounds: Vector2 = config.trust_event_ranges[event_id]
		var mild: float = bounds.x if absf(bounds.x) < absf(bounds.y) else bounds.y
		delta = mild if is_zero_approx(amount) else clampf(amount, bounds.x, bounds.y)
	elif config.trust_event_deltas.has(event_id):
		delta = _to_float(config.trust_event_deltas[event_id])
	else:
		push_warning("CrimeSystem: unknown trust event %s" % event_id)
		return get_trust(district)
	return change_trust(district, delta)


## The mafia head [param boss_id] was arrested: the floor of his districts is gone now, and they drop
## to 0 at the next morning step (complete_pending_cleanups). Returns the affected district indexes.
func arrest_boss(boss_id: StringName) -> Array[int]:
	var affected: Array[int] = []
	for data: DistrictData in districts:
		if data.boss_id == boss_id and boss_free[data.index]:
			boss_free[data.index] = false
			pending_clean[data.index] = true
			affected.append(data.index)
	if not affected.is_empty():
		boss_arrested.emit(boss_id)
	return affected


## The morning step after a head's arrest (chapter-end scene, or the morning hour): every district
## that waits drops to 0 and becomes clean; district_cleaned is emitted once per district (the
## economy pays the $20,000 grant, the rank system the 500 XP). Returns the cleaned indexes.
func complete_pending_cleanups() -> Array[int]:
	var done: Array[int] = []
	for i: int in pending_clean.size():
		if not pending_clean[i]:
			continue
		pending_clean[i] = false
		set_crime(i, 0.0)
		if not cleaned[i]:
			cleaned[i] = true
			done.append(i)
			district_cleaned.emit(i)
	return done


## End of a game day: +2 in every district with a free head and no police activity today, the patrol
## units' daily reduction, then the daily counters start again.
func process_day_end() -> void:
	for i: int in crime.size():
		if boss_free[i] and not activity_today[i]:
			apply_event(i, &"idle_day")
		var patrol_delta: float = compute_patrol_delta(i)
		if patrol_delta < 0.0:
			change_crime(i, patrol_delta)
		activity_today[i] = false
		patrol_removed_today[i] = 0.0


## Save contract: this system's section of the save file (JSON-safe values only).
func get_save_state() -> Dictionary:
	var district_list: Array[Dictionary] = []
	for i: int in crime.size():
		var units: Array[String] = []
		for unit_type: Variant in patrol_units[i]:
			units.append(str(unit_type))
		district_list.append({
			"id": i,
			"crime": crime[i],
			"trust": trust[i],
			"boss_free": boss_free[i],
			"cleaned": cleaned[i],
			"pending_clean": pending_clean[i],
			"activity_today": activity_today[i],
			"patrol_removed_today": patrol_removed_today[i],
			"patrol_units": units,
		})
	var applied: Array[String] = []
	for mission_id: StringName in progress_missions:
		applied.append(String(mission_id))
	return {"state_version": STATE_VERSION, "districts": district_list, "progress_missions": applied}


## Save contract: restores what get_save_state() returned. Emits crime_changed and trust_changed for
## every district so the world can refresh.
func apply_save_state(state: Dictionary) -> void:
	reset_state()
	for entry: Variant in state.get("districts", []):
		if not entry is Dictionary:
			continue
		var row: Dictionary = entry
		var i: int = _to_int(row.get("id", -1))
		if not _valid(i):
			continue
		boss_free[i] = _to_bool(row.get("boss_free", true))
		cleaned[i] = _to_bool(row.get("cleaned", false))
		pending_clean[i] = _to_bool(row.get("pending_clean", false))
		activity_today[i] = _to_bool(row.get("activity_today", false))
		patrol_removed_today[i] = _to_float(row.get("patrol_removed_today", 0.0))
		crime[i] = clampf(_to_float(row.get("crime", crime[i])), get_crime_min(i), get_crime_max(i))
		trust[i] = clampf(_to_float(row.get("trust", trust[i])), 0.0, config.meter_max)
		var units: Array = []
		for unit_type: Variant in row.get("patrol_units", []):
			units.append(StringName(str(unit_type)))
		patrol_units[i] = units
	# Version 1 saves have no list: their missions count as not applied (harmless: replays never apply).
	for mission_id: Variant in state.get("progress_missions", []):
		var id: StringName = StringName(str(mission_id))
		if not progress_missions.has(id):
			progress_missions.append(id)
	for i: int in crime.size():
		crime_changed.emit(i, crime[i])
		trust_changed.emit(i, trust[i])


func _valid(district: int) -> bool:
	return district >= 0 and district < crime.size()


func _on_hour_changed(hour: int) -> void:
	if hour == config.morning_hour:
		complete_pending_cleanups()


func _on_day_changed(_day: int) -> void:
	process_day_end()


## A mission ended: its crime progress, unless it is a replay or the mission's own data already lowers
## crime (MissionData.crime_change, applied by MissionManager).
func _on_mission_completed(mission_id: StringName) -> void:
	var missions: Node = get_node_or_null(^"/root/MissionManager")
	if missions == null or bool(missions.get(&"is_replay")):
		return
	var data: MissionData = missions.call(&"load_mission", mission_id) as MissionData if missions.has_method(&"load_mission") else null
	if data == null:
		return
	if not is_zero_approx(data.crime_change):
		if not progress_missions.has(mission_id):
			progress_missions.append(mission_id)
		return
	apply_mission_progress(mission_id, data.district, data.crime_event_id, data.xp_source)


## Converts a Variant (e.g. a JSON number) to int without an unsafe call.
static func _to_int(value: Variant) -> int:
	return type_convert(value, TYPE_INT)


## Converts a Variant to float without an unsafe call.
static func _to_float(value: Variant) -> float:
	return type_convert(value, TYPE_FLOAT)


## Converts a Variant to bool without an unsafe call.
static func _to_bool(value: Variant) -> bool:
	return type_convert(value, TYPE_BOOL)
