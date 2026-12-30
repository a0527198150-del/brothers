class_name MetroPlan
extends RefCounted
## The red line as data (partA "trains"): the way, six stations, both tracks, the platforms and the strips of land it
## needs. The line starts over Cloth Street in the Old Market, runs south over Weavers Street, east over Street 12,
## north over Cypress Avenue (its deck there is drawn by the district generator), goes down into its own tunnel at
## Street 1, under the river and below Liberty Avenue to the City Hall. World coordinates; y = rail head.
##
## Station halls (other landmark builders) ask [method get_platform]: +Z = the way the trains go, origin = middle of
## the platform edge at floor height; the platform lies on the right of the train (local -X).

const RAIL_Y_HIGH: float = 8.84
const RAIL_Y_LOW: float = CityPlan.METRO_TRACK_Y
## Where [method in_tube] is true.
const TUBE_TOP_Y: float = -5.0
const TUBE_HALF_M: float = 13.0
const TUBE_Z: Vector2 = Vector2(280.0, 1524.0)
const CORNERS: Array[Vector3] = [
	Vector3(338.0, RAIL_Y_HIGH, 1791.0), Vector3(480.0, RAIL_Y_HIGH, 1791.0), Vector3(480.0, RAIL_Y_HIGH, 2447.0),
	Vector3(1300.0, RAIL_Y_HIGH, 2447.0), Vector3(1300.0, RAIL_Y_HIGH, 1515.0), Vector3(1342.0, RAIL_Y_HIGH, 1515.0),
	Vector3(CityPlan.METRO_X, -8.6, 1515.0), Vector3(CityPlan.METRO_X, RAIL_Y_LOW, 1440.0), Vector3(CityPlan.METRO_X, RAIL_Y_LOW, 296.0),
]
const MARKET: StringName = &"metro_market"
const STREET_9: StringName = &"metro_street_9"
const STREET_4: StringName = &"metro_street_4"
const RIVER_GATE: StringName = &"metro_river_gate"
const CENTRAL_SQUARE: StringName = &"metro_central_square"
const CITY_HALL: StringName = &"metro_city_hall"
## id -> {name (tr key), at (middle of the station on the centre line), high (elevated)} in line order.
const STATIONS: Dictionary[StringName, Dictionary] = {
	MARKET: {"name": "METRO_STATION_MARKET", "at": Vector3(376.0, 0.0, 1791.0), "high": true},
	STREET_9: {"name": "METRO_STATION_STREET_9", "at": Vector3(1300.0, 0.0, 2163.5), "high": true},
	STREET_4: {"name": "METRO_STATION_STREET_4", "at": Vector3(1300.0, 0.0, 1753.5), "high": true},
	RIVER_GATE: {"name": "METRO_STATION_RIVER_GATE", "at": Vector3(1300.0, 0.0, 1580.5), "high": true},
	CENTRAL_SQUARE: {"name": "METRO_STATION_CENTRAL_SQUARE", "at": Vector3(CityPlan.METRO_X, 0.0, CityPlan.METRO_CENTRAL_SQUARE_Z), "high": false},
	CITY_HALL: {"name": "METRO_STATION_CITY_HALL", "at": Vector3(CityPlan.METRO_X, 0.0, CityPlan.METRO_CITY_HALL_Z), "high": false},
}
const PLATFORM_LENGTH_M: float = 49.0
## Platform edge from the centre line, platform width, floor above the rails.
const PLATFORM_EDGE_M: float = 3.38
const PLATFORM_WIDTH_M: float = 4.1
const FLOOR_ABOVE_RAIL_M: float = 1.1
## Streets the elevated line crosses: no columns there. [along x?, coordinate, half width].
const CROSS_STREETS_X: Array[float] = [230.0, 480.0, 760.0, 988.0, 1060.0, 1300.0]
const CROSS_STREETS_Z: Array[float] = [1791.0, 1955.0, 2119.0, 2283.0, 2447.0]
const CROSS_HALF_M: float = 8.6
## Ground the sloping portal needs at Street 1: free of lots; inside [constant PORTAL_HOLE] the street-level ground
## should be open (the train goes down through it, hidden by the portal's walls and roof).
const PORTAL_RECT: Rect2 = Rect2(1292.0, 1509.0, 226.0, 12.0)
const PORTAL_HOLE: Rect2 = Rect2(1428.0, 1510.5, 78.0, 9.0)
## Service room in the tunnel south of the City Hall station (mission 4.7), on the right of the northbound track.
const SERVICE_ROOM_Z: float = 470.0
## Street doors of the two underground stations' default halls (their real halls may bring their own).
const STREET_EXITS: Dictionary[StringName, Vector3] = {
	CENTRAL_SQUARE: Vector3(1540.0, 0.1, 672.0),
	CITY_HALL: Vector3(1540.0, 0.1, 342.0),
}


static func center_line() -> RailTrack:
	var cached: Variant = VehicleCache.get_value(&"metro_center")
	if cached is RailTrack:
		return cached
	var t: RailTrack = RailTrack.from_polyline(CORNERS, RailNumbers.METRO_CURVE_RADIUS_M)
	VehicleCache.set_value(&"metro_center", t)
	return t


## The rails of the trains toward the City Hall ([param direction] +1) or toward the market (-1); +s = their way.
static func track(direction: int) -> RailTrack:
	var key: StringName = &"metro_out" if direction > 0 else &"metro_back"
	var cached: Variant = VehicleCache.get_value(key)
	if cached is RailTrack:
		return cached
	var base: RailTrack = center_line() if direction > 0 else center_line().reversed_track()
	var t: RailTrack = base.offset_track(-RailNumbers.METRO_TRACK_HALF_GAP_M)
	VehicleCache.set_value(key, t)
	return t


## Station ids in the order of the way.
static func order(direction: int) -> Array[StringName]:
	var out: Array[StringName] = []
	out.assign(STATIONS.keys())
	if direction < 0:
		out.reverse()
	return out


static func station_s(id: StringName, direction: int) -> float:
	var at: Vector3 = STATIONS[id]["at"]
	var y: float = RAIL_Y_HIGH if bool(STATIONS[id]["high"]) else RAIL_Y_LOW
	return track(direction).closest(Vector3(at.x, y, at.z))


## Middle of the platform edge for trains going [param direction]: +Z = their way, -X = into the platform, floor height.
static func get_platform(id: StringName, direction: int) -> Transform3D:
	var t: RailTrack = track(direction)
	var x: Transform3D = t.get_transform(station_s(id, direction))
	var edge: float = PLATFORM_EDGE_M - RailNumbers.METRO_TRACK_HALF_GAP_M
	return Transform3D(x.basis, x * Vector3(-edge, FLOOR_ABOVE_RAIL_M, 0.0))


## True when [param at] is inside the tunnel or an underground station (dark, no rain, no sky).
static func is_underground(at: Vector3) -> bool:
	if at.y > -1.5:
		return false
	return absf(at.x - CityPlan.METRO_X) < 14.0 and at.z < 1530.0 and at.z > 280.0 \
			or (absf(at.z - 1515.0) < 7.0 and at.x > 1430.0 and at.x < 1575.0)


## Ground the stations, stairs and columns need (world x / z): keep lots, trees and lamps off.
static func get_reserved_rects() -> Array[Rect2]:
	var out: Array[Rect2] = [PORTAL_RECT]
	for id: StringName in STATIONS.keys():
		if not bool(STATIONS[id]["high"]):
			var door: Vector3 = STREET_EXITS[id]
			out.append(Rect2(door.x - 2.5, door.z - 4.0, 5.0, 8.0))
			continue
		for direction: int in [1, -1]:
			var p: Transform3D = get_platform(id, direction)
			var a: Vector3 = p * Vector3(-3.6, 0.0, -PLATFORM_LENGTH_M * 0.5)
			var b: Vector3 = p * Vector3(-6.2, 0.0, PLATFORM_LENGTH_M * 0.5)
			out.append(Rect2(Vector2(a.x, a.z), Vector2.ZERO).expand(Vector2(b.x, b.z)))
	return out


## True inside the tube below the streets (and below the river): dry, whatever the map says about water there.
static func in_tube(p: Vector3) -> bool:
	return p.y < TUBE_TOP_Y and absf(p.x - CityPlan.METRO_X) < TUBE_HALF_M and p.z > TUBE_Z.x and p.z < TUBE_Z.y
