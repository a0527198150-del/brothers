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
## One node updates everybody (no per-person scripts). People positions are in the crowd's own frame, so the
## node may stand at any junction (translated; the X street of the crowd runs along its local X axis).

signal person_stepped_aside(world_position: Vector3)

enum PedState { WALK, WAIT, CROSS, STEP_ASIDE, GO_HOME }
enum Lod { NEAR, MID, FAR }

const LOD_REFRESH_S: float = 0.25
const KID_REFRESH_S: float = 1.0
const HURRY_FACTOR: float = 1.8
const CROSS_SPEED_FACTOR: float = 1.1
const STEP_ASIDE_DEPTH_M: float = 3.6
const BUILDING_LINE_M: float = 5.2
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
	## Shots near by (CombatState): he ducks for a moment, then runs away from it.
	var scared: bool = false
	var duck_left_s: float = 0.0


@export var tuning: LifeTuning
var light: TrafficLight = null
var half_road: float = 6.0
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


## Spawns [param count] men (capped by Constants.QUALITY_PEDESTRIAN_CAP for the current quality); every
## n-th man walks with a boy by day.
func spawn(count: int, seed_value: int) -> void:
	_rng.seed = seed_value
	var cap: int = Constants.QUALITY_PEDESTRIAN_CAP[clampi(GameState.quality_level, Constants.QUALITY_LOW, Constants.QUALITY_HIGH)]
	var t: LifeTuning = _t()
	var men: int = mini(count, cap)
	for k: int in men:
		var p: Ped = _make_ped(false)
		var side: float = 1.0 if k % 2 == 0 else -1.0
		p.lane_z = side * _rng.randf_range(half_road + 1.4, half_road + 3.2)
		var x: float = _rng.randf_range(-street_half_length * 0.85, street_half_length * 0.85)
		if absf(x) < half_road + 3.0:
			x += signf(x + 0.01) * (half_road + 5.0)
		p.pos = Vector3(x, t.sidewalk_height_m, p.lane_z)
		p.dir_x = 1.0 if _rng.randf() < 0.5 else -1.0
		p.speed = _rng.randf_range(t.walk_speed_min_mps, t.walk_speed_max_mps)
		p.wants_kid = t.boy_companion_every > 0 and k % t.boy_companion_every == 1
		peds.append(p)
		_apply(p)
	_refresh_kids(true)


func _make_ped(boy: bool) -> Ped:
	var p: Ped = Ped.new()
	p.is_boy = boy
	var model: HumanModel = HumanModel.new()
	_counter += 1
	model.name = ("Boy%02d" if boy else "Man%02d") % _counter
	model.look = HumanLook.random_boy(_rng) if boy else HumanLook.random_civilian(_rng)
	add_child(model)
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
	var siren_pos: Vector3 = Vector3.INF
	if player != null and is_instance_valid(player) and player.has_method(&"is_siren_on") and player.call(&"is_siren_on") == true:
		siren_pos = _to_crowd(player.global_position)
	for p: Ped in peds.duplicate():
		if p.lod == Lod.FAR:
			p.far_accum_s += delta
			if p.far_accum_s < _t().ai_mid_interval_s:
				continue
			_step_ped(p, p.far_accum_s, siren_pos)
			p.far_accum_s = 0.0
		else:
			_step_ped(p, delta, siren_pos)


## A shout (G) at [param origin]: people within [param radius_m] step aside and look at it.
func notify_shout(origin: Vector3, radius_m: float = -1.0) -> void:
	var r: float = radius_m if radius_m > 0.0 else _t().shout_range_m
	var local_origin: Vector3 = _to_crowd(origin)
	for p: Ped in peds:
		if p.pos.distance_to(local_origin) <= r and p.state != PedState.GO_HOME:
			_step_aside(p, local_origin)


## Positions of people on the roadway (crossing), for TrafficManager.obstacle_provider.
func get_road_positions() -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for p: Ped in peds:
		if p.state == PedState.CROSS:
			out.append(_to_world(p.pos))
	return out


## World position -> this crowd's frame (people positions are local, so a crowd can stand at any junction).
func _to_crowd(world_pos: Vector3) -> Vector3:
	return to_local(world_pos) if is_inside_tree() else world_pos


## This crowd's frame -> world position.
func _to_world(local_pos: Vector3) -> Vector3:
	return to_global(local_pos) if is_inside_tree() else local_pos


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
	return h >= Constants.KIDS_FIRST_HOUR and h < Constants.KIDS_CURFEW_HOUR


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
		eye = _to_crowd(cam.global_position)
	elif player != null and is_instance_valid(player):
		eye = _to_crowd(player.global_position)
	for p: Ped in peds:
		var d: float = p.pos.distance_to(eye) if eye != Vector3.INF else 0.0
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
	var curb: float = half_road + t.curb_wait_margin_m
	var speed: float = p.speed * p.hurry
	match p.state:
		PedState.WALK:
			var next_x: float = p.pos.x + p.dir_x * speed * delta
			if absf(p.pos.x) >= curb and absf(next_x) < curb and signf(p.pos.x) == -p.dir_x:
				p.crossing_axis = StreetKit.AXIS_Z
				p.state = PedState.WAIT
			elif not p.crossed_here and absf(p.pos.x) > half_road + 1.5 and absf(p.pos.x) < half_road + 3.0:
				p.crossed_here = true
				if _rng.randf() < t.cross_chance:
					p.crossing_axis = StreetKit.AXIS_X
					p.cross_target_z = -p.lane_z
					p.state = PedState.WAIT
				else:
					p.pos.x = next_x
			else:
				p.pos.x = next_x
				if absf(p.pos.x) > half_road + 4.0:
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
				p.pos.y = 0.0 if absf(p.pos.x) < half_road else t.sidewalk_height_m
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
			var target_z: float = signf(p.lane_z) * (half_road + STEP_ASIDE_DEPTH_M)
			p.pos.z = move_toward(p.pos.z, target_z, 1.5 * delta)
			p.aside_left_s -= delta
			if p.aside_left_s <= 0.0:
				p.lane_z = p.pos.z
				p.state = PedState.WALK
		PedState.GO_HOME:
			var home_z: float = signf(p.pos.z + 0.001) * (half_road + BUILDING_LINE_M)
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
	if p.state == PedState.WAIT and (light == null or light.can_cross(p.crossing_axis)):
		p.state = PedState.CROSS
	if siren_pos != Vector3.INF and p.pos.distance_to(siren_pos) < t.step_aside_siren_range_m:
		if p.state == PedState.CROSS:
			p.hurry = HURRY_FACTOR
		elif p.state == PedState.WALK and absf(p.pos.z) - half_road < 2.0 and p.leader == null:
			_step_aside(p, siren_pos)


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
	p.model.position = p.pos
	var dir: Vector3 = Vector3(p.dir_x, 0.0, 0.0)
	var moving: bool = true
	match p.state:
		PedState.CROSS:
			if p.crossing_axis == StreetKit.AXIS_X:
				dir = Vector3(0.0, 0.0, signf(p.cross_target_z - p.pos.z))
		PedState.WAIT:
			moving = false
		PedState.STEP_ASIDE:
			var to_face: Vector3 = p.face_point - p.pos
			to_face.y = 0.0
			if to_face.length_squared() > 0.01:
				dir = to_face.normalized()
			moving = absf(p.pos.z - signf(p.lane_z) * (half_road + STEP_ASIDE_DEPTH_M)) > 0.05
		PedState.GO_HOME:
			dir = Vector3(0.0, 0.0, signf(p.pos.z + 0.001))
	p.model.rotation.y = atan2(-dir.x, -dir.z)
	p.model.crouching = p.duck_left_s > 0.0
	p.model.move_speed = p.speed * p.hurry if moving and p.duck_left_s <= 0.0 else 0.0
