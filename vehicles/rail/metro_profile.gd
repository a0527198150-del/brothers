class_name MetroProfile
extends RefCounted
## One run of a red line train from end to end as a table: where it is, how fast, and what its doors do at every
## moment after the departure. Computed once per direction; the timetable, the far trains and the shown train all
## read it, so everything agrees.

const STEP_S: float = 0.25

var direction: int = 1
var stations: Array[StringName] = []
## Arrival and departure time of each station (seconds after the run began; the first is boarded from 0).
var arrive_s: PackedFloat32Array = PackedFloat32Array()
var depart_s: PackedFloat32Array = PackedFloat32Array()
var stop_at_s: PackedFloat32Array = PackedFloat32Array()
var total_s: float = 0.0
var _places: PackedFloat32Array = PackedFloat32Array()
var _speeds: PackedFloat32Array = PackedFloat32Array()


static func get_profile(for_direction: int) -> MetroProfile:
	var key: StringName = &"metro_profile_out" if for_direction > 0 else &"metro_profile_back"
	var cached: Variant = VehicleCache.get_value(key)
	if cached is MetroProfile:
		return cached
	var p: MetroProfile = MetroProfile.new()
	p._compute(for_direction)
	VehicleCache.set_value(key, p)
	return p


func _compute(for_direction: int) -> void:
	direction = for_direction
	stations = MetroPlan.order(direction)
	var track: RailTrack = MetroPlan.track(direction)
	for id: StringName in stations:
		stop_at_s.append(MetroPlan.station_s(id, direction))
	# Speed allowed at every metre: curves slow, and braking / starting ramps come from two passes.
	var n: int = int(track.length) + 1
	var limit: PackedFloat32Array = PackedFloat32Array()
	for i: int in n:
		var v: float = RailNumbers.METRO_MAX_MPS
		for ahead: int in [-22, -12, 0, 12, 22]:
			if absf(track.curvature(clampf(float(i + ahead), 0.0, track.length))) > 0.012:
				v = RailNumbers.METRO_CURVE_MPS
		limit.append(v)
	for at: float in stop_at_s:
		limit[clampi(roundi(at), 0, n - 1)] = 0.0
	for i: int in range(1, n):
		limit[i] = minf(limit[i], sqrt(limit[i - 1] * limit[i - 1] + 2.0 * RailNumbers.METRO_ACCEL))
	for i: int in range(n - 2, -1, -1):
		limit[i] = minf(limit[i], sqrt(limit[i + 1] * limit[i + 1] + 2.0 * RailNumbers.METRO_BRAKE))
	var t: float = 0.0
	var s: float = stop_at_s[0]
	for k: int in stations.size():
		arrive_s.append(t)
		s = stop_at_s[k]
		var leave: float = t + RailNumbers.METRO_DWELL_S
		while t < leave:
			_add(s, 0.0)
			t += STEP_S
		depart_s.append(t)
		if k == stations.size() - 1:
			break
		var goal: float = stop_at_s[k + 1]
		while s < goal - 0.02:
			var v: float = maxf(0.45, _limit_at(limit, s))
			var v2: float = maxf(0.45, _limit_at(limit, minf(s + v * STEP_S, goal)))
			s = minf(goal, s + (v + v2) * 0.5 * STEP_S)
			_add(s, v2 if s < goal else 0.0)
			t += STEP_S
	total_s = t


func _add(s: float, v: float) -> void:
	_places.append(s)
	_speeds.append(v)


static func _limit_at(limit: PackedFloat32Array, s: float) -> float:
	var i: int = clampi(int(s), 0, limit.size() - 2)
	return lerpf(limit[i], limit[i + 1], clampf(s - float(i), 0.0, 1.0))


## Place of the train's middle along its track at [param t].
func place(t: float) -> float:
	return _read(_places, t)


func speed(t: float) -> float:
	return _read(_speeds, t)


func _read(table: PackedFloat32Array, t: float) -> float:
	var f: float = clampf(t / STEP_S, 0.0, float(table.size() - 1))
	var i: int = mini(int(f), table.size() - 2)
	return lerpf(table[i], table[i + 1], f - float(i))


## Index of the station where the train stands at [param t], or -1.
func standing_at(t: float) -> int:
	for k: int in stations.size():
		if t >= arrive_s[k] and t <= depart_s[k]:
			return k
	return -1


## Index of the next station the train reaches after [param t] (the one it stands at counts), -1 = none.
func next_station(t: float) -> int:
	for k: int in stations.size():
		if t <= depart_s[k]:
			return k
	return -1


## 0 = doors shut, 1 = open, at [param t].
func doors(t: float) -> float:
	var k: int = standing_at(t)
	if k < 0:
		return 0.0
	var d: float = RailNumbers.METRO_DOOR_S
	return clampf(minf((t - arrive_s[k] - 0.6) / d, (depart_s[k] - 0.8 - t) / d), 0.0, 1.0)
