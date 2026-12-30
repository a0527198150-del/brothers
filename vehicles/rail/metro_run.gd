class_name MetroRun
extends RefCounted
## One train of the red line on its way from end to end: a clock on a MetroProfile. Missions slow the clock down
## (stop in the tunnel) or hold it in a station (doors stay open).

var number: int = 0
var direction: int = 1
var profile: MetroProfile = null
## Seconds since the run began at its first station.
var t: float = 0.0
## Clock rate: 1 = timetable, 0 = standing; glides to [member wanted_rate] so the train brakes softly.
var rate: float = 1.0
var wanted_rate: float = 1.0
## Station where the train waits with open doors until [member held_at] is cleared.
var held_at: StringName = &""
var train: MetroTrain = null
const RATE_CHANGE: float = 0.22


static func create(new_number: int, for_direction: int, at_t: float = 0.0) -> MetroRun:
	var r: MetroRun = MetroRun.new()
	r.number = new_number
	r.direction = for_direction
	r.profile = MetroProfile.get_profile(for_direction)
	r.t = at_t
	return r


func step(delta: float) -> void:
	rate = move_toward(rate, wanted_rate, RATE_CHANGE * delta)
	var next: float = t + delta * rate
	if held_at != &"":
		var k: int = profile.stations.find(held_at)
		# Holds in the middle of the stop: doors open.
		var hold_t: float = (profile.arrive_s[k] + profile.depart_s[k]) * 0.5
		if t <= hold_t and next > hold_t:
			next = hold_t
	t = next


func is_done() -> bool:
	return t >= profile.total_s


func get_s() -> float:
	return profile.place(t)


func get_speed() -> float:
	return profile.speed(t) * rate


func get_doors() -> float:
	return profile.doors(t)


## Station where it stands now, or &"".
func get_station() -> StringName:
	var k: int = profile.standing_at(t)
	return profile.stations[k] if k >= 0 else &""


func get_next_station() -> StringName:
	var k: int = profile.next_station(t)
	return profile.stations[k] if k >= 0 else &""


func get_time_to_departure() -> float:
	var k: int = profile.standing_at(t)
	return profile.depart_s[k] - t if k >= 0 else INF


## Seconds until it arrives at [param station] (0 while it stands there, INF when it has passed).
func get_eta(station: StringName) -> float:
	var k: int = profile.stations.find(station)
	if k < 0 or t > profile.depart_s[k]:
		return INF
	return maxf(0.0, profile.arrive_s[k] - t)


func get_position() -> Vector3:
	return MetroPlan.track(direction).sample(get_s())
