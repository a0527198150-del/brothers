extends Node
## RankSystem (autoload): XP, rank, what is unlocked, officer quota.
## The ladder and the XP rules are data: res://data/ranks/rank_table.tres (CLAUDE.md §7.4, partD).
## Rules: mission XP is fixed (score and clean arrest change money only, canon §3); the clean-arrest
## bonus (+50%) and the self-transport bonus (+25%) apply only to dispatch calls and open-world arrests;
## XP never goes below 0 and the rank never goes down; rank 20 also needs its story flag
## (the Shadow arrested). A rank reached mid-chase is kept as a pending ceremony for the UI.

@warning_ignore_start("unused_signal")
## Emitted when XP is added (amount > 0).
signal xp_gained(amount: int, total: int)
## Emitted once for every rank reached (several in a row if one big award jumps ranks).
signal rank_up(new_rank: int)
## Emitted once for every unlock id granted by a new rank.
signal unlock_granted(unlock_id: StringName)
@warning_ignore_restore("unused_signal")
## Emitted when a penalty takes XP away ([param amount] > 0 is the XP removed).
signal xp_lost(amount: int, total: int)
## Emitted after rank_up with everything the new rank opened (for the ceremony cards).
signal rank_unlocks_granted(new_rank: int, unlock_ids: Array[StringName])

const FIRST_RANK: int = 1
const RANK_TABLE_PATH: String = "res://data/ranks/rank_table.tres"
## Format of this system's section in the save file.
const STATE_VERSION: int = 1

## Total experience points.
var xp: int = 0
## Current rank, starting at FIRST_RANK.
var rank: int = FIRST_RANK
## Ids of everything unlocked so far.
var unlocks: Array[StringName] = []
## Ranks reached whose ceremony was not shown yet (oldest first). The UI pops them after the mission.
var pending_ceremonies: Array[int] = []
## District indexes that already gave their one-time "district cleaned" XP.
var cleaned_districts_rewarded: Array[int] = []
## The loaded ladder and rules.
var table: RankTable = null


func _init() -> void:
	table = load(RANK_TABLE_PATH) as RankTable
	reset_state()


func _ready() -> void:
	var game_state: Node = get_node_or_null(^"/root/GameState")
	if game_state != null and game_state.has_signal(&"flag_changed"):
		game_state.connect(&"flag_changed", _on_flag_changed)
	var crime_system: Node = get_node_or_null(^"/root/CrimeSystem")
	if crime_system != null and crime_system.has_signal(&"district_cleaned"):
		crime_system.connect(&"district_cleaned", _on_district_cleaned)


## Back to a new game: rank 1, 0 XP, the rank-1 unlocks. No signals.
func reset_state() -> void:
	xp = 0
	rank = FIRST_RANK
	unlocks.clear()
	pending_ceremonies.clear()
	cleaned_districts_rewarded.clear()
	for unlock_id: StringName in get_unlocks_for_rank(FIRST_RANK):
		unlocks.append(unlock_id)


## True when the unlock id was granted.
func is_unlocked(unlock_id: StringName) -> bool:
	return unlocks.has(unlock_id)


## Row of [param rank_number] in the ladder, or null.
func get_rank_data(rank_number: int) -> RankData:
	if table == null:
		return null
	return table.get_rank(rank_number)


## Highest rank number (20).
func get_max_rank() -> int:
	return table.get_rank_count() if table != null else FIRST_RANK


## Translation key of the name of [param rank_number] (the current rank when 0).
func get_rank_name_key(rank_number: int = 0) -> String:
	var row: RankData = get_rank_data(rank if rank_number == 0 else rank_number)
	return row.name_key if row != null else ""


## Total XP needed for [param rank_number].
func get_xp_required(rank_number: int) -> int:
	var row: RankData = get_rank_data(rank_number)
	return row.xp_required if row != null else 0


## XP still missing to the next rank (0 at the top rank).
func get_xp_to_next_rank() -> int:
	if rank >= get_max_rank():
		return 0
	return maxi(get_xp_required(rank + 1) - xp, 0)


## Progress 0..1 between the current rank and the next one (1.0 at the top).
func get_progress_to_next_rank() -> float:
	if rank >= get_max_rank():
		return 1.0
	var low: int = get_xp_required(rank)
	var high: int = get_xp_required(rank + 1)
	if high <= low:
		return 1.0
	return clampf(_to_float(xp - low) / _to_float(high - low), 0.0, 1.0)


## Unlock ids that [param rank_number] opens.
func get_unlocks_for_rank(rank_number: int) -> Array[StringName]:
	var row: RankData = get_rank_data(rank_number)
	var result: Array[StringName] = []
	if row != null:
		result.assign(row.unlocks)
	return result


## Translation key of an unlock id (UNLOCK_<ID in upper case>).
static func get_unlock_name_key(unlock_id: StringName) -> String:
	return "UNLOCK_" + String(unlock_id).to_upper()


## Recruited-officer cap (on top of the two partners) at [param rank_number] (the current rank when 0).
func get_officer_cap(rank_number: int = 0) -> int:
	var row: RankData = get_rank_data(rank if rank_number == 0 else rank_number)
	return row.officer_cap if row != null else 0


## Officers that join for free when [param rank_number] is reached.
func get_free_officers_at(rank_number: int) -> int:
	var row: RankData = get_rank_data(rank_number)
	return row.free_officers if row != null else 0


## Ceremony size of [param rank_number]: &"small", &"large" or &"huge".
func get_ceremony_size(rank_number: int) -> StringName:
	var row: RankData = get_rank_data(rank_number)
	return row.ceremony if row != null else &"small"


## The rank that [param total_xp] earns; [param flags_met] = the rank-20 story flag is set.
## Pure: changes nothing.
func compute_rank_for_xp(total_xp: int, flags_met: bool) -> int:
	var result: int = FIRST_RANK
	if table == null:
		return result
	for row: RankData in table.ranks:
		if total_xp < row.xp_required:
			break
		if row.required_flag != &"" and not flags_met:
			break
		result = row.rank
	return result


## XP that an award of [param amount] from [param source] is worth. Fixed sources (missions,
## challenges...) return the amount unchanged. Dispatch and open-world arrests add +50% for a clean
## arrest and +25% for driving the suspect in yourself (both on the base amount, rounded).
func compute_xp(source: StringName, amount: int, clean_arrest: bool = false, self_transport: bool = false) -> int:
	if table == null or not table.bonus_sources.has(source) or amount <= 0:
		return amount
	var factor: float = 1.0
	if clean_arrest:
		factor += table.clean_arrest_bonus
	if self_transport:
		factor += table.self_transport_bonus
	return roundi(_to_float(amount) * factor)


## Adds XP from [param source]: &"mission", &"story", &"side", &"spy", &"partner", &"challenge",
## &"dispatch", &"open_world", &"district_cleaned" or &"debug". The bonuses count only for &"dispatch"
## and &"open_world". Returns the XP actually added (negative for a penalty).
func add_xp(source: StringName, amount: int, clean_arrest: bool = false, self_transport: bool = false) -> int:
	var value: int = compute_xp(source, amount, clean_arrest, self_transport)
	if value == 0:
		return 0
	var old_xp: int = xp
	xp = maxi(xp + value, 0)
	var applied: int = xp - old_xp
	if applied > 0:
		xp_gained.emit(applied, xp)
	elif applied < 0:
		xp_lost.emit(-applied, xp)
	_update_rank()
	return applied


## Adds a flat dispatch / open-world bonus or penalty by id: &"shot_prevented" (+100),
## &"life_saved" (+150), &"civilian_hurt" (-200), &"unjustified_shot" (-100). Returns the XP change.
func add_bonus_xp(bonus_id: StringName) -> int:
	if table == null or not table.flat_bonuses.has(bonus_id):
		push_warning("RankSystem: unknown XP bonus %s" % bonus_id)
		return 0
	return add_xp(&"challenge", _to_int(table.flat_bonuses[bonus_id]))


## XP for an open-world arrest of [param suspect_type] (partE §4.3, data/economy/arrest_rewards.tres)
## with the clean and self-transport bonuses. Returns the XP added (0 for an unknown type).
func award_open_world_arrest(suspect_type: StringName, clean_arrest: bool, self_transport: bool = false) -> int:
	var rewards: ArrestRewardTable = load(EconomyTables.ARREST_REWARDS_PATH) as ArrestRewardTable
	var row: ArrestRewardData = rewards.find(suspect_type) if rewards != null else null
	if row == null:
		push_warning("RankSystem: unknown suspect type %s" % suspect_type)
		return 0
	return add_xp(&"open_world", row.xp, clean_arrest, self_transport)


## True when the story flag of [param rank_number] is set, or the rank needs none.
func is_rank_flag_met(rank_number: int) -> bool:
	var row: RankData = get_rank_data(rank_number)
	if row == null or row.required_flag == &"":
		return true
	var game_state: Node = get_node_or_null(^"/root/GameState")
	if game_state == null:
		return false
	return _to_bool(game_state.call(&"get_flag", row.required_flag, false))


## Soft gate before a chapter's last mission: true when the player may start [param mission_id].
func can_start_mission(mission_id: StringName) -> bool:
	if table == null:
		return true
	if table.mission_rank_gates.has(mission_id) and rank < _to_int(table.mission_rank_gates[mission_id]):
		return false
	if table.mission_xp_gates.has(mission_id) and xp < _to_int(table.mission_xp_gates[mission_id]):
		return false
	return true


## True while a reached rank still waits for its ceremony.
func has_pending_ceremony() -> bool:
	return not pending_ceremonies.is_empty()


## Takes the oldest rank that waits for its ceremony (0 when none).
func pop_pending_ceremony() -> int:
	if pending_ceremonies.is_empty():
		return 0
	return pending_ceremonies.pop_front()


## Save contract: this system's section of the save file (JSON-safe values only).
func get_save_state() -> Dictionary:
	var unlock_list: Array[String] = []
	for unlock_id: StringName in unlocks:
		unlock_list.append(String(unlock_id))
	return {
		"state_version": STATE_VERSION,
		"xp": xp,
		"rank": rank,
		"unlocks": unlock_list,
		"pending_ceremonies": pending_ceremonies.duplicate(),
		"cleaned_districts_rewarded": cleaned_districts_rewarded.duplicate(),
	}


## Save contract: restores what get_save_state() returned (numbers may arrive as floats from JSON).
## Emits no signals.
func apply_save_state(state: Dictionary) -> void:
	reset_state()
	xp = maxi(_to_int(state.get("xp", 0)), 0)
	rank = clampi(_to_int(state.get("rank", FIRST_RANK)), FIRST_RANK, get_max_rank())
	unlocks.clear()
	for value: Variant in state.get("unlocks", []):
		var unlock_id: StringName = StringName(str(value))
		if not unlocks.has(unlock_id):
			unlocks.append(unlock_id)
	# Every unlock up to the stored rank, in case the table gained ids after the game was saved.
	for rank_number: int in range(FIRST_RANK, rank + 1):
		for unlock_id: StringName in get_unlocks_for_rank(rank_number):
			if not unlocks.has(unlock_id):
				unlocks.append(unlock_id)
	for value: Variant in state.get("pending_ceremonies", []):
		pending_ceremonies.append(_to_int(value))
	for value: Variant in state.get("cleaned_districts_rewarded", []):
		cleaned_districts_rewarded.append(_to_int(value))


func _update_rank() -> void:
	var target: int = compute_rank_for_xp(xp, true)
	while rank < target:
		var next_rank: int = rank + 1
		if not is_rank_flag_met(next_rank):
			break
		rank = next_rank
		pending_ceremonies.append(rank)
		var granted: Array[StringName] = []
		for unlock_id: StringName in get_unlocks_for_rank(rank):
			if not unlocks.has(unlock_id):
				unlocks.append(unlock_id)
				granted.append(unlock_id)
		rank_up.emit(rank)
		for unlock_id: StringName in granted:
			unlock_granted.emit(unlock_id)
		rank_unlocks_granted.emit(rank, granted)


func _on_flag_changed(_flag: StringName, _value: Variant) -> void:
	_update_rank()


func _on_district_cleaned(district: int) -> void:
	if cleaned_districts_rewarded.has(district) or table == null:
		return
	cleaned_districts_rewarded.append(district)
	add_xp(&"district_cleaned", table.district_cleaned_xp)


## Converts a Variant (e.g. a JSON number) to int without an unsafe call.
static func _to_int(value: Variant) -> int:
	return type_convert(value, TYPE_INT)


## Converts a Variant to float without an unsafe call.
static func _to_float(value: Variant) -> float:
	return type_convert(value, TYPE_FLOAT)


## Converts a Variant to bool without an unsafe call.
static func _to_bool(value: Variant) -> bool:
	return type_convert(value, TYPE_BOOL)
