class_name PartnerBond
extends RefCounted
## Trust of the two partners (partB §2: 0-100, starts at 50), what it changes, who comes along with the player, and the
## little bandage after a hit. Shared by the game: PartnerBond.shared().add_event(&"rafi", &"clean_arrest").
## Trust never makes a partner leave; below 30 he answers slowly and coldly, from 60 he is quick, covers without a
## command and shoots 10% better, from 85 he offers ways and golden hints by himself. Saved in section "partners".

signal trust_changed(partner_id: StringName, value: int, delta: int)
signal tier_changed(partner_id: StringName, tier: int)
signal companions_changed

const PARTNERS: Array[StringName] = [&"rafi", &"meir"]
const TIER_COLD: int = 0
const TIER_NORMAL: int = 1
const TIER_CLOSE: int = 2
const TIER_BROTHERS: int = 3
const ALL_EVENTS_TO: StringName = &"partners"
## Reaction before he starts to move after an order (real seconds) by trust tier (partB: a second and a half when cold).
const REACTION_S: Array[float] = [1.5, 0.6, 0.25, 0.15]
const ACCURACY_BONUS: Array[float] = [0.0, 0.0, 0.1, 0.1]
## Officer rank ladder: the partners are two ranks under the player.
const RANKS_BELOW_PLAYER: int = 2

static var _shared: PartnerBond = null

var cfg: OfficerConfig = OfficerConfig.shared()
var trust: Dictionary = {}
## Who comes along (the other one works at the station).
var companions: Array[StringName] = []
## Until this day he wears the little bandage (0 = none).
var bandage_until: Dictionary = {}
var praised_hour: Dictionary = {}


static func shared() -> PartnerBond:
	if _shared == null:
		_shared = PartnerBond.new()
	return _shared


func _init() -> void:
	reset_state()


func reset_state() -> void:
	for id: StringName in PARTNERS:
		trust[id] = cfg.trust_start
		bandage_until[id] = 0
		praised_hour[id] = -999
	companions = PARTNERS.duplicate()
	companions_changed.emit()


func get_trust(partner_id: StringName) -> int:
	return int(trust.get(partner_id, cfg.trust_start))


## 0 cold (0-29), 1 normal (30-59), 2 close (60-84), 3 brothers (85-100).
func get_tier(partner_id: StringName) -> int:
	return tier_for(get_trust(partner_id))


func tier_for(value: int) -> int:
	var tier: int = 0
	for i: int in cfg.trust_tiers.size():
		if value >= cfg.trust_tiers[i]:
			tier = i
	return tier


## Applies a trust event of OfficerConfig.trust_events to one partner, or to both with &"partners". Shooting during a
## crime or when fired on is no event (it never costs trust).
func add_event(partner_id: StringName, event_id: StringName) -> void:
	if not cfg.trust_events.has(event_id):
		push_warning("PartnerBond: unknown trust event %s" % event_id)
		return
	change(partner_id, int(cfg.trust_events[event_id]))


func change(partner_id: StringName, delta: int) -> void:
	if partner_id == ALL_EVENTS_TO:
		for id: StringName in PARTNERS:
			change(id, delta)
		return
	if not trust.has(partner_id) or delta == 0:
		return
	var before: int = get_trust(partner_id)
	var after: int = clampi(before + delta, 0, 100)
	if after == before:
		return
	trust[partner_id] = after
	trust_changed.emit(partner_id, after, after - before)
	if tier_for(after) != tier_for(before):
		tier_changed.emit(partner_id, tier_for(after))


## The partners argue about the way (Rafi: wait for the cameras; Meir: break in now) and the player chose one: +2 for
## him, nothing lost for the other.
func choose_advice(partner_id: StringName) -> void:
	add_event(partner_id, &"good_advice")


func reaction_time(partner_id: StringName) -> float:
	return REACTION_S[get_tier(partner_id)]


func accuracy_bonus(partner_id: StringName) -> float:
	return ACCURACY_BONUS[get_tier(partner_id)]


## From 60 he covers you without a command.
func covers_by_himself(partner_id: StringName) -> bool:
	return get_tier(partner_id) >= TIER_CLOSE


## From 85 he offers ways and hints by himself.
func gives_golden_hints(partner_id: StringName) -> bool:
	return get_tier(partner_id) >= TIER_BROTHERS


## Rank of the partners on the ladder.
func get_partner_rank() -> int:
	return maxi(RankSystem.rank - RANKS_BELOW_PLAYER, 1)


## Who comes along: &"both", &"rafi", &"meir" or &"none" (tablet, officers tab).
func set_companions(choice: StringName) -> void:
	var next: Array[StringName] = []
	match choice:
		&"both":
			next = PARTNERS.duplicate()
		&"rafi", &"meir":
			next.append(choice)
	if next != companions:
		companions = next
		companions_changed.emit()


func get_companion_choice() -> StringName:
	if companions.size() == PARTNERS.size():
		return &"both"
	return companions[0] if companions.size() == 1 else &"none"


func comes_along(partner_id: StringName) -> bool:
	return companions.has(partner_id)


## He was hit in a fight: a short check at Dr. Levi's after it, and a small bandage until the morning.
func note_hit(partner_id: StringName) -> void:
	bandage_until[partner_id] = TimeWeather.day + 1


func wears_bandage(partner_id: StringName) -> bool:
	var until: int = int(bandage_until.get(partner_id, 0))
	return TimeWeather.day < until or (TimeWeather.day == until and TimeWeather.hour < 7.0)


## "Well done": at most once a game hour.
func praise(partner_id: StringName) -> bool:
	var hour: int = TimeWeather.day * 24 + floori(TimeWeather.hour)
	if hour - int(praised_hour.get(partner_id, -999)) < 1:
		return false
	praised_hour[partner_id] = hour
	add_event(partner_id, &"praise")
	return true


static func tier_name_key(tier: int) -> String:
	return "OFF_TRUST_TIER_%d" % tier


func get_save_state() -> Dictionary:
	var trust_map: Dictionary = {}
	var bandage_map: Dictionary = {}
	for id: StringName in PARTNERS:
		trust_map[String(id)] = get_trust(id)
		bandage_map[String(id)] = int(bandage_until.get(id, 0))
	return {"trust": trust_map, "companions": String(get_companion_choice()), "bandage": bandage_map}


func apply_save_state(state: Dictionary) -> void:
	reset_state()
	var trust_map: Dictionary = state.get("trust", {}) as Dictionary
	var bandage_map: Dictionary = state.get("bandage", {}) as Dictionary
	for id: StringName in PARTNERS:
		trust[id] = clampi(int(trust_map.get(String(id), cfg.trust_start)), 0, 100)
		bandage_until[id] = int(bandage_map.get(String(id), 0))
	set_companions(StringName(str(state.get("companions", "both"))))
