class_name PedestrianCrowd
extends Node3D
## Simple pedestrians (men only) for the test street: they walk along both sidewalks of the X street,
## wait at the curb until the light lets them cross (TrafficLight.can_cross) and sometimes cross to the
## other side. One node updates everybody (no per-person scripts).

enum PedState { WALK, WAIT, CROSS }

const WALK_SPEED_MIN: float = 1.15
const WALK_SPEED_MAX: float = 1.55
const STRIDE_RATE: float = 4.6
const LEG_SWING_RAD: float = 0.5
const ARM_SWING_RAD: float = 0.4
const CURB_WAIT_MARGIN: float = 0.5
const CROSS_CHANCE: float = 0.5
const SIDEWALK_HEIGHT: float = 0.15
const VISIBLE_RANGE_M: float = 90.0


class Ped:
	var parts: Dictionary
	var root: Node3D
	var pos: Vector3
	var dir_x: float = 1.0
	var speed: float = 1.3
	var phase: float = 0.0
	var state: int = 0
	var lane_z: float = 8.0
	var cross_target_z: float = 0.0
	var crossing_axis: int = 0
	var crossed_here: bool = false


var light: TrafficLight = null
var half_road: float = 6.0
var street_half_length: float = 140.0
var peds: Array[Ped] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func spawn(count: int, seed_value: int) -> void:
	_rng.seed = seed_value
	for k: int in count:
		var p: Ped = Ped.new()
		p.parts = PedestrianKit.build_man(_rng, "Man%02d" % k)
		p.root = p.parts["root"]
		add_child(p.root)
		var side: float = 1.0 if k % 2 == 0 else -1.0
		p.lane_z = side * _rng.randf_range(half_road + 1.2, half_road + 3.4)
		var x: float = _rng.randf_range(-street_half_length * 0.6, street_half_length * 0.6)
		if absf(x) < half_road + 2.0:
			x += signf(x + 0.01) * (half_road + 4.0)
		p.pos = Vector3(x, SIDEWALK_HEIGHT, p.lane_z)
		p.dir_x = 1.0 if _rng.randf() < 0.5 else -1.0
		p.speed = _rng.randf_range(WALK_SPEED_MIN, WALK_SPEED_MAX)
		p.phase = _rng.randf() * TAU
		for mi: Node in p.root.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).visibility_range_end = VISIBLE_RANGE_M
		peds.append(p)
		_apply(p, 0.0)


func _physics_process(delta: float) -> void:
	for p: Ped in peds:
		_step(p, delta)


func _step(p: Ped, delta: float) -> void:
	var curb: float = half_road + CURB_WAIT_MARGIN
	match p.state:
		PedState.WALK:
			var next_x: float = p.pos.x + p.dir_x * p.speed * delta
			# About to step onto the Z street (crossing it along X)?
			if absf(p.pos.x) >= curb and absf(next_x) < curb and signf(p.pos.x) == -p.dir_x:
				p.crossing_axis = StreetKit.AXIS_Z
				p.state = PedState.WAIT
			# At the crosswalk of the X street: maybe cross to the other sidewalk.
			elif not p.crossed_here and absf(p.pos.x) > half_road + 1.5 and absf(p.pos.x) < half_road + 3.0:
				p.crossed_here = true
				if _rng.randf() < CROSS_CHANCE:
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
			p.phase += delta * STRIDE_RATE * p.speed
			p.pos.y = SIDEWALK_HEIGHT
		PedState.WAIT:
			if light == null or light.can_cross(p.crossing_axis):
				p.state = PedState.CROSS
			p.phase = lerpf(p.phase, roundf(p.phase / PI) * PI, minf(1.0, delta * 5.0))
		PedState.CROSS:
			p.phase += delta * STRIDE_RATE * p.speed
			if p.crossing_axis == StreetKit.AXIS_Z:
				p.pos.x += p.dir_x * p.speed * 1.1 * delta
				p.pos.y = 0.0 if absf(p.pos.x) < half_road else SIDEWALK_HEIGHT
				if absf(p.pos.x) > curb and signf(p.pos.x) == p.dir_x:
					p.state = PedState.WALK
					p.crossed_here = true
			else:
				var dz: float = signf(p.cross_target_z - p.pos.z)
				p.pos.z += dz * p.speed * 1.1 * delta
				p.pos.y = 0.0 if absf(p.pos.z) < half_road else SIDEWALK_HEIGHT
				if absf(p.pos.z - p.cross_target_z) < 0.1:
					p.pos.z = p.cross_target_z
					p.lane_z = p.cross_target_z
					p.state = PedState.WALK
	_apply(p, delta)


func _apply(p: Ped, _delta: float) -> void:
	p.root.position = p.pos
	var dir: Vector3 = Vector3(p.dir_x, 0.0, 0.0)
	if p.state == PedState.CROSS and p.crossing_axis == StreetKit.AXIS_X:
		dir = Vector3(0.0, 0.0, signf(p.cross_target_z - p.pos.z))
	p.root.rotation.y = atan2(-dir.x, -dir.z)
	var swing: float = sin(p.phase)
	var amount: float = 0.0 if p.state == PedState.WAIT else 1.0
	var leg_l: Node3D = p.parts["leg_l"]
	var leg_r: Node3D = p.parts["leg_r"]
	var arm_l: Node3D = p.parts["arm_l"]
	var arm_r: Node3D = p.parts["arm_r"]
	leg_l.rotation.x = swing * LEG_SWING_RAD * amount
	leg_r.rotation.x = -swing * LEG_SWING_RAD * amount
	arm_l.rotation.x = -swing * ARM_SWING_RAD * amount
	arm_r.rotation.x = swing * ARM_SWING_RAD * amount
