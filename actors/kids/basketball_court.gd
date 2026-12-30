class_name BasketballCourt
extends Node3D
## A neighbourhood half court (procedural: asphalt slab, painted lines, a hoop with backboard, rim and
## net, fence posts with a top rail, a bench) with boys (10-13) playing: one dribbles towards the hoop and
## shoots, the ball bounces, the nearest boy picks it up; the others jog to free spots. Boys are there only
## from LifeTuning.court_open_hour (08:00) until Constants.KIDS_CURFEW_HOUR (19:30) game time: after that
## they walk out of the gate and are removed (at the latest after court_walk_home_max_s). Every boy has an
## ArrestableComponent with is_child = true (never tackled, never cuffed) and is in the group "kids".
## The court faces +Z: the hoop stands at -Z, the gate at +Z. Origin = centre of the slab, on the ground.

signal boys_arrived
signal boys_went_home

enum BoyState { ARRIVE, PLAY, LEAVE }
enum BallState { HELD, FLYING, LOOSE }

const COURT_SIZE: Vector2 = Vector2(15.0, 14.0)
const SLAB_HEIGHT: float = 0.06
const LINE_WIDTH: float = 0.09
const RIM_HEIGHT: float = 3.05
const RIM_RADIUS: float = 0.23
const BALL_RADIUS: float = 0.12
const HOOP_INSET: float = 1.2
const FENCE_HEIGHT: float = 1.4
const GRAVITY: float = 9.8
const BALL_RESTITUTION: float = 0.62
const DRIBBLE_HZ: float = 2.2
const SHOOT_RANGE_M: float = 4.5
const SHOT_TIME_S: float = 1.0
const RETARGET_S: float = 2.5
const GATE_EXIT_M: float = 22.0
const SURFACE_COLOR: Color = Color(0.3, 0.5, 0.4)
const KEY_COLOR: Color = Color(0.62, 0.3, 0.2)
const LINE_COLOR: Color = Color(0.92, 0.92, 0.88)
const POST_COLOR: Color = Color(0.25, 0.28, 0.3)
const RIM_COLOR: Color = Color(0.85, 0.32, 0.08)
const BOARD_COLOR: Color = Color(0.93, 0.93, 0.92)
const BALL_COLOR: Color = Color(0.78, 0.36, 0.12)
const BENCH_COLOR: Color = Color(0.42, 0.28, 0.16)


## One boy on the court.
class Boy:
	var model: HumanModel
	var arrest: ArrestableComponent
	var state: int = 0
	var target: Vector3 = Vector3.ZERO
	var retarget_s: float = 0.0
	var leave_s: float = 0.0


@export var tuning: LifeTuning
@export var seed_value: int = 7
## Game hour for the opening hours; < 0 = TimeWeather.hour.
@export var hour_override: float = -1.0
## false = only the boys and the ball (the court surface, hoop and fence come from the district chunk).
@export var build_geometry: bool = true

## Ready-made boys to pick from (StreetLooks.boys(): their meshes are built already); empty = new random ones.
var look_pool: Array[HumanLook] = []
var boys: Array[Boy] = []
var ball: MeshInstance3D = null

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _ball_state: int = BallState.LOOSE
var _ball_holder: Boy = null
var _ball_pos: Vector3 = Vector3(0.0, BALL_RADIUS, 0.0)
var _ball_vel: Vector3 = Vector3.ZERO
var _dribble_t: float = 0.0
var _was_open: bool = false
var _leaving: bool = false


func _t() -> LifeTuning:
	if tuning == null:
		tuning = LifeTuning.get_default()
	return tuning


func _ready() -> void:
	_rng.seed = seed_value
	if build_geometry:
		_build_court()
	else:
		_build_ball()
	update_court(0.0)


func _process(delta: float) -> void:
	update_court(delta)


## Hoop rim centre in local space.
func get_rim_position() -> Vector3:
	return Vector3(0.0, RIM_HEIGHT, -COURT_SIZE.y * 0.5 + HOOP_INSET + RIM_RADIUS + 0.15)


## Gate (entrance) in local space.
func get_gate_position() -> Vector3:
	return Vector3(COURT_SIZE.x * 0.5 - 1.5, 0.0, COURT_SIZE.y * 0.5 + 0.6)


## True while boys may play here (court_open_hour <= hour < 19:30).
func is_open_hour(hour: float) -> bool:
	return hour >= _t().court_open_hour and hour < Constants.KIDS_CURFEW_HOUR


func get_boy_count() -> int:
	return boys.size()


## Advances the court by [param delta] seconds: opening hours, boys and the ball.
func update_court(delta: float) -> void:
	var hour: float = hour_override if hour_override >= 0.0 else TimeWeather.hour
	# A fight near by: the boys go home and come back when it is over (partE §1.7).
	var open: bool = is_open_hour(hour) and not CombatState.is_combat_near(global_position if is_inside_tree() else position)
	if open and boys.is_empty() and not _leaving:
		_spawn_boys()
	elif not open and not boys.is_empty() and not _leaving:
		_send_home()
	_was_open = open
	for b: Boy in boys.duplicate():
		_update_boy(b, delta)
	if _leaving and boys.is_empty():
		_leaving = false
		boys_went_home.emit()
	_update_ball(delta)


func _spawn_boys() -> void:
	var t: LifeTuning = _t()
	var gate: Vector3 = get_gate_position()
	for i: int in t.court_boy_count:
		var b: Boy = Boy.new()
		var model: HumanModel = HumanModel.new()
		model.name = "CourtBoy%d" % i
		model.look = look_pool[i % look_pool.size()] if not look_pool.is_empty() else HumanLook.random_boy(_rng)
		model.add_to_group(&"kids")
		add_child(model)
		var comp: ArrestableComponent = ArrestableComponent.new()
		comp.name = "Arrestable"
		comp.is_child = true
		comp.body = model
		model.add_child(comp)
		b.model = model
		b.arrest = comp
		b.state = BoyState.ARRIVE
		model.position = gate + Vector3(_rng.randf_range(-1.0, 1.0), 0.0, 3.0 + float(i) * 1.2)
		b.target = _random_spot()
		boys.append(b)
	_ball_state = BallState.LOOSE
	_ball_holder = null
	_ball_pos = Vector3(0.0, BALL_RADIUS + SLAB_HEIGHT, 0.0)
	_ball_vel = Vector3.ZERO
	boys_arrived.emit()


func _send_home() -> void:
	_leaving = true
	for b: Boy in boys:
		b.state = BoyState.LEAVE
		b.leave_s = _t().court_walk_home_max_s
		b.target = get_gate_position() + Vector3(0.0, 0.0, GATE_EXIT_M)
	if _ball_state == BallState.HELD:
		_ball_state = BallState.LOOSE
		_ball_holder = null


func _random_spot() -> Vector3:
	var hx: float = COURT_SIZE.x * 0.5 - 1.2
	return Vector3(_rng.randf_range(-hx, hx), SLAB_HEIGHT, _rng.randf_range(-COURT_SIZE.y * 0.5 + 2.0, COURT_SIZE.y * 0.5 - 1.5))


func _update_boy(b: Boy, delta: float) -> void:
	var t: LifeTuning = _t()
	var speed: float = t.boy_jog_speed_mps
	match b.state:
		BoyState.ARRIVE:
			speed = t.boy_walk_speed_mps * 1.4
			if b.model.position.distance_to(b.target) < 0.4:
				b.state = BoyState.PLAY
		BoyState.PLAY:
			b.retarget_s -= delta
			if b == _ball_holder:
				b.target = get_rim_position() * Vector3(1.0, 0.0, 1.0) + Vector3(0.0, SLAB_HEIGHT, 2.2)
				if b.model.position.distance_to(b.target) < SHOOT_RANGE_M * 0.5:
					_shoot(b)
			elif _ball_state == BallState.LOOSE and _closest_boy_to_ball() == b:
				b.target = Vector3(_ball_pos.x, SLAB_HEIGHT, _ball_pos.z)
				if b.model.position.distance_to(b.target) < 0.6 and _ball_pos.y < 0.6:
					_ball_state = BallState.HELD
					_ball_holder = b
			elif b.retarget_s <= 0.0:
				b.retarget_s = RETARGET_S + _rng.randf()
				b.target = _random_spot()
		BoyState.LEAVE:
			speed = t.boy_walk_speed_mps
			b.leave_s -= delta
			if b.leave_s <= 0.0 or b.model.position.distance_to(b.target) < 0.5:
				boys.erase(b)
				b.model.queue_free()
				return
	var to: Vector3 = b.target - b.model.position
	to.y = 0.0
	var dist: float = to.length()
	if dist > 0.3:
		var step_len: float = minf(dist, speed * delta)
		b.model.position += to / dist * step_len
		b.model.rotation.y = atan2(-to.x, -to.z)
		b.model.move_speed = speed
	else:
		b.model.move_speed = 0.0
		if b.state == BoyState.PLAY:
			var look: Vector3 = _ball_pos - b.model.position
			if look.length_squared() > 0.01:
				b.model.rotation.y = atan2(-look.x, -look.z)


func _closest_boy_to_ball() -> Boy:
	var best: Boy = null
	var best_d: float = INF
	for b: Boy in boys:
		if b.state != BoyState.PLAY:
			continue
		var d: float = b.model.position.distance_squared_to(_ball_pos)
		if d < best_d:
			best_d = d
			best = b
	return best


func _shoot(b: Boy) -> void:
	_ball_state = BallState.FLYING
	_ball_holder = null
	var start: Vector3 = b.model.position + Vector3(0.0, b.model.get_height() * 0.95, 0.0)
	var rim: Vector3 = get_rim_position() + Vector3(_rng.randf_range(-0.25, 0.25), 0.0, _rng.randf_range(-0.2, 0.2))
	_ball_pos = start
	_ball_vel = (rim - start) / SHOT_TIME_S
	_ball_vel.y = (rim.y - start.y + 0.5 * GRAVITY * SHOT_TIME_S * SHOT_TIME_S) / SHOT_TIME_S
	b.retarget_s = 0.0


func _update_ball(delta: float) -> void:
	if ball == null:
		return
	match _ball_state:
		BallState.HELD:
			if _ball_holder == null or not is_instance_valid(_ball_holder.model):
				_ball_state = BallState.LOOSE
			else:
				_dribble_t += delta * DRIBBLE_HZ
				var m: HumanModel = _ball_holder.model
				var side: Vector3 = m.basis.x * 0.32 - m.basis.z * 0.35
				var bounce: float = absf(sin(_dribble_t * PI))
				_ball_pos = m.position + side + Vector3(0.0, SLAB_HEIGHT + BALL_RADIUS + bounce * 0.75, 0.0)
		BallState.FLYING, BallState.LOOSE:
			_ball_vel.y -= GRAVITY * delta
			_ball_pos += _ball_vel * delta
			var floor_y: float = SLAB_HEIGHT + BALL_RADIUS
			if _ball_pos.y < floor_y:
				_ball_pos.y = floor_y
				if absf(_ball_vel.y) > 0.8:
					_ball_vel.y = -_ball_vel.y * BALL_RESTITUTION
				else:
					_ball_vel.y = 0.0
				_ball_vel.x *= 0.85
				_ball_vel.z *= 0.85
				_ball_state = BallState.LOOSE
			var hx: float = COURT_SIZE.x * 0.5 - BALL_RADIUS
			var hz: float = COURT_SIZE.y * 0.5 - BALL_RADIUS
			if absf(_ball_pos.x) > hx:
				_ball_pos.x = signf(_ball_pos.x) * hx
				_ball_vel.x = -_ball_vel.x * 0.5
			if absf(_ball_pos.z) > hz:
				_ball_pos.z = signf(_ball_pos.z) * hz
				_ball_vel.z = -_ball_vel.z * 0.5
	ball.position = _ball_pos


# --- building ------------------------------------------------------------------------------------------

func _mat(color: Color, rough: float = 0.9, metal: float = 0.0) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _box(st: SurfaceTool, center: Vector3, size: Vector3) -> void:
	var h: Vector3 = size * 0.5
	var corners: Array[Vector3] = [
		Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
		Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]
	var faces: Array[PackedInt32Array] = [
		PackedInt32Array([4, 5, 6, 7]), PackedInt32Array([1, 0, 3, 2]), PackedInt32Array([5, 1, 2, 6]),
		PackedInt32Array([0, 4, 7, 3]), PackedInt32Array([7, 6, 2, 3]), PackedInt32Array([0, 1, 5, 4])]
	var normals: Array[Vector3] = [Vector3.BACK, Vector3.FORWARD, Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN]
	for f: int in 6:
		var q: PackedInt32Array = faces[f]
		st.set_normal(normals[f])
		for idx: int in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(center + corners[q[idx]])


func _mesh_node(node_name: String, st: SurfaceTool, mat: Material) -> MeshInstance3D:
	st.set_material(mat)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	add_child(mi)
	return mi


func _new_st() -> SurfaceTool:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


func _build_court() -> void:
	var hx: float = COURT_SIZE.x * 0.5
	var hz: float = COURT_SIZE.y * 0.5
	# Slab.
	var slab: SurfaceTool = _new_st()
	_box(slab, Vector3(0.0, SLAB_HEIGHT * 0.5 - 0.01, 0.0), Vector3(COURT_SIZE.x + 1.0, SLAB_HEIGHT, COURT_SIZE.y + 1.0))
	_mesh_node("Slab", slab, _mat(SURFACE_COLOR))
	# Painted key.
	var key_st: SurfaceTool = _new_st()
	_box(key_st, Vector3(0.0, SLAB_HEIGHT + 0.002, -hz + 2.9), Vector3(4.9, 0.004, 5.8))
	_mesh_node("Key", key_st, _mat(KEY_COLOR))
	# Lines: border, key outline, free-throw circle, three-point arc.
	var lines: SurfaceTool = _new_st()
	var y: float = SLAB_HEIGHT + 0.006
	_box(lines, Vector3(0.0, y, -hz), Vector3(COURT_SIZE.x, 0.005, LINE_WIDTH))
	_box(lines, Vector3(0.0, y, hz), Vector3(COURT_SIZE.x, 0.005, LINE_WIDTH))
	_box(lines, Vector3(-hx, y, 0.0), Vector3(LINE_WIDTH, 0.005, COURT_SIZE.y))
	_box(lines, Vector3(hx, y, 0.0), Vector3(LINE_WIDTH, 0.005, COURT_SIZE.y))
	_box(lines, Vector3(-2.45, y, -hz + 2.9), Vector3(LINE_WIDTH, 0.005, 5.8))
	_box(lines, Vector3(2.45, y, -hz + 2.9), Vector3(LINE_WIDTH, 0.005, 5.8))
	_box(lines, Vector3(0.0, y, -hz + 5.8), Vector3(4.9, 0.005, LINE_WIDTH))
	_arc(lines, Vector3(0.0, y, -hz + 5.8), 1.8, 0.0, PI, 16)
	_arc(lines, Vector3(0.0, y, -hz + 1.6), 6.4, 0.18, PI - 0.18, 28)
	_mesh_node("Lines", lines, _mat(LINE_COLOR, 0.7))
	# Hoop: pole, arm, backboard, square, rim, net.
	var steel: SurfaceTool = _new_st()
	_box(steel, Vector3(0.0, 1.75, -hz - 0.2), Vector3(0.16, 3.5, 0.16))
	_box(steel, Vector3(0.0, 3.35, -hz + 0.45), Vector3(0.1, 0.1, 1.3))
	# Fence posts and top rail around the court (gate gap at +Z right).
	var post_step: float = 2.5
	var x: float = -hx - 0.4
	while x <= hx + 0.41:
		_box(steel, Vector3(x, FENCE_HEIGHT * 0.5, -hz - 0.4), Vector3(0.06, FENCE_HEIGHT, 0.06))
		if x < hx - 3.0:
			_box(steel, Vector3(x, FENCE_HEIGHT * 0.5, hz + 0.4), Vector3(0.06, FENCE_HEIGHT, 0.06))
		x += post_step
	var z: float = -hz - 0.4
	while z <= hz + 0.41:
		_box(steel, Vector3(-hx - 0.4, FENCE_HEIGHT * 0.5, z), Vector3(0.06, FENCE_HEIGHT, 0.06))
		_box(steel, Vector3(hx + 0.4, FENCE_HEIGHT * 0.5, z), Vector3(0.06, FENCE_HEIGHT, 0.06))
		z += post_step
	_box(steel, Vector3(0.0, FENCE_HEIGHT, -hz - 0.4), Vector3(COURT_SIZE.x + 0.8, 0.05, 0.05))
	_box(steel, Vector3(-hx - 0.4, FENCE_HEIGHT, 0.0), Vector3(0.05, 0.05, COURT_SIZE.y + 0.8))
	_box(steel, Vector3(hx + 0.4, FENCE_HEIGHT, 0.0), Vector3(0.05, 0.05, COURT_SIZE.y + 0.8))
	_box(steel, Vector3(-1.9, FENCE_HEIGHT, hz + 0.4), Vector3(COURT_SIZE.x - 3.0, 0.05, 0.05))
	_mesh_node("Steel", steel, _mat(POST_COLOR, 0.5, 0.6))
	var board: SurfaceTool = _new_st()
	var rim: Vector3 = get_rim_position()
	_box(board, Vector3(0.0, RIM_HEIGHT + 0.45, -hz + HOOP_INSET), Vector3(1.8, 1.05, 0.05))
	_mesh_node("Backboard", board, _mat(BOARD_COLOR, 0.4))
	var square: SurfaceTool = _new_st()
	var front: float = -hz + HOOP_INSET + 0.03
	_box(square, Vector3(0.0, RIM_HEIGHT + 0.15, front), Vector3(0.59, 0.05, 0.01))
	_box(square, Vector3(0.0, RIM_HEIGHT + 0.6, front), Vector3(0.59, 0.05, 0.01))
	_box(square, Vector3(-0.27, RIM_HEIGHT + 0.375, front), Vector3(0.05, 0.45, 0.01))
	_box(square, Vector3(0.27, RIM_HEIGHT + 0.375, front), Vector3(0.05, 0.45, 0.01))
	_box(square, Vector3(0.0, RIM_HEIGHT + 0.97, front), Vector3(1.8, 0.05, 0.01))
	_mesh_node("BoardLines", square, _mat(RIM_COLOR, 0.6))
	var rim_node: MeshInstance3D = MeshInstance3D.new()
	rim_node.name = "Rim"
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = RIM_RADIUS - 0.012
	torus.outer_radius = RIM_RADIUS + 0.012
	torus.rings = 24
	torus.ring_segments = 6
	torus.material = _mat(RIM_COLOR, 0.4, 0.5)
	rim_node.mesh = torus
	rim_node.position = rim
	add_child(rim_node)
	var net: MeshInstance3D = MeshInstance3D.new()
	net.name = "Net"
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = RIM_RADIUS
	cyl.bottom_radius = RIM_RADIUS * 0.62
	cyl.height = 0.42
	cyl.radial_segments = 12
	cyl.rings = 1
	cyl.cap_top = false
	cyl.cap_bottom = false
	var net_mat: StandardMaterial3D = _mat(Color(0.95, 0.95, 0.95, 0.55), 1.0)
	net_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	net_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	cyl.material = net_mat
	net.mesh = cyl
	net.position = rim - Vector3(0.0, 0.22, 0.0)
	add_child(net)
	# Bench outside the side line.
	var bench: SurfaceTool = _new_st()
	_box(bench, Vector3(hx + 1.3, 0.45, 1.0), Vector3(0.4, 0.06, 2.4))
	_box(bench, Vector3(hx + 1.3, 0.22, 0.0), Vector3(0.35, 0.44, 0.08))
	_box(bench, Vector3(hx + 1.3, 0.22, 2.0), Vector3(0.35, 0.44, 0.08))
	_mesh_node("Bench", bench, _mat(BENCH_COLOR))
	_build_ball()


func _build_ball() -> void:
	ball = MeshInstance3D.new()
	ball.name = "Ball"
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = BALL_RADIUS
	sphere.height = BALL_RADIUS * 2.0
	sphere.radial_segments = 16
	sphere.rings = 8
	sphere.material = _mat(BALL_COLOR, 0.75)
	ball.mesh = sphere
	add_child(ball)
	ball.position = _ball_pos


func _arc(st: SurfaceTool, center: Vector3, radius: float, from_a: float, to_a: float, segments: int) -> void:
	for i: int in segments:
		var a0: float = lerpf(from_a, to_a, float(i) / float(segments))
		var a1: float = lerpf(from_a, to_a, float(i + 1) / float(segments))
		var p0: Vector3 = center + Vector3(cos(a0), 0.0, sin(a0)) * radius
		var p1: Vector3 = center + Vector3(cos(a1), 0.0, sin(a1)) * radius
		var mid: Vector3 = (p0 + p1) * 0.5
		var seg: Vector3 = p1 - p0
		var piece: SurfaceTool = st
		var len_seg: float = seg.length()
		var ang: float = atan2(seg.x, seg.z)
		# Thin quad along the segment.
		var side: Vector3 = Vector3(cos(ang), 0.0, -sin(ang)) * LINE_WIDTH * 0.5
		var fwd: Vector3 = seg / maxf(len_seg, 0.001) * (len_seg * 0.5 + 0.01)
		piece.set_normal(Vector3.UP)
		var a: Vector3 = mid - fwd - side
		var b: Vector3 = mid - fwd + side
		var c: Vector3 = mid + fwd + side
		var d: Vector3 = mid + fwd - side
		for v: Vector3 in [a, c, b, a, d, c]:
			piece.add_vertex(v)
