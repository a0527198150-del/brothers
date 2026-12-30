class_name FreightTrain
extends Node3D
## The freight train as nodes: engine + cars on a RailTrack. FreightLine owns the timetable and tells it where to be;
## a mission may drive one by itself (speed_limit, hold, release). It pushes empty cars off the rails, warns with the
## horn, moves people who stand on the rails aside unharmed, knocks down whoever stands upright on a roof under a low
## beam, and squeals when it brakes.

signal vehicle_pushed(vehicle: Node3D)
## A vehicle stands on the rails and will be reached in [param seconds]: its driver must get out now.
signal vehicle_in_danger(vehicle: Node3D, seconds: float)
## Someone stood upright under a low beam and was knocked onto his back on the roof (unhurt).
signal rider_hit_beam(rider: Node3D, car: RailCar)
signal rider_ducked_beam(rider: Node3D, car: RailCar)
signal stopped
signal departed

const FALL_S: float = 1.4
const STAND_HEAD_M: float = 1.78
const CROUCH_HEAD_M: float = 1.2
const PUSH_UP_MPS: float = 1.5
const PUSH_SIDE_MPS: float = 5.5
const SQUEAL_BRAKE: float = 0.25

var track: RailTrack = null
var cars: Array[RailCar] = []
## Distance of the front coupler of the engine along the track, and the way it goes (+1 / -1).
var head_s: float = 0.0
var direction: float = 1.0
var speed: float = 0.0
var beams: Array[OverheadBeam] = []
var audio: SpecialAudio = null
var headlight: SpotLight3D = null
var _offsets: PackedFloat32Array = PackedFloat32Array()
var _last_rider_s: Dictionary[int, float] = {}
var _warned: Dictionary[int, bool] = {}
var _last_speed: float = 0.0


static func create(on: RailTrack, consist: Array[Array]) -> FreightTrain:
	var t: FreightTrain = FreightTrain.new()
	t.name = "FreightTrain"
	t.track = on
	t.process_physics_priority = -60
	var list: Array[Array] = [[RailCarBuilder.LOCO, 0]]
	list.append_array(consist)
	var at: float = 0.0
	for i: int in list.size():
		var car: RailCar = RailCar.create(list[i][0], int(list[i][1]), i)
		car.track = on
		t.cars.append(car)
		var half: float = car.get_length() * 0.5
		t._offsets.append(at + half)
		at += half * 2.0 + RailNumbers.CAR_GAP_M
	return t


func _ready() -> void:
	for car: RailCar in cars:
		car.facing = direction
		add_child(car)
	audio = SpecialAudio.new()
	cars[0].add_child(audio)
	audio.add_sound(&"diesel", "loco_diesel", Constants.BUS_VEHICLES, 16.0, 320.0, -1.0)
	audio.add_sound(&"horn", "train_horn", Constants.BUS_SIRENS, 45.0, 900.0, 0.0)
	audio.add_sound(&"squeal", "rail_squeal", Constants.BUS_VEHICLES, 12.0, 220.0, -5.0)
	audio.add_sound(&"clank", "coupling_clank", Constants.BUS_VEHICLES, 14.0, 260.0, -2.0)
	for i: int in [2, 6, 10]:
		if i < cars.size():
			var roll: SpecialAudio = SpecialAudio.new()
			roll.name = "Roll"
			cars[i].add_child(roll)
			roll.add_sound(&"roll", "freight_roll", Constants.BUS_VEHICLES, 13.0, 220.0, -2.0)
	headlight = SpotLight3D.new()
	headlight.name = "Headlight"
	headlight.position = Vector3(0.0, 4.0, 8.2)
	headlight.rotation = Vector3(-0.06, PI, 0.0)
	headlight.spot_range = 90.0
	headlight.spot_angle = 16.0
	headlight.light_energy = 8.0
	headlight.light_color = Color(1.0, 0.95, 0.84)
	headlight.shadow_enabled = false
	cars[0].add_child(headlight)
	set_state(head_s, speed, direction)


func get_length() -> float:
	return _offsets[_offsets.size() - 1] + cars[cars.size() - 1].get_length() * 0.5


## Puts the whole train: engine's front at [param s], going [param dir] with [param v] m/s (>= 0).
func set_state(s: float, v: float, dir: float) -> void:
	head_s = s
	speed = v
	direction = dir
	for i: int in cars.size():
		cars[i].facing = dir
		cars[i].place(s - dir * _offsets[i], v * dir)


## One step of the simulation with the state the line gives (called by FreightLine or a mission).
func advance(s: float, v: float, dir: float, delta: float) -> void:
	var was: float = speed
	set_state(s, v, dir)
	if was > 0.05 and v <= 0.0:
		stopped.emit()
		audio.play(&"clank", 0.9)
	elif was <= 0.0 and v > 0.0:
		departed.emit()
		audio.play(&"clank", 1.0)
	_clear_the_way(delta)
	_check_beams()
	_sounds(was, v, delta)


func blow_horn() -> void:
	audio.play(&"horn")


func _sounds(was: float, v: float, delta: float) -> void:
	var r: float = clampf(v / RailNumbers.FREIGHT_MAX_MPS, 0.0, 1.0)
	audio.set_loop(&"diesel", 0.45 + 0.55 * r, 0.75 + 0.45 * r)
	var braking: float = (was - v) / maxf(delta, 0.001)
	audio.set_loop(&"squeal", 0.8 if braking > SQUEAL_BRAKE and v > 0.3 and v < 6.0 else 0.0)
	for car: RailCar in cars:
		var roll: SpecialAudio = car.get_node_or_null(^"Roll") as SpecialAudio
		if roll != null:
			roll.set_loop(&"roll", clampf(v / 5.0, 0.0, 1.0), 0.6 + 0.6 * r)
	headlight.visible = SpecialWeather.night_factor() > 0.3


# ------------------------------------------------------------------------------------------------ people on top
## Everybody who stands on some car's roof or deck now: rider -> car.
func get_riders() -> Dictionary[Node3D, RailCar]:
	var out: Dictionary[Node3D, RailCar] = {}
	for car: RailCar in cars:
		for rider: Node3D in car.ride.get_riders():
			out[rider] = car
	return out


## Distance along the track of [param rider] on [param car].
func rider_s(rider: Node3D, car: RailCar) -> float:
	return car.s + car.to_local(rider.global_position).z * car.facing


func _check_beams() -> void:
	if beams.is_empty():
		return
	var riders: Dictionary[Node3D, RailCar] = get_riders()
	for rider: Node3D in riders.keys():
		var car: RailCar = riders[rider]
		var at: float = rider_s(rider, car)
		var id: int = rider.get_instance_id()
		var last: float = _last_rider_s.get(id, at)
		_last_rider_s[id] = at
		if absf(at - last) > 5.0:
			continue
		var feet: float = car.to_local(rider.global_position).y
		if feet < 2.0:
			continue
		for beam: OverheadBeam in beams:
			if (last - beam.s) * (at - beam.s) > 0.0 or last == at:
				continue
			var crouched: bool = bool(rider.get(&"crouching")) if rider.get(&"crouching") != null else rider.has_meta(&"ducking")
			var head: float = feet + (CROUCH_HEAD_M if crouched else STAND_HEAD_M)
			if head > beam.clearance_m:
				knock_down(rider)
				rider_hit_beam.emit(rider, car)
			else:
				rider_ducked_beam.emit(rider, car)


## Flat on his back on the roof for a moment; no injury.
func knock_down(rider: Node3D) -> void:
	if rider.has_method(&"_set_mode") and rider is PlayerController:
		rider.call(&"_set_mode", PlayerController.Mode.FALLEN, FALL_S)
	elif rider.has_method(&"knock_down"):
		rider.call(&"knock_down", FALL_S)
	var character: CharacterBody3D = rider as CharacterBody3D
	if character != null:
		character.velocity = -cars[0].global_basis.z * minf(speed, 3.0)


# --------------------------------------------------------------------------------------------------- the rails
## Empty cars on the rails are pushed aside, people step (are moved) off the rails.
func _clear_the_way(_delta: float) -> void:
	if speed < 0.2 or not is_inside_tree():
		return
	var front: Transform3D = track.get_transform(head_s)
	if direction < 0.0:
		front.basis = front.basis.rotated(front.basis.y, PI)
	var fwd: Vector3 = front.basis.z
	for node: Node in _vehicles():
		var v: Node3D = node as Node3D
		if v == null or v.has_meta(&"rail_car") or not v.is_inside_tree():
			continue
		var p: Vector3 = v.global_position
		if absf(p.y - front.origin.y) > 3.0:
			continue
		var at: float = track.closest(p)
		var ahead: float = (at - head_s) * direction
		var side: Vector3 = p - track.sample(at)
		side.y = 0.0
		var reach: float = 2.6
		if ahead < -8.0 or ahead > speed * RailNumbers.WARN_S + 12.0 or side.length() > reach:
			_warned.erase(v.get_instance_id())
			continue
		if not _warned.has(v.get_instance_id()):
			_warned[v.get_instance_id()] = true
			blow_horn()
		var body: RigidBody3D = v as RigidBody3D
		var nose: float = ahead - 2.4
		if nose > 0.0:
			vehicle_in_danger.emit(v, nose / maxf(speed, 0.1))
			continue
		if body != null and ahead > -3.0:
			var out: Vector3 = side.normalized() if side.length() > 0.3 else front.basis.x
			body.sleeping = false
			body.linear_velocity = fwd * speed * 0.85 + out * PUSH_SIDE_MPS + Vector3.UP * PUSH_UP_MPS
			body.angular_velocity = Vector3.UP * (1.6 if out.dot(front.basis.x) > 0.0 else -1.6)
			vehicle_pushed.emit(v)
	for group: StringName in RideFrame.RIDER_GROUPS:
		for node2: Node in get_tree().get_nodes_in_group(group):
			var person: CharacterBody3D = node2 as CharacterBody3D
			if person == null or RideFrame.frame_of(person) != null or LadderClimb.is_climbing(person):
				continue
			var q: Vector3 = front.affine_inverse() * person.global_position
			if q.z > -1.0 and q.z < speed * 0.5 + 1.5 and absf(q.x) < 1.75 and absf(q.y) < 2.5:
				var away: Vector3 = front.basis.x * (1.0 if q.x >= 0.0 else -1.0)
				person.global_position += away * (1.95 - absf(q.x))


func _vehicles() -> Array[Node]:
	var out: Array[Node] = get_tree().get_nodes_in_group(&"police_vehicle")
	out.append_array(get_tree().get_nodes_in_group(&"suspect_vehicles"))
	out.append_array(get_tree().get_nodes_in_group(&"on_rails_risk"))
	return out
