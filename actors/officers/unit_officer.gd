class_name UnitOfficer
extends Partner
## A recruited officer as a real person near the player: rides in his unit's car, gets out, does what the unit's task
## needs (arrest, escort, search, stand guard, direct traffic, lay spikes), covers himself in a fight and never shoots
## with a kid or a bystander in the line (all of that is Partner), and gets back in. His skills come from his officer
## card. Spawned and ordered by UnitAgent; a mission may order him directly (give_order).

signal work_finished(officer: UnitOfficer, order_id: StringName)
signal went_down(officer: UnitOfficer)

## Orders on top of Partner's.
const ORDER_STAND: StringName = &"stand"
const ORDER_WORK: StringName = &"work"
const ORDER_TRAFFIC: StringName = &"direct_traffic"
const EXTRA_ORDERS: Array[StringName] = [ORDER_STAND, ORDER_WORK, ORDER_TRAFFIC]
const LOOK_AROUND_S: Vector2 = Vector2(2.5, 6.0)
const LEAN_AFTER_S: float = 9.0
const LIGHT_SIT_S: float = 60.0

var officer: Officer = null
var unit: PoliceUnit = null
## 0 driver, 1 front passenger, 2.. rear seats.
var seat: int = 0
## Yaw he faces while standing (INF: looks around by himself).
var stand_yaw: float = INF
var work_s: float = 4.0
var work_pose: int = HumanModel.Pose.STAND_WORK
var home_car: UnitVehicle = null
## Walks with the player ("join me"); otherwise a finished order leaves him where he is.
var follows_player: bool = false
## True when a hit put him out of work (an ambulance or his mates take him).
var is_down: bool = false

var _look_left_s: float = 0.0
var _stood_s: float = 0.0
var _done_reported: bool = false


## Makes the person of [param member] of [param of_unit] for seat [param seat_index].
static func create(member: Officer, of_unit: PoliceUnit, seat_index: int, car: UnitVehicle) -> UnitOfficer:
	var node: UnitOfficer = UnitOfficer.new()
	node.officer = member
	node.unit = of_unit
	node.seat = seat_index
	node.home_car = car
	node.partner_id = member.get_node_id()
	node.name = "Officer_%d" % member.id
	node.is_partner = false
	node.profile = make_profile(member, seat_index)
	return node


## PartnerProfile from the officer's card (skills 1..10, voice, look).
static func make_profile(member: Officer, seat_index: int) -> PartnerProfile:
	var p: PartnerProfile = PartnerProfile.new()
	p.id = member.get_node_id()
	p.call_sign_key = "AI_CALLSIGN_OFFICER"
	p.name_key = "AI_NAME_OFFICER"
	p.discipline = member.get_skill(OfficerConfig.DISCIPLINE)
	p.fitness = member.get_skill(OfficerConfig.FITNESS)
	p.marksmanship = member.get_skill(OfficerConfig.SHOOTING)
	p.courage = clampi(5 + (member.mood - 50) / 15, 2, 9)
	p.run_speed = 4.9 + 0.12 * float(p.fitness)
	p.follow_side = 1.0 if seat_index % 2 == 0 else -1.0
	p.look = member.make_look()
	p.pitch = member.get_pitch()
	return p


func _ready() -> void:
	super()
	rng.seed = hash(String(partner_id)) + Time.get_ticks_msec()
	order = ORDER_STAND
	order_position = global_position


## Unit officers don't chase on their own: their unit decides and asks (UnitReports).
func _watch_runners() -> void:
	pass


func think(think_delta: float) -> void:
	if EXTRA_ORDERS.has(order) and hit_left_s <= 0.0 and vehicle == null and not _should_take_cover() and not _player_is_down():
		_suppress_cooldown_s = maxf(0.0, _suppress_cooldown_s - think_delta)
		_act_extra(think_delta)
		return
	super(think_delta)


func give_order(order_id: StringName, at: Vector3 = Vector3.ZERO, target: Node3D = null) -> void:
	super(order_id, at, target)
	_done_reported = false
	_stood_s = 0.0
	if model != null and model.pose != HumanModel.Pose.LOCOMOTION and hit_left_s <= 0.0:
		model.set_pose(HumanModel.Pose.LOCOMOTION)
	if EXTRA_ORDERS.has(order_id):
		steering.set_goal(self, at)


## Walks to [param at] and works there [param seconds] in [param pose]; then work_finished.
func work_at(at: Vector3, seconds: float, pose: int = HumanModel.Pose.STAND_WORK, face: Vector3 = Vector3.ZERO) -> void:
	work_s = seconds
	work_pose = pose
	stand_yaw = atan2(-(face.x - at.x), -(face.z - at.z)) if face != Vector3.ZERO else INF
	give_order(ORDER_WORK, at)


## Walks to [param at] and stands there, facing [param yaw] (INF: looks around).
func stand_at(at: Vector3, yaw: float = INF) -> void:
	stand_yaw = yaw
	give_order(ORDER_STAND, at)


## Directs traffic at [param at], facing [param yaw].
func direct_traffic(at: Vector3, yaw: float) -> void:
	stand_yaw = yaw
	give_order(ORDER_TRAFFIC, at)


func _act_follow(bb: BTBlackboard, delta: float) -> int:
	if follows_player:
		return super(bb, delta)
	stand_at(global_position)
	return BTNode.Status.RUNNING


## Prisoners go into his own car.
func _nearest_police_car() -> Node3D:
	if home_car != null and is_instance_valid(home_car):
		return home_car if RearDoorPoint.ensure(home_car).get_free_seats() > 0 else null
	return super()


func _act_extra(delta: float) -> void:
	if _flat_distance(order_position, global_position) > ARRIVE_M:
		var hurry: bool = order == ORDER_WORK or (unit != null and unit.siren)
		_walk_to(order_position, profile.run_speed * (0.85 if hurry else 0.4), delta, false)
		return
	_stop()
	_stood_s += delta
	if stand_yaw != INF:
		_facing_yaw = stand_yaw
	match order:
		ORDER_TRAFFIC:
			model.set_pose(HumanModel.Pose.DIRECT_TRAFFIC)
		ORDER_WORK:
			model.set_pose(work_pose as HumanModel.Pose)
			if _stood_s >= work_s:
				_finish_work()
		ORDER_STAND:
			_look_left_s -= delta
			if stand_yaw == INF and _look_left_s <= 0.0:
				_look_left_s = rng.randf_range(LOOK_AROUND_S.x, LOOK_AROUND_S.y)
				_facing_yaw += rng.randf_range(-1.1, 1.1)
			var by_car: bool = home_car != null and is_instance_valid(home_car) and _flat_distance(home_car.global_position, global_position) < 2.4
			model.set_pose(HumanModel.Pose.LEAN if _stood_s > LEAN_AFTER_S and by_car and seat % 2 == 1 else HumanModel.Pose.LOCOMOTION)


func _finish_work() -> void:
	order_done = true
	model.set_pose(HumanModel.Pose.LOCOMOTION)
	var finished: StringName = order
	order = ORDER_STAND
	_stood_s = 0.0
	stand_yaw = INF
	work_finished.emit(self, finished)


## The unit speaks, not the man: "patrol 12: in position".
func report(text_key: String, args: Dictionary = {}) -> void:
	if unit != null and is_instance_valid(RadioSystem):
		var full: Dictionary = args.duplicate()
		full["player"] = RadioSystem.get_call_sign(RadioSystem.PLAYER_UNIT)
		full["unit"] = unit.get_call_sign()
		RadioSystem.say(unit.id, text_key, RadioSystem.PRIORITY_NORMAL, full)
	reported.emit(self, text_key)


func _on_hit_down() -> void:
	super()
	is_down = true
	model.set_pose(HumanModel.Pose.SIT_WOUNDED)
	went_down.emit(self)


## A hit man sits (no kneeling comeback after 20 seconds like the partners): his unit calls an ambulance; a light wound
## gets up by itself after a minute.
func _act_hit_kneel(_bb: BTBlackboard, delta: float) -> int:
	if not is_down:
		return super(_bb, delta)
	_stop()
	model.set_pose(HumanModel.Pose.SIT_WOUNDED)
	return BTNode.Status.RUNNING


## Sits down for [param seconds] with a light wound, then works on (slower).
func sit_for(seconds: float) -> void:
	is_down = false
	hit_left_s = seconds
	profile.run_speed *= 0.8


func get_seat_door_point(car: Node3D) -> Vector3:
	var side: float = 1.0 if seat % 2 == 0 else -1.0
	return car.global_transform * Vector3(1.45 * side, 0.0, 0.45 if seat < 2 else -0.75)


## In the car at once (no walking).
func sit_in(car: Node3D) -> void:
	_enter_vehicle(car)


## Out of the car at his door, standing.
func step_out() -> void:
	if vehicle == null:
		return
	leave_vehicle()
	stand_at(global_position)


## Walks to his door and gets in.
func get_in(car: Node3D) -> void:
	give_order(ORDER_BOARD, car.global_position, car)
