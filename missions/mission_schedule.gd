class_name MissionSchedule
extends RefCounted
## When a mission may start (partC section 6): time windows, weekdays, "rest until tomorrow", and how far the clock
## has to run when the player waits at the station. Pure functions over TimeWeather's day and hour.
## Day 1 is a Sunday (mission 0.1 "day one"), so weekday = (day - 1) mod 7.

const NIGHT_FROM: float = 20.0
const NIGHT_TO: float = 5.0
## "Tomorrow morning" of a rest (hour).
const MORNING_HOUR: float = 6.0
const DAYS_PER_WEEK: int = 7
const HOURS_PER_DAY: float = 24.0
const SUNDAY: int = 0
const MONDAY: int = 1
const TUESDAY: int = 2
const WEDNESDAY: int = 3
const THURSDAY: int = 4
const FRIDAY: int = 5
const SATURDAY: int = 6
const WEEKDAY_KEYS: Array[String] = ["STAGE_WEEKDAY_0", "STAGE_WEEKDAY_1", "STAGE_WEEKDAY_2", "STAGE_WEEKDAY_3",
	"STAGE_WEEKDAY_4", "STAGE_WEEKDAY_5", "STAGE_WEEKDAY_6"]


## Weekday (0 = Sunday) of a game day.
static func weekday_of(day: int) -> int:
	return posmod(day - 1, DAYS_PER_WEEK)


## 20.5 -> "20:30".
static func format_hour(hour: float) -> String:
	var minutes: int = roundi(fposmod(hour, HOURS_PER_DAY) * 60.0)
	@warning_ignore("integer_division")
	return "%02d:%02d" % [minutes / 60 % 24, minutes % 60]


## Day (counted from this one: 0 = today) and hour after some hours have passed.
static func moment_after(hour: float, hours: float) -> Vector2:
	var total: float = hour + hours
	return Vector2(floorf(total / HOURS_PER_DAY), fposmod(total, HOURS_PER_DAY))


## The window of a mission as [from, to) hours; to may be smaller than from (over midnight). [] = any hour.
static func window_hours(data: MissionData) -> Array[float]:
	match data.time_window:
		&"night":
			return [NIGHT_FROM, NIGHT_TO]
		&"day":
			return [NIGHT_TO, NIGHT_FROM]
		&"hours":
			return [data.hour_from, data.hour_to]
	return []


static func is_hour_in(hour: float, window: Array[float]) -> bool:
	if window.is_empty():
		return true
	if window[0] <= window[1]:
		return hour >= window[0] and hour < window[1]
	return hour >= window[0] or hour < window[1]


## True when the clock fits the mission's hours.
static func is_hour_open(data: MissionData, hour: float) -> bool:
	return is_hour_in(hour, window_hours(data))


## True when the day fits (weekday). The hours after midnight of a night window belong to the evening before.
static func is_day_open(data: MissionData, day: int, hour: float) -> bool:
	if data.weekday < 0:
		return true
	var window: Array[float] = window_hours(data)
	var over_midnight: bool = not window.is_empty() and window[0] > window[1]
	var night_of: int = day - 1 if over_midnight and hour < window[1] else day
	return weekday_of(night_of) == data.weekday


## Game hours from (day, hour) until the mission may start; 0 when it may start now. earliest_day (with
## MORNING_HOUR) is the end of a rest.
static func hours_until_open(data: MissionData, day: int, hour: float, earliest_day: int = 0) -> float:
	var waited: float = 0.0
	var d: int = day
	var h: float = hour
	if earliest_day > day or (earliest_day == day and hour < MORNING_HOUR):
		waited = float(earliest_day - day) * HOURS_PER_DAY + MORNING_HOUR - hour
		d = earliest_day
		h = MORNING_HOUR
	var window: Array[float] = window_hours(data)
	for _attempt: int in DAYS_PER_WEEK * 2 + 2:
		if is_hour_in(h, window) and is_day_open(data, d, h):
			return waited
		# Next moment when something can change: the start of the window, or midnight / the next day.
		var next: float = window[0] if not window.is_empty() and h < window[0] else HOURS_PER_DAY
		if next >= HOURS_PER_DAY:
			waited += HOURS_PER_DAY - h
			d += 1
			h = 0.0
		else:
			waited += next - h
			h = next
	return waited
