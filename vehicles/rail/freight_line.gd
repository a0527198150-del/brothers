class_name FreightLine
extends Node3D
## The freight railway of the city (partA): one long train that leaves every eight real minutes, once from the yard
## to the container terminal, once back; 40 km/h, slow in the yard and up to the East Bridge, a minute's stop at the
## Water Junction, closed box cars only at night. The timetable is pure data and always runs; the train, crossings
## and beams become nodes near the viewer. Missions take it over with [method take_control].

signal train_departed(direction: float)
signal train_arrived(direction: float)
signal junction_reached
signal junction_left
signal train_shown(train: FreightTrain)
signal train_hidden

enum Phase { WAIT_YARD, RUN, JUNCTION, WAIT_PORT }

const GROUP: StringName = &"freight_line"
## A road crossing closed or opened (id = the traffic gate of the road, see CityFrame.rail_crossings()).
signal crossing_changed(id: StringName, closed: bool)
## Road crossings: [id (= traffic gate), a point on the track, the road runs along x (true) or z, half road width].
## Same places and ids as CityFrame.rail_crossings() of the city generator; [method set_crossings] takes its list.
const CROSSINGS: Array[Array] = [
	[&"crossing_ind_industry", Vector3(2620.0, 0.0, 1791.0), true, 7.0],
	[&"crossing_liberty", Vector3(1560.0, 0.0, 1350.0), false, 8.6],
	[&"crossing_harbor_street_1310", Vector3(587.0, 0.0, 1310.0), true, 7.0],
]
## Low beam at the south portal of the East Bridge's upper deck.
const BEAMS: Array[Vector3] = [Vector3(2412.0, 13.0, 1512.0)]

@export var show_crossings: bool = true

var track: RailTrack = null
var phase: Phase = Phase.WAIT_YARD
## +1 = yard -> port.
var direction: float = 1.0
var head_s: float = 0.0
var speed: float = 0.0
var wait_s: float = 0.0
var train: FreightTrain = null
var junction_s: float = 0.0
var crossings: Array[LevelCrossing] = []
var beams: Array[OverheadBeam] = []
var consist_preset: StringName = &"mixed"
## A mission drives: no timetable; [member speed_limit] and [member holding] decide.
var controlled: bool = false
var speed_limit: float = INF
var holding: bool = false
## Slow in the yard, uphill to the bridge and at the port (off for a mission's own speed).
var slow_zones: bool = true
## Trains wait for the yard end this long after arriving (rest of the eight minutes).
var _clock_s: float = 0.0
var _consist: Array[Array] = []
var _train_length: float = 180.0
var _served_junction: bool = false
var _view_timer_s: float = 0.0
var _run_index: int = 0
var _horned: Dictionary[StringName, bool] = {}


func _ready() -> void:
	name = "FreightLine"
	add_to_group(GROUP)
	process_physics_priority = -61
	if track == null:
		setup(RailTrack.from_polyline(CityPlan.FREIGHT_LINE, RailNumbers.CURVE_RADIUS_M), CityPlan.WATER_JUNCTION)
	_build_fixed()


## Uses another line (tests, a mission's own track).
func setup(on: RailTrack, junction: Vector3 = Vector3.INF) -> void:
	track = on
	junction_s = track.closest(junction) if junction.is_finite() else -1.0
	_pick_consist()
	_to_start(1.0)


func _build_fixed() -> void:
	for at: Vector3 in BEAMS:
		var beam_s: float = track.closest(at)
		if track.sample(beam_s).distance_to(at) < 12.0:
			var beam: OverheadBeam = OverheadBeam.create(track, beam_s)
			beams.append(beam)
			add_child(beam)
	if not show_crossings:
		return
	for row: Array in CROSSINGS:
		var s: float = track.closest(row[1])
		var p: Vector3 = track.sample(s)
		if Vector2(p.x - (row[1] as Vector3).x, p.z - (row[1] as Vector3).z).length() > 14.0:
			continue
		add_crossing(row[0], s, bool(row[2]), float(row[3]))


## Replaces the crossings by the city generator's own list: {id, position, yaw of the track, road_x (the road runs
## along x), half (optional)}.
func set_crossings(rows: Array[Dictionary]) -> void:
	for c: LevelCrossing in crossings:
		c.queue_free()
	crossings.clear()
	for row: Dictionary in rows:
		var at: Vector3 = row["position"]
		add_crossing(StringName(str(row["id"])), track.closest(at), bool(row.get("road_x", absf(cos(float(row.get("yaw", 0.0)))) > 0.7)), float(row.get("half", 7.0)))


## Adds a crossing at [param s]; the road runs along x ([param road_x]) or z.
func add_crossing(id: StringName, s: float, road_x: bool, half_road: float = 7.0) -> LevelCrossing:
	var c: LevelCrossing = LevelCrossing.new()
	c.crossing_id = id
	c.name = String(id)
	c.half_road = half_road
	c.s = s
	add_child(c)
	var p: Vector3 = track.sample(s)
	c.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5 if road_x else 0.0), Vector3(p.x, 0.0, p.z))
	crossings.append(c)
	c.closed.connect(func(_c: LevelCrossing) -> void: crossing_changed.emit(id, true))
	c.opened.connect(func(_c: LevelCrossing) -> void: crossing_changed.emit(id, false))
	return c


func get_crossing(id: StringName) -> LevelCrossing:
	for c: LevelCrossing in crossings:
		if c.crossing_id == id:
			return c
	return null


# ------------------------------------------------------------------------------------------------- timetable
func is_night() -> bool:
	var h: float = TimeWeather.hour
	return h >= RailNumbers.NIGHT_FROM_H or h < RailNumbers.NIGHT_TO_H


func _pick_consist() -> void:
	var preset: StringName = consist_preset if controlled else (&"night" if is_night() else &"mixed")
	_consist = RailCarBuilder.consist(preset, 300 + _run_index)
	_train_length = RailCarBuilder.get_length(RailCarBuilder.LOCO)
	for c: Array in _consist:
		_train_length += RailCarBuilder.get_length(c[0]) + RailNumbers.CAR_GAP_M


func _to_start(dir: float) -> void:
	direction = dir
	speed = 0.0
	_served_junction = false
	head_s = _train_length + 4.0 if dir > 0.0 else track.length - _train_length - 4.0
	phase = Phase.WAIT_YARD if dir > 0.0 else Phase.WAIT_PORT


func get_end_s() -> float:
	return track.length - 6.0 if direction > 0.0 else 6.0


## Seconds until the next departure (tablet: "the freight train leaves in ...").
func get_next_departure_s() -> float:
	return maxf(0.0, RailNumbers.FREIGHT_INTERVAL_S - _clock_s)


## Seconds until the head of the train reaches the Water Junction in this run (INF when it does not).
func get_junction_eta_s() -> float:
	if junction_s < 0.0 or _served_junction or phase == Phase.JUNCTION:
		return INF
	var s: float = head_s
	var v: float = speed
	var t: float = 0.0 if phase == Phase.RUN else get_next_departure_s()
	var stop_s: float = _junction_stop_s()
	while (stop_s - s) * direction > 0.5 and t < 1200.0:
		v = _next_speed(s, v, stop_s, 0.25)
		s += direction * v * 0.25
		t += 0.25
	return t


## Where the engine stops at the junction (its head a little past the signal).
func _junction_stop_s() -> float:
	return junction_s


## Speed the zones allow at [param s].
func zone_speed(s: float) -> float:
	var v: float = RailNumbers.FREIGHT_MAX_MPS
	if not slow_zones:
		return minf(v, speed_limit)
	if s < RailNumbers.YARD_ZONE_M:
		v = RailNumbers.FREIGHT_YARD_MPS
	elif s < RailNumbers.CLIMB_ZONE_M:
		v = RailNumbers.FREIGHT_CLIMB_MPS
	elif s > track.length - RailNumbers.PORT_ZONE_M:
		v = RailNumbers.FREIGHT_PORT_MPS
	return minf(v, speed_limit)


func _next_speed(s: float, v: float, stop_s: float, delta: float) -> float:
	var limit: float = zone_speed(s)
	# Look ahead: brake for the next slower zone and for the stop.
	var to_stop: float = maxf(0.0, (stop_s - s) * direction)
	limit = minf(limit, sqrt(2.0 * RailNumbers.FREIGHT_BRAKE * to_stop))
	for ahead: float in [25.0, 60.0, 110.0]:
		var z: float = zone_speed(s + direction * ahead)
		limit = minf(limit, sqrt(z * z + 2.0 * RailNumbers.FREIGHT_BRAKE * ahead))
	if holding:
		limit = 0.0
	if v < limit:
		return minf(limit, v + RailNumbers.FREIGHT_ACCEL * delta)
	return maxf(limit, v - RailNumbers.FREIGHT_BRAKE * 1.6 * delta)


func _physics_process(delta: float) -> void:
	step(delta)
	_view_timer_s -= delta
	if _view_timer_s <= 0.0:
		_view_timer_s = 0.4
		update_view(_viewer_position())


## One step of the line (tests may call it with big steps when no nodes are shown).
func step(delta: float) -> void:
	_clock_s += delta
	match phase:
		Phase.WAIT_YARD, Phase.WAIT_PORT:
			if not controlled and _clock_s >= RailNumbers.FREIGHT_INTERVAL_S:
				depart()
		Phase.RUN:
			var stop_s: float = get_end_s()
			var for_junction: bool = junction_s >= 0.0 and not _served_junction and (junction_s - head_s) * direction > 0.0
			if for_junction:
				stop_s = _junction_stop_s()
			speed = _next_speed(head_s, speed, stop_s, delta)
			head_s += direction * speed * delta
			if (stop_s - head_s) * direction < 0.4 and not holding:
				speed = 0.0
				if for_junction:
					phase = Phase.JUNCTION
					_served_junction = true
					wait_s = RailNumbers.JUNCTION_STOP_S
					junction_reached.emit()
				else:
					phase = Phase.WAIT_PORT if direction > 0.0 else Phase.WAIT_YARD
					train_arrived.emit(direction)
		Phase.JUNCTION:
			wait_s -= delta
			if wait_s <= 0.0 and not holding:
				phase = Phase.RUN
				junction_left.emit()
	_update_crossings()
	if train != null:
		train.advance(head_s, speed, direction, delta)


## Leaves now (the timetable does it by itself every eight minutes).
func depart() -> void:
	_clock_s = 0.0
	_run_index += 1
	if phase == Phase.RUN or phase == Phase.JUNCTION:
		return
	if phase == Phase.WAIT_PORT and direction > 0.0:
		_turn_round(-1.0)
	elif phase == Phase.WAIT_YARD and direction < 0.0:
		_turn_round(1.0)
	phase = Phase.RUN
	_served_junction = false
	_horned.clear()
	if train != null:
		train.blow_horn()
	train_departed.emit(direction)


## The engine runs round to the other end: the train goes back the way it came.
func _turn_round(dir: float) -> void:
	_pick_consist()
	_to_start(dir)
	if train != null:
		_hide_train()


# ------------------------------------------------------------------------------------------------- missions
## A mission takes the line: the train stands at [param from_s] (front of the engine) and waits for [method depart].
## [param preset] = cars (mission 2.5: &"chase"). Give it back with [method release_control].
func take_control(preset: StringName = &"chase", from_s: float = -1.0, dir: float = 1.0) -> void:
	controlled = true
	consist_preset = preset
	_pick_consist()
	_to_start(dir)
	if from_s >= 0.0:
		head_s = from_s
	holding = false
	speed_limit = INF
	if train != null:
		_hide_train()
	update_view(_viewer_position(), true)


func release_control() -> void:
	controlled = false
	holding = false
	slow_zones = true
	speed_limit = INF


## Stops the train where it is / lets it go on.
func hold(on: bool) -> void:
	holding = on


# ---------------------------------------------------------------------------------------------- the visible train
func _viewer_position() -> Vector3:
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	return camera.global_position if camera != null else Vector3.INF


## Shows or hides the train by the distance from [param viewer]. [param force] = show now.
func update_view(viewer: Vector3, force: bool = false) -> void:
	var near: float = _distance_to_train(viewer)
	if train == null and (force or near < RailNumbers.SHOW_DISTANCE_M):
		train = FreightTrain.create(track, _consist)
		train.direction = direction
		train.head_s = head_s
		train.speed = speed
		train.beams = beams
		add_child(train)
		train_shown.emit(train)
	elif train != null and not force and not controlled and near > RailNumbers.HIDE_DISTANCE_M and train.get_riders().is_empty():
		_hide_train()


func _hide_train() -> void:
	train.queue_free()
	train = null
	train_hidden.emit()


func _distance_to_train(viewer: Vector3) -> float:
	if not viewer.is_finite():
		return INF
	var best: float = INF
	for i: int in 5:
		best = minf(best, viewer.distance_to(track.sample(head_s - direction * _train_length * float(i) / 4.0)))
	return best


func _update_crossings() -> void:
	for c: LevelCrossing in crossings:
		var to_head: float = (c.s - head_s) * direction
		var tail_past: float = -to_head - _train_length
		var closing: bool = phase == Phase.RUN and speed > 0.1 and to_head > 0.0 and to_head < maxf(speed * RailNumbers.CROSSING_CLOSE_S, 18.0)
		var under: bool = to_head <= 0.0 and tail_past < speed * RailNumbers.CROSSING_OPEN_S + 6.0
		c.set_down(closing or under)
		if train != null and closing and to_head < RailNumbers.HORN_BEFORE_CROSSING_M and not _horned.has(c.crossing_id):
			_horned[c.crossing_id] = true
			train.blow_horn()


# ------------------------------------------------------------------------------------------------------- save
func get_state() -> Dictionary:
	return {"phase": int(phase), "direction": direction, "head_s": head_s, "clock_s": _clock_s, "run": _run_index,
			"served": _served_junction, "wait_s": wait_s}


func apply_state(state: Dictionary) -> void:
	_run_index = int(state.get("run", 0))
	_pick_consist()
	direction = signf(float(state.get("direction", 1.0)))
	phase = clampi(int(state.get("phase", 0)), 0, 3) as Phase
	head_s = clampf(float(state.get("head_s", _train_length)), 0.0, track.length)
	_clock_s = float(state.get("clock_s", 0.0))
	_served_junction = bool(state.get("served", false))
	wait_s = float(state.get("wait_s", 0.0))
	speed = 0.0
	if train != null:
		_hide_train()
