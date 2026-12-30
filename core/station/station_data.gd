class_name StationData
extends RefCounted
## Reads the JSON tables of the station and the case files (data/station, data/cases) and answers the
## small questions all their models share: the game clock in hours, and "is this condition met?".

const HOURS_PER_DAY: float = Constants.HOURS_PER_DAY

static var _cache: Dictionary = {}


## The table at [param path] (parsed once).
static func read(path: String) -> Dictionary:
	if not _cache.has(path):
		var json: JSON = load(path) as JSON
		if json == null or not json.data is Dictionary:
			push_error("StationData: cannot read %s" % path)
			return {}
		_cache[path] = json.data
	return _cache[path]


## Game time in hours since the start of day 1 (day 1, 12:00 = 12.0).
static func now_hours() -> float:
	return float(TimeWeather.day - Constants.START_DAY) * HOURS_PER_DAY + TimeWeather.hour


## Game time of [param hour] on [param day], in the same unit as now_hours().
static func hours_at(day: int, hour: float) -> float:
	return float(day - Constants.START_DAY) * HOURS_PER_DAY + hour


## Clock text "HH:MM" of a time given in hours since day 1.
static func clock_text(hours: float) -> String:
	var minute: int = roundi(fposmod(hours, HOURS_PER_DAY) * Constants.MINUTES_PER_HOUR) % int(HOURS_PER_DAY * Constants.MINUTES_PER_HOUR)
	return "%02d:%02d" % [floori(float(minute) / Constants.MINUTES_PER_HOUR), minute % int(Constants.MINUTES_PER_HOUR)]


## Day number of a time given in hours since day 1.
static func day_of(hours: float) -> int:
	return floori(hours / HOURS_PER_DAY) + Constants.START_DAY


## "day 4 · 21:42:13" of an absolute hour, as under a security picture.
static func moment_text(hours: float) -> String:
	var rest: float = fposmod(hours, 24.0)
	var seconds: int = floori(rest * 3600.0)
	return text("CAM_WALL_CLOCK").format({"day": day_of(hours), "time": "%02d:%02d:%02d" % [floori(seconds / 3600.0), floori(seconds / 60.0) % 60, seconds % 60]})


## Real seconds that [param hours] game hours take.
static func real_seconds(hours: float) -> float:
	return hours * Constants.REAL_SECONDS_PER_GAME_HOUR


static func i(value: Variant) -> int:
	return type_convert(value, TYPE_INT)


static func f(value: Variant) -> float:
	return type_convert(value, TYPE_FLOAT)


static func b(value: Variant) -> bool:
	return type_convert(value, TYPE_BOOL)


## A Dictionary out of a save file or table ({} when [param value] is something else).
static func dict(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}


## An Array out of a save file or table ([] when [param value] is something else).
static func list(value: Variant) -> Array:
	return value if value is Array else []


## Array[StringName] from a list of strings.
static func names(value: Variant) -> Array[StringName]:
	var result: Array[StringName] = []
	for item: Variant in list(value):
		result.append(StringName(str(item)))
	return result


## Array[String] from any list (for JSON).
static func texts(value: Array) -> Array[String]:
	var result: Array[String] = []
	for item: Variant in value:
		result.append(str(item))
	return result


## True when the mafia head [param boss_id] was arrested.
static func is_boss_arrested(boss_id: StringName) -> bool:
	for d: int in CrimeSystem.districts.size():
		if CrimeSystem.districts[d].boss_id == boss_id:
			return not CrimeSystem.boss_free[d]
	return false


## Condition of the content tables: {"always": true}, {"mission": id}, {"boss": id}, {"clean": district},
## {"rank": n}, {"stat": [name, count]} (from [param stats]). {"event": id} is never met by itself.
static func is_met(when: Dictionary, stats: Dictionary = {}) -> bool:
	if b(when.get("always", false)):
		return true
	if when.has("mission"):
		return MissionManager.is_completed(StringName(str(when["mission"])))
	if when.has("boss"):
		return is_boss_arrested(StringName(str(when["boss"])))
	if when.has("clean"):
		var d: int = i(when["clean"])
		return d < CrimeSystem.cleaned.size() and CrimeSystem.cleaned[d]
	if when.has("rank"):
		return RankSystem.rank >= i(when["rank"])
	if when.has("stat"):
		var pair: Array = list(when["stat"])
		return pair.size() == 2 and i(stats.get(str(pair[0]), 0)) >= i(pair[1])
	return false


## Translated text of [param key].
static func text(key: String) -> String:
	return String(TranslationServer.translate(key))
