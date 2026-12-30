class_name Officer
extends RefCounted
## One officer of the station (partD "the officer card"): a man with a name, a face (look seed), age, five skills,
## a trait, XP and an officer rank (the first eight ranks of the ladder), mood, energy, duty status, training,
## his specialty, his unit, statistics and an automatic history. Also a candidate on the academy list.
## Data only (JSON-safe with get_state / apply_state); OfficerForce changes it.

const STATUS_READY: StringName = &"ready"
const STATUS_ARRIVING: StringName = &"arriving"
const STATUS_TRAINING: StringName = &"training"
const STATUS_COURSE: StringName = &"course"
const STATUS_HOSPITAL: StringName = &"hospital"
const STATUS_DAY_OFF: StringName = &"day_off"
const STATUSES: Array[StringName] = [STATUS_READY, STATUS_ARRIVING, STATUS_TRAINING, STATUS_COURSE, STATUS_HOSPITAL,
		STATUS_DAY_OFF]
const FIRST_NAMES: int = 40
const LAST_NAMES: int = 36
const MOTTOS: int = 16
const MAX_HISTORY: int = 24
const MOOD_MAX: int = 100
const ENERGY_MAX: float = 100.0
const STAT_IDS: Array[StringName] = [&"arrests", &"clean_arrests", &"chases", &"calls", &"missions", &"wounds", &"patrol_days"]

var id: int = 0
## Numbers of the name keys OFF_FIRST_<n> / OFF_LAST_<n>.
var first: int = 1
var last: int = 1
var age: int = 30
var look_seed: int = 1
var skills: Dictionary = {}
var trait_id: StringName = &"warm"
var preferred_kind: StringName = OfficerConfig.KIND_PATROL
var motto: int = 1
var xp: int = 0
var rank: int = 1
var skill_points: int = 0
var mood: int = 65
var energy: float = Officer.ENERGY_MAX
var status: StringName = STATUS_READY
## Game day the present status ends (arrives, leaves the hospital, back from the course / day off).
var until_day: int = 0
var specialty: StringName = OfficerConfig.KIND_PATROL
var learning_specialty: StringName = &""
var training_skill: StringName = &""
var training_progress: float = 0.0
var training_hours: int = 0
var courses: Array[StringName] = []
var course_skill: StringName = &""
var unit_id: StringName = &""
## Other officer id -> shifts together.
var shifts_with: Dictionary = {}
var duty_hours: float = 0.0
var zero_mood_days: int = 0
var birthday: int = 1
var joined_day: int = 0
var free_pick: bool = false
var star: bool = false
## Last day the star candidate stays on the list (0 = the whole week).
var leaves_list_day: int = 0
var praised_at: int = -999
var visited_day: int = -1
var wound_level: StringName = &""
var stats: Dictionary = {}
var history: Array[Dictionary] = []


func _init() -> void:
	for skill: StringName in OfficerConfig.SKILLS:
		skills[skill] = 4
	for stat: StringName in STAT_IDS:
		stats[stat] = 0


## Radio / node id of the man: officer_<id>.
func get_node_id() -> StringName:
	return StringName("officer_%d" % id)


## First and family name (translated).
func get_full_name() -> String:
	return "%s %s" % [TranslationServer.translate("OFF_FIRST_%d" % first), TranslationServer.translate("OFF_LAST_%d" % last)]


## Family name only (radio).
func get_last_name() -> String:
	return String(TranslationServer.translate("OFF_LAST_%d" % last))


func get_skill(skill: StringName) -> int:
	return int(skills.get(skill, 1))


func get_skill_sum() -> int:
	var total: int = 0
	for skill: StringName in OfficerConfig.SKILLS:
		total += get_skill(skill)
	return total


func add_skill(skill: StringName, points: int) -> void:
	skills[skill] = clampi(get_skill(skill) + points, 1, OfficerConfig.shared().skill_max)


## Name key of his rank (same ladder as the player's).
func get_rank_name_key() -> String:
	return RankSystem.get_rank_name_key(rank)


## XP to the next officer rank (0 at the top).
func get_xp_to_next() -> int:
	var table: Array[int] = OfficerConfig.shared().rank_xp
	return maxi(table[rank] - xp, 0) if rank < table.size() else 0


func get_rank_progress() -> float:
	var table: Array[int] = OfficerConfig.shared().rank_xp
	if rank >= table.size():
		return 1.0
	return clampf(float(xp - table[rank - 1]) / float(maxi(table[rank] - table[rank - 1], 1)), 0.0, 1.0)


func change_mood(delta: int) -> void:
	mood = clampi(mood + delta, 0, MOOD_MAX)


func change_energy(delta: float) -> void:
	energy = clampf(energy + delta, 0.0, ENERGY_MAX)


## Works today: at the station or on the street.
func is_available() -> bool:
	return status == STATUS_READY


## Days left of a timed status on game day [param day].
func get_days_left(day: int) -> int:
	return maxi(until_day - day, 0)


func add_stat(stat: StringName, amount: int = 1) -> void:
	stats[stat] = int(stats.get(stat, 0)) + amount


## Adds a line to his history: [param key] is a text key, [param args] its values (text or numbers).
func log_event(day: int, minute: int, key: String, args: Dictionary = {}) -> void:
	history.append({"day": day, "minute": minute, "key": key, "args": args.duplicate()})
	while history.size() > MAX_HISTORY:
		history.pop_front()


## Voice pitch of this man on the radio (0.9 .. 1.1, always the same).
func get_pitch() -> float:
	return 0.9 + 0.2 * float(absi(hash(look_seed * 31 + 7)) % 1000) / 1000.0


## His look (face by seed, always a man in uniform).
func make_look() -> HumanLook:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = look_seed
	return HumanLook.police_officer(rng)


## JSON-safe copy.
func get_state() -> Dictionary:
	var skill_map: Dictionary = {}
	for skill: StringName in OfficerConfig.SKILLS:
		skill_map[String(skill)] = get_skill(skill)
	var with_map: Dictionary = {}
	for other: Variant in shifts_with:
		with_map[str(other)] = int(shifts_with[other])
	var stat_map: Dictionary = {}
	for stat: Variant in stats:
		stat_map[str(stat)] = int(stats[stat])
	return {
		"id": id, "first": first, "last": last, "age": age, "look": look_seed, "skills": skill_map, "trait": String(trait_id),
		"preferred": String(preferred_kind), "motto": motto, "xp": xp, "rank": rank, "points": skill_points, "mood": mood,
		"energy": energy, "status": String(status), "until": until_day, "specialty": String(specialty),
		"learning": String(learning_specialty), "training": String(training_skill), "progress": training_progress,
		"training_hours": training_hours, "courses": courses.map(func(c: StringName) -> String: return String(c)),
		"course_skill": String(course_skill), "unit": String(unit_id), "with": with_map, "duty": duty_hours,
		"zero_days": zero_mood_days, "birthday": birthday, "joined": joined_day, "free": free_pick, "star": star,
		"leaves": leaves_list_day, "praised": praised_at, "visited": visited_day, "wound": String(wound_level),
		"stats": stat_map, "history": history.duplicate(true),
	}


## Restores what get_state() returned (numbers may be floats after JSON).
static func from_state(state: Dictionary) -> Officer:
	var o: Officer = Officer.new()
	o.id = int(state.get("id", 0))
	o.first = clampi(int(state.get("first", 1)), 1, FIRST_NAMES)
	o.last = clampi(int(state.get("last", 1)), 1, LAST_NAMES)
	o.age = int(state.get("age", 30))
	o.look_seed = int(state.get("look", 1))
	var skill_map: Dictionary = state.get("skills", {}) as Dictionary
	for skill: StringName in OfficerConfig.SKILLS:
		o.skills[skill] = clampi(int(skill_map.get(String(skill), 4)), 1, OfficerConfig.shared().skill_max)
	o.trait_id = StringName(str(state.get("trait", "warm")))
	o.preferred_kind = StringName(str(state.get("preferred", "patrol")))
	o.motto = int(state.get("motto", 1))
	o.xp = int(state.get("xp", 0))
	o.rank = clampi(int(state.get("rank", 1)), 1, OfficerConfig.shared().rank_xp.size())
	o.skill_points = int(state.get("points", 0))
	o.mood = clampi(int(state.get("mood", 65)), 0, MOOD_MAX)
	o.energy = clampf(float(state.get("energy", ENERGY_MAX)), 0.0, ENERGY_MAX)
	o.status = StringName(str(state.get("status", "ready")))
	if not STATUSES.has(o.status):
		o.status = STATUS_READY
	o.until_day = int(state.get("until", 0))
	o.specialty = StringName(str(state.get("specialty", "patrol")))
	o.learning_specialty = StringName(str(state.get("learning", "")))
	o.training_skill = StringName(str(state.get("training", "")))
	o.training_progress = float(state.get("progress", 0.0))
	o.training_hours = int(state.get("training_hours", 0))
	for course: Variant in state.get("courses", []) as Array:
		o.courses.append(StringName(str(course)))
	o.course_skill = StringName(str(state.get("course_skill", "")))
	o.unit_id = StringName(str(state.get("unit", "")))
	var with_map: Dictionary = state.get("with", {}) as Dictionary
	for other: Variant in with_map:
		o.shifts_with[str(other).to_int()] = int(with_map[other])
	o.duty_hours = float(state.get("duty", 0.0))
	o.zero_mood_days = int(state.get("zero_days", 0))
	o.birthday = int(state.get("birthday", 1))
	o.joined_day = int(state.get("joined", 0))
	o.free_pick = bool(state.get("free", false))
	o.star = bool(state.get("star", false))
	o.leaves_list_day = int(state.get("leaves", 0))
	o.praised_at = int(state.get("praised", -999))
	o.visited_day = int(state.get("visited", -1))
	o.wound_level = StringName(str(state.get("wound", "")))
	var stat_map: Dictionary = state.get("stats", {}) as Dictionary
	for stat: Variant in stat_map:
		o.stats[StringName(str(stat))] = int(stat_map[stat])
	for item: Variant in state.get("history", []) as Array:
		if item is Dictionary:
			var row: Dictionary = item
			o.history.append({"day": int(row.get("day", 0)), "minute": int(row.get("minute", 0)), "key": str(row.get("key", "")),
				"args": (row.get("args", {}) as Dictionary).duplicate()})
	return o
