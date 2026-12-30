class_name DifficultyRules
extends RefCounted
## The numbers of the difficulty chosen in the settings (GameState.difficulty: 0 easy, 1 normal, 2 hard), for
## combat, missions, chases and the districts. It can change at any moment, so read it when you need it:
##   var limit: float = 120.0 * DifficultyRules.mission_time()

const TABLE_PATH: String = "res://data/combat/difficulty.tres"
const EASY: int = 0
const NORMAL: int = 1
const HARD: int = 2

static var _table: DifficultyTable = null


static func table() -> DifficultyTable:
	if _table == null:
		_table = load(TABLE_PATH) as DifficultyTable
		if _table == null:
			_table = DifficultyTable.new()
	return _table


## 0 easy, 1 normal, 2 hard.
static func level() -> int:
	return clampi(GameState.difficulty if is_instance_valid(GameState) else NORMAL, EASY, HARD)


static func player_damage() -> float:
	return table().player_damage[level()]


static func enemy_accuracy() -> float:
	return table().enemy_accuracy[level()]


static func enemy_reaction() -> float:
	return table().enemy_reaction[level()]


static func enemy_shooters() -> int:
	return table().enemy_shooters[level()]


## Guards to place for a raid planned with [param planned] (never fewer than 1 when some were planned).
static func guard_count(planned: int) -> int:
	if planned <= 0:
		return 0
	return maxi(1, roundi(float(planned) * table().guard_count[level()]))


static func runner_speed() -> float:
	return table().runner_speed[level()]


static func runner_stamina() -> float:
	return table().runner_stamina[level()]


static func runner_uses_shortcuts() -> bool:
	return table().runner_shortcuts[level()]


## Factor for a mission's time limit (+50 % / as is / -20 %).
static func mission_time() -> float:
	return table().mission_time[level()]


static func rescue_time_s() -> float:
	return table().rescue_time_s[level()]


static func rescue_health() -> float:
	return table().rescue_health[level()]


## Gamepad aim help 0..1 (never with the mouse, never at the head).
static func aim_assist() -> float:
	return table().aim_assist[level()]


static func evidence_hint_m() -> float:
	return table().evidence_hint_m[level()]


static func hospital_fee_id() -> StringName:
	return table().hospital_fee_id[level()]


static func crime_return() -> float:
	return table().crime_return[level()]


static func checkpoint_every() -> int:
	return table().checkpoint_every[level()]


static func shows_suspicion_icon() -> bool:
	return table().suspicion_icon[level()]


static func gear_wheel_speed() -> float:
	return table().gear_wheel_speed[level()]


static func hospital_loses_evidence() -> bool:
	return table().hospital_loses_evidence[level()]


static func hospital_ammo_loss() -> float:
	return table().hospital_ammo_loss[level()]
