class_name MapMarkers
extends RefCounted
## Shared registry of things shown on the city map, the tablet map tab and the minimap: dispatch calls,
## mission objectives, units, the player's waypoint... Any system adds or removes a marker with the
## static calls below (no autoload needed); the map views listen to the shared instance's signals.
##
##     MapMarkers.add_marker(&"call_17", MapMarkers.KIND_DISPATCH, Vector3(1530, 0, 1720))
##     MapMarkers.move_marker(&"unit_rafi", new_position)
##     MapMarkers.remove_marker(&"call_17")
##     MapMarkers.shared().marker_added.connect(_on_marker_added)
##
## Positions are world positions (x = east, z = south); only x and z are drawn.

## A marker was added (or re-added with a new kind / position).
signal marker_added(marker_id: StringName, kind: StringName, world_position: Vector3)
## A marker was removed.
signal marker_removed(marker_id: StringName)
## A marker moved.
signal marker_moved(marker_id: StringName, world_position: Vector3)
## Every marker was removed (new game, load).
signal markers_cleared
## The player's waypoint was set (has_waypoint true) or cleared.
signal waypoint_changed(has_waypoint: bool, world_position: Vector3)

## Kinds the views know how to draw (partF tablet map icons). Unknown kinds are drawn as a plain dot.
const KIND_STORY: StringName = &"story"
const KIND_SIDE: StringName = &"side"
const KIND_DISPATCH: StringName = &"dispatch"
const KIND_SPY: StringName = &"spy"
## A partner's own mission (his badge).
const KIND_PARTNER: StringName = &"partner"
const KIND_UNIT: StringName = &"unit"
const KIND_MARK: StringName = &"mark"
const KIND_CAMERA: StringName = &"camera"
const KIND_CAMERA_BROKEN: StringName = &"camera_broken"
const KIND_CAMERA_FREE: StringName = &"camera_free"
const KIND_STATION: StringName = &"station"
const KIND_HOSPITAL: StringName = &"hospital"
const KIND_GARAGE: StringName = &"garage"
const KIND_WAYPOINT: StringName = &"waypoint"
## An end of a passage through a block (Noam's alley map).
const KIND_SHORTCUT: StringName = &"shortcut"
const KNOWN_KINDS: Array[StringName] = [KIND_PARTNER, KIND_STORY, KIND_SIDE, KIND_DISPATCH, KIND_SPY, KIND_UNIT, KIND_MARK,
		KIND_CAMERA, KIND_CAMERA_BROKEN, KIND_CAMERA_FREE, KIND_STATION, KIND_HOSPITAL, KIND_GARAGE, KIND_WAYPOINT, KIND_SHORTCUT]
## Id of the one waypoint marker.
const WAYPOINT_ID: StringName = &"waypoint"

static var _shared: MapMarkers = null

## marker id -> {"id", "kind", "position" (Vector3), "label" (String, already translated or ""), "order"}
var markers: Dictionary = {}
## circle id -> {"center" (Vector3), "radius" (metres), "color"}: mission areas and search circles.
var circles: Dictionary = {}
var _next_order: int = 0


## The registry every view and system uses.
static func shared() -> MapMarkers:
	if _shared == null:
		_shared = MapMarkers.new()
	return _shared


## Starts a fresh registry (tests, new game). Views that listened to the old one must reconnect.
static func reset_shared() -> MapMarkers:
	_shared = MapMarkers.new()
	return _shared


## Adds (or replaces) marker [param marker_id] of [param kind] at [param world_position].
## [param label] is optional text drawn next to the icon (already translated, e.g. a unit number).
static func add_marker(marker_id: StringName, kind: StringName, world_position: Vector3, label: String = "") -> void:
	shared().put(marker_id, kind, world_position, label)


## Removes marker [param marker_id] (nothing happens when it does not exist).
static func remove_marker(marker_id: StringName) -> void:
	shared().erase(marker_id)


## Moves marker [param marker_id] (ignored when it does not exist).
static func move_marker(marker_id: StringName, world_position: Vector3) -> void:
	shared().move(marker_id, world_position)


## Sets the player's waypoint (one at a time).
static func set_waypoint(world_position: Vector3) -> void:
	var registry: MapMarkers = shared()
	registry.put(WAYPOINT_ID, KIND_WAYPOINT, world_position, "")
	registry.waypoint_changed.emit(true, world_position)


## Clears the player's waypoint.
static func clear_waypoint() -> void:
	var registry: MapMarkers = shared()
	if registry.markers.has(WAYPOINT_ID):
		registry.erase(WAYPOINT_ID)
		registry.waypoint_changed.emit(false, Vector3.ZERO)


## True while a waypoint is set.
static func has_waypoint() -> bool:
	return shared().markers.has(WAYPOINT_ID)


## World position of the waypoint (Vector3.ZERO when none).
static func get_waypoint() -> Vector3:
	var entry: Dictionary = shared().markers.get(WAYPOINT_ID, {})
	return entry.get("position", Vector3.ZERO)


## Draws a circle on every map (a search area, a mission zone) until clear_circle().
static func set_circle(circle_id: StringName, center: Vector3, radius_m: float, color: Color = Color(1.0, 0.42, 0.3)) -> void:
	shared().circles[circle_id] = {"center": center, "radius": radius_m, "color": color}


## Removes a circle.
static func clear_circle(circle_id: StringName) -> void:
	shared().circles.erase(circle_id)


## Adds or replaces a marker on this registry instance.
func put(marker_id: StringName, kind: StringName, world_position: Vector3, label: String = "") -> void:
	var order: int = _next_order
	if markers.has(marker_id):
		order = int((markers[marker_id] as Dictionary).get("order", order))
	else:
		_next_order += 1
	markers[marker_id] = {"id": marker_id, "kind": kind, "position": world_position, "label": label, "order": order}
	marker_added.emit(marker_id, kind, world_position)


## Removes a marker from this registry instance.
func erase(marker_id: StringName) -> void:
	if markers.erase(marker_id):
		marker_removed.emit(marker_id)


## Moves a marker of this registry instance.
func move(marker_id: StringName, world_position: Vector3) -> void:
	if not markers.has(marker_id):
		return
	var entry: Dictionary = markers[marker_id]
	entry["position"] = world_position
	marker_moved.emit(marker_id, world_position)


## Removes every marker (the waypoint too).
func clear() -> void:
	markers.clear()
	circles.clear()
	markers_cleared.emit()


## True when marker [param marker_id] exists.
func has(marker_id: StringName) -> bool:
	return markers.has(marker_id)


## One marker's entry ({} when missing).
func get_entry(marker_id: StringName) -> Dictionary:
	return markers.get(marker_id, {})


## Every marker entry in the order they were first added (optionally only one [param kind]).
func get_entries(kind: StringName = &"") -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry: Variant in markers.values():
		var item: Dictionary = entry
		if kind == &"" or item.get("kind", &"") == kind:
			result.append(item)
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["order"]) < int(b["order"]))
	return result


## Number of markers (all kinds).
func count() -> int:
	return markers.size()
