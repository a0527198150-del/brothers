class_name GuardBehaviour
extends StageBehaviour
## A guard (MissionScript.guard; partE 1.9): stands, sits or walks a round; sees in a cone (90 degrees, 8 m in the dark,
## 25 m in light, 40 m when the player's flashlight is on), hears steps (walking 5 m, running 15 m, crouching nothing) and
## noises (stage.noise). The suspicion meter over his head: half full = he goes to look, full = alarm ("detected"): he
## calls the others and acts like any suspect (fights() / runs()). From behind, while he has not noticed, holding F takes
## him down silently: events "arrested" and "neutralized". Marked with T he stays marked (also in later missions,
## stage.marked). hidden(): crouches behind something, not shown, until the dog or the player finds him ("found").
## only_warns(): never an alarm, he only sends the officer away (a guard who is just watched from far).
## Example: guard(&"guard_1", &"gate").patrols([&"gate", &"corner"], 4.0).sees(7.0)

enum State { POST, LOOK, INVESTIGATE, RETURN, ALARM }

const STEP_WALK_M: float = 5.0
const STEP_RUN_M: float = 15.0
const WALK_FROM_SPEED: float = 0.6
const RUN_FROM_SPEED: float = 3.6
const FLASHLIGHT_M: float = 40.0
const NEAR_M: float = 3.0
const RISE_NEAR_PER_S: float = 2.6
const RISE_FAR_PER_S: float = 0.4
const HEAR_RISE_PER_S: float = 0.35
const FALL_PER_S: float = 0.14
const CROUCH_FACTOR: float = 0.55
const EDGE_FACTOR: float = 0.45
const INVESTIGATE_AT: float = 0.5
const LOOK_AROUND_S: float = 3.5
const CALL_OTHERS_M: float = 28.0
const BEHIND_DOT: float = 0.15
const WALK_SPEED: float = 1.25
const CHECK_SPEED: float = 1.7
const BOUND_CHECK_S: float = 0.7
const FOUND_M: float = 2.2
const FULL_CONE: float = 360.0
const STARE_S: float = 25.0
const WARN_AGAIN_S: float = 9.0

## 0-1, drawn by StageHud over his head.
var suspicion: float = 0.0
var state: State = State.POST
## Not found yet (hidden()).
var is_hidden: bool = false

var _suspect: Suspect = null
var _post: Vector3 = Vector3.ZERO
var _post_facing: Vector3 = Vector3.FORWARD
var _route: Array[Vector3] = []
var _index: int = 0
var _pause_s: float = 0.0
var _look_s: float = 0.0
var _check_point: Vector3 = Vector3.ZERO
var _bound_s: float = 0.0
var _bound_seen: Dictionary = {}
var _warn_wait_s: float = 0.0


func begin() -> void:
	_suspect = actor as Suspect
	_post = actor.global_position
	_post_facing = _suspect.get_facing()
	for item: Variant in entry.params.get("route", []) as Array:
		_route.append(stage.place_position(StringName(str(item))))
	is_hidden = bool(entry.params.get("hidden", false))
	_suspect.idle_behaviour = _think
	_suspect.arrestable.silent_takedown_check = can_be_taken_from
	_suspect.arrestable.shouted_at.connect(_on_shouted_at)
	_suspect.let_go_silently.connect(_on_let_go)


func end() -> void:
	if _suspect != null and is_instance_valid(_suspect):
		if _suspect.let_go_silently.is_connected(_on_let_go):
			_suspect.let_go_silently.disconnect(_on_let_go)
		_suspect.idle_behaviour = Callable()
		_suspect.arrestable.silent_takedown_check = Callable()


## True while an officer standing there can take him down silently.
func can_be_taken_from(officer: Vector3) -> bool:
	if state == State.ALARM or suspicion >= 1.0:
		return false
	var to_officer: Vector3 = officer - actor.global_position
	if absf(to_officer.y) > 1.2:
		return false
	to_officer.y = 0.0
	return is_hidden or to_officer.length() < 0.2 or to_officer.normalized().dot(_suspect.get_facing()) < BEHIND_DOT


## Another post for him (change of the guard): he walks there and stays, looking where the place looks.
func take_post(where: Transform3D) -> void:
	_post = where.origin
	_post_facing = -where.basis.z
	_route.clear()
	if state != State.ALARM:
		state = State.RETURN


## A noise at a point (dropped crate, thrown can, running boots): he goes to look.
func hear(point: Vector3, loud: bool = true) -> void:
	if state == State.ALARM or is_hidden or _suspect.mode != Suspect.Mode.IDLE:
		return
	suspicion = maxf(suspicion, INVESTIGATE_AT if loud else 0.3)
	_go_and_look(point)


## Somebody called: alarm for him too.
func raise_alarm() -> void:
	if state == State.ALARM or _suspect.mode != Suspect.Mode.IDLE:
		return
	state = State.ALARM
	suspicion = 1.0
	is_hidden = false
	var choice: StringName = entry.params.get("choice", &"fight") as StringName
	_suspect.choice = choice
	stage.combat.set_mode(_suspect, Suspect.Mode.FIGHT if choice == Suspect.CHOICE_FIGHT else Suspect.Mode.FLEE_FOOT)


## The dog or the player found the hidden one. He stands up and stares at who found him.
func reveal(by: Vector3 = Vector3.INF) -> void:
	if not is_hidden:
		return
	is_hidden = false
	_suspect.model.crouching = false
	if by.is_finite():
		_check_point = by
		_look_s = STARE_S
		state = State.LOOK
	stage.report(&"found", entry.id)


## Held from behind and let go again: he turns to where he felt somebody. What he sees there decides the rest.
func _on_let_go(officer: Node3D) -> void:
	is_hidden = false
	if officer != null:
		hear(officer.global_position)


func _on_shouted_at(_origin: Vector3, _kneel: bool) -> void:
	# The shout is an open arrest: the others hear it.
	if state != State.ALARM:
		state = State.ALARM
		stage.guard_alarm(entry.id, false)


func _think(delta: float) -> void:
	if _suspect.arrestable.is_being_cuffed():
		_suspect.set_desired_velocity(Vector3.ZERO)
		_suspect.model.set_pose(HumanModel.Pose.STAND_CUFFED)
		return
	if is_hidden:
		_suspect.set_desired_velocity(Vector3.ZERO)
		_suspect.model.crouching = true
		if distance_to(player_position()) <= FOUND_M and stage.has_line_of_sight(_eye(), player_position() + Vector3.UP):
			reveal()
		return
	_sense(delta)
	if state == State.ALARM:
		return
	match state:
		State.LOOK:
			_suspect.set_desired_velocity(Vector3.ZERO)
			_suspect.face(_check_point - actor.global_position)
			_look_s -= delta
			if _look_s <= 0.0:
				state = State.RETURN
		State.INVESTIGATE:
			if _walk_towards(_check_point, CHECK_SPEED, delta, 1.4):
				_suspect.set_desired_velocity(Vector3.ZERO)
				_look_s -= delta
				_suspect.face(_suspect.get_facing().rotated(Vector3.UP, delta * 1.6))
				if _look_s <= 0.0:
					state = State.RETURN
		State.RETURN:
			var back_to: Vector3 = _route[_index] if not _route.is_empty() else _post
			if _walk_towards(back_to, WALK_SPEED, delta, 0.8):
				state = State.POST
		State.POST:
			_do_round(delta)


func _do_round(delta: float) -> void:
	if _route.is_empty():
		_suspect.set_desired_velocity(Vector3.ZERO)
		_suspect.face(_post_facing)
		if (entry.params.get("pose", &"") as StringName) == &"sit":
			_suspect.model.set_pose(HumanModel.Pose.SIT_CHAIR)
		return
	if _pause_s > 0.0:
		_pause_s -= delta
		_suspect.set_desired_velocity(Vector3.ZERO)
		return
	if _walk_towards(_route[_index], WALK_SPEED, delta, 0.7):
		_index = (_index + 1) % _route.size()
		_pause_s = float(entry.params.get("pause", 3.0))


## Walks; true when he is there.
func _walk_towards(point: Vector3, speed: float, delta: float, reach: float) -> bool:
	if distance_to(point) <= reach:
		_suspect.steering.clear()
		return true
	if _suspect.model.pose == HumanModel.Pose.SIT_CHAIR:
		_suspect.model.set_pose(HumanModel.Pose.LOCOMOTION)
	steer(_suspect, point, speed, delta)
	return false


func _sense(delta: float) -> void:
	var player: PlayerController = stage.world.player
	var target: Vector3 = player_position()
	var distance: float = distance_to(target)
	var same_floor: bool = absf(target.y - actor.global_position.y) < 3.2
	var rise: float = 0.0
	if stage.player_can_be_noticed():
		if same_floor and _sees(target, player, distance):
			var reach: float = sight_range()
			rise = lerpf(RISE_NEAR_PER_S, RISE_FAR_PER_S, clampf((distance - NEAR_M) / maxf(reach - NEAR_M, 0.1), 0.0, 1.0))
			if player.crouching:
				rise *= CROUCH_FACTOR
			var to_player: Vector3 = target - actor.global_position
			to_player.y = 0.0
			if rad_to_deg(_suspect.get_facing().angle_to(to_player)) > _cone() * 0.35:
				rise *= EDGE_FACTOR
			_check_point = target
		elif same_floor:
			var speed: float = stage.player_speed()
			var heard_m: float = 0.0
			if not player.crouching:
				heard_m = STEP_RUN_M if speed > RUN_FROM_SPEED else (STEP_WALK_M if speed > WALK_FROM_SPEED else 0.0)
			if stage.world.driving:
				heard_m = STEP_RUN_M * 2.0
			if distance <= heard_m:
				rise = HEAR_RISE_PER_S * (2.0 if speed > RUN_FROM_SPEED else 1.0)
				_check_point = target
	_bound_s -= delta
	if _bound_s <= 0.0:
		_bound_s = BOUND_CHECK_S
		_look_for_bound_friends()
	_warn_wait_s = maxf(0.0, _warn_wait_s - delta)
	suspicion = clampf(suspicion + (rise if rise > 0.0 else -FALL_PER_S) * delta, 0.0, 1.0)
	if suspicion >= 1.0 and bool(entry.params.get("only_warns", false)):
		suspicion = 0.6
		if _warn_wait_s <= 0.0:
			_warn_wait_s = WARN_AGAIN_S
			RadioSystem.say(entry.model, "STAGE_GUARD_MOVE_ON", RadioSystem.PRIORITY_NORMAL, {}, RadioSystem.CHANNEL_VOICE)
			stage.report(&"warned", entry.id)
	elif suspicion >= 1.0:
		stage.guard_alarm(entry.id, true)
	elif suspicion >= INVESTIGATE_AT and rise > 0.0 and state != State.INVESTIGATE:
		_go_and_look(_check_point)
	elif rise > 0.0 and suspicion > 0.2 and state == State.POST:
		state = State.LOOK
		_look_s = 1.6


func _go_and_look(point: Vector3) -> void:
	_check_point = point
	_look_s = LOOK_AROUND_S
	state = State.INVESTIGATE


## How far he sees the player now.
func sight_range() -> float:
	var reach: float = float(entry.params.get("light_m", 25.0)) if stage.is_player_lit() else float(entry.params.get("dark_m", 8.0))
	if stage.is_flashlight_on():
		reach = maxf(reach, FLASHLIGHT_M)
	return reach * (0.5 if bool(entry.params.get("sleepy", false)) else 1.0)


func _cone() -> float:
	return float(entry.params.get("cone", 90.0)) * (0.6 if bool(entry.params.get("sleepy", false)) else 1.0)


func _sees(target: Vector3, player: PlayerController, distance: float) -> bool:
	if distance > sight_range():
		return false
	var chest: Vector3 = target + Vector3.UP * (0.7 if player.crouching else 1.3)
	var to_player: Vector3 = chest - _eye()
	to_player.y = 0.0
	if distance > 0.9 and rad_to_deg(_suspect.get_facing().angle_to(to_player)) > _cone() * 0.5:
		return false
	return stage.has_line_of_sight(_eye(), chest)


func _eye() -> Vector3:
	return actor.global_position + Vector3.UP * 1.55


## A bound guard he can see makes him go and look, once each.
func _look_for_bound_friends() -> void:
	for id: StringName in stage.get_bound_guards():
		if _bound_seen.has(id) or id == entry.id:
			continue
		var friend: Node3D = stage.actor(id)
		if friend == null or distance_to(friend.global_position) > float(entry.params.get("dark_m", 8.0)) * 1.2:
			continue
		var to_friend: Vector3 = friend.global_position - actor.global_position
		to_friend.y = 0.0
		if rad_to_deg(_suspect.get_facing().angle_to(to_friend)) > _cone() * 0.5:
			continue
		if stage.has_line_of_sight(_eye(), friend.global_position + Vector3.UP * 0.6):
			_bound_seen[id] = true
			suspicion = maxf(suspicion, 0.7)
			_go_and_look(friend.global_position)
