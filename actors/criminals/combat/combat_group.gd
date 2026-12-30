class_name CombatGroup
extends RefCounted
## The men who fight together (partE §1.6): who may shoot at this moment (DifficultyRules.enemy_shooters), who goes
## round the side ("flank him from the right!"), and what a friend's fall or the boss's arrest does to the others.
## Suspects with the same config "group" share one; without it armed men who stand near each other join up when the
## first of them is attacked. Holds only weak references through instance ids.

const JOIN_RADIUS_M: float = 35.0
const CALL_RADIUS_M: float = 45.0
const FRIEND_RADIUS_M: float = 25.0
const LONER_RADIUS_M: float = 18.0
const BOSS_RADIUS_M: float = 20.0
const TOKEN_LIFE_S: float = 4.0

static var _groups: Dictionary = {}

var id: StringName = &""
var members: Array[Suspect] = []
## Member instance id -> time his permission to shoot ends.
var _tokens: Dictionary = {}
var flanker: Suspect = null
var _next_flank_s: float = 0.0
var _last_line_s: float = -100.0
var alarmed: bool = false


## The group of [param suspect] (his config "group", or the one of a comrade nearby, or a new one).
static func for_suspect(suspect: Suspect) -> CombatGroup:
	var wanted: StringName = StringName(str(suspect.config.get("group", "")))
	if wanted == &"":
		for node: Node in suspect.get_tree().get_nodes_in_group(Suspect.GROUP):
			var other: Suspect = node as Suspect
			if other == null or other == suspect or other.combat == null or other.combat.group == null:
				continue
			if str(other.config.get("group", "")).is_empty() and other.is_at_large() \
					and other.global_position.distance_to(suspect.global_position) <= JOIN_RADIUS_M:
				other.combat.group.add(suspect)
				return other.combat.group
		wanted = StringName("auto_%d" % suspect.get_instance_id())
	var group: CombatGroup = _groups.get(wanted) as CombatGroup
	if group == null:
		group = CombatGroup.new()
		group.id = wanted
		_groups[wanted] = group
	group.add(suspect)
	return group


## The group with [param group_id] if it has living members, else null (missions).
static func find(group_id: StringName) -> CombatGroup:
	return _groups.get(group_id) as CombatGroup


## Forgets everything (new world, tests).
static func reset_all() -> void:
	_groups.clear()


func add(suspect: Suspect) -> void:
	_drop_gone()
	if not members.has(suspect):
		members.append(suspect)


func remove(suspect: Suspect) -> void:
	members.erase(suspect)
	_tokens.erase(suspect.get_instance_id())
	if flanker == suspect:
		flanker = null
	if members.is_empty():
		_groups.erase(id)


## Members who still stand against the police.
func get_active() -> Array[Suspect]:
	_drop_gone()
	var out: Array[Suspect] = []
	for member: Suspect in members:
		if member.is_at_large() and not member.health.is_wounded and not PlayerGear.has_given_up(member) and member.mode != Suspect.Mode.ESCAPED:
			out.append(member)
	return out


func get_boss() -> Suspect:
	for member: Suspect in members:
		if is_instance_valid(member) and member.config["archetype"] == &"boss":
			return member
	return null


## Asks to shoot now: at most DifficultyRules.enemy_shooters() at a time, the others stay in cover or move.
func take_token(suspect: Suspect) -> bool:
	var now: float = CombatState.now()
	for key: Variant in _tokens.keys():
		if float(_tokens[key]) < now:
			_tokens.erase(key)
	var own: int = suspect.get_instance_id()
	if _tokens.has(own):
		_tokens[own] = now + TOKEN_LIFE_S
		return true
	if _tokens.size() >= DifficultyRules.enemy_shooters():
		return false
	_tokens[own] = now + TOKEN_LIFE_S
	return true


func give_token_back(suspect: Suspect) -> void:
	_tokens.erase(suspect.get_instance_id())


func get_shooter_count() -> int:
	return _tokens.size()


## More than two fight: one of them goes round the side while the others keep shooting. True = you are that one.
func wants_flank(suspect: Suspect) -> bool:
	if flanker != null and (not is_instance_valid(flanker) or not get_active().has(flanker)):
		flanker = null
	if flanker != null or CombatState.now() < _next_flank_s:
		return flanker == suspect
	if get_active().size() < 3 or _tokens.has(suspect.get_instance_id()):
		return false
	flanker = suspect
	_next_flank_s = CombatState.now() + CombatTuning.get_default().enemy_flank_every_s
	for member: Suspect in get_active():
		if member != suspect:
			shout_line(member, "COMBAT_LINE_FLANK_RIGHT" if suspect.combat.flank_side > 0.0 else "COMBAT_LINE_FLANK_LEFT")
			break
	return true


func end_flank(suspect: Suspect) -> void:
	if flanker == suspect:
		flanker = null


## Someone was attacked or saw the police: everybody in earshot joins in after a moment, also armed men beside him who
## belong to no group.
func call_others(caller: Suspect, target: Node3D) -> void:
	if str(caller.config.get("group", "")).is_empty():
		for node: Node in caller.get_tree().get_nodes_in_group(Suspect.GROUP):
			var loner: Suspect = node as Suspect
			if loner != null and loner != caller and loner.combat != null and loner.combat.group == null and loner.combat.can_shoot() \
					and loner.mode == Suspect.Mode.IDLE and loner.global_position.distance_to(caller.global_position) <= LONER_RADIUS_M:
				loner.combat.group = self
				add(loner)
	if not alarmed:
		alarmed = true
		if get_active().size() > 1:
			shout_line(caller, "COMBAT_LINE_POLICE_HERE")
	for member: Suspect in get_active():
		if member == caller or member.mode != Suspect.Mode.IDLE:
			continue
		if member.global_position.distance_to(caller.global_position) <= CALL_RADIUS_M:
			member.combat.join_fight(target, member.rng.randf_range(0.3, 1.3) * DifficultyRules.enemy_reaction())


## A friend was put out of action or arrested: the ones who saw it lose heart (the boss counts more).
func on_member_lost(lost: Suspect) -> void:
	var tuning: CombatTuning = CombatTuning.get_default()
	give_token_back(lost)
	end_flank(lost)
	var was_boss: bool = lost.config["archetype"] == &"boss"
	for member: Suspect in get_active():
		if member == lost:
			continue
		if was_boss:
			member.combat.change_morale(tuning.morale_boss_lost)
		elif member.global_position.distance_to(lost.global_position) <= FRIEND_RADIUS_M:
			member.combat.change_morale(tuning.morale_friend_down)


## Fresh men came (missions: reinforcements): +10 for everybody who is still in it.
func on_friends_arrived() -> void:
	for member: Suspect in get_active():
		member.combat.change_morale(CombatTuning.get_default().morale_friends_arrive)


## True when the boss stands near [param suspect] and is still free.
func is_boss_near(suspect: Suspect) -> bool:
	var boss: Suspect = get_boss()
	return boss != null and boss != suspect and boss.is_at_large() and not boss.health.is_wounded and not PlayerGear.has_given_up(boss) \
			and boss.global_position.distance_to(suspect.global_position) <= BOSS_RADIUS_M


## Places the others hold (so two men do not run to one crate).
func get_taken_spots(suspect: Suspect) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for member: Suspect in get_active():
		if member != suspect and member.combat.has_cover:
			out.append(member.combat.cover_spot)
	return out


## A line one of them calls out (subtitle; never two at once).
func shout_line(speaker: Suspect, text_key: String) -> void:
	var now: float = CombatState.now()
	if now - _last_line_s < 4.0:
		return
	_last_line_s = now
	var player: Node3D = speaker.get_tree().get_first_node_in_group(Suspect.PLAYER_GROUP) as Node3D
	if player != null and player.global_position.distance_to(speaker.global_position) <= 60.0:
		RadioSystem.say(&"suspect", text_key, RadioSystem.PRIORITY_URGENT, {}, RadioSystem.CHANNEL_VOICE)


func _drop_gone() -> void:
	for i: int in range(members.size() - 1, -1, -1):
		if not is_instance_valid(members[i]) or members[i].is_queued_for_deletion():
			members.remove_at(i)
