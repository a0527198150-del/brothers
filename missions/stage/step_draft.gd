class_name StepDraft
extends RefCounted
## One step being written (MissionBuilder.step). First pick a type, then add modifiers; every method returns the
## draft. Places are names from MissionScript.places() or world location ids. Texts by convention:
## hint PREFIX_HINT_<STEP> (used when the key exists), choice PREFIX_CHOICE_<STEP>[_<ANSWER>],
## dialogue <short>_<step>.

const FACE: StringName = &"voice"
const RADIO: StringName = &"radio"
## Events that pass in and out of a step by default.
const EVENT_NEUTRALIZED: StringName = &"neutralized"

var step: MissionStep = MissionStep.new()

var _prefix: String = ""
var _short: String = ""
var _is_choice: bool = false


func _init(step_id: StringName, prefix: String, short_id: String) -> void:
	_prefix = prefix
	_short = short_id
	step.id = step_id
	step.hint_key = "%s_HINT_%s" % [prefix, String(step_id).to_upper()]
	step.step_type = &""


# --- Types: moving ---------------------------------------------------------------------------------------------------

## Reach a place on foot or by car.
func go_to(place: StringName, radius_m: float = 4.0) -> StepDraft:
	return _at(&"go_to", place, radius_m)


## Drive the patrol car there (on foot also counts unless in_vehicle_only).
func drive_to(place: StringName, radius_m: float = 10.0, in_vehicle_only: bool = false) -> StepDraft:
	step.params["in_vehicle_only"] = in_vehicle_only
	return _at(&"drive_to", place, radius_m)


## Reach a place unseen; being seen fails only with unseen().
func sneak_to(place: StringName, radius_m: float = 3.0) -> StepDraft:
	step.params["radio_context"] = "stealth"
	return _at(&"stealth", place, radius_m)


## Drive through every place of the route in order; limit() gives the time.
func race(route: Array[StringName], radius_m: float = 12.0) -> StepDraft:
	step.params["route"] = route
	step.count = route.size()
	return _at(&"race", route[0] if not route.is_empty() else &"", radius_m)


## Walk someone (a cast escort) to a place.
func escort(who: StringName, place: StringName, radius_m: float = 5.0) -> StepDraft:
	step.target_id = who
	return _at(&"escort", place, radius_m)


# --- Types: people ------------------------------------------------------------------------------------------------------

## Talk to someone on stage with E. dialogue default: <short>_<step>.
func talk(who: StringName, dialogue_id: StringName = &"") -> StepDraft:
	step.step_type = &"talk"
	step.target_id = who
	step.dialogue_id = dialogue_id if dialogue_id != &"" else _default_dialogue()
	return self


## Lines that play by themselves, face to face. dialogue default: <short>_<step>.
func say(dialogue_id: StringName = &"") -> StepDraft:
	step.step_type = &"talk"
	step.dialogue_id = dialogue_id if dialogue_id != &"" else _default_dialogue()
	return self


## The same on the radio.
func radio(dialogue_id: StringName = &"") -> StepDraft:
	step.dialogue_channel = RADIO
	return say(dialogue_id)


## A yes / no question of a radio unit or a person nearby (Y / N): text PREFIX_CHOICE_<STEP>; the answer is kept in
## GameState flag (default <short>_<step>) and picks the dialogue <short>_<step>_yes / _no when it exists.
func yes_no(who: StringName, flag: StringName = &"") -> StepDraft:
	step.step_type = &"choice"
	step.target_id = who
	step.choice_text_key = "%s_CHOICE_%s" % [_prefix, String(step.id).to_upper()]
	step.choice_flag = flag if flag != &"" else StringName("%s_%s" % [_short, step.id])
	step.choice_yes_dialogue = _existing(StringName("%s_%s_yes" % [_short, step.id]))
	step.choice_no_dialogue = _existing(StringName("%s_%s_no" % [_short, step.id]))
	step.hint_key = ""
	return self


## A question with 2-4 answers on the screen (keys 1-4); add each with answer(). limit() = time, then the first
## answer (or default_answer()) is taken. The picked id is kept in GameState flag <short>_<step>.
func ask(who: StringName) -> StepDraft:
	step.step_type = &"choice"
	step.target_id = who
	_is_choice = true
	step.choice_text_key = "%s_CHOICE_%s" % [_prefix, String(step.id).to_upper()]
	step.choice_flag = StringName("%s_%s" % [_short, step.id])
	step.hint_key = ""
	return self


## An answer of ask(): text PREFIX_CHOICE_<STEP>_<ANSWER>, dialogue <short>_<step>_<answer> when it exists,
## go_to_step = where the story goes ("" = the next step), points = score.
func answer(answer_id: StringName, go_to_step: StringName = &"", points: int = 0) -> StepDraft:
	step.answers.append({
		"id": answer_id,
		"text_key": "%s_%s" % [step.choice_text_key, String(answer_id).to_upper()],
		"dialogue": _existing(StringName("%s_%s_%s" % [_short, step.id, answer_id])),
		"step": go_to_step,
		"score": points,
	})
	return self


## The answer taken when the time of ask() runs out.
func default_answer(answer_id: StringName) -> StepDraft:
	step.params["default_answer"] = answer_id
	return self


# --- Types: arrests and fights ------------------------------------------------------------------------------------------

## Run after a suspect until he is arrested. tackled_ends = bringing him down is enough (the cuffing is its own step).
func chase(suspect_prefix: StringName, count: int = 1, tackled_ends: bool = false) -> StepDraft:
	step.step_type = &"chase_foot"
	step.target_id = suspect_prefix
	step.count = count
	step.event_id = &"tackled" if tackled_ends else &""
	return self


## Chase a cast vehicle whose driver has this id until he is arrested.
func chase_car(driver: StringName) -> StepDraft:
	step.step_type = &"chase_vehicle"
	step.target_id = driver
	return self


## Arrest count suspects whose ids start with this.
func arrest(suspect_prefix: StringName, count: int = 1) -> StepDraft:
	step.step_type = &"arrest"
	step.target_id = suspect_prefix
	step.count = count
	return self


## Storm a place and arrest everyone inside (ids that start with the prefix).
func raid(suspect_prefix: StringName, count: int) -> StepDraft:
	step.step_type = &"raid"
	step.target_id = suspect_prefix
	step.count = count
	step.params["radio_context"] = "combat"
	return self


## Hold a place for some seconds; leaving it for long (area_lost) or fail events break it.
func defend(place: StringName, seconds: float, radius_m: float = 20.0) -> StepDraft:
	step.duration_s = seconds
	step.params["radio_context"] = "combat"
	return _at(&"defend", place, radius_m)


## Silent takedowns from behind: count guards whose ids start with this.
func take_down(guard_prefix: StringName, count: int = 1) -> StepDraft:
	step.step_type = &"neutralize"
	step.target_id = guard_prefix
	step.count = count
	step.params["radio_context"] = "stealth"
	return self


# --- Types: eyes and ears -------------------------------------------------------------------------------------------------

## Mark count people / things (T) whose ids start with this, usually through the binoculars.
func mark(target_prefix: StringName, count: int = 1) -> StepDraft:
	step.step_type = &"observe"
	step.target_id = target_prefix
	step.count = count
	return self


## Just see it through the binoculars or the crosshair (event spotted).
func spot(target_prefix: StringName, count: int = 1) -> StepDraft:
	mark(target_prefix, count)
	step.event_id = &"spotted"
	return self


## Photograph cast photo targets with the evidence camera (Z).
func photo(target_prefix: StringName, count: int = 1) -> StepDraft:
	step.step_type = &"photo"
	step.target_id = target_prefix
	step.count = count
	return self


## Stay at a cast listening point until the talk was heard.
func listen(point: StringName) -> StepDraft:
	step.step_type = &"listen"
	step.target_id = point
	return self


## Follow someone on foot without being noticed until he reaches the end of his route.
func tail(who: StringName) -> StepDraft:
	step.step_type = &"tail_foot"
	step.target_id = who
	return self


## The same by car, behind a cast vehicle.
func tail_car(vehicle: StringName) -> StepDraft:
	step.step_type = &"tail_vehicle"
	step.target_id = vehicle
	return self


# --- Types: things ------------------------------------------------------------------------------------------------------------

## Pick up count items whose ids start with this.
func collect(item_prefix: StringName, count: int = 1) -> StepDraft:
	step.step_type = &"collect"
	step.target_id = item_prefix
	step.count = count
	return self


## Look for things in an area: like collect, but nothing is marked on the map until 40 seconds passed.
func search(item_prefix: StringName, count: int = 1) -> StepDraft:
	collect(item_prefix, count)
	step.params["marker_delay_s"] = 40.0
	return self


## Use a cast use() point (E) or count of them.
func use(target_prefix: StringName, count: int = 1) -> StepDraft:
	step.step_type = &"interact"
	step.target_id = target_prefix
	step.count = count
	return self


## Get everybody of a crowd (cast crowd) out.
func evacuate(crowd: StringName, count: int) -> StepDraft:
	step.step_type = &"evacuate"
	step.target_id = crowd
	step.count = count
	return self


## Give an order on the radio wheel: command("meir", "wait_signal"). command "" = any order.
func command(recipient: StringName, command_id: StringName = &"") -> StepDraft:
	step.step_type = &"command"
	step.target_id = StringName("%s:%s" % [recipient, command_id])
	return self


## Buy something from the station fund (tablet). Done at once when it is already owned.
func buy(item_id: StringName) -> StepDraft:
	step.step_type = &"purchase"
	step.target_id = item_id
	return self


## A small game: &"lock", &"cable" ... (ui/minigames). settings go to Minigame.setup().
func minigame(game_id: StringName, settings: Dictionary = {}) -> StepDraft:
	step.step_type = &"minigame"
	step.target_id = game_id
	step.params["settings"] = settings
	return self


## A small game that starts with E at a cast use() point.
func minigame_at(point: StringName, game_id: StringName, settings: Dictionary = {}) -> StepDraft:
	minigame(game_id, settings)
	step.params["at"] = point
	return self


## A cut-scene: MissionScript.shots(scene_id) gives the pictures (default scene id = the step id).
func scene(scene_id: StringName = &"") -> StepDraft:
	step.step_type = &"scene"
	step.target_id = scene_id if scene_id != &"" else step.id
	step.hint_key = ""
	return self


# --- Types: waiting -------------------------------------------------------------------------------------------------------------

## Time passes.
func wait(seconds: float) -> StepDraft:
	step.step_type = &"wait"
	step.duration_s = seconds
	return self


## Until an event comes (from the stage or from stage.report()).
func wait_for(event_id: StringName, subject_prefix: StringName = &"", count: int = 1) -> StepDraft:
	step.step_type = &"wait"
	step.event_id = event_id
	step.target_id = subject_prefix
	step.count = count
	return self


# --- Types: boats, trains, air --------------------------------------------------------------------------------------------------

## Sail to a place.
func boat_to(place: StringName, radius_m: float = 15.0) -> StepDraft:
	return _at(&"boat_to", place, radius_m)


## Chase a cast boat until its driver is arrested.
func boat_chase(driver: StringName) -> StepDraft:
	step.step_type = &"boat_chase"
	step.target_id = driver
	return self


## Pull count people out of the water (event collected, ids that start with this).
func boat_rescue(people_prefix: StringName, count: int = 1) -> StepDraft:
	step.step_type = &"boat_rescue"
	step.target_id = people_prefix
	step.count = count
	return self


## Ride a train (event ride_done with the cast train's id, or being near the place).
func train_ride(train: StringName, place: StringName = &"") -> StepDraft:
	step.target_id = train
	return _at(&"train_ride", place, 15.0)


## Fly the drone and mark count targets.
func drone(target_prefix: StringName, count: int = 1) -> StepDraft:
	step.step_type = &"drone"
	step.target_id = target_prefix
	step.count = count
	return self


## Fly the helicopter to a place.
func helicopter(place: StringName, radius_m: float = 30.0) -> StepDraft:
	return _at(&"helicopter", place, radius_m)


## A runner script of your own (extends MissionStepRunner), res://missions/special/<file>.gd.
func custom(script_path: String, params: Dictionary = {}) -> StepDraft:
	step.step_type = &"custom"
	step.custom_script_path = script_path
	return with(params)


# --- Modifiers --------------------------------------------------------------------------------------------------------------------

## The mandatory objective this step belongs to (its last step ticks it).
func goal(goal_id: StringName) -> StepDraft:
	step.objective_id = StringName("obj_" + String(goal_id))
	return self


## Another step's hint, or a full key. &"" = no hint line.
func hint(key: String) -> StepDraft:
	step.hint_key = key
	return self


## Dialogue when the step starts (default id <short>_<step>_start) / when it ends (<short>_<step>_end).
func opening(dialogue_id: StringName = &"") -> StepDraft:
	step.dialogue_start = dialogue_id if dialogue_id != &"" else StringName("%s_%s_start" % [_short, step.id])
	return self


func closing(dialogue_id: StringName = &"") -> StepDraft:
	step.dialogue_end = dialogue_id if dialogue_id != &"" else StringName("%s_%s_end" % [_short, step.id])
	return self


## Opening and closing dialogues come over the radio (default: face to face).
func on_radio() -> StepDraft:
	step.dialogue_channel = RADIO
	return self


## Time limit; the HUD shows it (label key STAGE_TIMER_DEFAULT or yours). Running out fails the step.
func limit(seconds: float, label_key: String = "STAGE_TIMER_DEFAULT") -> StepDraft:
	step.time_limit_s = seconds
	step.timer_key = label_key
	return self


## This event fails the step, with the reason shown on the fail screen.
func fails_on(event_id: StringName, reason_key: String = "") -> StepDraft:
	step.fail_event = event_id
	step.fail_reason_key = reason_key
	return self


## Being seen fails the step (only where the file says "without being seen").
func unseen() -> StepDraft:
	step.fail_on_detected = true
	return self


## The suspect getting away does not fail the step (only costs points).
func escape_ok() -> StepDraft:
	step.fail_on_escape = false
	return self


## When the step fails, the story goes on from another (harder) step instead of the fail screen.
func on_fail(step_id: StringName) -> StepDraft:
	step.fail_step = step_id
	return self


## After it the story goes to this step (default: the next one).
func then(step_id: StringName) -> StepDraft:
	step.next_step = step_id
	return self


## The mission ends after this step.
func ends_mission() -> StepDraft:
	step.next_step = MissionManager.STEP_END
	return self


## While it runs, this event moves the story to another step.
func jump(event_id: StringName, to_step: StringName, subject_prefix: String = "") -> StepDraft:
	step.jumps.append({"event": event_id, "subject": subject_prefix, "step": to_step})
	return self


## Runs only when a flag is set / not set / a function says so (func() -> bool).
func only_if(flag: StringName) -> StepDraft:
	step.only_if_flag = flag
	return self


func unless(flag: StringName) -> StepDraft:
	step.skip_if_flag = flag
	return self


func only_when(check: Callable) -> StepDraft:
	step.condition = check
	step.has_condition = true
	return self


## Points for finishing it, with a line in the report.
func score(points: int, report_key: String) -> StepDraft:
	step.score_points = points
	step.score_key = report_key
	return self


## Finishing within these seconds also does a bonus.
func fast(seconds: float, bonus_id: StringName) -> StepDraft:
	step.fast_bonus_s = seconds
	step.fast_objective_id = StringName("opt_" + String(bonus_id))
	return self


## Its end also does a bonus.
func completes(bonus_id: StringName) -> StepDraft:
	step.complete_objective_on_end = StringName("opt_" + String(bonus_id))
	return self


## No checkpoint after it (short steps in the middle of an action).
func no_checkpoint() -> StepDraft:
	step.checkpoint = false
	return self


## Where the world marker and the GPS point (a place, a location or a cast id) when it is not the step's own target.
func marker(place: StringName) -> StepDraft:
	step.marker = place
	return self


## No marker: the player has to find it.
func no_marker() -> StepDraft:
	step.marker = &"none"
	return self


## Arrival radius.
func radius(meters: float) -> StepDraft:
	step.radius_m = meters
	return self


## Radio wheel context while it runs: &"stealth", &"chase", &"combat".
func context(context_id: StringName) -> StepDraft:
	step.params["radio_context"] = String(context_id)
	return self


## Extra data for the stage or a custom runner (step.params).
func with(params: Dictionary) -> StepDraft:
	step.params.merge(params, true)
	return self


## The finished step (MissionBuilder.done calls it).
func finish() -> MissionStep:
	if step.step_type == &"":
		push_error("%s: step %s has no type" % [_prefix, step.id])
		step.step_type = &"wait"
	if _is_choice and step.answers.is_empty():
		push_error("%s: ask() step %s has no answer()" % [_prefix, step.id])
	return step


func _at(type: StringName, place: StringName, radius_m: float) -> StepDraft:
	step.step_type = type
	step.location_id = place
	step.radius_m = radius_m
	return self


func _default_dialogue() -> StringName:
	return StringName("%s_%s" % [_short, step.id])


func _existing(dialogue_id: StringName) -> StringName:
	var db: DialogueDB = RadioSystem.dialogue_db
	return dialogue_id if db != null and db.has_dialogue(dialogue_id) else &""
