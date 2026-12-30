class_name RaceCourse
extends Node3D
## A race over checkpoint gates: the course line (over the streets of the RoadNetwork or straight between points),
## countdown, laps, times and places of every racer, the gates in the world, and results. Used by the night race
## (5.2), partner missions and the driving challenges. One racer alone = a time trial (par times give medals).
##   var course := RaceCourse.new(); world_root.add_child(course)
##   course.setup(points, laps, closed); course.add_racer(player_car, true); course.add_racer(rival)
##   RoadDriver.hire(rival, DriverProfile.make(&"racer")).race(course, 1); course.start()

signal countdown_changed(seconds: int)
signal started
signal checkpoint_passed(racer: Node3D, index: int, lap: int)
signal lap_finished(racer: Node3D, lap: int, seconds: float)
signal racer_finished(racer: Node3D, place: int, seconds: float)
## Everybody (or the player) is in; [{racer, place, time}] in the order of the places.
signal finished(results: Array[Dictionary])

const GATE_RADIUS_M: float = 13.0
const LINE_STEP_M: float = 6.0
const GATE_COLOR: Color = Color(1.0, 0.45, 0.05)
const NEXT_COLOR: Color = Color(0.25, 0.95, 0.4)
const POST_H: float = 3.4
## Lower edge of the truss: a bus passes under it.
const BEAM_H: float = 5.0
## The first lane beside the middle line.
const LANE_OFFSET_M: float = 1.75


## One racer's state.
class Racer:
	var node: Node3D = null
	var is_player: bool = false
	var name_text: String = ""
	## Checkpoints passed in all laps.
	var passed: int = 0
	var lap: int = 1
	var lap_started_s: float = 0.0
	var best_lap_s: float = INF
	var time_s: float = 0.0
	var place: int = 0
	var done: bool = false
	var out: bool = false


var checkpoints: PackedVector3Array = PackedVector3Array()
var laps: int = 1
var closed: bool = false
## The line the drivers take (points a few metres apart).
var line: PackedVector3Array = PackedVector3Array()
var racers: Array[Racer] = []
var running: bool = false
var time_s: float = 0.0
## Finish the race when the player is in (the others get their times estimated).
var end_with_player: bool = true
var gate_half_width: float = 6.2
var show_gates: bool = true
var _countdown_s: float = -1.0
var _line_length: float = 0.0
var _gate_at: PackedFloat32Array = PackedFloat32Array()
var _finished_count: int = 0
var _gates: Array[MeshInstance3D] = []
var _on_streets: bool = false
var _lamp: StandardMaterial3D = null
var _lamp_next: StandardMaterial3D = null
var _over: bool = false


## Builds the course through [param points] (at least two gates; the first is the start). [param is_closed] = the
## last gate leads back to the first and [param lap_count] laps are driven. Over the streets when a network is there.
func setup(points: PackedVector3Array, lap_count: int = 1, is_closed: bool = false, over_streets: bool = true) -> void:
	checkpoints = points
	laps = maxi(lap_count, 1)
	closed = is_closed
	line = PackedVector3Array()
	var network: RoadNetwork = RoadNetwork.get_active() if over_streets else null
	_on_streets = network != null
	if _on_streets:
		gate_half_width = network.half_road + 0.35
	var count: int = points.size() + (1 if closed else 0)
	var heading: Vector3 = (points[1] - points[0]).normalized()
	for i: int in count - 1:
		var a: Vector3 = points[i % points.size()]
		var b: Vector3 = points[(i + 1) % points.size()]
		var part: PackedVector3Array = PackedVector3Array()
		if network != null:
			var route: RoadNetwork.Route = network.find_route(a, heading, b)
			part = route.points
		if part.size() < 2:
			part = PackedVector3Array()
			var steps: int = maxi(1, ceili(a.distance_to(b) / LINE_STEP_M))
			for k: int in steps + 1:
				part.append(a.lerp(b, float(k) / float(steps)))
		for p: Vector3 in part:
			if line.is_empty() or line[line.size() - 1].distance_to(p) > 1.0:
				line.append(p)
		if part.size() >= 2:
			heading = (part[part.size() - 1] - part[part.size() - 2]).normalized()
	_smooth_line()
	_measure()
	_build_gates()


func is_loop() -> bool:
	return closed


## Cuts the corners a little (the racing line).
func _smooth_line() -> void:
	for pass_i: int in 3:
		var next: PackedVector3Array = line.duplicate()
		for i: int in range(1, line.size() - 1):
			next[i] = line[i - 1] * 0.25 + line[i] * 0.5 + line[i + 1] * 0.25
		line = next


func _measure() -> void:
	_line_length = 0.0
	_gate_at = PackedFloat32Array()
	_gate_at.resize(checkpoints.size())
	var best: PackedFloat32Array = PackedFloat32Array()
	best.resize(checkpoints.size())
	best.fill(INF)
	var walked: float = 0.0
	for i: int in line.size():
		if i > 0:
			walked += line[i - 1].distance_to(line[i])
		for c: int in checkpoints.size():
			var d: float = line[i].distance_to(checkpoints[c])
			if d < best[c] - 0.01:
				best[c] = d
				_gate_at[c] = walked
	_line_length = walked


## Adds somebody to the race; the name is shown in the results. Returns his state.
func add_racer(node: Node3D, is_player: bool = false, name_text: String = "") -> Racer:
	var r: Racer = Racer.new()
	r.node = node
	r.is_player = is_player
	r.name_text = name_text
	racers.append(r)
	return r


## Where racer number [param slot] stands before the start (two rows behind the first gate).
func get_grid_transform(slot: int) -> Transform3D:
	var dir: Vector3 = (line[mini(3, line.size() - 1)] - line[0]).normalized()
	var right: Vector3 = dir.cross(Vector3.UP)
	var at: Vector3 = line[0] - dir * (4.0 + 7.0 * floorf(float(slot) * 0.5)) + right * (1.9 if slot % 2 == 0 else -1.9)
	return Transform3D(Basis.looking_at(dir, Vector3.UP, true), at)


## Starts after a countdown (0 = at once).
func start(countdown_s: float = 3.0) -> void:
	time_s = 0.0
	_over = false
	_finished_count = 0
	for r: Racer in racers:
		r.passed = 0
		r.lap = 1
		r.done = false
		r.time_s = 0.0
		r.lap_started_s = 0.0
	_countdown_s = countdown_s
	if countdown_s <= 0.0:
		_go()
	else:
		countdown_changed.emit(ceili(countdown_s))
	_color_gates()


func _go() -> void:
	_countdown_s = -1.0
	running = true
	started.emit()


## Ends the race without a result (mission failed, abandoned).
func cancel() -> void:
	running = false
	_countdown_s = -1.0
	_over = true


func _physics_process(delta: float) -> void:
	if _countdown_s > 0.0:
		var before: int = ceili(_countdown_s)
		_countdown_s -= delta
		if _countdown_s <= 0.0:
			countdown_changed.emit(0)
			_go()
		elif ceili(_countdown_s) != before:
			countdown_changed.emit(ceili(_countdown_s))
		return
	if not running:
		return
	time_s += delta
	for r: Racer in racers:
		if r.done or r.out:
			continue
		if not is_instance_valid(r.node):
			r.out = true
			continue
		var next: int = next_gate(r)
		var gate: Vector3 = checkpoints[next]
		var p: Vector3 = r.node.global_position
		if Vector2(p.x - gate.x, p.z - gate.z).length() < GATE_RADIUS_M:
			_pass_gate(r, next)
	if _over:
		return
	var open: int = 0
	var player_done: bool = false
	for r: Racer in racers:
		if not r.done and not r.out:
			open += 1
		elif r.is_player and r.done:
			player_done = true
	if open == 0 or (player_done and end_with_player):
		_finish()


## Index of the gate this racer has to reach now.
func next_gate(r: Racer) -> int:
	return (r.passed + 1) % checkpoints.size()


func gates_per_race() -> int:
	return checkpoints.size() * laps if closed else checkpoints.size() - 1


func _pass_gate(r: Racer, index: int) -> void:
	r.passed += 1
	checkpoint_passed.emit(r.node, index, r.lap)
	if closed and index == 0:
		var lap_s: float = time_s - r.lap_started_s
		r.best_lap_s = minf(r.best_lap_s, lap_s)
		r.lap_started_s = time_s
		lap_finished.emit(r.node, r.lap, lap_s)
		r.lap = mini(r.lap + 1, laps)
	if r.passed >= gates_per_race():
		r.done = true
		r.time_s = time_s
		_finished_count += 1
		r.place = _finished_count
		racer_finished.emit(r.node, r.place, r.time_s)
	if r.is_player:
		_color_gates()


func _finish() -> void:
	_over = true
	running = false
	# The ones still driving get the time they would have needed.
	var rest: Array[Racer] = []
	for r: Racer in racers:
		if not r.done:
			rest.append(r)
	rest.sort_custom(func(a: Racer, b: Racer) -> bool: return get_progress(a.node) > get_progress(b.node))
	var total: float = _line_length * float(laps if closed else 1)
	for r: Racer in rest:
		_finished_count += 1
		r.place = _finished_count
		if not r.out:
			var share: float = clampf(get_progress(r.node) / maxf(total, 1.0), 0.05, 1.0)
			r.time_s = time_s / share
	var results: Array[Dictionary] = []
	var order: Array[Racer] = racers.duplicate()
	order.sort_custom(func(a: Racer, b: Racer) -> bool: return a.place < b.place)
	for r: Racer in order:
		results.append({"racer": r.node, "place": r.place, "time": r.time_s, "name": r.name_text, "player": r.is_player, "out": r.out})
	finished.emit(results)


func find(node: Node3D) -> Racer:
	for r: Racer in racers:
		if r.node == node:
			return r
	return null


func is_finished(node: Node3D) -> bool:
	var r: Racer = find(node)
	return _over or (r != null and (r.done or r.out))


## Metres driven of the race (for places and the rubber band).
func get_progress(node: Node3D) -> float:
	var r: Racer = find(node)
	if r == null or not is_instance_valid(node):
		return 0.0
	var next: int = next_gate(r)
	var goal: float = _gate_at[next]
	if closed and next == 0:
		goal = _line_length
	var full_laps: float = floorf(float(r.passed) / float(checkpoints.size())) if closed else 0.0
	return full_laps * _line_length + goal - node.global_position.distance_to(checkpoints[next])


## Place of [param node] now (1 = first).
func get_place(node: Node3D) -> int:
	var r: Racer = find(node)
	if r == null:
		return 0
	if r.done:
		return r.place
	var mine: float = get_progress(node)
	var place: int = _finished_count + 1
	for other: Racer in racers:
		if other != r and not other.done and not other.out and get_progress(other.node) > mine:
			place += 1
	return place


func get_player_racer() -> Racer:
	for r: Racer in racers:
		if r.is_player:
			return r
	return null


## Metres [param node] is ahead of the player (negative = behind).
func get_gap_to_player(node: Node3D) -> float:
	var p: Racer = get_player_racer()
	if p == null or not is_instance_valid(p.node):
		return 0.0
	return get_progress(node) - get_progress(p.node)


## Index of the line point nearest to [param at], moved on a little so that nobody turns back.
func nearest_line_point(at: Vector3) -> int:
	var best: int = 0
	var best_d: float = INF
	for i: int in line.size():
		var d: float = line[i].distance_squared_to(at)
		if d < best_d:
			best_d = d
			best = i
	return (best + 2) % line.size() if closed else mini(best + 2, line.size() - 1)


# --- the gates -------------------------------------------------------------------------------------------------

func _build_gates() -> void:
	for g: MeshInstance3D in _gates:
		g.queue_free()
	_gates.clear()
	if not show_gates:
		return
	var mesh: ArrayMesh = _gate_mesh()
	_lamp = _lamp_material(GATE_COLOR, 0.9)
	_lamp_next = _lamp_material(NEXT_COLOR, 2.6)
	for c: int in checkpoints.size():
		var gate: MeshInstance3D = MeshInstance3D.new()
		gate.name = "Gate%d" % c
		gate.mesh = mesh
		gate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gate.visibility_range_end = 260.0
		var dir: Vector3 = _line_direction(_gate_at[c])
		gate.transform = Transform3D(Basis.looking_at(dir, Vector3.UP, true), _road_middle(checkpoints[c], dir))
		add_child(gate)
		gate.set_surface_override_material(1, _lamp)
		_gates.append(gate)
	_color_gates()


## Over a street the gate spans the whole road, whatever lane the checkpoint lies on.
func _road_middle(point: Vector3, dir: Vector3) -> Vector3:
	var network: RoadNetwork = RoadNetwork.get_active()
	if network == null or not _on_streets:
		return point
	var spot: RoadNetwork.Spot = network.nearest_lane(point, dir, true)
	if spot == null or spot.distance > network.half_road or absf(spot.direction.dot(dir)) < 0.9:
		return point
	var middle: Vector3 = spot.position - spot.direction.cross(Vector3.UP) * minf(network.half_road * 0.25, LANE_OFFSET_M)
	return Vector3(middle.x, point.y, middle.z)


func _line_direction(at: float) -> Vector3:
	var walked: float = 0.0
	for i: int in range(1, line.size()):
		var l: float = line[i - 1].distance_to(line[i])
		if walked + l >= at or i == line.size() - 1:
			var d: Vector3 = line[i] - line[i - 1]
			d.y = 0.0
			return d.normalized() if d.length_squared() > 0.0001 else Vector3.BACK
		walked += l
	return Vector3.BACK


## Two weighted scaffold posts with a light strip and a board (surface 0 = steel and board, 1 = lamps).
func _gate_mesh() -> ArrayMesh:
	var steel: SurfaceTool = SurfaceTool.new()
	steel.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lamps: SurfaceTool = SurfaceTool.new()
	lamps.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [1.0, -1.0]:
		var x: float = gate_half_width * side
		_box(steel, Vector3(x, 0.14, 0.0), Vector3(0.7, 0.28, 0.7))
		for leg: float in [0.14, -0.14]:
			_box(steel, Vector3(x + leg, BEAM_H * 0.5, 0.0), Vector3(0.05, BEAM_H, 0.05))
		for k: int in 9:
			_box(steel, Vector3(x, 0.45 + 0.52 * float(k), 0.0), Vector3(0.3, 0.035, 0.035))
		_box(lamps, Vector3(x, POST_H * 0.55, 0.04), Vector3(0.07, POST_H * 0.75, 0.05))
	# The truss over the road: two rails with cross bars, a light strip and a row of lamps.
	var top: float = BEAM_H
	var full: float = gate_half_width * 2.0 + 0.3
	for y: float in [0.0, 0.42]:
		for z: float in [0.16, -0.16]:
			_box(steel, Vector3(0.0, top + y, z), Vector3(full, 0.05, 0.05))
	var bars: int = roundi(full / 0.9)
	for i: int in bars + 1:
		var bx: float = lerpf(-gate_half_width, gate_half_width, float(i) / float(bars))
		_box(steel, Vector3(bx, top + 0.21, 0.0), Vector3(0.035, 0.42, 0.32))
	_box(lamps, Vector3(0.0, top - 0.06, 0.0), Vector3(full - 0.6, 0.09, 0.14))
	for i: int in 9:
		_box(lamps, Vector3(lerpf(-gate_half_width * 0.8, gate_half_width * 0.8, float(i) / 8.0), top + 0.21, -0.2), Vector3(0.34, 0.26, 0.05))
	var mesh: ArrayMesh = steel.commit()
	lamps.commit(mesh)
	var metal: StandardMaterial3D = StandardMaterial3D.new()
	metal.albedo_color = Color(0.32, 0.33, 0.35)
	metal.metallic = 0.6
	metal.roughness = 0.5
	mesh.surface_set_material(0, metal)
	mesh.surface_set_material(1, metal)
	return mesh


static func _box(st: SurfaceTool, center: Vector3, size: Vector3) -> void:
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	st.append_from(box, 0, Transform3D(Basis.IDENTITY, center))


static func _lamp_material(color: Color, energy: float) -> StandardMaterial3D:
	var lamp: StandardMaterial3D = StandardMaterial3D.new()
	lamp.albedo_color = color
	lamp.emission_enabled = true
	lamp.emission = color
	lamp.emission_energy_multiplier = energy
	return lamp


func _color_gates() -> void:
	var r: Racer = get_player_racer()
	for c: int in _gates.size():
		var next: bool = r != null and not r.done and c == next_gate(r)
		_gates[c].set_surface_override_material(1, _lamp_next if next else _lamp)
