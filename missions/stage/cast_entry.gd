class_name CastEntry
extends RefCounted
## One line of MissionScript.cast(): who or what stands where, from which step to which, and what he does. Made with
## the factories of MissionScript (person, guard, suspect, item ...) and completed with these methods; every method
## returns the entry. MissionStage builds the node (get it with stage.actor(id)).

const PERSON: StringName = &"person"
const KID: StringName = &"kid"
const PARTNER: StringName = &"partner"
const LOCATION_PREFIX: String = "loc_"
const DOG: StringName = &"dog"
const GUARD: StringName = &"guard"
const SUSPECT: StringName = &"suspect"
const CROWD: StringName = &"crowd"
const ITEM: StringName = &"item"
const USE: StringName = &"use"
const PROP: StringName = &"prop"
const PHOTO: StringName = &"photo"
const SPOT: StringName = &"spot"
const LISTEN: StringName = &"listen"
const AREA: StringName = &"area"
const ZONE: StringName = &"zone"
const FIRE: StringName = &"fire"
const SMOKE: StringName = &"smoke"
const LAMP: StringName = &"lamp"
const CLIMB: StringName = &"climb"
const SHORTCUT: StringName = &"shortcut"
const BARRIER: StringName = &"barrier"
const VEHICLE: StringName = &"vehicle"
const BOAT: StringName = &"boat"

## Kinds with a body of a person.
const PEOPLE: Array[StringName] = [PERSON, KID, PARTNER, DOG, GUARD, SUSPECT]

var id: StringName = &""
var kind: StringName = PERSON
## Place name (MissionScript.places) or world location id. Empty = next to the player.
var place: StringName = &""
## Character id (people), prop model (things), vehicle model.
var model: StringName = &""
## Extra offset from the place (the place's axes) and extra yaw in degrees.
var offset: Vector3 = Vector3.ZERO
var yaw_degrees: float = 0.0
## On stage from this step to this step (both included). Empty = from the first / to the last.
var from_step: StringName = &""
var to_step: StringName = &""
## If set: only while one of these steps runs.
var only_steps: Array[StringName] = []
## Only when this GameState flag / mission var is true ("" = always); prefix "not:" turns it round.
var condition: String = ""
## Numbers and options of the kind and of the behaviour (see the methods).
var params: Dictionary = {}
## What he does: a script of missions/stage/behaviours/ by its short name ("" = nothing).
var behaviour: StringName = &""


static func create(entry_id: StringName, entry_kind: StringName, at_place: StringName, entry_model: StringName) -> CastEntry:
	var entry: CastEntry = CastEntry.new()
	entry.id = entry_id
	entry.kind = entry_kind
	entry.place = at_place
	entry.model = entry_model
	return entry


# --- When -----------------------------------------------------------------------------------------------------------------

## From this step on.
func from(step_id: StringName) -> CastEntry:
	from_step = step_id
	return self


## Until the end of this step.
func to(step_id: StringName) -> CastEntry:
	to_step = step_id
	return self


## Only while these steps run (branches).
func during(steps: Array[StringName]) -> CastEntry:
	only_steps = steps
	return self


## Comes only when the script calls stage.spawn(id) (a van that turns up, something handed over).
func on_call() -> CastEntry:
	params["on_call"] = true
	return self


## Only when a mission var or a GameState flag is true, or a world location exists ("loc_bank_vault"); "not:x" turns
## it round.
func only_if(var_or_flag: String) -> CastEntry:
	condition = var_or_flag
	return self


# --- Where ----------------------------------------------------------------------------------------------------------------

## Moved from the place (right, up, back in the place's axes).
func moved(by: Vector3) -> CastEntry:
	offset = by
	return self


## Turned by degrees from the place's direction.
func turned(degrees: float) -> CastEntry:
	yaw_degrees = degrees
	return self


# --- People: what they do ------------------------------------------------------------------------------------------------------

## What he says on E outside a talk step (a dialogue id).
func says(dialogue_id: StringName) -> CastEntry:
	params["idle_dialogue"] = dialogue_id
	return self


## Sits (on the ground or on the chair of the scene).
func sits() -> CastEntry:
	params["pose"] = &"sit"
	return self


## Any HumanModel pose: &"hands_up", &"work", &"kneel_work", &"crouch", &"cuffed", &"sit", &"lie".
func pose(pose_id: StringName) -> CastEntry:
	params["pose"] = pose_id
	return self


## Looks at a cast id or a place instead of the place's direction (&"player" = at you).
func looks_at(target: StringName) -> CastEntry:
	params["look_at"] = target
	return self


## Comes up to the player when he is this near and stops in front of him (then the talk starts by itself).
func walks_up(within_m: float = 14.0) -> CastEntry:
	behaviour = &"approach"
	params["within"] = within_m
	return self


## Walks these places in order (loop = round and round), waits pause_s at each. Event walk_done at the end.
func walks(route: Array[StringName], loop: bool = false, pause_s: float = 0.0, run: bool = false) -> CastEntry:
	behaviour = &"walk"
	params["route"] = route
	params["loop"] = loop
	params["pause"] = pause_s
	params["run"] = run
	return self


## Follows the player (escort). lost_m = farther than this for 8 seconds: event escort_lost.
func follows(lost_m: float = 30.0) -> CastEntry:
	behaviour = &"follow"
	params["lost_m"] = lost_m
	return self


## Walks in a group behind this cast id.
func in_group_of(leader: StringName) -> CastEntry:
	behaviour = &"follow"
	params["leader"] = leader
	return self


## The target of a tail step: walks the route, stops at places in stops and looks round, gets suspicious.
func tailed(route: Array[StringName], stops: Array[StringName] = [], speed: float = 1.5) -> CastEntry:
	behaviour = &"tail"
	params["route"] = route
	params["stops"] = stops
	params["speed"] = speed
	return self


## A little spy at his post: plays there, walks home by himself when the police act (or it gets late).
func spies() -> CastEntry:
	behaviour = &"spy"
	return self


# --- Partners -------------------------------------------------------------------------------------------------------------------------

## Waits at his place (takes radio orders).
func waits() -> CastEntry:
	params["order"] = &"hold"
	return self


## Hides at his place until the signal.
func waits_hidden() -> CastEntry:
	params["order"] = &"wait_signal"
	return self


# --- Guards and suspects --------------------------------------------------------------------------------------------------------------------

## A guard's round: these places, pause at each.
func patrols(route: Array[StringName], pause_s: float = 3.0) -> CastEntry:
	params["route"] = route
	params["pause"] = pause_s
	return self


## Sees this far: in the dark, in light, and the angle of the cone.
func sees(dark_m: float, light_m: float = 25.0, cone_deg: float = 90.0) -> CastEntry:
	params["dark_m"] = dark_m
	params["light_m"] = light_m
	params["cone"] = cone_deg
	return self


## Sits hidden: not marked, not shown, found by the dog (event found) or by coming very near.
func hidden() -> CastEntry:
	params["hidden"] = true
	return self


## Never raises an alarm: he only sends the officer away when he comes too near (watching from far, by day).
func only_warns() -> CastEntry:
	params["only_warns"] = true
	return self


## Dozes: sees half as far and half as wide.
func sleepy() -> CastEntry:
	params["sleepy"] = true
	return self


## Has a weapon (partE surrender table); shoots = may shoot at officers.
func armed(shoots: bool = false) -> CastEntry:
	params["armed"] = true
	params["may_shoot"] = shoots
	return self


## Always gives up at the first shout.
func gives_up() -> CastEntry:
	params["choice"] = &"surrender"
	return self


## Always runs at the first shout, along this route when given (roofs, stairs, alleys), else away from you.
func runs(route: Array[StringName] = []) -> CastEntry:
	params["choice"] = &"flee_foot"
	params["route"] = route
	return self


## Runs as soon as he comes on stage.
func runs_now(route: Array[StringName] = []) -> CastEntry:
	params["start_running"] = true
	return runs(route)


## Runs to this cast vehicle and drives away.
func runs_to_car(vehicle_id: StringName, route: Array[StringName] = []) -> CastEntry:
	params["choice"] = &"flee_car"
	params["vehicle"] = vehicle_id
	params["car_route"] = route
	return self


## Fights.
func fights() -> CastEntry:
	params["choice"] = &"fight"
	return self


## Hides and runs when found.
func hides() -> CastEntry:
	params["choice"] = &"hide"
	return self


## At the end of his running route he is gone (event escaped) instead of being cornered there.
func gets_away() -> CastEntry:
	params["escape_at_end"] = true
	return self


## Running speed (default 5.0 m/s; the player sprints about 6).
func speed(meters_per_s: float) -> CastEntry:
	params["flee_speed"] = meters_per_s
	return self


## What a search finds (ids; each one is an event collected).
func carries(items: Array[String]) -> CastEntry:
	params["items"] = items
	return self


## Does nothing until stage.wake(id) (a suspect who stands and talks first).
func calm() -> CastEntry:
	params["calm"] = true
	return self


# --- Things -----------------------------------------------------------------------------------------------------------------------------------

## Text next to the key.
func prompt(key: String) -> CastEntry:
	params["prompt"] = key
	return self


## Hold E this long.
func hold(seconds: float) -> CastEntry:
	params["hold"] = seconds
	return self


## Can be used again and again (default: once).
func again() -> CastEntry:
	params["again"] = true
	return self


## Usable in every step, not only in the one that asks for it.
func always() -> CastEntry:
	params["always"] = true
	return self


## Using it makes noise that guards hear, this far.
func noisy(radius_m: float) -> CastEntry:
	params["noise"] = radius_m
	return self


## Blocks the way (props and vehicles are solid by default).
func solid(is_solid: bool) -> CastEntry:
	params["solid"] = is_solid
	return self


## Stretches a prop by these factors (width, height, depth).
func sized(factor: Vector3) -> CastEntry:
	params["scale"] = factor
	return self


## Colour of a prop, a lamp or a vehicle.
func colored(color: Color) -> CastEntry:
	params["color"] = color
	return self


## A name over it (strings.csv key).
func labeled(key: String) -> CastEntry:
	params["label"] = key
	return self


# --- Vehicles ------------------------------------------------------------------------------------------------------------------------------------

## Drives this route at this speed by itself (loop = round and round). Event drive_done at the end.
func drives(route: Array[StringName], kmh: float = 35.0, loop: bool = false) -> CastEntry:
	params["route"] = route
	params["kmh"] = kmh
	params["loop"] = loop
	return self


## The person inside (id): arrested when the car is stopped; chase_car / tail_car steps use his id.
func driven_by(driver_id: StringName, character: StringName = &"suspect") -> CastEntry:
	params["driver"] = driver_id
	params["driver_model"] = character
	return self


## A loose wheel: the car rocks while it drives and breaks down after so many metres.
func broken(range_m: float, wobble_deg: float = 3.5) -> CastEntry:
	params["breaks_after_m"] = range_m
	params["wobble"] = wobble_deg
	return self


## The driver waits at the wheel; stage.vehicles.flee(id) sends him off along this route.
func waits_to_flee(route: Array[StringName] = [], kmh: float = 47.0) -> CastEntry:
	params["route"] = route
	params["kmh"] = kmh
	params["waits"] = true
	return self


## What the driver does when his car has been stopped: &"surrender", &"flee_foot" or &"fight" (default: he decides).
func after_stop(choice: StringName) -> CastEntry:
	params["after_car"] = choice
	return self


## Flees from the police along this route as soon as he is on stage.
func flees(route: Array[StringName] = [], kmh: float = 47.0) -> CastEntry:
	params["flee"] = true
	params["route"] = route
	params["kmh"] = kmh
	return self


# --- Any -----------------------------------------------------------------------------------------------------------------------------------------------

## Extra options for your own behaviour script or later features.
func with(more: Dictionary) -> CastEntry:
	params.merge(more, true)
	return self


## Your own behaviour script (extends StageBehaviour), res path or a short name of missions/stage/behaviours/.
func acts(script_name: StringName, more: Dictionary = {}) -> CastEntry:
	behaviour = script_name
	return with(more)


## True when a mission var / flag condition holds.
func is_condition_met(vars: Dictionary, has_location: Callable = Callable()) -> bool:
	if condition.is_empty():
		return true
	var turned_round: bool = condition.begins_with("not:")
	var key: String = condition.trim_prefix("not:")
	if key.begins_with(LOCATION_PREFIX) and has_location.is_valid():
		return bool(has_location.call(StringName(key))) != turned_round
	var value: bool = bool(vars[key]) if vars.has(key) else bool(GameState.get_flag(StringName(key), false))
	return value != turned_round
