class_name DispatchRewards
extends RefCounted
## Reward math of a finished dispatch call (CLAUDE.md §7.4, §7.7.6; partE §8.2), kept pure so the tests
## can check it without the autoloads. DispatchDirector.apply_rewards() pays what plan() returns:
## XP through RankSystem (source &"dispatch": +50% clean, +25% self transport, flat bonuses, never a
## rank down), the fixed money through EconomySystem, crime through CrimeSystem.apply_call_progress()
## (x1.5 when clean) and trust through CrimeSystem.apply_trust_event().

## XP source of a dispatch call (RankSystem adds the clean / transport bonuses only for it and
## &"open_world").
const XP_SOURCE: StringName = &"dispatch"
## Station income source of a dispatch call.
const MONEY_SOURCE: StringName = &"dispatch"


## XP of a call before the bonuses: its whole XP when every suspect was arrested (or the boy talked
## to), its share when only some were, and 0 when nobody was. A call with no suspects pays it all.
static func compute_base_xp(call_xp: int, settled_good: int, total: int) -> int:
	if total <= 0:
		return call_xp
	if settled_good <= 0:
		return 0
	return roundi(float(call_xp) * float(mini(settled_good, total)) / float(total))


## Flat XP bonus ids of a call (RankSystem.add_bonus_xp, one entry per +/-): &"shot_prevented"
## (+100), &"life_saved" (+150), &"civilian_hurt" (-200), &"unjustified_shot" (-100).
## An armed suspect who gave up while nobody fired counts as a shot prevented (once per suspect).
static func get_bonus_ids(dispatch_call: DispatchCall) -> Array[StringName]:
	var ids: Array[StringName] = []
	var prevented: int = dispatch_call.get_incident_count(&"shot_prevented")
	if dispatch_call.get_incident_count(&"shot_fired") == 0:
		prevented += dispatch_call.surrendered_armed_count
	prevented = mini(prevented, maxi(dispatch_call.suspects_count, 1))
	for i: int in prevented:
		ids.append(&"shot_prevented")
	for kind: StringName in [&"life_saved", &"civilian_hurt", &"unjustified_shot"]:
		for i: int in dispatch_call.get_incident_count(kind):
			ids.append(kind)
	return ids


## Trust events of a call (CrimeSystem trust_event_deltas): a clean arrest +1, a fast response +1,
## a boy brought back to his club +2, harm prevented +2; a civilian hurt -5, a shot without danger -3.
static func get_trust_events(dispatch_call: DispatchCall, fast_response_s: float) -> Array[StringName]:
	var events: Array[StringName] = []
	var good: bool = dispatch_call.arrested_count + dispatch_call.talked_count > 0
	if good and dispatch_call.is_clean() and dispatch_call.arrested_count > 0:
		events.append(&"clean_arrest")
	if dispatch_call.response_s >= 0.0 and dispatch_call.response_s <= fast_response_s:
		events.append(&"fast_response")
	if dispatch_call.talked_count > dispatch_call.talk_trust_given:
		events.append(&"youth_club_activity")
	if dispatch_call.get_incident_count(&"life_saved") > 0 or get_bonus_ids(dispatch_call).has(&"shot_prevented"):
		events.append(&"harm_prevented")
	if good or dispatch_call.suspects_count == 0:
		for event_id: StringName in dispatch_call.solved_trust:
			if not events.has(event_id):
				events.append(event_id)
	for i: int in dispatch_call.get_incident_count(&"civilian_hurt"):
		events.append(&"pedestrian_hit")
	for i: int in dispatch_call.get_incident_count(&"unjustified_shot"):
		events.append(&"unjustified_shot")
	return events


## What a finished call pays: {base_xp, clean, self_transport, bonus_ids, money, crime_drop (bool:
## apply the call's crime progress), trust_events}. Nothing is paid here. "Clean" needs an arrest
## (talking to a boy is not one, and a call with no suspects has none).
static func plan(dispatch_call: DispatchCall, fast_response_s: float) -> Dictionary:
	var good: int = dispatch_call.arrested_count + dispatch_call.talked_count
	var resolved: bool = good > 0 or dispatch_call.suspects_count == 0
	var clean: bool = resolved and dispatch_call.arrested_count > 0 and dispatch_call.is_clean()
	return {
		"base_xp": compute_base_xp(dispatch_call.xp, good, dispatch_call.suspects_count) if resolved else 0,
		"clean": clean,
		"self_transport": resolved and dispatch_call.self_transport and dispatch_call.arrested_count > 0,
		"bonus_ids": get_bonus_ids(dispatch_call),
		"money": dispatch_call.money if resolved else 0,
		"crime_drop": resolved,
		"trust_events": get_trust_events(dispatch_call, fast_response_s),
	}


## XP the plan is worth with the bonuses (for the result card), without RankSystem's floor at 0.
## [param clean_bonus] / [param transport_bonus] are the RankSystem table fractions (0.5 / 0.25) and
## [param flat_bonuses] its flat values by id.
static func compute_total_xp(plan_data: Dictionary, clean_bonus: float, transport_bonus: float, flat_bonuses: Dictionary) -> int:
	var base_xp: int = int(plan_data.get("base_xp", 0))
	var factor: float = 1.0
	if bool(plan_data.get("clean", false)):
		factor += clean_bonus
	if bool(plan_data.get("self_transport", false)):
		factor += transport_bonus
	var total: int = roundi(float(base_xp) * factor) if base_xp > 0 else 0
	for bonus_id: StringName in plan_data.get("bonus_ids", []) as Array:
		total += int(flat_bonuses.get(bonus_id, 0))
	return total
