class_name StationTerminals
extends Node
## The places in the station (and Buddy's garage) where the management screens open. One table: point in the
## station's local frame, reach, prompt, screen. A station that knows better (new rooms) may give the point itself:
## `get_terminal_point(id) -> Vector3` (local, Vector3.INF = that place does not exist yet). Furniture that the
## building does not have (trophy case, camp bed, lab table, catalogue stand) is built here unless the station
## says `has_terminal_furniture(id)`.

const Y: float = StationBuilding.FLOOR_Y + 1.0
## id -> {"at", "range", "prompt", "screen"}. "door" = from the corridor side while the room is closed.
const POINTS: Dictionary[StringName, Dictionary] = {
	&"armory": {"at": Vector3(10.0, Y, -6.6), "range": 1.5, "prompt": "TERMINAL_ARMORY"},
	&"wardrobe": {"at": Vector3(12.1, Y, -3.2), "range": 1.7, "prompt": "TERMINAL_WARDROBE"},
	&"office": {"at": Vector3(-8.8, Y, -4.0), "range": 1.75, "prompt": "TERMINAL_OFFICE"},
	&"board": {"at": Vector3(-12.5, Y, -4.0), "range": 1.5, "prompt": "TERMINAL_BOARD"},
	&"notes": {"at": Vector3(4.8, Y, -2.4), "range": 1.6, "prompt": "TERMINAL_NOTES"},
	&"booking": {"at": Vector3(-1.6, Y, -4.2), "range": 1.35, "prompt": "TERMINAL_BOOKING"},
	&"trophies": {"at": Vector3(5.35, Y, -8.0), "range": 1.6, "prompt": "TERMINAL_TROPHIES"},
	&"cells": {"at": Vector3(-9.4, Y, -18.0), "range": 2.0, "prompt": "TERMINAL_CELLS"},
	&"rest": {"at": Vector3(-12.0, Y, -8.8), "range": 1.6, "prompt": "TERMINAL_REST"},
	&"lab": {"at": Vector3(12.0, Y, -9.3), "range": 1.6, "prompt": "TERMINAL_LAB"},
	&"briefing": {"at": Vector3(-5.0, Y, -9.85), "range": 1.5, "prompt": "TERMINAL_BRIEFING"},
	&"garage": {"at": Vector3(12.0, Y, -13.2), "range": 1.8, "prompt": "TERMINAL_GARAGE"},
	&"dealer": {"at": Vector3(0.5, Y, -13.0), "range": 1.6, "prompt": "TERMINAL_DEALER"},
}
## The management opens with the station itself: after mission 0.4. The locker, the camp bed and the notes work before.
const OPEN_AFTER: StringName = &"m_0_4"
const ALWAYS_OPEN: Array[StringName] = [&"wardrobe", &"rest", &"notes"]
const REFRESH_S: float = 0.5
const NOTE_KEY: StringName = &"notes"

var link: StationLink = null
var points: Dictionary[StringName, Interactable] = {}
var furniture: Node3D = null

var _trophies: Node3D = null
var _refresh_left_s: float = 0.0


func setup(station_link: StationLink) -> void:
	link = station_link
	var station: Node3D = link.get_station()
	if station == null:
		return
	for id: StringName in POINTS:
		var item: Interactable = Interactable.new()
		item.name = "Terminal_%s" % id
		item.kind = Interactable.KIND_USE
		item.prompt_key = str(POINTS[id]["prompt"])
		item.range_m = float(POINTS[id]["range"])
		item.target = self
		item.interaction_completed.connect(func(_actor: Node) -> void: use(id))
		station.add_child(item)
		item.position = get_point(station, id)
		points[id] = item
	furniture = StationFurniture.build(station)
	_show_trophies()
	StationOps.trophy_earned.connect(func(_id: StringName) -> void: _show_trophies())
	StationOps.state_loaded.connect(_show_trophies)
	refresh()
	StationOps.rooms.room_built.connect(_on_room_built)
	StationOps.state_loaded.connect(sync_rooms)
	sync_rooms.call_deferred()
	# The desks upstairs (office, lab, briefing, rest, board, trophies) open the same screens.
	if station.has_method(&"connect_terminals"):
		station.call(&"connect_terminals", func(id: StringName) -> void: use(id))


static func get_point(station: Node3D, id: StringName) -> Vector3:
	if station.has_method(&"get_terminal_point"):
		var own: Vector3 = station.call(&"get_terminal_point", id)
		if own.is_finite():
			return own
	return POINTS[id]["at"]


## Opens the screen of a terminal. Null when it is closed or something else is open.
func use(id: StringName) -> StationScreen:
	if not is_available(id):
		return null
	if id == &"booking" and StationOps.booking.get_in_stage(BookingOffice.STAGE_DESK).is_empty():
		StationOps.notice.emit("TERMINAL_NOBODY_TO_BOOK", {})
		return null
	return link.open_screen(id)


func is_available(id: StringName) -> bool:
	return ALWAYS_OPEN.has(id) or MissionManager.is_completed(OPEN_AFTER)


## Switches the points on and off (0.4 opened the station; a mission may need the locker for itself).
func refresh() -> void:
	for id: StringName in points:
		points[id].enabled = is_available(id)


func _process(delta: float) -> void:
	_refresh_left_s -= delta
	if _refresh_left_s <= 0.0:
		_refresh_left_s = REFRESH_S
		refresh()


func _show_trophies() -> void:
	_trophies = StationFurniture.build_trophies(furniture, _trophies)


## Tells the building which rooms are ready (landmarks: `station.set_room_built(room_id, true)`).
func sync_rooms() -> void:
	var station: Node3D = link.get_station()
	if station == null or not station.has_method(&"set_room_built"):
		return
	for room_id: StringName in StationOps.rooms.get_ids():
		station.call(&"set_room_built", room_id, StationOps.rooms.is_built(room_id))


func _on_room_built(_room_id: StringName) -> void:
	sync_rooms()
