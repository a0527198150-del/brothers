class_name MetroLine
extends Node3D
## The red line (partA): a train each way every three real minutes (every six at night, none between 01:00 and 05:00),
## twenty seconds in each of the six stations. All runs exist as clocks; only a train near the viewer is built. Also
## owns the line's structure (viaduct, portal, tunnel, platforms). Group "metro_line".

signal train_arrived(station: StringName, direction: int, run: MetroRun)
signal train_departed(station: StringName, direction: int, run: MetroRun)
signal train_shown(train: MetroTrain)
signal train_hidden(run: MetroRun)
## The player got into a train / off it (at a platform, or anywhere for a mission).
signal player_boarded(train: MetroTrain)
signal player_left(train: MetroTrain, station: StringName)

const GROUP: StringName = &"metro_line"
const SERVICE_FROM_H: float = 5.0
const SERVICE_TO_H: float = 1.0
const NIGHT_INTERVAL_FACTOR: float = 2.0

@export var with_structure: bool = true

var runs: Array[MetroRun] = []
var structure: MetroStructure = null
## Missions: trains also run at closing time.
var force_service: bool = false
var _clock_s: float = 0.0
var _next_s: Array[float] = [0.0, 0.0]
var _number: int = 0
var _view_s: float = 0.0
var _player_train: MetroTrain = null


func _ready() -> void:
	name = "MetroLine"
	add_to_group(GROUP)
	process_physics_priority = -61
	if with_structure:
		structure = MetroStructure.new()
		add_child(structure)
	if runs.is_empty():
		_fill()


static func find(tree: SceneTree) -> MetroLine:
	return tree.get_first_node_in_group(GROUP) as MetroLine


func is_night() -> bool:
	return TimeWeather.hour >= 21.0 or TimeWeather.hour < SERVICE_FROM_H + 0.5


func is_open() -> bool:
	return force_service or TimeWeather.hour >= SERVICE_FROM_H or TimeWeather.hour < SERVICE_TO_H


func get_interval_s() -> float:
	return RailNumbers.METRO_INTERVAL_S * (NIGHT_INTERVAL_FACTOR if is_night() else 1.0)


## Trains spread over the line as the timetable has them (start of the game, after loading).
func _fill() -> void:
	runs.clear()
	var step_s: float = get_interval_s()
	for d: int in 2:
		var dir: int = 1 if d == 0 else -1
		var t: float = step_s * (0.35 if d == 0 else 0.8)
		_next_s[d] = step_s - t
		var total: float = MetroProfile.get_profile(dir).total_s
		while t < total and is_open():
			_add_run(dir, t)
			t += step_s


func _add_run(direction: int, at_t: float = 0.0) -> MetroRun:
	_number += 1
	var r: MetroRun = MetroRun.create(_number, direction, at_t)
	runs.append(r)
	return r


func _physics_process(delta: float) -> void:
	step(delta)
	_view_s -= delta
	if _view_s <= 0.0:
		_view_s = 0.35
		var camera: Camera3D = get_viewport().get_camera_3d()
		if camera != null:
			update_view(camera.global_position)


func step(delta: float) -> void:
	_clock_s += delta
	for d: int in 2:
		_next_s[d] -= delta
		if _next_s[d] <= 0.0:
			_next_s[d] += get_interval_s()
			if is_open():
				_add_run(1 if d == 0 else -1)
	for i: int in range(runs.size() - 1, -1, -1):
		var r: MetroRun = runs[i]
		var before: StringName = r.get_station()
		r.step(delta)
		var after: StringName = r.get_station()
		if after != before:
			if before != &"":
				train_departed.emit(before, r.direction, r)
			if after != &"":
				train_arrived.emit(after, r.direction, r)
		if r.train != null:
			r.train.advance(r.get_s(), r.get_speed(), delta)
		if r.is_done():
			# Everybody gets off at the end of the line; the empty train goes to the sidings out of sight.
			if r.train == null or r.train.get_riders().is_empty():
				_hide(r)
				runs.remove_at(i)
			else:
				# Somebody is still inside: the doors stay open for him.
				r.t = (r.profile.arrive_s[r.profile.stations.size() - 1] + r.profile.total_s) * 0.5
	_watch_player()


func _watch_player() -> void:
	var player: Node3D = get_tree().get_first_node_in_group(&"player") as Node3D
	var now: MetroTrain = null
	if player != null:
		for r: MetroRun in runs:
			if r.train != null and r.train.car_of(player) != null:
				now = r.train
	if now != _player_train:
		if is_instance_valid(_player_train):
			player_left.emit(_player_train, _player_train.run.get_station())
		_player_train = now
		if now != null:
			player_boarded.emit(now)


## The train the player rides, or null.
func get_player_train() -> MetroTrain:
	return _player_train if is_instance_valid(_player_train) else null


func update_view(viewer: Vector3) -> void:
	for r: MetroRun in runs:
		var d: float = viewer.distance_to(r.get_position())
		# Below ground one only sees along the tube.
		var hidden_by_ground: bool = (viewer.y > -1.0) != (r.get_position().y > -4.0) and d > 60.0
		if r.train == null and d < RailNumbers.METRO_SHOW_DISTANCE_M and not hidden_by_ground:
			show_run(r)
		elif r.train != null and d > RailNumbers.METRO_HIDE_DISTANCE_M and r.train.get_riders().is_empty():
			_hide(r)


## Builds the train of a run now.
func show_run(r: MetroRun) -> MetroTrain:
	if r.train == null:
		r.train = MetroTrain.create(r)
		add_child(r.train)
		train_shown.emit(r.train)
	return r.train


func _hide(r: MetroRun) -> void:
	if r.train != null:
		r.train.queue_free()
		r.train = null
		train_hidden.emit(r)


# ------------------------------------------------------------------------------------------------- questions
## The train standing at [param station] in [param direction] (+1 to the City Hall, -1 to the market), or null.
func get_train_at(station: StringName, direction: int) -> MetroTrain:
	for r: MetroRun in runs:
		if r.direction == direction and r.get_station() == station:
			return show_run(r)
	return null


## Seconds to the next train at [param station].
func get_next_arrival_s(station: StringName, direction: int) -> float:
	var best: float = INF
	for r: MetroRun in runs:
		if r.direction == direction:
			best = minf(best, r.get_eta(station))
	var p: MetroProfile = MetroProfile.get_profile(direction)
	var coming: float = _next_s[0 if direction > 0 else 1] + p.arrive_s[p.stations.find(station)]
	return minf(best, coming)


func get_platform(station: StringName, direction: int) -> Transform3D:
	return MetroPlan.get_platform(station, direction)


# ------------------------------------------------------------------------------------------------- missions
## Makes a train arrive at [param station] in [param in_seconds] (mission 4.7: the suspect jumps on it). Any other
## train of that direction close by is taken off the line. Returns its run.
func call_train(station: StringName, direction: int, in_seconds: float) -> MetroRun:
	var p: MetroProfile = MetroProfile.get_profile(direction)
	var t: float = p.arrive_s[p.stations.find(station)] - in_seconds
	for i: int in range(runs.size() - 1, -1, -1):
		var r: MetroRun = runs[i]
		if r.direction == direction and absf(r.t - t) < 75.0 and (r.train == null or r.train.get_riders().is_empty()):
			_hide(r)
			runs.remove_at(i)
	return _add_run(direction, maxf(0.0, t))


## The driver waits at [param station] with open doors ("ask the driver to stop at City Hall"); [method release].
func hold_at(r: MetroRun, station: StringName) -> void:
	r.held_at = station


## The train brakes and stands where it is, also in the tunnel.
func stop(r: MetroRun) -> void:
	r.wanted_rate = 0.0


func release(r: MetroRun) -> void:
	r.wanted_rate = 1.0
	r.held_at = &""


# ------------------------------------------------------------------------------------------------- save
func get_state() -> Dictionary:
	var rows: Array[Array] = []
	for r: MetroRun in runs:
		rows.append([r.direction, r.t])
	return {"runs": rows, "next": [_next_s[0], _next_s[1]]}


func apply_state(state: Dictionary) -> void:
	for r: MetroRun in runs:
		_hide(r)
	runs.clear()
	for row: Array in state.get("runs", []):
		_add_run(1 if int(row[0]) > 0 else -1, float(row[1]))
	var next: Array = state.get("next", [60.0, 120.0])
	_next_s = [float(next[0]), float(next[1])]
