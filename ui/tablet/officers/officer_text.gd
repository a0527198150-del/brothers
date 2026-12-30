class_name OfficerText
extends RefCounted
## Texts of the officers pages: refusals, status, history lines, place of a unit.


## Hebrew reason of a refusal of OfficerForce. [param skill] / [param kind] fill the details.
static func block_text(reason: StringName, skill: StringName = &"", kind: StringName = &"") -> String:
	var cfg: OfficerConfig = OfficerConfig.shared()
	var key: String = "OFF_BLOCK_" + String(reason).to_upper()
	var text: String = tr_key(key)
	if text == key:
		return tr_key(EconomySystem.get_purchase_fail_key(reason))
	var args: Dictionary = {}
	match reason:
		OfficerForce.BLOCK_NO_QUOTA:
			var first: int = TabletModel.first_rank_with_quota()
			args = {"rank": TabletText.number_ltr(first), "name": tr_key(RankSystem.get_rank_name_key(first))}
		OfficerForce.BLOCK_RANK:
			var rank: int = int(cfg.kind_row(kind).get("rank", 1))
			args = {"rank": TabletText.number_ltr(rank), "name": tr_key(RankSystem.get_rank_name_key(rank))}
		OfficerForce.BLOCK_NO_ROOM:
			var room: StringName = cfg.kind_row(kind).get("room", &"") as StringName if kind != &"" else cfg.training_rooms.get(skill, &"") as StringName
			var item: ShopItemData = EconomySystem.get_item(room)
			args = {"room": tr_key(item.name_key) if item != null else ""}
		OfficerForce.BLOCK_SKILL:
			var row: Dictionary = cfg.kind_row(kind)
			args = {"skill": tr_key(OfficerConfig.skill_name_key(row.get("skill", &"discipline") as StringName)),
				"n": TabletText.number_ltr(int(row.get("min_skill", 0)))}
	return text.format(args)


static func tr_key(key: String) -> String:
	return String(TranslationServer.translate(key))


## [text, colour] of an officer's duty status on [param day].
static func status(officer: Officer, day: int) -> Array:
	var left: int = officer.get_days_left(day)
	var days: Dictionary = {"days": TabletText.number_ltr(left)}
	match officer.status:
		Officer.STATUS_ARRIVING:
			return [tr_key("OFF_STATUS_ARRIVING"), TabletKit.SILVER]
		Officer.STATUS_TRAINING:
			return [tr_key("OFF_STATUS_TRAINING").format({"skill": tr_key(OfficerConfig.skill_name_key(officer.training_skill))}), TabletKit.TRUST_BLUE]
		Officer.STATUS_COURSE:
			return [tr_key("OFF_STATUS_COURSE_ONE") if left <= 1 else tr_key("OFF_STATUS_COURSE").format(days), TabletKit.TRUST_BLUE]
		Officer.STATUS_HOSPITAL:
			return [tr_key("OFF_STATUS_HOSPITAL_ONE") if left <= 1 else tr_key("OFF_STATUS_HOSPITAL").format(days), TabletKit.WARN]
		Officer.STATUS_DAY_OFF:
			return [tr_key("OFF_STATUS_DAY_OFF"), TabletKit.SILVER]
	return [tr_key("OFF_STATUS_READY"), TabletKit.GOOD]


## State of a unit in words.
static func unit_state(unit: PoliceUnit) -> String:
	if unit.resting and unit.state == PoliceUnit.STATE_STATION:
		return tr_key("OFF_STATE_RESTING")
	return tr_key("OFF_STATE_" + String(unit.state).to_upper())


## One history line: "day 3, 21:40 - ...". Keys inside the values (…_key) are translated.
static func history_line(entry: Dictionary) -> String:
	var args: Dictionary = {}
	for name: Variant in (entry["args"] as Dictionary):
		var value: String = str((entry["args"] as Dictionary)[name])
		args[name] = tr_key(value) if str(name).ends_with("_key") else value
	var minute: int = int(entry["minute"])
	var when: String = tr_key("OFF_LOG_WHEN").format({"day": TabletText.number_ltr(int(entry["day"])),
		"time": TabletText.ltr("%02d:%02d" % [floori(float(minute) / 60.0), minute % 60])})
	return "%s %s" % [when, tr_key(str(entry["key"])).format(args).strip_edges()]


static func vehicle_name(vehicle: StringName) -> String:
	if vehicle == OfficerConfig.VEHICLE_LOANER:
		return tr_key("OFF_VEHICLE_LOANER_CRUISER")
	var item: ShopItemData = EconomySystem.get_item(vehicle)
	return tr_key(item.name_key) if item != null else String(vehicle)


static func crew_names(unit: PoliceUnit) -> String:
	var names: PackedStringArray = PackedStringArray()
	for officer_id: int in unit.officer_ids:
		var officer: Officer = OfficerForce.shared().get_officer(officer_id)
		if officer != null:
			names.append(officer.get_full_name())
	return ", ".join(names) if not names.is_empty() else tr_key("OFF_CREW_AIR" if unit.kind == OfficerConfig.KIND_AIR else "OFF_CREW_NONE")
