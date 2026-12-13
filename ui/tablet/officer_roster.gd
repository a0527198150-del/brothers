class_name OfficerRoster
extends RefCounted
## The station's officers beyond the two partners, as the tablet's officers tab shows them (partD, recruiting
## and training officers): free officers that arrive with a rank, officers recruited for $2,000 (they arrive the next morning),
## a $100 daily wage each (EconomySystem pays it for paid_officers), and hospital days.
## Interim data owner until an officers system exists: the list lives in the GameState flag
## FLAG_ID (saved with the game by SaveSystem's GameState section). Names are boys'/men's first names and
## family names from localization keys (TABLET_OFFICER_FIRST_* / TABLET_OFFICER_LAST_*).

const FLAG_ID: StringName = &"tablet_officer_roster"
const STATE_VERSION: int = 1
const RECRUIT_ITEM: StringName = &"officer_recruit"
const SOURCE_FREE: String = "free"
const SOURCE_RECRUIT: String = "recruit"
## Number of first-name and family-name keys (TABLET_OFFICER_FIRST_1.., TABLET_OFFICER_LAST_1..).
const FIRST_NAME_COUNT: int = 16
const LAST_NAME_COUNT: int = 12
## Radio unit number of the first officer (patrol 11, TABLET_OFFICER_UNIT); the next ones count up.
const FIRST_UNIT_NUMBER: int = 11
## Status ids shown on the card.
const STATUS_ON_DUTY: StringName = &"on_duty"
const STATUS_ARRIVING: StringName = &"arriving"
const STATUS_HOSPITAL: StringName = &"hospital"

## Officer entries: {"id", "first", "last", "unit", "source", "joined_day", "arrives_day", "hospital_until_day"}.
var officers: Array[Dictionary] = []
var next_id: int = 1


## Loads the roster from GameState (empty on a new game).
static func load_from_game_state() -> OfficerRoster:
	var roster: OfficerRoster = OfficerRoster.new()
	var saved: Variant = GameState.get_flag(FLAG_ID, {})
	if saved is Dictionary:
		roster.apply_state(saved as Dictionary)
	return roster


## Writes the roster into GameState (it is saved with the game).
func store_to_game_state() -> void:
	GameState.set_flag(FLAG_ID, get_state())


## JSON-safe copy of the roster.
func get_state() -> Dictionary:
	var list: Array = []
	for officer: Dictionary in officers:
		list.append(officer.duplicate())
	return {"state_version": STATE_VERSION, "next_id": next_id, "officers": list}


## Restores what get_state() returned (numbers may come back from JSON as floats).
func apply_state(state: Dictionary) -> void:
	officers.clear()
	next_id = maxi(1, type_convert(state.get("next_id", 1), TYPE_INT))
	var list: Variant = state.get("officers", [])
	if not list is Array:
		return
	for item: Variant in list as Array:
		if not item is Dictionary:
			continue
		var source: Dictionary = item
		officers.append({
			"id": type_convert(source.get("id", 0), TYPE_INT),
			"first": type_convert(source.get("first", 1), TYPE_INT),
			"last": type_convert(source.get("last", 1), TYPE_INT),
			"unit": type_convert(source.get("unit", FIRST_UNIT_NUMBER), TYPE_INT),
			"source": str(source.get("source", SOURCE_RECRUIT)),
			"joined_day": type_convert(source.get("joined_day", 1), TYPE_INT),
			"arrives_day": type_convert(source.get("arrives_day", 1), TYPE_INT),
			"hospital_until_day": type_convert(source.get("hospital_until_day", 0), TYPE_INT),
		})


## All officers (the partners are not in the list).
func count() -> int:
	return officers.size()


## Officers that came for free with a rank.
func count_free() -> int:
	return officers.filter(func(o: Dictionary) -> bool: return o["source"] == SOURCE_FREE).size()


## Officers recruited with money.
func count_recruited() -> int:
	return officers.filter(func(o: Dictionary) -> bool: return o["source"] == SOURCE_RECRUIT).size()


## Adds the free officers that the ranks up to [param rank_number] give (partD), up to the quota.
## Returns how many joined now.
func sync_free_officers(rank_number: int, day: int) -> int:
	var cap: int = RankSystem.get_officer_cap(rank_number)
	var wanted: int = mini(TabletModel.free_officers_through(rank_number), cap)
	var added: int = 0
	while count_free() < wanted and count() < cap:
		_add(SOURCE_FREE, day, day)
		added += 1
	return added


## Why a recruit is refused now (&"" = allowed): &"no_quota_yet", &"quota_full" or an EconomySystem purchase reason.
func get_recruit_block_reason(rank_number: int) -> StringName:
	var cap: int = RankSystem.get_officer_cap(rank_number)
	if cap <= 0:
		return TabletModel.RECRUIT_NO_QUOTA
	if count() >= cap:
		return TabletModel.RECRUIT_QUOTA_FULL
	return EconomySystem.get_purchase_block_reason(RECRUIT_ITEM)


## Recruits one officer: pays $2,000 from the station fund (EconomySystem item officer_recruit); he arrives
## the next morning. Returns the new entry, or {} when refused.
func recruit(rank_number: int, day: int) -> Dictionary:
	if get_recruit_block_reason(rank_number) != &"":
		return {}
	if not EconomySystem.purchase(RECRUIT_ITEM):
		return {}
	var entry: Dictionary = _add(SOURCE_RECRUIT, day, day + 1)
	return entry


## Puts officer [param officer_id] in hospital for [param days] game days from [param day] (partD: light 1,
## hurt 3, badly hurt 7; the station clinic shortens it – the caller passes the final number).
func send_to_hospital(officer_id: int, days: int, day: int) -> void:
	for officer: Dictionary in officers:
		if int(officer["id"]) == officer_id:
			officer["hospital_until_day"] = day + maxi(days, 0)


## Status id of an officer on game day [param day].
static func get_status(officer: Dictionary, day: int) -> StringName:
	if int(officer.get("hospital_until_day", 0)) > day:
		return STATUS_HOSPITAL
	if int(officer.get("arrives_day", 0)) > day:
		return STATUS_ARRIVING
	return STATUS_ON_DUTY


## Game days left in hospital (0 when not there).
static func get_hospital_days_left(officer: Dictionary, day: int) -> int:
	return maxi(int(officer.get("hospital_until_day", 0)) - day, 0)


## Translation keys of an officer's first and family name.
static func get_name_keys(officer: Dictionary) -> Array[String]:
	return ["TABLET_OFFICER_FIRST_%d" % int(officer.get("first", 1)), "TABLET_OFFICER_LAST_%d" % int(officer.get("last", 1))]


## Officers on the payroll ($100 a day each; partners are paid by the city).
func count_paid() -> int:
	return count()


## Tells EconomySystem how many officers it pays wages for.
func sync_payroll() -> void:
	EconomySystem.paid_officers = count_paid()


func _add(source: String, day: int, arrives_day: int) -> Dictionary:
	var id: int = next_id
	next_id += 1
	var names: Vector2i = _pick_names(id)
	var entry: Dictionary = {"id": id, "first": names.x, "last": names.y, "unit": FIRST_UNIT_NUMBER + id - 1,
		"source": source, "joined_day": day, "arrives_day": arrives_day, "hospital_until_day": 0}
	officers.append(entry)
	return entry


## First and family name numbers for officer [param id]: spread over the lists, never the same full name twice.
func _pick_names(id: int) -> Vector2i:
	for attempt: int in FIRST_NAME_COUNT * LAST_NAME_COUNT:
		var first: int = ((id - 1) * 7 + attempt) % FIRST_NAME_COUNT + 1
		var last: int = ((id - 1) * 5 + attempt * 3) % LAST_NAME_COUNT + 1
		var taken: bool = false
		for officer: Dictionary in officers:
			if int(officer["first"]) == first and int(officer["last"]) == last:
				taken = true
				break
		if not taken:
			return Vector2i(first, last)
	return Vector2i(1, 1)
