class_name MissionStep
extends Resource
## One step of a mission (partG). step_type picks the runner script in
## res://missions/steps/ (go_to, talk, choice, chase_foot, chase_vehicle, arrest, observe, stealth,
## collect, escort, wait, interact, custom). Events come from MissionManager.report_event().

## Runner type.
@export var step_type: StringName = &"go_to"
## Mandatory objective this step completes (the last step with this id marks it done).
@export var objective_id: StringName = &""
## HUD objective line while the step runs (strings.csv key).
@export var hint_key: String = ""
## World location id (MissionManager.register_location) for go_to / escort / stealth.
@export var location_id: StringName = &""
## Arrival radius in metres.
@export var radius_m: float = 4.0
## Suspect / person / item id (or id prefix for observe and collect).
@export var target_id: StringName = &""
## Event that completes the step (wait, interact, stealth, observe, collect). Empty = the runner default.
@export var event_id: StringName = &""
## How many distinct subjects the step needs.
@export var count: int = 1
## Seconds to wait (wait step without event).
@export var duration_s: float = 0.0
## Time limit in seconds, 0 = none. Running out fails the mission.
@export var time_limit_s: float = 0.0
## Event that fails the mission while this step runs (for example the suspect left the search area).
@export var fail_event: StringName = &""
## Failure text (strings.csv key) for fail_event / time limit.
@export var fail_reason_key: String = ""
## Dialogue played when the step starts / ends (data/dialogues.csv ids).
@export var dialogue_start: StringName = &""
@export var dialogue_end: StringName = &""
## Main dialogue of a talk step.
@export var dialogue_id: StringName = &""
## &"voice" (face to face) or &"radio".
@export var dialogue_channel: StringName = &"voice"
## Choice step: request text (Y / N) and the dialogue played for each answer.
@export var choice_text_key: String = ""
@export var choice_yes_dialogue: StringName = &""
@export var choice_no_dialogue: StringName = &""
## Story flag set to true / false by the choice.
@export var choice_flag: StringName = &""
## Stealth: being seen fails the mission (only where the briefing says "without being seen").
@export var fail_on_detected: bool = false
## Chase: the suspect escaping fails the mission (else it only costs points).
@export var fail_on_escape: bool = true
## Save a checkpoint when this step ends.
@export var checkpoint: bool = true
## Step needs night (20:00–05:00); MissionManager reports it, the world decides what to do.
@export var night_only: bool = false
## Finishing within this many seconds also completes fast_objective_id (0 = off).
@export var fast_bonus_s: float = 0.0
@export var fast_objective_id: StringName = &""
## Optional objective completed when this step ends (for example "photo the money handover" is not this).
@export var complete_objective_on_end: StringName = &""
## Script that extends MissionStepRunner, for step_type custom.
@export var custom_script_path: String = ""
## Free extra data for custom runners and the world.
@export var params: Dictionary = {}
