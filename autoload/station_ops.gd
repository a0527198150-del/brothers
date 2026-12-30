extends Node
## StationOps (autoload): everything about running the station that is not money, rank or crime itself - rooms and
## their building time, the vehicles of the yard, the player's clothes and home, messages, mood, visitors,
## arrested men, statistics, hot spots, trophies. Data only (no world nodes); the models are in core/station/.
## The screens (ui/station/), the tablet and the world link (world/station/) read and call it.

## A line for the player on the screen: text key and args.
signal notice(text_key: String, args: Dictionary)
## A trophy was earned.
signal trophy_earned(trophy_id: StringName)
signal state_loaded

const STATE_VERSION: int = 1
const TICK_S: float = 0.5
const TROPHIES_PATH: String = "res://data/station/trophies.json"
const HELICOPTER_WEEK_DAYS: int = 7
const COURT_HOUR: int = 9
const REST_STEP_H: float = 0.5
const REST_TARGETS: Array[float] = [7.0, 20.0]
const HEADQUARTERS_MISSION: StringName = &"m_5_10"
const BLOCK_BUILDING: StringName = &"item_building"
const BLOCK_NO_PARKING: StringName = &"no_parking"
const BLOCK_ONCE_A_DAY: StringName = &"once_a_day"
const BLOCK_CLUB_POINTS: StringName = &"club_points"
const PASTRY_TRUST: float = 1.0
const SUBSTATION_HOUR: int = 0

var rooms: StationRooms = StationRooms.new()
var ledger: StationLedger = StationLedger.new()
var fleet: StationFleet = StationFleet.new()
var wardrobe: PlayerWardrobe = PlayerWardrobe.new()
var inbox: StationInbox = StationInbox.new()
var mood: StationMood = StationMood.new()
var visitors: StationVisitors = StationVisitors.new()
var booking: BookingOffice = BookingOffice.new()
var stats: RecordBook = RecordBook.new()
var city: CityChange = CityChange.new()
var camera_crew: CameraCrew = CameraCrew.new()
var form: PlayerForm = PlayerForm.new()
## Trophies already shown to the player.
var trophies_seen: Array[StringName] = []
## False in tests that move the clock by hand.
var processing_enabled: bool = true

var _tick_left_s: float = 0.0


func _ready() -> void:
	EconomySystem.purchase_guards.append(get_extra_block)
	EconomySystem.purchase_made.connect(_on_purchase_made)
	EconomySystem.income_received.connect(func(wallet: StringName, amount: int, source: StringName) -> void: ledger.add(wallet, amount, _ledger_source(source)))
	EconomySystem.expense_paid.connect(_on_expense_paid)
	EconomySystem.salary_paid.connect(func(amount: int, _day: int) -> void: notice.emit("NOTICE_SALARY", {"amount": TabletText.money_ltr(amount)}))
	EconomySystem.station_debt_over_limit.connect(_on_debt_over_limit)
	TimeWeather.hour_changed.connect(_on_hour_changed)
	TimeWeather.day_changed.connect(_on_day_changed)
	MissionManager.mission_completed.connect(_on_mission_completed)
	RankSystem.rank_up.connect(_on_rank_up)
	CrimeSystem.boss_arrested.connect(func(_boss_id: StringName) -> void: _check_story.call_deferred())
	CrimeSystem.district_cleaned.connect(_on_district_cleaned)
	CameraSystem.camera_repaired.connect(func(_id: StringName, _paid: int) -> void: stats.add(&"cameras_repaired"))
	CameraSystem.plate_read.connect(func(_id: StringName, _plate: String, sharp: bool) -> void:
		if sharp:
			stats.add(&"plates_read"))
	ledger.weekly_report_ready.connect(_on_weekly_report)
	rooms.room_built.connect(_on_room_built)
	fleet.job_done.connect(_on_fleet_job_done)
	booking.sent_to_jail.connect(func(_ids: Array[int]) -> void: inbox.check_story(&"cells_full"))
	booking.record_added.connect(_on_arrest_recorded)
	booking.booked.connect(_on_booked)
	booking.suspect_returned.connect(_on_suspect_returned)
	stats.stat_changed.connect(func(_stat: StringName, _value: int) -> void: check_trophies())
	city.hot_spot_cleaned.connect(func(_spot: StringName, _district: int) -> void: stats.add(&"hot_spots"))
	camera_crew.job_done.connect(_on_camera_job_done)
	camera_crew.job_failed.connect(func(camera_id: StringName, reason: StringName) -> void:
		notice.emit("NOTICE_CAMERA_CREW_FAILED", {"camera": CameraSystem.get_screen_name(camera_id), "reason": tr(CameraSystem.get_block_reason_key(reason))}))
	RadioSystem.unit_info[CameraWatcher.UNIT] = {"call_sign_key": "CAM_WATCHER_CALL_SIGN", "name_key": "CAM_WATCHER_CALL_SIGN", "kind": &"watcher", "pitch": 1.0, "radio_unit": false}
	visitors.plan_day(TimeWeather.day)


func _process(delta: float) -> void:
	if not processing_enabled:
		return
	_tick_left_s -= delta
	if _tick_left_s <= 0.0:
		_tick_left_s = TICK_S
		tick()


## Looks at everything that waits for a time (also called twice a second by _process).
func tick() -> void:
	var now: float = StationData.now_hours()
	rooms.tick(now)
	fleet.tick(now)
	booking.tick(now)
	visitors.tick(now)
	inbox.deliver(now)
	camera_crew.tick(now)
	form.tick(now)


## Back to a new game.
func reset_state() -> void:
	apply_save_state({})


# --- buying ----------------------------------------------------------------------------------------

## What stands in the way of a purchase besides money, rank and story (a guard of EconomySystem).
func get_extra_block(item_id: StringName) -> StringName:
	var item: ShopItemData = EconomySystem.get_item(item_id)
	if item == null:
		return &""
	if item.required_item != &"" and rooms.is_building(item.required_item):
		return BLOCK_BUILDING
	if fleet.is_vehicle_item(item_id):
		return fleet.get_place_block(item_id, rooms.get_parking_capacity(), wardrobe.get_private_parking())
	if item.category == &"treat" and mood.had_treat_today(item_id):
		return BLOCK_ONCE_A_DAY
	if CaseFiles.spies.club_points < CaseFiles.spies.get_club_points_needed(item_id):
		return BLOCK_CLUB_POINTS
	return &""


## Buys an item. Returns the reason it was refused (&"" = bought).
func buy(item_id: StringName) -> StringName:
	var reason: StringName = EconomySystem.get_purchase_block_reason(item_id)
	if reason == &"" and not EconomySystem.purchase(item_id):
		return &"not_enough_money"
	return reason


## Gives the player's own money to the station.
func donate(amount: int) -> bool:
	if not EconomySystem.donate_to_station(amount):
		return false
	stats.add(&"donated", amount)
	return true


## The last receipt ({} = none).
func get_last_receipt() -> Dictionary:
	return ledger.receipts[0] if not ledger.receipts.is_empty() else {}


func _on_purchase_made(item_id: StringName, cost: int) -> void:
	var item: ShopItemData = EconomySystem.get_item(item_id)
	if item == null:
		return
	ledger.add_purchase(item, cost)
	if rooms.has_room(item_id):
		rooms.start_build(item_id)
	if fleet.is_vehicle_item(item_id):
		fleet.add_vehicle(item_id)
	if item.category == &"treat":
		mood.serve(item_id)
		if item_id == &"team_pastries":
			CrimeSystem.change_trust(1, PASTRY_TRUST)
	if wardrobe.get_slot(item_id) != PlayerWardrobe.NONE and not wardrobe.is_worn(item_id):
		wardrobe.wear(item_id)


func _on_expense_paid(wallet: StringName, amount: int, source: StringName) -> void:
	ledger.add(wallet, -amount, _ledger_source(source))


## Report lines: every mission is one line, everything unknown is "other".
func _ledger_source(source: StringName) -> StringName:
	var text: String = String(source)
	if text.begins_with("m_") or text.begins_with("s_") or text.begins_with("p_") or text.begins_with("spy_"):
		return &"missions"
	return source


# --- resting ---------------------------------------------------------------------------------------

## Why the player cannot rest now (&"" = he can): &"mission", &"suspect".
func get_rest_block() -> StringName:
	if MissionManager.has_active_mission():
		return &"mission"
	if not booking.get_in_stage(BookingOffice.STAGE_CAR).is_empty():
		return &"suspect"
	return &""


## Sleeps until the next 07:00 or 20:00. Every hour in between really passes (pay, court, building).
## Returns the hours that went by.
func rest_until(target_hour: float) -> float:
	if get_rest_block() != &"":
		return 0.0
	var hours: float = fposmod(target_hour - TimeWeather.hour, Constants.HOURS_PER_DAY)
	if hours < 0.05:
		hours = Constants.HOURS_PER_DAY
	var left: float = hours
	while left > 0.0001:
		var step: float = minf(left, REST_STEP_H)
		TimeWeather.advance_time(StationData.real_seconds(step))
		tick()
		left -= step
	form.sleep()
	return hours


## An hour of training in the gym. False when there is no gym, he trained today, or he cannot stay now.
func train_in_gym() -> bool:
	if get_rest_block() != &"" or not form.can_train():
		return false
	TimeWeather.advance_time(StationData.real_seconds(form.get_value("training_hours")))
	tick()
	return form.train()


# --- trophies and the photo ------------------------------------------------------------------------

## Every trophy: {"id", "kind", "earned"} in table order.
func get_trophies() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for row: Variant in StationData.list(StationData.read(TROPHIES_PATH).get("trophies", [])):
		var def: Dictionary = row
		result.append({"id": StringName(str(def["id"])), "kind": str(def["kind"]), "earned": StationData.is_met(StationData.dict(def["when"]), stats.values)})
	return result


## Medals on the uniform: ids of the earned trophies of kind "medal".
func get_medals() -> Array[StringName]:
	var result: Array[StringName] = []
	for trophy: Dictionary in get_trophies():
		if StationData.b(trophy["earned"]) and str(trophy["kind"]) == "medal":
			result.append(trophy["id"])
	return result


## The story of father's photo so far: text keys, oldest first (empty = not found yet).
func get_photo_story() -> Array[String]:
	var result: Array[String] = []
	for row: Variant in StationData.list(StationData.read(TROPHIES_PATH).get("father_photo", [])):
		if StationData.is_met(StationData.dict((row as Dictionary)["when"])):
			result.append(str((row as Dictionary)["text_key"]))
	return result


## Announces trophies that were just earned.
func check_trophies() -> void:
	for trophy: Dictionary in get_trophies():
		var id: StringName = trophy["id"]
		if StationData.b(trophy["earned"]) and not trophies_seen.has(id):
			trophies_seen.append(id)
			trophy_earned.emit(id)
			notice.emit("NOTICE_TROPHY", {"name_key": "TROPHY_" + String(id).to_upper()})


# --- clock -----------------------------------------------------------------------------------------

func _on_hour_changed(hour: int) -> void:
	tick()
	ledger.process_day(TimeWeather.day, TimeWeather.hour)
	if hour == COURT_HOUR:
		_hold_court()
	if hour == StationData.i(StationData.read("res://data/districts/neighbourhood.json").get("dawn_hour", 6)):
		city.at_dawn()


func _on_day_changed(day: int) -> void:
	booking.empty_cells(rooms.get_cell_capacity())
	city.note_day(day - 1)
	visitors.plan_day(day)
	if EconomySystem.station_funds < 0:
		mood.shift(StationMood.DEBT_PER_DAY, &"debt")
	for d: int in Constants.DISTRICT_COUNT:
		var change: float = rooms.get_daily_crime_change(d)
		if change < 0.0 and CrimeSystem.get_crime(d) > 0.0:
			CrimeSystem.change_crime(d, change)
	if EconomySystem.owns(&"helicopter") and day % HELICOPTER_WEEK_DAYS == 0:
		EconomySystem.pay_expense(EconomySystem.WALLET_STATION, EconomySystem.get_price(&"helicopter_maintenance"), &"helicopter_maintenance", true)
	_check_story()


func _on_debt_over_limit(debt: int) -> void:
	mood.shift(StationMood.DEBT_PER_DAY, &"debt")
	notice.emit("NOTICE_DEBT", {"amount": TabletText.money_ltr(debt)})


func _hold_court() -> void:
	var verdicts: Array[Dictionary] = booking.hold_court()
	if verdicts.is_empty():
		return
	var lines: Array = []
	for verdict: Dictionary in verdicts:
		stats.add(&"charged" if StationData.b(verdict["charged"]) else &"bailed")
		var record: Dictionary = booking.get_record(StationData.i(verdict["id"]))
		lines.append({"key": "MSG_COURT_CHARGED" if StationData.b(verdict["charged"]) else "MSG_COURT_BAIL",
			"args": {"name": booking.get_display_name(record), "reason_key": str(verdict["reason_key"])}})
	inbox.post(&"davies", "MSG_COURT", "MSG_COURT_BODY", {"count": verdicts.size()}, lines)


# --- events ----------------------------------------------------------------------------------------

func _check_story() -> void:
	inbox.check_story()
	check_trophies()


func _on_mission_completed(mission_id: StringName) -> void:
	stats.add(&"missions_done")
	if mission_id == HEADQUARTERS_MISSION:
		rooms.headquarters_open = true
	_check_story()


func _on_rank_up(new_rank: int) -> void:
	if StationMood.RANK_BONUS.has(new_rank):
		mood.shift(StationData.f(StationMood.RANK_BONUS[new_rank]), &"rank")
	wardrobe.changed.emit()
	_check_story()


func _on_district_cleaned(district: int) -> void:
	stats.add(&"districts_clean")
	city.queue_clean_morning(district)
	_check_story()


func _on_room_built(room_id: StringName) -> void:
	if StationMood.ROOM_BONUS.has(room_id):
		mood.shift(StationData.f(StationMood.ROOM_BONUS[room_id]), &"room")
	if room_id == &"youth_club":
		CrimeSystem.change_trust(0, StationData.f(rooms.get_effect("trust_south", 0.0)))
	if rooms.get_build_hours(room_id) > 0.0:
		notice.emit("NOTICE_ROOM_BUILT", {"name_key": "SHOP_" + String(room_id).to_upper()})
		RadioSystem.say(&"dispatch", "RADIO_ROOM_BUILT", RadioSystem.PRIORITY_CHATTER)


func _on_fleet_job_done(vehicle_id: int, kind: StringName) -> void:
	var vehicle: Dictionary = fleet.get_vehicle(vehicle_id)
	notice.emit("NOTICE_FLEET_" + String(kind).to_upper(), {"name": StationFleet.get_type_name(StringName(str(vehicle["type"]))), "side": StationData.i(vehicle["side"])})


func _on_camera_job_done(camera_id: StringName, repaired: bool) -> void:
	RadioSystem.say(&"dispatch", "CAM_CREW_REPAIRED" if repaired else "CAM_CREW_INSTALLED", RadioSystem.PRIORITY_NORMAL, {"camera": CameraSystem.get_screen_name(camera_id)})


func _on_arrest_recorded(record_id: int) -> void:
	stats.add_arrest(StationData.b(booking.get_record(record_id)["clean"]))


## Tells the books how clean an arrest was once the call or the mission is over.
func set_arrest_clean(record_id: int, clean: bool) -> void:
	var record: Dictionary = booking.get_record(record_id)
	if record.is_empty() or StationData.b(record["clean"]) == clean:
		return
	record["clean"] = clean
	if not clean:
		stats.undo_clean_arrest()
	booking.record_changed.emit(record_id)


## What the desk kept as evidence goes to the evidence store too (one piece of every kind).
func _on_booked(record_id: int) -> void:
	stats.add(&"booked")
	var record: Dictionary = booking.get_record(record_id)
	var kinds: Array[String] = []
	for item: Variant in StationData.list(record["tagged"]):
		var def_id: String = str(booking.get_item(str(item)).get("evidence_def", ""))
		if def_id == "" or kinds.has(def_id):
			continue
		kinds.append(def_id)
		CaseFiles.add_evidence(StringName(def_id), {"district": StationData.i(record["district"]), "record": record_id, "quality": 70})


func _on_suspect_returned(record_id: int) -> void:
	var record: Dictionary = booking.get_record(record_id)
	inbox.post(&"shalom", "MSG_RETURNED", "MSG_RETURNED_BODY", {"name": booking.get_display_name(record), "district_key": CrimeSystem.get_district_name_key(StationData.i(record["district"]))})


func _on_weekly_report(report: Dictionary) -> void:
	var lines: Array = []
	for part: String in ["income", "expense"]:
		var rows: Dictionary = report[part]
		if rows.is_empty():
			continue
		lines.append({"key": "LEDGER_HEAD_" + part.to_upper(), "args": {}})
		for source: Variant in rows:
			lines.append({"key": "LEDGER_LINE", "args": {"source_key": get_source_key(StringName(str(source))), "amount": TabletText.money_ltr(StationData.i(rows[source]))}})
	var net: int = StationData.i(report["net"])
	lines.append({"key": "LEDGER_NET", "args": {"amount": TabletText.money_ltr(net)}})
	inbox.post(&"city", "MSG_WEEKLY", "MSG_WEEKLY_BODY", {"from": StationData.i(report["from"]), "to": StationData.i(report["to"])}, lines)


## Text key of a ledger source ("LEDGER_OTHER" when it has no line of its own).
static func get_source_key(source: StringName) -> String:
	var key: String = "LEDGER_" + String(source).to_upper()
	return key if StationData.text(key) != key else "LEDGER_OTHER"


# --- save ------------------------------------------------------------------------------------------

func get_save_state() -> Dictionary:
	return {
		"state_version": STATE_VERSION, "rooms": rooms.get_state(), "ledger": ledger.get_state(), "fleet": fleet.get_state(), "wardrobe": wardrobe.get_state(),
		"inbox": inbox.get_state(), "mood": mood.get_state(), "visitors": visitors.get_state(), "booking": booking.get_state(), "stats": stats.get_state(),
		"city": city.get_state(), "camera_crew": camera_crew.get_state(), "form": form.get_state(), "trophies_seen": StationData.texts(trophies_seen),
	}


func apply_save_state(state: Dictionary) -> void:
	rooms.apply_state(StationData.dict(state.get("rooms", {})))
	ledger.apply_state(StationData.dict(state.get("ledger", {})))
	fleet.apply_state(StationData.dict(state.get("fleet", {})))
	wardrobe.apply_state(StationData.dict(state.get("wardrobe", {})))
	inbox.apply_state(StationData.dict(state.get("inbox", {})))
	mood.apply_state(StationData.dict(state.get("mood", {})))
	visitors.apply_state(StationData.dict(state.get("visitors", {})))
	booking.apply_state(StationData.dict(state.get("booking", {})))
	stats.apply_state(StationData.dict(state.get("stats", {})))
	city.apply_state(StationData.dict(state.get("city", {})))
	camera_crew.apply_state(StationData.dict(state.get("camera_crew", {})))
	form.apply_state(StationData.dict(state.get("form", {})))
	trophies_seen = StationData.names(state.get("trophies_seen", []))
	state_loaded.emit()
