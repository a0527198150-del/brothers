class_name StationInbox
extends RefCounted
## Messages of the tablet: the Mayor, Graves, father Shimon, prosecutor Davies, the lab, the weekly report...
## Story messages come from data/station/messages.json; other systems add theirs with post().

signal message_added(message: Dictionary)
signal unread_changed(count: int)

const DATA_PATH: String = "res://data/station/messages.json"
const KEEP: int = 80

## Newest first: {"id", "from", "subject_key", "body_key", "args", "lines", "day", "hour", "read"}.
var messages: Array[Dictionary] = []
## Story messages already sent (ids).
var sent: Array[StringName] = []
## Story messages on their way: id -> game hour since day 1.
var on_the_way: Dictionary = {}
var _next_id: int = 1


## Sends a message now. [param args] fill {name} fields of the body, [param lines] are extra ready lines
## [{"key", "args"}] under the body (report tables). Returns its id.
func post(from_id: StringName, subject_key: String, body_key: String, args: Dictionary = {}, lines: Array = []) -> int:
	var message: Dictionary = {"id": _next_id, "from": String(from_id), "subject_key": subject_key, "body_key": body_key, "args": args,
		"lines": lines, "day": TimeWeather.day, "hour": TimeWeather.hour, "read": false}
	_next_id += 1
	messages.push_front(message)
	while messages.size() > KEEP:
		messages.pop_back()
	message_added.emit(message)
	unread_changed.emit(get_unread_count())
	return StationData.i(message["id"])


## Looks which story messages became due. [param event_id] = something that has no other condition.
func check_story(event_id: StringName = &"") -> void:
	var now: float = StationData.now_hours()
	for row: Variant in StationData.list(StationData.read(DATA_PATH).get("messages", [])):
		var def: Dictionary = row
		var id: StringName = StringName(str(def["id"]))
		if sent.has(id) or on_the_way.has(String(id)):
			continue
		var when: Dictionary = def["when"]
		var met: bool = StringName(str(when.get("event", ""))) == event_id if when.has("event") and event_id != &"" else StationData.is_met(when)
		if met:
			var delay_days: int = StationData.i(def["delay_days"])
			on_the_way[String(id)] = now if delay_days <= 0 else StationData.hours_at(TimeWeather.day + delay_days, 8.0)
	deliver(now)


## Delivers the story messages whose time came.
func deliver(now_h: float) -> void:
	for id: Variant in on_the_way.keys():
		if now_h < StationData.f(on_the_way[id]):
			continue
		on_the_way.erase(id)
		sent.append(StringName(str(id)))
		var def: Dictionary = _find_def(str(id))
		if not def.is_empty():
			post(StringName(str(def["from"])), str(def["subject"]), str(def["body"]))


func get_message(message_id: int) -> Dictionary:
	for message: Dictionary in messages:
		if StationData.i(message["id"]) == message_id:
			return message
	return {}


func mark_read(message_id: int) -> void:
	var message: Dictionary = get_message(message_id)
	if not message.is_empty() and not StationData.b(message["read"]):
		message["read"] = true
		unread_changed.emit(get_unread_count())


func get_unread_count() -> int:
	var count: int = 0
	for message: Dictionary in messages:
		if not StationData.b(message["read"]):
			count += 1
	return count


## The whole text of a message, translated, with its extra lines.
static func get_body_text(message: Dictionary) -> String:
	var text: String = StationData.text(str(message["body_key"])).format(_translate_args(StationData.dict(message.get("args", {}))))
	for row: Variant in StationData.list(message.get("lines", [])):
		var line: Dictionary = row
		text += "\n" + StationData.text(str(line["key"])).format(_translate_args(StationData.dict(line.get("args", {}))))
	return text


## Args whose name ends with "_key" are translated: {"spot_key": "HOTSPOT_0_1"} fills {spot}.
static func _translate_args(args: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for name: Variant in args:
		var field: String = str(name)
		if field.ends_with("_key"):
			result[field.trim_suffix("_key")] = StationData.text(str(args[name]))
		elif args[name] is float or args[name] is int:
			result[field] = TabletText.number_ltr(StationData.i(args[name]))
		else:
			result[field] = args[name]
	return result


func get_state() -> Dictionary:
	return {"messages": messages.duplicate(true), "sent": StationData.texts(sent), "on_the_way": on_the_way.duplicate(), "next_id": _next_id}


func apply_state(state: Dictionary) -> void:
	messages.clear()
	for row: Variant in StationData.list(state.get("messages", [])):
		messages.append(StationData.dict(row).duplicate(true))
	sent = StationData.names(state.get("sent", []))
	on_the_way = StationData.dict(state.get("on_the_way", {})).duplicate()
	_next_id = StationData.i(state.get("next_id", messages.size() + 1))
	unread_changed.emit(get_unread_count())


func _find_def(id: String) -> Dictionary:
	for row: Variant in StationData.list(StationData.read(DATA_PATH).get("messages", [])):
		if str((row as Dictionary)["id"]) == id:
			return row
	return {}
