class_name PedestrianCrowd
extends Node3D
## Pedestrians (men, and by day some boys walking with a man) for a straight street along X crossed by a
## street along Z at the origin: they walk the sidewalks, wait at the curb until the light lets them
## cross (TrafficLight.can_cross), sometimes cross to the other side, and step aside for a police siren
## or a shout. Every person is a HumanModel (one skinned mesh, 1 draw call). AI LOD by distance to the
## camera (CLAUDE.md §9): up to 40 m think every 0.1 s and animate every frame, up to 120 m think every
## 0.5 s and animate at 10 fps, beyond that abstract (no model drawn, moved twice a second).
## Boys are on the street only while TimeWeather.are_kids_outside() (never after 19:30): at curfew they
## walk home (into the building line) and are removed. Men and boys only.
## One node updates everybody (no per-person scripts). People positions (Ped.pos) are in street space: x along the
## street from the junction, z across it (+ = right of the street's direction), y above the ground. The node may stand at
## any junction, turned any way, or walk along a bent, sloped road (follow_path).

signal person_stepped_aside(world_position: Vector3)

enum PedState { WALK, WAIT, CROSS, STEP_ASIDE, GO_HOME }
enum Lod { NEAR, MID, FAR }

const LOD_REFRESH_S: float = 0.25
const KID_REFRESH_S: float = 1.0
const HURRY_FACTOR: float = 1.8
const CROSS_SPEED_FACTOR: float = 1.1
## Depths on a 4 m sidewalk (scaled for others): stepping aside, the front doors, and the walking band.
const STEP_ASIDE_DEPTH_M: float = 3.6
const BUILDING_LINE_M: float = 5.2
const WALK_BAND_M: Vector2 = Vector2(1.4, 3.2)
const REFERENCE_SIDEWALK_M: float = 4.0
const HIDE_TRIES: int = 8
const UMBRELLA_COLORS: Array[Color] = [Color(0.12, 0.12, 0.13), Color(0.14, 0.18, 0.3), Color(0.12, 0.12, 0.13), Color(0.32, 0.08, 0.08), Color(0.16, 0.24, 0.18)]
const SCARED_FACTOR: float = 2.6
const SCARED_RADIUS_M: float = 60.0


## One person.
class Ped:
	var model: HumanModel
	var pos: Vector3
	var dir_x: float = 1.0
	var speed: float = 1.3
	var state: int = 0
	var lane_z: float = 8.0
	var cross_target_z: float = 0.0
	var crossing_axis: int = 0
	var crossed_here: bool = false
	var is_boy: bool = false
	var wants_kid: bool = false
	var leader: Ped = null
	var companion: Ped = null
	var aside_left_s: float = 0.0
	var face_point: Vector3 = Vector3.ZERO
	var think_s: float = 0.0
	var lod: int = 0
	var hurry: float = 1.0
	var home_left_s: float = 0.0
	var far_accum_s: float = 0.0
	var arrest: ArrestableComponent = null
	var umbrella: bool = false
	## Shots near by (CombatState): he ducks for a moment, then runs away from it.
	var scared: bool = false
	var duck_left_s: float = 0.0


@export var tuning: LifeTuning
var light: TrafficLight = null
## The light's X axis is this crowd's cross street (its street runs along the light's Z axis).
var light_swapped: bool = false
## People drawn up to here (m; 0 = as far as the LOD goes), and new crowds appear out of the camera's sight.
var model_view_m: float = 0.0
var hide_spawns: bool = false
var half_road: float = 6.0
## Half width of the crossing street (< 0 = as wide as this one); false = no crossing at the origin.
var cross_half_road: float = -1.0
var has_cross_street: bool = true
var sidewalk_width: float = REFERENCE_SIDEWALK_M
## Looks to choose from (StreetLooks); empty = a new random look for everybody.
var look_pool: Array[HumanLook] = []
var boy_pool: Array[HumanLook] = []
var street_half_length: float = 140.0
var peds: Array[Ped] = []
## The player (car or officer); a node with is_siren_on() makes people step aside.
var player: Node3D = null
## Game hour for the kids rule; < 0 = TimeWeather.hour.
var hour_override: float = -1.0

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _lod_timer: float = 0.0
var _kid_timer: float = 0.0
var _counter: int = 0
var _path: PackedVector3Array = PackedVector3Array()
var _path_cum: PackedFloat32Array = PackedFloat32Array()
var _path_zero: float = 0.0
var _target: int = -1
var _target_timer: float = 0.0
var _umbrellas: MultiMesh = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		# A man and his boy refer to each other; break the cycles so they are freed.
		for p: Ped in peds:
			p.leader = null
			p.companion = null
		peds.clear()


func _t() -> LifeTuning:
	if tuning == null:
		tuning = LifeTuning.get_default()
	return tuning


## Walks along a bent or sloped road: [param points] is its centre line in world space, [param zero] the distance along it
## where the junction (x = 0) is. The node itself stays at the origin, not turned.
func follow_path(points: PackedVector3Array, zero: float) -> void:
	_path = points
	_path_zero = zero
	_path_cum = PackedFloat32Array([0.0])
	for i: int in range(1, points.size()):
		_path_cum.append(_path_cum[i - 1] + Vector2(points[i].x - points[i - 1].x, points[i].z - points[i - 1].z).length())


func _cross() -> float:
	return cross_half_road if cross_half_road > 0.0 else half_road


func _deep(m: float) -> float:
	return m * sidewalk_width / REFERENCE_SIDEWALK_M


## Street space -> this node's frame.
func _map(p: Vector3) -> Vector3:
	if _path.size() < 2:
		return p
	var s: float = _path_zero + p.x
	var i: int = clampi(_path_cum.bsearch(s, false) - 1, 0, _path.size() - 2)
	var d: float = maxf(_path_cum[i + 1] - _path_cum[i], 0.001)
	var q: Vector3 = _path[i].lerp(_path[i + 1], (s - _path_cum[i]) / d)
	var f: Vector3 = _path[i + 1] - _path[i]
	var r: Vector3 = Vector3(-f.z, 0.0, f.x).normalized()
	return q + r * p.z + Vector3(0.0, p.y, 0.0)


## Direction in street space -> this node's frame.
func _map_dir(p: Vector3, dir: Vector3) -> Vector3:
	if _path.size() < 2:
		return dir
	var i: int = clampi(_path_cum.bsearch(_path_zero + p.x, false) - 1, 0, _path.size() - 2)
	var f: Vector3 = _path[i + 1] - _path[i]
	f.y = 0.0
	f = f.normalized()
	return f * dir.x + Vector3(-f.z, 0.0, f.x) * dir.z


## Spawns [param count] men (capped by Constants.QUALITY_PEDESTRIAN_CAP for the current quality); every
## n-th man walks with a boy by day.
func spawn(count: int, seed_value: int) -> void:
	_rng.seed = seed_value
	var cap: int = Constants.QUALITY_PEDESTRIAN_CAP[clampi(GameState.quality_level, Constants.QUALITY_LOW, Constants.QUALITY_HIGH)]
	var t: LifeTuning = _t()
	var men: int = mini(count, cap)
	for k: int in men:
		_spawn_man(k, hide_spawns)
	_target = men
	_refresh_kids(true)


func _spawn_man(k: int, hidden: bool) -> void:
	var t: LifeTuning = _t()
	var p: Ped = _make_ped(false)
	var side: float = 1.0 if k % 2 == 0 else -1.0
	p.lane_z = side * _rng.randf_range(half_road + _deep(WALK_BAND_M.x), half_road + _deep(WALK_BAND_M.y))
	var room: float = _cross() if has_cross_street else 0.0
	for attempt: int in HIDE_TRIES:
		var x: float = _rng.randf_range(-street_half_length * 0.85, street_half_length * 0.85)
		if absf(x) < room + 3.0:
			x += signf(x + 0.01) * (room + 5.0)
		p.pos = Vector3(x, t.sidewalk_height_m, p.lane_z)
		if not hidden or not _in_view(p.pos):
			break
	p.dir_x = 1.0 if _rng.randf() < 0.5 else -1.0
	p.speed = _rng.randf_range(t.walk_speed_min_mps, t.walk_speed_max_mps)
	p.wants_kid = t.boy_companion_every > 0 and k % t.boy_companion_every == 1
	p.umbrella = k % 3 != 2
	peds.append(p)
	_apply(p)


## The camera sees the place (street space) close enough to notice somebody appearing.
func _in_view(pos: Vector3) -> bool:
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return false
	var at: Vector3 = _to_world(pos) + Vector3.UP
	return at.distance_to(cam.global_position) < _t().crowd_pop_m and cam.is_position_in_frustum(at)


## Changes the number of men over the next seconds: people come out of doors out of sight, or are taken away where
## nobody looks.
func set_target_count(count: int) -> void:
	_target = maxi(count, 0)


func _follow_target(delta: float) -> void:
	_target_timer -= delta
	if _target < 0 or _target_timer > 0.0:
		return
	_target_timer = _t().crowd_change_s
	var men: int = get_man_count()
	if men < _target and peds.size() < Constants.QUALITY_PEDESTRIAN_CAP[clampi(GameState.quality_level, 0, 2)]:
		_spawn_man(_counter, true)
	elif men > _target:
		for p: Ped in peds:
			if not p.is_boy and p.companion == null and not _in_view(p.pos):
				_remove(p)
				break


func _make_ped(boy: bool) -> Ped:
	var p: Ped = Ped.new()
	p.is_boy = boy
	var model: HumanModel = HumanModel.new()
	_counter += 1
	model.name = ("Boy%02d" if boy else "Man%02d") % _counter
	var pool: Array[HumanLook] = boy_pool if boy else look_pool
	if pool.is_empty():
		model.look = HumanLook.random_boy(_rng) if boy else HumanLook.random_civilian(_rng)
	else:
		model.look = pool[_rng.randi_range(0, pool.size() - 1)]
	add_child(model)
	if model_view_m > 0.0 and model.mesh_instance != null:
		model.mesh_instance.visibility_range_end = model_view_m
	p.model = model
	if not boy:
		# LineOfFire: nobody shoots with a passer-by in the line (partE §1.7).
		model.add_to_group(LineOfFire.CIVILIANS_GROUP)
	if boy:
		model.add_to_group(&"kids")
		var comp: ArrestableComponent = ArrestableComponent.new()
		comp.name = "Arrestable"
		comp.is_child = true
		comp.body = model
		model.add_child(comp)
		p.arrest = comp
	p.think_s = _rng.randf() * 0.1
	return p


func _physics_process(delta: float) -> void:
	step(delta)


## Advances everybody by [param delta] seconds (tests call it directly).
func step(delta: float) -> void:
	_lod_timer -= delta
	if _lod_timer <= 0.0:
		_lod_timer = LOD_REFRESH_S
		_refresh_lod()
	_kid_timer -= delta
	if _kid_timer <= 0.0:
		_kid_timer = KID_REFRESH_S
		_refresh_kids(false)
	_follow_target(delta)
	var siren_pos: Vector3 = Vector3.INF
	if player != null and is_instance_valid(player) and player.has_method(&"is_siren_on") and player.call(&"is_siren_on") == true:
		siren_pos = player.global_position
	for p: Ped in peds.duplicate():
		if p.lod == Lod.FAR:
			p.far_accum_s += delta
			if p.far_accum_s < _t().ai_mid_interval_s:
				continue
			_step_ped(p, p.far_accum_s, siren_pos)
			p.far_accum_s = 0.0
		else:
			_step_ped(p, delta, siren_pos)
	_draw_umbrellas()


## A shout (G) at [param origin]: people within [param radius_m] step aside and look at it.
func notify_shout(origin: Vector3, radius_m: float = -1.0) -> void:
	var r: float = radius_m if radius_m > 0.0 else _t().shout_range_m
	for p: Ped in peds:
		if _to_world(p.pos).distance_to(origin) <= r and p.state != PedState.GO_HOME:
			_step_aside(p, origin)


## Positions of people on the roadway (crossing), for TrafficManager.obstacle_provider.
func get_road_positions() -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for p: Ped in peds:
		if p.state == PedState.CROSS:
			out.append(_to_world(p.pos))
	return out


## Street space -> world position.
func _to_world(local_pos: Vector3) -> Vector3:
	return to_global(_map(local_pos)) if is_inside_tree() else _map(local_pos)


## World position -> the crowd's street space (x along the street, z across it).
func _to_crowd(world_pos: Vector3) -> Vector3:
	var at: Vector3 = to_local(world_pos) if is_inside_tree() else world_pos
	if _path.size() < 2:
		return at
	var best: float = INF
	var out: Vector3 = Vector3.ZERO
	for i: int in _path.size() - 1:
		var q: Vector3 = Geometry3D.get_closest_point_to_segment(at, _path[i], _path[i + 1])
		var d: float = q.distance_to(at)
		if d < best:
			best = d
			var f: Vector3 = _path[i + 1] - _path[i]
			var side: Vector3 = Vector3(-f.z, 0.0, f.x).normalized()
			out = Vector3(_path_cum[i] + Vector2(q.x - _path[i].x, q.z - _path[i].z).length() - _path_zero, at.y - q.y, (at - q).dot(side))
	return out


func get_boy_count() -> int:
	var n: int = 0
	for p: Ped in peds:
		if p.is_boy:
			n += 1
	return n


func get_man_count() -> int:
	return peds.size() - get_boy_count()


func _hour() -> float:
	return hour_override if hour_override >= 0.0 else TimeWeather.hour


func _kids_allowed() -> bool:
	var h: float = _hour()
	if h < Constants.KIDS_FIRST_HOUR or h >= Constants.KIDS_CURFEW_HOUR:
		return false
	var spans: Array[Vector2] = _t().boy_hours
	for span: Vector2 in spans:
		if h >= span.x and h < span.y:
			return true
	return spans.is_empty()


## Boys join their man by day (only where the camera does not see it happen) and go home at curfew.
func _refresh_kids(initial: bool) -> void:
	var allowed: bool = _kids_allowed()
	var cap: int = Constants.QUALITY_PEDESTRIAN_CAP[clampi(GameState.quality_level, Constants.QUALITY_LOW, Constants.QUALITY_HIGH)]
	for p: Ped in peds.duplicate():
		if p.is_boy:
			var fight_near: bool = CombatState.is_combat_near(_to_world(p.pos))
			if (not allowed or fight_near) and p.state != PedState.GO_HOME:
				_send_home(p)
				p.hurry = SCARED_FACTOR if fight_near else 1.0
			continue
		if allowed and not CombatState.is_combat_near(_to_world(p.pos)) and p.wants_kid and p.companion == null and peds.size() < cap and (initial or p.lod != Lod.NEAR):
			var boy: Ped = _make_ped(true)
			boy.leader = p
			p.companion = boy
			boy.speed = p.speed
			boy.pos = p.pos + _side_offset(p)
			boy.lane_z = p.lane_z
			boy.dir_x = p.dir_x
			peds.append(boy)
			_apply(boy)


func _send_home(p: Ped) -> void:
	p.state = PedState.GO_HOME
	p.home_left_s = _t().walk_home_s
	if p.leader != null:
		p.leader.companion = null
		p.leader = null


func _side_offset(leader: Ped) -> Vector3:
	return Vector3(0.0, 0.0, signf(leader.lane_z) * _t().boy_side_offset_m)


func _refresh_lod() -> void:
	var t: LifeTuning = _t()
	var eye: Vector3 = Vector3.INF
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam != null:
		eye = cam.global_position
	elif player != null and is_instance_valid(player):
		eye = player.global_position
	for p: Ped in peds:
		var d: float = _to_world(p.pos).distance_to(eye) if eye != Vector3.INF else 0.0
		var lod: int = Lod.NEAR if d <= t.ai_near_m else (Lod.MID if d <= t.ai_mid_m else Lod.FAR)
		if lod == p.lod:
			continue
		p.lod = lod
		p.model.visible = lod != Lod.FAR
		p.model.set_process(lod != Lod.FAR)
		p.model.anim_interval_s = 0.0 if lod == Lod.NEAR else t.mid_anim_interval_s


func _step_ped(p: Ped, delta: float, siren_pos: Vector3) -> void:
	var t: LifeTuning = _t()
	p.think_s -= delta
	if p.think_s <= 0.0:
		p.think_s = t.ai_near_interval_s if p.lod == Lod.NEAR else t.ai_mid_interval_s
		_think(p, siren_pos)
	if p.duck_left_s > 0.0:
		p.duck_left_s -= delta
		_apply(p)
		return
	if p.leader != null and p.state != PedState.GO_HOME and p.state != PedState.STEP_ASIDE:
		_follow_leader(p, delta)
		_apply(p)
		return
	var cross: float = _cross()
	var curb: float = cross + t.curb_wait_margin_m
	var speed: float = p.speed * p.hurry
	match p.state:
		PedState.WALK:
			var next_x: float = p.pos.x + p.dir_x * speed * delta
			if not has_cross_street:
				p.pos.x = next_x
			elif absf(p.pos.x) >= curb and absf(next_x) < curb and signf(p.pos.x) == -p.dir_x:
				p.crossing_axis = StreetKit.AXIS_Z
				p.state = PedState.WAIT
			elif not p.crossed_here and absf(p.pos.x) > cross + 1.5 and absf(p.pos.x) < cross + 3.0:
				p.crossed_here = true
				if _rng.randf() < t.cross_chance:
					p.crossing_axis = StreetKit.AXIS_X
					p.cross_target_z = -p.lane_z
					p.state = PedState.WAIT
				else:
					p.pos.x = next_x
			else:
				p.pos.x = next_x
				if absf(p.pos.x) > cross + 4.0:
					p.crossed_here = false
			if absf(p.pos.x) > street_half_length:
				p.dir_x = -p.dir_x
				p.pos.x = signf(p.pos.x) * street_half_length
			p.pos.y = t.sidewalk_height_m
		PedState.WAIT:
			pass
		PedState.CROSS:
			if p.crossing_axis == StreetKit.AXIS_Z:
				p.pos.x += p.dir_x * speed * CROSS_SPEED_FACTOR * delta
				p.pos.y = 0.0 if absf(p.pos.x) < cross else t.sidewalk_height_m
				if absf(p.pos.x) > curb and signf(p.pos.x) == p.dir_x:
					p.state = PedState.WALK
					p.crossed_here = true
					p.hurry = 1.0
			else:
				var dz: float = signf(p.cross_target_z - p.pos.z)
				p.pos.z += dz * speed * CROSS_SPEED_FACTOR * delta
				p.pos.y = 0.0 if absf(p.pos.z) < half_road else t.sidewalk_height_m
				if absf(p.pos.z - p.cross_target_z) < 0.1:
					p.pos.z = p.cross_target_z
					p.lane_z = p.cross_target_z
					p.state = PedState.WALK
					p.hurry = 1.0
		PedState.STEP_ASIDE:
			var target_z: float = signf(p.lane_z) * (half_road + _deep(STEP_ASIDE_DEPTH_M))
			p.pos.z = move_toward(p.pos.z, target_z, 1.5 * delta)
			p.aside_left_s -= delta
			if p.aside_left_s <= 0.0:
				p.lane_z = p.pos.z
				p.state = PedState.WALK
		PedState.GO_HOME:
			var home_z: float = signf(p.pos.z + 0.001) * (half_road + _deep(BUILDING_LINE_M))
			p.pos.z = move_toward(p.pos.z, home_z, t.boy_walk_speed_mps * p.hurry * delta)
			p.home_left_s -= delta
			if p.home_left_s <= 0.0 or (absf(p.pos.z - home_z) < 0.05 and p.lod == Lod.FAR):
				_remove(p)
				return
	_apply(p)


# Shots near by: grown men duck, then run away along the street until it is over (partE §1.7).
func _think_scared(p: Ped) -> void:
	var near: bool = not p.is_boy and CombatState.is_combat_near(_to_world(p.pos), SCARED_RADIUS_M)
	if near and not p.scared:
		p.scared = true
		p.duck_left_s = _rng.randf_range(0.6, 3.0)
		p.hurry = SCARED_FACTOR
		if p.state == PedState.STEP_ASIDE or p.state == PedState.WAIT:
			p.state = PedState.WALK
		var from_fight: float = p.pos.x - _to_crowd(CombatState.combat_center).x
		if p.state == PedState.WALK:
			p.dir_x = 1.0 if from_fight >= 0.0 else -1.0
	elif not near and p.scared:
		p.scared = false
		p.hurry = 1.0


func _think(p: Ped, siren_pos: Vector3) -> void:
	var t: LifeTuning = _t()
	_think_scared(p)
	if p.state == PedState.WAIT and _may_cross(p.crossing_axis):
		p.state = PedState.CROSS
	if siren_pos != Vector3.INF and _to_world(p.pos).distance_to(siren_pos) < t.step_aside_siren_range_m:
		if p.state == PedState.CROSS:
			p.hurry = HURRY_FACTOR
		elif p.state == PedState.WALK and absf(p.pos.z) - half_road < 2.0 and p.leader == null:
			_step_aside(p, siren_pos)


func _may_cross(street_axis: int) -> bool:
	if light == null:
		return true
	if light_swapped:
		return light.can_cross(StreetKit.AXIS_Z if street_axis == StreetKit.AXIS_X else StreetKit.AXIS_X)
	return light.can_cross(street_axis)


## [param from_point] is a world position.
func _step_aside(p: Ped, from_point: Vector3) -> void:
	if p.state == PedState.CROSS:
		p.hurry = HURRY_FACTOR
		return
	p.state = PedState.STEP_ASIDE
	p.aside_left_s = _t().step_aside_s
	p.face_point = from_point
	person_stepped_aside.emit(_to_world(p.pos))
	if p.companion != null:
		p.companion.state = PedState.STEP_ASIDE
		p.companion.aside_left_s = p.aside_left_s
		p.companion.face_point = from_point


func _follow_leader(p: Ped, delta: float) -> void:
	var l: Ped = p.leader
	var target: Vector3 = l.pos + _side_offset(l)
	if l.state == PedState.CROSS and l.crossing_axis == StreetKit.AXIS_X:
		target = l.pos + Vector3(-l.dir_x * 0.8, 0.0, 0.0)
	p.pos = p.pos.move_toward(target, maxf(l.speed * l.hurry * 1.6, 0.5) * delta * 2.0)
	p.pos.y = l.pos.y
	p.dir_x = l.dir_x
	p.state = l.state if l.state != PedState.STEP_ASIDE else PedState.WALK
	p.crossing_axis = l.crossing_axis
	p.cross_target_z = l.cross_target_z
	p.lane_z = l.lane_z
	p.hurry = l.hurry


func _remove(p: Ped) -> void:
	peds.erase(p)
	if p.leader != null:
		p.leader.companion = null
	if is_instance_valid(p.model):
		p.model.queue_free()


func _apply(p: Ped) -> void:
	p.model.position = _map(p.pos)
	var dir: Vector3 = Vector3(p.dir_x, 0.0, 0.0)
	var moving: bool = true
	var turned: bool = false
	match p.state:
		PedState.CROSS:
			if p.crossing_axis == StreetKit.AXIS_X:
				dir = Vector3(0.0, 0.0, signf(p.cross_target_z - p.pos.z))
		PedState.WAIT:
			moving = false
		PedState.STEP_ASIDE:
			var to_face: Vector3 = (to_local(p.face_point) if is_inside_tree() else p.face_point) - p.model.position
			to_face.y = 0.0
			if to_face.length_squared() > 0.01:
				p.model.rotation.y = atan2(-to_face.x, -to_face.z)
				turned = true
			moving = absf(p.pos.z - signf(p.lane_z) * (half_road + _deep(STEP_ASIDE_DEPTH_M))) > 0.05
		PedState.GO_HOME:
			dir = Vector3(0.0, 0.0, signf(p.pos.z + 0.001))
	if not turned:
		dir = _map_dir(p.pos, dir)
		p.model.rotation.y = atan2(-dir.x, -dir.z)
	p.model.crouching = p.duck_left_s > 0.0
	p.model.move_speed = p.speed * p.hurry if moving and p.duck_left_s <= 0.0 else 0.0


# --- umbrellas -------------------------------------------------------------------------------------------

## In the rain two men of three carry an umbrella: all umbrellas of the crowd are one MultiMesh.
func _draw_umbrellas() -> void:
	var raining: bool = TimeWeather.rain_intensity > 0.35
	if not raining:
		if _umbrellas != null:
			_umbrellas.visible_instance_count = 0
		return
	if _umbrellas == null:
		_umbrellas = MultiMesh.new()
		_umbrellas.transform_format = MultiMesh.TRANSFORM_3D
		_umbrellas.use_colors = true
		_umbrellas.mesh = PropCatalog.umbrella_mesh()
		_umbrellas.instance_count = Constants.QUALITY_PEDESTRIAN_CAP[Constants.QUALITY_HIGH]
		var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mi.name = "Umbrellas"
		mi.multimesh = _umbrellas
		mi.custom_aabb = AABB(Vector3(-8000.0, -100.0, -8000.0), Vector3(16000.0, 600.0, 16000.0))
		add_child(mi)
	var n: int = 0
	for p: Ped in peds:
		if p.umbrella and p.lod != Lod.FAR and n < _umbrellas.instance_count:
			var b: Basis = Basis(Vector3.UP, p.model.rotation.y)
			_umbrellas.set_instance_transform(n, Transform3D(b, p.model.position + b * Vector3(0.24, p.model.get_height() - 0.42, -0.2)))
			_umbrellas.set_instance_color(n, UMBRELLA_COLORS[n % UMBRELLA_COLORS.size()])
			n += 1
	_umbrellas.visible_instance_count = n
