class_name MapFeed
extends Node
## Keeps the map up to date with what the station knows: hot spots, meetings, marked cars, Jimmy's corner at night and
## the youth club. Uses MapMarkers ids that start with "st_".

const STEP_S: float = 1.0
const PREFIX: String = "st_"

var link: StationLink = null
var _left_s: float = 0.0


func setup(station_link: StationLink) -> void:
	link = station_link
	StationOps.city.hot_spot_cleaned.connect(func(_id: StringName, _district: int) -> void: refresh())
	CaseFiles.lead_opened.connect(func(_id: StringName, _key: String) -> void: refresh())


func _process(delta: float) -> void:
	_left_s -= delta
	if _left_s <= 0.0:
		_left_s = STEP_S
		refresh()


func refresh() -> void:
	var wanted: Dictionary[StringName, Array] = {}
	for spot_id: StringName in StationOps.city.known_spots:
		wanted[StringName(PREFIX + String(spot_id))] = [MapLayers.KIND_HOT_SPOT, StationOps.city.get_spot_position(spot_id)]
	for index: int in CaseFiles.meetings.size():
		var place: StringName = StringName(str(CaseFiles.meetings[index]["location"]))
		if link.has_location(place):
			wanted[StringName("%smeeting_%s" % [PREFIX, place])] = [MapLayers.KIND_MEETING, link.get_location(place)]
	var now: float = StationData.now_hours()
	for car: Dictionary in CaseFiles.spies.marked_cars:
		if StationData.f(car["until_h"]) > now and StationData.f(car["x"]) != 0.0:
			wanted[StringName("%scar_%s" % [PREFIX, str(car["plate"])])] = [MapLayers.KIND_MARKED_CAR, Vector3(StationData.f(car["x"]), 0.0, StationData.f(car["z"]))]
	if CaseFiles.informant.known and CaseFiles.informant.is_there():
		for index: int in StreetPoints.JIMMY_CORNERS.size():
			wanted[StringName("%sjimmy_%d" % [PREFIX, index])] = [MapLayers.KIND_CONTACT, StreetPoints.JIMMY_CORNERS[index]["at"]]
	if MissionManager.is_completed(StreetPoints.CLUB_AFTER) and link.has_location(StreetPoints.CLUB_LOCATION):
		wanted[StringName(PREFIX + "club")] = [MapMarkers.KIND_SPY, link.get_location(StreetPoints.CLUB_LOCATION)]
	for entry: Dictionary in MapMarkers.shared().get_entries():
		var id: StringName = entry["id"]
		if String(id).begins_with(PREFIX) and not wanted.has(id) and id != CityCameraFeed.TRACK_MARKER and not String(id).begins_with(Neighbourhood.RESIDENT_MARKER):
			MapMarkers.remove_marker(id)
	for id: StringName in wanted:
		if not MapMarkers.shared().has(id):
			MapMarkers.add_marker(id, wanted[id][0], wanted[id][1])
