class_name EvidenceStore
extends RefCounted
## Every piece of evidence the station holds (partE §5.1): kind, quality, place, time, who found it, and the case
## it belongs to. A story mission's evidence comes in when the mission is completed.

signal evidence_added(evidence_id: String)
signal evidence_changed(evidence_id: String)

const DATA_PATH: String = "res://data/cases/evidence.json"
const KIND_FINGERPRINT: StringName = &"fingerprint"
const KIND_CLIP: StringName = &"clip"
const LAB_NONE: StringName = &""
const LAB_WAITING: StringName = &"waiting"
const LAB_WORKING: StringName = &"working"
const LAB_MATCH: StringName = &"match"
const LAB_NO_MATCH: StringName = &"no_match"

## Newest first: {"id", "def", "kind", "quality" 0-100, "case" (boss id or ""), "points", "lab" (status), "place_key",
## "place", "day", "hour", "finder_key", "plate", "camera", "clip", "record", "text_key", "read", "note_key", "name_key"}.
var items: Array[Dictionary] = []
var _data: Dictionary = {}
var _next: int = 1


func _init() -> void:
	_data = StationData.read(DATA_PATH)


## The content table row of a definition ({} = unknown).
func get_def(def_id: StringName) -> Dictionary:
	return StationData.dict(StationData.dict(_data["defs"]).get(String(def_id), {}))


## Adds a piece of evidence of [param def_id]. [param info] may override "quality", "case", "place" (text),
## "place_key", "finder_key", "plate", "camera", "clip", "record" (arrest record id), "text_key", "points".
## Story evidence comes only once. Returns its id ("" when it was not added).
func add(def_id: StringName, info: Dictionary = {}) -> String:
	var def: Dictionary = get_def(def_id)
	if def.is_empty():
		push_warning("EvidenceStore: unknown evidence %s" % def_id)
		return ""
	var story: bool = str(def["mission"]) != ""
	var id: String = String(def_id) if story else "%s_%d" % [def_id, _next]
	if story and has(id):
		return ""
	_next += 1
	var item: Dictionary = {
		"id": id, "def": String(def_id), "kind": str(def["kind"]), "quality": clampi(StationData.i(info.get("quality", def["quality"])), 0, 100),
		"case": str(info.get("case", def["case"])), "points": StationData.i(info.get("points", def["points"])),
		"lab": String(LAB_WAITING if str(def["lab"]) != "" else LAB_NONE), "place_key": str(info.get("place_key", def["place_key"])), "place": str(info.get("place", "")),
		"day": TimeWeather.day, "hour": TimeWeather.hour, "finder_key": str(info.get("finder_key", "EVIDENCE_FOUND_BY_YOU")), "plate": str(info.get("plate", "")),
		"camera": str(info.get("camera", "")), "clip": str(info.get("clip", "")), "record": StationData.i(info.get("record", 0)), "text_key": str(info.get("text_key", "")),
		"read": false, "name_key": str(def["name_key"]), "note_key": str(def["note_key"]),
	}
	items.push_front(item)
	evidence_added.emit(id)
	return id


func has(evidence_id: String) -> bool:
	return not get_item(evidence_id).is_empty()


func get_item(evidence_id: String) -> Dictionary:
	for item: Dictionary in items:
		if str(item["id"]) == evidence_id:
			return item
	return {}


## Items of [param kind] and / or [param case_id] (&"" = any), newest first.
func find(kind: StringName = &"", case_id: StringName = &"") -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for item: Dictionary in items:
		if (kind == &"" or str(item["kind"]) == String(kind)) and (case_id == &"" or str(item["case"]) == String(case_id)):
			found.append(item)
	return found


## Items waiting for the lab.
func get_lab_queue() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for item: Dictionary in items:
		if str(item["lab"]) == String(LAB_WAITING):
			found.push_front(item)
	return found


## The evidence of a completed story mission (&"" = the mission has none).
func get_story_evidence(mission_id: StringName) -> StringName:
	return StringName(str(StationData.dict(_data["story"]).get(String(mission_id), "")))


## Puts an item on a case (the board of a boss).
func assign_case(evidence_id: String, case_id: StringName) -> void:
	var item: Dictionary = get_item(evidence_id)
	if not item.is_empty() and str(item["case"]) != String(case_id):
		item["case"] = String(case_id)
		evidence_changed.emit(evidence_id)


func mark_read(evidence_id: String) -> void:
	var item: Dictionary = get_item(evidence_id)
	if not item.is_empty():
		item["read"] = true


func get_unread_count() -> int:
	var count: int = 0
	for item: Dictionary in items:
		if not StationData.b(item["read"]):
			count += 1
	return count


## True when the item proves something: no lab needed, or the lab found a match.
static func is_verified(item: Dictionary) -> bool:
	return str(item["lab"]) in [String(LAB_NONE), String(LAB_MATCH)]


## Where it was found, translated.
static func get_place_text(item: Dictionary) -> String:
	if str(item["place"]) != "":
		return str(item["place"])
	return StationData.text(str(item["place_key"])) if str(item["place_key"]) != "" else ""


func set_lab_state(evidence_id: String, state: StringName) -> void:
	var item: Dictionary = get_item(evidence_id)
	if item.is_empty():
		return
	item["lab"] = String(state)
	if state == LAB_MATCH:
		item["points"] = maxi(StationData.i(item["points"]), StationData.i(_data["lab_match_points"]))
	item["read"] = false if state in [LAB_MATCH, LAB_NO_MATCH] else item["read"]
	evidence_changed.emit(evidence_id)


func get_state() -> Dictionary:
	return {"items": items.duplicate(true), "next": _next}


func apply_state(state: Dictionary) -> void:
	items.clear()
	for row: Variant in StationData.list(state.get("items", [])):
		var item: Dictionary = StationData.dict(row).duplicate(true)
		for field: String in ["quality", "points", "day", "record"]:
			item[field] = StationData.i(item.get(field, 0))
		items.append(item)
	_next = StationData.i(state.get("next", items.size() + 1))
