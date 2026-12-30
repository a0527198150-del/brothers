class_name ArrestableComponent
extends Node
## Arrest state of one person (a suspect, or a kid who can never be arrested).
## The owner (suspect scene) reads [member state] and the signals to animate and move.
## Officers find these components through the group [constant GROUP].
## Kids ([member is_child]): never tackled, never cuffed; a shout only makes them step back.

## Emitted on every state change (values of [enum State]).
signal state_changed(new_state: int, old_state: int)
## Emitted when an officer shouted within range; [param kneel_command] = "on your knees!".
signal shouted_at(origin: Vector3, kneel_command: bool)
## Emitted after a tackle attempt on this person.
signal tackled(success: bool)
## Emitted when cuffing starts, with the hold time needed.
signal cuff_started(duration_s: float)
## Emitted while cuffing goes on (0..1).
signal cuff_progressed(ratio: float)
## Emitted when the officer let go before the cuffs closed.
signal cuff_cancelled
## Emitted once when the cuffs close.
signal arrested
## Kids only: a shout nearby; the owner moves the kid a little away from [param away_from].
signal stepped_back(away_from: Vector3)

enum State { FREE, SURRENDERED, KNEELING, FLEEING, DOWN, CUFFED }
enum ShoutResponse { IGNORED, SURRENDER, FLEE, KNEEL, STEP_BACK }

## Group of every ArrestableComponent in the tree.
const GROUP: StringName = &"arrestable"

## A kid: never tackled or cuffed (content rule: kids are never harmed).
@export var is_child: bool = false
## Chance (0..1) to surrender on the first shout. Used when [member threat] is not set.
@export_range(0.0, 1.0) var surrender_chance: float = 0.5
## Optional: decides surrender / flee from the partE §3.2 score instead of [member surrender_chance].
@export var threat: ThreatComponent
## Numbers; the shared default when empty.
@export var tuning: ArrestTuning
## The body this component belongs to (for distances). Defaults to the parent when it is a Node3D.
@export var body: Node3D

## Current state.
var state: State = State.FREE
## Optional (AI suspects): decides the first shout instead of [member surrender_chance] / [member threat].
## func() -> bool, true = surrender. Empty = the old behaviour.
var surrender_decider: Callable = Callable()
<<<<<<< HEAD
## Optional (guards, MissionStage): func(officer_position: Vector3) -> bool, true = an officer standing there can take
## him down silently now (from behind, unaware). Then F held cuffs him although he is free (partE 1.9).
var silent_takedown_check: Callable = Callable()
=======
## Badly hurt: first aid comes before the cuffs (SevereInjury).
var needs_aid: bool = false
## Longer cuffing when the officer has no cuffs or ties left (2 = twice).
var cuff_time_factor: float = 1.0
>>>>>>> origin/w/combat
## Random source (tests may replace it with a seeded one).
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _down_left_s: float = 0.0
var _quick_cuff: bool = false
## The story needs him to get away today: a tackle never brings him down (MissionStage, CastEntry.gets_away()).
var slips_tackles: bool = false

var _approach_checked: bool = false
var _cuff_timer: HoldTimer = HoldTimer.new()


func _ready() -> void:
	add_to_group(GROUP)
	if tuning == null:
		tuning = ArrestTuning.get_default()
	if body == null:
		body = get_parent() as Node3D
	rng.randomize()


func _physics_process(delta: float) -> void:
	tick(delta)


## Advances timers (down time after a tackle). Called every physics frame when in the tree.
func tick(delta: float) -> void:
	if state == State.DOWN and not _cuff_timer.active:
		_down_left_s -= delta
		if _down_left_s <= 0.0:
			_set_state(State.KNEELING)


## Position used for distances.
func get_body_position() -> Vector3:
	if body != null and body.is_inside_tree():
		return body.global_position
	return Vector3.ZERO


## Reacts to an officer's shout from [param origin]. Returns what this person did.
func receive_shout(origin: Vector3, kneel_command: bool = false) -> ShoutResponse:
	shouted_at.emit(origin, kneel_command)
	if is_child:
		stepped_back.emit(origin)
		return ShoutResponse.STEP_BACK
	match state:
		State.FREE:
			if _decide_surrender():
				_set_state(State.SURRENDERED)
				return ShoutResponse.SURRENDER
			_set_state(State.FLEEING)
			return ShoutResponse.FLEE
		State.SURRENDERED:
			if kneel_command:
				_set_state(State.KNEELING)
				return ShoutResponse.KNEEL
	return ShoutResponse.IGNORED


## The officer came close to a surrendered suspect who was not told to kneel: small chance to run
## (partE §3.3). Checked once. Returns true if he runs.
func notify_officer_approach(distance_m: float) -> bool:
	if is_child or state != State.SURRENDERED or _approach_checked:
		return false
	if distance_m > _tuning().flee_on_approach_m:
		return false
	_approach_checked = true
	if rng.randf() < _tuning().flee_on_approach_chance:
		_set_state(State.FLEEING)
		return true
	return false


## True if an officer may tackle this person now (never a kid).
func can_be_tackled() -> bool:
	if is_child:
		return false
	return state == State.FREE or state == State.FLEEING or state == State.SURRENDERED


## True if an officer may start cuffing now: on the knees or on the ground (never a kid).
func can_be_cuffed() -> bool:
	if is_child or needs_aid:
		return false
	return state == State.KNEELING or state == State.DOWN


## True if an officer at [param officer_position] can take him down silently now (see silent_takedown_check).
func can_be_taken_silently(officer_position: Vector3) -> bool:
	return not is_child and state == State.FREE and silent_takedown_check.is_valid() and bool(silent_takedown_check.call(officer_position))


## Applies a tackle that the officer rolled. Success puts the suspect down for tackle_down_s.
func apply_tackle(success: bool) -> void:
	if not can_be_tackled():
		return
	if success:
		_down_left_s = _tuning().tackle_down_s
		_quick_cuff = true
		_set_state(State.DOWN)
	tackled.emit(success)


## Puts the person on the ground for [param seconds] without a tackle (taser, spray, baton, rubber round). Never a
## kid, never someone in cuffs. [param quick_cuff] = cuffing takes one second while he lies there.
func force_down(seconds: float, quick_cuff: bool = true) -> bool:
	if is_child or state == State.CUFFED:
		return false
	_down_left_s = maxf(seconds, 0.1)
	if state == State.DOWN:
		_quick_cuff = quick_cuff
		return true
	_set_state(State.DOWN)
	_quick_cuff = quick_cuff
	return true


## Seconds he still stays down (0 = not down).
func get_down_left_s() -> float:
	return _down_left_s if state == State.DOWN else 0.0


## Hold time needed to cuff now (shorter right after a tackle).
func get_cuff_duration() -> float:
	if _quick_cuff and state == State.DOWN:
		return _tuning().cuff_hold_after_tackle_s
	return _tuning().cuff_hold_s


## Starts cuffing (the officer pressed and holds F). Returns false if not possible now. silent = the hold of a silent
## takedown on somebody who is still free.
func begin_cuff(silent: bool = false) -> bool:
	if not can_be_cuffed() and not (silent and not is_child and state == State.FREE):
		return false
	_cuff_timer.start(get_cuff_duration() * cuff_time_factor)
	cuff_started.emit(_cuff_timer.duration_s)
	return true


## Adds held time while cuffing. Returns true on the call that closes the cuffs.
func advance_cuff(delta: float) -> bool:
	if not _cuff_timer.active:
		return false
	var done: bool = _cuff_timer.advance(delta)
	cuff_progressed.emit(_cuff_timer.get_ratio())
	if done:
		_set_state(State.CUFFED)
		arrested.emit()
	return done


## The officer let go or moved away: cuffing starts over next time.
func cancel_cuff() -> void:
	if not _cuff_timer.active:
		return
	_cuff_timer.cancel()
	cuff_cancelled.emit()


## True while an officer is cuffing this person.
func is_being_cuffed() -> bool:
	return _cuff_timer.active


## Cuffing progress 0..1.
func get_cuff_ratio() -> float:
	return _cuff_timer.get_ratio()


## Forces a state (missions, saves, tests). Kids can only be FREE.
func force_state(new_state: State) -> void:
	if is_child and new_state != State.FREE:
		return
	_set_state(new_state)


## True once cuffed.
func is_arrested() -> bool:
	return state == State.CUFFED


func _decide_surrender() -> bool:
	if surrender_decider.is_valid():
		return bool(surrender_decider.call())
	if threat != null:
		var response: ThreatComponent.Response = threat.choose_response(threat.compute_surrender_score(), true)
		return response == ThreatComponent.Response.SURRENDER
	return rng.randf() < surrender_chance


func _tuning() -> ArrestTuning:
	if tuning == null:
		tuning = ArrestTuning.get_default()
	return tuning


func _set_state(new_state: State) -> void:
	if new_state == state:
		return
	var old_state: State = state
	state = new_state
	if new_state != State.SURRENDERED:
		_approach_checked = false
	if new_state != State.DOWN:
		_quick_cuff = false
	if new_state == State.CUFFED or new_state == State.FREE:
		_cuff_timer.cancel()
	state_changed.emit(new_state, old_state)
