class_name StageScoring
extends RefCounted
## The score lines of partE 8.1 that come from what happens on stage. MissionManager keeps the sum and the report.

const UNHARMED: int = 60
const SHOUT_ONLY: int = 80
const SHOOTING_AVOIDED: int = 100
const LIFE_SAVED: int = 150
const CIVILIAN_SAVED: int = 50
const NO_CIVILIAN_HURT: int = 150
const TIME_MAX: int = 150
const CIVILIAN_HURT: int = -150
const NEEDLESS_SHOT: int = -100
const EVIDENCE_LOST: int = -50
const DAMAGE_FREE: int = 2000
const DAMAGE_PER_100: int = -1
const DAMAGE_MAX: int = -200
const PLAYER_DOWN: int = -50
## The whole time bonus up to par, nothing from this many times par.
const TIME_ZERO_AT: float = 2.0

var stage: MissionStage = null
var civilians_hurt: int = 0
var damage: int = 0
## suspect id -> { "tackled": bool, "shouted": bool, "shot": bool, "harmed": bool }
var _watched: Dictionary[StringName, Dictionary] = {}


func _init(owner_stage: MissionStage) -> void:
	stage = owner_stage


## A mission starts (or goes back to a checkpoint).
func begin() -> void:
	civilians_hurt = 0
	damage = 0
	_watched.clear()


## Follows a suspect until he is arrested.
func watch(id: StringName, suspect: Suspect) -> void:
	_watched[id] = {"tackled": false, "shouted": false, "shot": false, "harmed": false}
	suspect.arrestable.shouted_at.connect(func(_from: Vector3, _kneel: bool) -> void: _note(id, "shouted"))
	suspect.arrestable.tackled.connect(func(ok: bool) -> void:
		if ok:
			_note(id, "tackled"))
	suspect.health.damaged.connect(func(_amount: float, _left: float) -> void: _note(id, "harmed"))
	suspect.shot_fired.connect(func(_s: Suspect, _from: Vector3, _to: Vector3, _hit: bool) -> void: _note(id, "shot"))
	suspect.arrested.connect(_on_arrested.bind(id))


func unwatch(id: StringName) -> void:
	_watched.erase(id)


func _note(id: StringName, what: String) -> void:
	if _watched.has(id):
		_watched[id][what] = true


func _on_arrested(suspect: Suspect, id: StringName) -> void:
	if not _watched.has(id):
		return
	var facts: Dictionary = _watched[id]
	_watched.erase(id)
	if stage.combat.is_there():
		# CombatDirector gives the same lines (unhurt, by shout, shooting avoided).
		return
	if not bool(facts["harmed"]):
		stage.score(UNHARMED, "STAGE_SCORE_UNHARMED")
	if bool(facts["shouted"]) and not bool(facts["tackled"]) and not bool(facts["harmed"]) and not suspect.runner.blackboard.get_bool(&"tried_flee"):
		stage.score(SHOUT_ONLY, "STAGE_SCORE_SHOUT")
	if bool(suspect.config.get("armed", false)) and not bool(facts["shot"]):
		stage.score(SHOOTING_AVOIDED, "STAGE_SCORE_NO_SHOOTING")


## Things the world, a mission or another system reports (MissionManager.report_event): "civilian_hurt", "needless_shot", "life_saved", "civilian_saved",
## "evidence_lost".
func note(what: StringName) -> void:
	match what:
		&"civilian_hurt":
			civilians_hurt += 1
			stage.score(CIVILIAN_HURT, "STAGE_SCORE_CIVILIAN_HURT")
			MissionManager.mark_not_clean("STAGE_SCORE_CIVILIAN_HURT")
		&"needless_shot":
			stage.score(NEEDLESS_SHOT, "STAGE_SCORE_NEEDLESS_SHOT")
			MissionManager.mark_not_clean("STAGE_SCORE_NEEDLESS_SHOT")
		&"life_saved":
			stage.score(LIFE_SAVED, "STAGE_SCORE_LIFE_SAVED")
		&"civilian_saved":
			stage.score(CIVILIAN_SAVED, "STAGE_SCORE_CIVILIAN_SAVED")
		&"evidence_lost":
			stage.score(EVIDENCE_LOST, "STAGE_SCORE_EVIDENCE_LOST")


## Damage to other people's property in dollars.
func add_damage(dollars: int) -> void:
	damage += dollars


func on_player_down() -> void:
	if MissionManager.has_active_mission():
		stage.score(PLAYER_DOWN, "STAGE_SCORE_PLAYER_DOWN")


## The last lines before the report.
func finish() -> void:
	var data: MissionData = stage.data
	if data.counts_civilians and civilians_hurt == 0:
		stage.score(NO_CIVILIAN_HURT, "STAGE_SCORE_CIVILIANS_SAFE")
	if data.par_time_s > 0.0:
		var share: float = clampf(inverse_lerp(data.par_time_s * TIME_ZERO_AT, data.par_time_s, MissionManager.mission_time_s), 0.0, 1.0)
		stage.score(int(roundf(float(TIME_MAX) * share / 10.0)) * 10, "STAGE_SCORE_TIME")
	if damage > DAMAGE_FREE:
		@warning_ignore("integer_division")
		stage.score(maxi((damage - DAMAGE_FREE) / 100 * DAMAGE_PER_100, DAMAGE_MAX), "STAGE_SCORE_DAMAGE")
