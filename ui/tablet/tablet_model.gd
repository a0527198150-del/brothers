class_name TabletModel
extends RefCounted
## What the tablet tabs show, built from the autoloads (RankSystem, EconomySystem, CrimeSystem, MissionManager,
## CameraSystem, GameState). Pure reads: nothing here changes game state. The tabs and the tests use it.

## Tab ids, in the order of the tab buttons (right side, top to bottom).
const TAB_MAP: StringName = &"map"
const TAB_MISSIONS: StringName = &"missions"
const TAB_RANK: StringName = &"rank"
const TAB_SHOP: StringName = &"shop"
const TAB_OFFICERS: StringName = &"officers"
const TAB_DISTRICTS: StringName = &"districts"
const TAB_CAMERAS: StringName = &"cameras"
const TAB_RADIO: StringName = &"radio"
const TAB_CALLS: StringName = &"calls"
const TAB_BOARD: StringName = &"board"
const TAB_SUSPECTS: StringName = &"suspects"
const TAB_STATION: StringName = &"station"
const TAB_SPIES: StringName = &"spies"
const TAB_MESSAGES: StringName = &"messages"
const TAB_STATS: StringName = &"stats"
const TAB_GUIDE: StringName = &"guide"
const TAB_SETTINGS: StringName = &"settings"
## Order of the buttons (top to bottom), of the digit keys and of LB / RB.
const TAB_IDS: Array[StringName] = [TAB_MAP, TAB_MISSIONS, TAB_CALLS, TAB_BOARD, TAB_SUSPECTS, TAB_OFFICERS,
		TAB_STATION, TAB_SHOP, TAB_DISTRICTS, TAB_CAMERAS, TAB_SPIES, TAB_MESSAGES, TAB_RANK, TAB_STATS, TAB_RADIO,
		TAB_GUIDE, TAB_SETTINGS]

## Shop sections: id -> categories of EconomySystem items (services such as cameras, tow and recruits are
## bought where they are used, not in the shop list).
const SHOP_SECTIONS: Array[Dictionary] = [
	{"id": &"equipment", "key": "TABLET_SHOP_SECTION_EQUIPMENT", "categories": [&"equipment", &"ammo", &"weapon_upgrade"]},
	{"id": &"vehicles", "key": "TABLET_SHOP_SECTION_VEHICLES", "categories": [&"vehicle"]},
	{"id": &"rooms", "key": "TABLET_SHOP_SECTION_ROOMS", "categories": [&"room"]},
	{"id": &"personal", "key": "TABLET_SHOP_SECTION_PERSONAL", "categories": [&"uniform", &"housing", &"private_car", &"treat"]},
]
## Donation buttons (personal -> station), in dollars.
const DONATION_STEPS: Array[int] = [100, 500, 1000]

## Recruit refusals of the tablet itself (the rest are EconomySystem purchase reasons).
const RECRUIT_NO_QUOTA: StringName = &"no_quota_yet"
const RECRUIT_QUOTA_FULL: StringName = &"quota_full"

## Cameras tab locks.
const CAMERAS_LOCK_NO_ROOM: StringName = &"no_room"
const CAMERAS_LOCK_SPEED: StringName = &"speed"
const CAMERA_ROOM_ITEM: StringName = &"camera_room"


# --- Rank -------------------------------------------------------------------------------------------------

## Rank, XP and the next rank: {"rank", "name_key", "xp", "rank_xp", "next_rank", "next_name_key",
## "next_xp", "xp_to_next", "progress", "is_max", "next_unlock_keys": Array[String]}.
static func rank_info() -> Dictionary:
	var rank: int = RankSystem.rank
	var max_rank: int = RankSystem.get_max_rank()
	var is_max: bool = rank >= max_rank
	var next_rank: int = mini(rank + 1, max_rank)
	var unlock_keys: Array[String] = []
	if not is_max:
		for unlock_id: StringName in RankSystem.get_unlocks_for_rank(next_rank):
			unlock_keys.append(RankSystem.get_unlock_name_key(unlock_id))
	return {
		"rank": rank,
		"name_key": RankSystem.get_rank_name_key(rank),
		"xp": RankSystem.xp,
		"rank_xp": RankSystem.get_xp_required(rank),
		"next_rank": next_rank,
		"next_name_key": RankSystem.get_rank_name_key(next_rank),
		"next_xp": RankSystem.get_xp_required(next_rank),
		"xp_to_next": RankSystem.get_xp_to_next_rank(),
		"progress": RankSystem.get_progress_to_next_rank(),
		"is_max": is_max,
		"next_unlock_keys": unlock_keys,
	}


# --- Officers ---------------------------------------------------------------------------------------------

## Free officers that every rank up to [param rank_number] gives together (partD quota table).
static func free_officers_through(rank_number: int) -> int:
	var total: int = 0
	for r: int in range(1, rank_number + 1):
		total += RankSystem.get_free_officers_at(r)
	return total


## Officer quota at [param rank_number] with [param officer_count] officers on the roster:
## {"cap", "officers", "open", "free_total"}.
static func officer_quota(rank_number: int, officer_count: int) -> Dictionary:
	var cap: int = RankSystem.get_officer_cap(rank_number)
	return {"cap": cap, "officers": officer_count, "open": maxi(cap - officer_count, 0),
		"free_total": mini(free_officers_through(rank_number), cap)}


## First rank whose quota is above 0 (rank 4 in partD), or 0 when none.
static func first_rank_with_quota() -> int:
	for r: int in range(1, RankSystem.get_max_rank() + 1):
		if RankSystem.get_officer_cap(r) > 0:
			return r
	return 0


## Translation key of a recruit refusal.
static func recruit_block_key(reason: StringName) -> String:
	match reason:
		RECRUIT_NO_QUOTA:
			return "TABLET_RECRUIT_NO_QUOTA"
		RECRUIT_QUOTA_FULL:
			return "TABLET_RECRUIT_QUOTA_FULL"
	return EconomySystem.get_purchase_fail_key(reason)


# --- Shop -------------------------------------------------------------------------------------------------

## Items of shop section [param section_id] in table order.
static func shop_items(section_id: StringName) -> Array[ShopItemData]:
	var result: Array[ShopItemData] = []
	for section: Dictionary in SHOP_SECTIONS:
		if section["id"] != section_id:
			continue
		for category: StringName in section["categories"]:
			result.append_array(EconomySystem.get_items_in_category(category))
	return result


## One shop row: {"item_id", "name_key", "price", "wallet", "rank_required", "given", "owned", "repeatable",
## "reason" (&"" = can buy now), "rank_locked"}.
static func shop_item_state(item: ShopItemData) -> Dictionary:
	var reason: StringName = EconomySystem.get_purchase_block_reason(item.item_id)
	return {
		"item_id": item.item_id,
		"name_key": item.name_key,
		"price": item.price,
		"wallet": item.wallet,
		"rank_required": item.rank_required,
		"given": item.given,
		"owned": EconomySystem.get_owned_count(item.item_id),
		"repeatable": item.repeatable,
		"reason": reason,
		"rank_locked": reason == &"rank_too_low",
		"required_item": item.required_item,
	}


## The rows of a shop section in the order the tab shows them: what can still be bought (now or at a
## later rank) first, in the data's order, and what the station already has at the end.
static func shop_rows(section_id: StringName) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var done_rows: Array[Dictionary] = []
	for item: ShopItemData in shop_items(section_id):
		var state: Dictionary = shop_item_state(item)
		if is_shop_row_done(state):
			done_rows.append(state)
		else:
			rows.append(state)
	rows.append_array(done_rows)
	return rows


## True when a shop row is finished: owned (bought or handed out) and not sold again.
static func is_shop_row_done(state: Dictionary) -> bool:
	return int(state.get("owned", 0)) > 0 and not bool(state.get("repeatable", false))


## The line under a shop row that says why it cannot be bought (already translated; "" when it can).
static func shop_lock_text(state: Dictionary) -> String:
	var reason: StringName = state.get("reason", &"")
	if reason == &"":
		return ""
	if reason == &"rank_too_low":
		var rank_number: int = int(state.get("rank_required", 1))
		return TranslationServer.translate("TABLET_SHOP_LOCK_RANK").format({
			"rank": TabletText.number_ltr(rank_number),
			"name": TranslationServer.translate(RankSystem.get_rank_name_key(rank_number))})
	if reason == &"item_required":
		# Name what is missing (the armory before pepper spray and the taser...), not just "the step before".
		var required: ShopItemData = EconomySystem.get_item(state.get("required_item", &"") as StringName)
		if required != null:
			return TranslationServer.translate("TABLET_SHOP_LOCK_ITEM").format({
				"name": TranslationServer.translate(required.name_key)})
	return TranslationServer.translate(EconomySystem.get_purchase_fail_key(reason))


## True when the station fund is in debt (partF / CLAUDE.md §7.5: no purchases, debt up to the limit).
static func is_station_in_debt() -> bool:
	return EconomySystem.station_funds < 0


## Daily wages of [param officer_count] officers (partners not paid by the station).
static func daily_wages(officer_count: int) -> int:
	return officer_count * EconomySystem.config.officer_daily_wage


## Donation amounts the player can give now (those not above the personal wallet).
static func donation_options() -> Array[int]:
	var result: Array[int] = []
	for amount: int in DONATION_STEPS:
		if amount <= EconomySystem.personal_funds:
			result.append(amount)
	return result


# --- Districts --------------------------------------------------------------------------------------------

## One row per district: {"index", "name_key", "crime", "trust", "tier", "tier_key", "tier_color",
## "trust_tier_key", "floor" (crime floor now: 35 while the head is free), "boss_free", "open", "cleaned"}.
static func district_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for d: int in Constants.DISTRICT_COUNT:
		rows.append(district_row(d))
	return rows


## One district's row (see district_rows()).
static func district_row(d: int) -> Dictionary:
	var tier: int = CrimeSystem.get_tier(d)
	var data: DistrictData = CrimeSystem.get_district_data(d)
	return {
		"index": d,
		"name_key": CrimeSystem.get_district_name_key(d),
		"crime": CrimeSystem.get_crime(d),
		"trust": CrimeSystem.get_trust(d),
		"tier": tier,
		"tier_key": CrimeSystem.get_tier_name_key(tier),
		"tier_color": CrimeSystem.get_tier_color(tier),
		"trust_tier_key": CrimeSystem.get_trust_tier_name_key(CrimeSystem.get_trust_tier(d)),
		"floor": CrimeSystem.get_crime_min(d),
		"boss_free": CrimeSystem.boss_free[d] if d < CrimeSystem.boss_free.size() else true,
		"open": is_district_open(d),
		"cleaned": CrimeSystem.cleaned[d] if d < CrimeSystem.cleaned.size() else false,
		"opens_in_chapter": data.opens_in_chapter if data != null else 0,
	}


## True when the story has reached district [param d] (GameState.chapter >= its opening chapter).
static func is_district_open(d: int) -> bool:
	var data: DistrictData = CrimeSystem.get_district_data(d)
	if data == null:
		return false
	return GameState.chapter >= data.opens_in_chapter


## The number shown for a crime value (rounded up, so 0.5 never shows as "0" = clean).
static func crime_display_value(value: float) -> int:
	return ceili(value - 0.0001) if value > 0.0 else 0


# --- Missions ---------------------------------------------------------------------------------------------

## {"active": StringName (&"" when none), "available": Array[StringName], "completed": Array[StringName]}
## in story order, then the side, spy and partner missions.
static func mission_lists() -> Dictionary:
	var available: Array[StringName] = []
	var completed: Array[StringName] = []
	var ids: Array[StringName] = MissionManager.get_mission_ids()
	for kind: StringName in [MissionCatalog.KIND_SIDE, MissionCatalog.KIND_SPY, MissionCatalog.KIND_PARTNER]:
		ids.append_array(MissionManager.get_mission_ids_of(kind))
	for mission_id: StringName in ids:
		if MissionManager.is_completed(mission_id):
			completed.append(mission_id)
		elif mission_id != MissionManager.active_mission_id and MissionManager.is_available(mission_id):
			available.append(mission_id)
	return {"active": MissionManager.active_mission_id, "available": available, "completed": completed}


## Translation key of the best grade of [param mission_id] ("" when it was never finished).
static func mission_grade_key(mission_id: StringName) -> String:
	if not MissionManager.best_grades.has(mission_id):
		return ""
	return EconomySystem.get_grade_name_key(StringName(str(MissionManager.best_grades[mission_id])))


# --- Cameras ----------------------------------------------------------------------------------------------

## Why the cameras tab is closed now: CAMERAS_LOCK_NO_ROOM (no camera room yet, rank 12 + $30,000),
## CAMERAS_LOCK_SPEED (in a vehicle above the limit), or &"" when it works.
static func cameras_lock(in_vehicle: bool, speed_kmh: float, limit_kmh: float) -> StringName:
	if not CameraSystem.has_camera_room():
		return CAMERAS_LOCK_NO_ROOM
	if TabletSpeedLock.is_too_fast(in_vehicle, speed_kmh, limit_kmh):
		return CAMERAS_LOCK_SPEED
	return &""


## Rank and price of the camera room (for the locked explanation): {"rank", "price"}.
static func camera_room_terms() -> Dictionary:
	var item: ShopItemData = EconomySystem.get_item(CAMERA_ROOM_ITEM)
	if item == null:
		return {"rank": 0, "price": 0}
	return {"rank": item.rank_required, "price": item.price}


## Camera counts of district [param d]: {"installed", "broken", "points"}.
static func camera_counts(d: int) -> Dictionary:
	var installed: int = 0
	var broken: int = 0
	var ids: Array[StringName] = CameraSystem.get_district_point_ids(d)
	for camera_id: StringName in ids:
		var state: StringName = CameraSystem.get_state(camera_id)
		if state == CameraSystem.STATE_INSTALLED:
			installed += 1
		elif state == CameraSystem.STATE_BROKEN:
			broken += 1
	return {"installed": installed, "broken": broken, "points": ids.size()}
