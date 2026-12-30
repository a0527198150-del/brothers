class_name CityPlan
extends RefCounted
## Master plan of the whole city in WORLD coordinates (x = east, z = south, north = -Z, metres). The one source
## for district rectangles, the main roads that join districts, river, sea, bridges, tunnel, rail and terrain
## heights. Layout builders, the streamer, the traffic graph, the map and the boats all read it.
## Chunk (cx, cy) = 500 x 500 m. City grid: columns 0..6, rows 0..5, plus row 6 for the quarry / old base.

const CHUNK_SIZE: float = 500.0

## District indexes = CrimeSystem / DistrictData order.
const SOUTH_QUARTER: int = 0
const OLD_MARKET: int = 1
const INDUSTRIAL: int = 2
const HARBOR: int = 3
const DOWNTOWN: int = 4
const HILL: int = 5
const OUTSKIRTS: int = 6
const DISTRICT_COUNT: int = 7

const DISTRICT_IDS: Array[StringName] = [&"south_quarter", &"old_market", &"industrial", &"harbor", &"downtown",
		&"hill", &"outskirts"]

## Built area of each inner district (x, z). The outskirts are everything on land outside them.
const DISTRICT_RECTS: Dictionary[int, Rect2] = {
	SOUTH_QUARTER: Rect2(1000.0, 1500.0, 1000.0, 1000.0),
	OLD_MARKET: Rect2(150.0, 1500.0, 850.0, 1000.0),
	INDUSTRIAL: Rect2(2000.0, 1500.0, 940.0, 1000.0),
	HARBOR: Rect2(0.0, 90.0, 1000.0, 1290.0),
	DOWNTOWN: Rect2(1000.0, 90.0, 1000.0, 1290.0),
	HILL: Rect2(2000.0, 90.0, 940.0, 1290.0),
}

## Chunks whose scenes belong to each district's generator run (a chunk has exactly one owner).
const DISTRICT_CHUNKS: Dictionary[int, Array] = {
	SOUTH_QUARTER: [Vector2i(2, 3), Vector2i(3, 3), Vector2i(2, 4), Vector2i(3, 4)],
	OLD_MARKET: [Vector2i(0, 3), Vector2i(1, 3), Vector2i(0, 4), Vector2i(1, 4)],
	INDUSTRIAL: [Vector2i(4, 3), Vector2i(5, 3), Vector2i(4, 4), Vector2i(5, 4)],
	HARBOR: [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 2), Vector2i(1, 2)],
	DOWNTOWN: [Vector2i(2, 0), Vector2i(3, 0), Vector2i(2, 1), Vector2i(3, 1), Vector2i(2, 2), Vector2i(3, 2)],
	HILL: [Vector2i(4, 0), Vector2i(5, 0), Vector2i(4, 1), Vector2i(5, 1), Vector2i(4, 2), Vector2i(5, 2)],
	OUTSKIRTS: [Vector2i(0, 5), Vector2i(1, 5), Vector2i(2, 5), Vector2i(3, 5), Vector2i(4, 5), Vector2i(5, 5),
			Vector2i(6, 5), Vector2i(6, 0), Vector2i(6, 1), Vector2i(6, 2), Vector2i(6, 3), Vector2i(6, 4),
			Vector2i(3, 6), Vector2i(4, 6)],
}

# --- Water -----------------------------------------------------------------------------------------------
## Sea level. Streets are at y 0, quays and river walls drop to the water.
const WATER_Y: float = -2.0
## The shore line: west of it is sea (the harbour basin and piers reach into it).
const SHORE_X: float = 150.0
## Boats drift back beyond this (partA: 800 m from the shore).
const SEA_LIMIT_X: float = -800.0
## River band (z), flowing from the east edge to the sea.
const RIVER_Z0: float = 1380.0
const RIVER_Z1: float = 1500.0
const RIVER_X0: float = 150.0
const RIVER_X1: float = 3500.0

# --- Crossings of the river (all run north-south) ---------------------------------------------------------
const HARBOR_BRIDGE_X: float = 230.0
const LIBERTY_BRIDGE_X: float = 1560.0
const EAST_BRIDGE_X: float = 2400.0
## Road deck height of the bridges at mid river (ramps start at the banks' first cross street).
const BRIDGE_DECK_Y: float = 6.0
## The freight rail runs on the upper deck of the East Bridge.
const EAST_BRIDGE_RAIL_Y: float = 13.0
## River tunnel: from Street 2 (south portal) to downtown (north portal), 200 m east of Liberty Avenue.
const TUNNEL_X: float = 1760.0
const TUNNEL_SOUTH_Z: float = 1600.0
const TUNNEL_NORTH_Z: float = 1170.0
const TUNNEL_FLOOR_Y: float = -9.0

# --- Main roads (centre lines) ----------------------------------------------------------------------------
## Coast road (2 lanes each way) along the sea, over the Harbor Bridge.
const COAST_ROAD_X: float = 230.0
## Ring road (2 lanes each way, 90 km/h): north, east and south sides; the west side is the coast road.
const RING_NORTH_Z: float = 60.0
const RING_EAST_X: float = 2970.0
const RING_SOUTH_Z: float = 2540.0
const RING_HALF_ROAD: float = 9.0
const LIBERTY_X: float = 1560.0
## Highway 9: straight east-west in the outskirts, km 12 at its west end to km 15 at the airport road.
const HIGHWAY_9_Z: float = 2680.0
const HIGHWAY_9_X0: float = 420.0
const HIGHWAY_9_X1: float = 3320.0
const HIGHWAY_9_HALF_ROAD: float = 8.0

## Where east-west streets cross a district border (z of the centre line). Both neighbours MUST have a street
## there with the same z and half_road 7, so traffic and the player pass from one to the other.
const CONNECT_X1000_SOUTH: Array[float] = [1627.0, 1791.0, 1955.0, 2119.0, 2283.0, 2447.0]
const CONNECT_X2000_SOUTH: Array[float] = [1627.0, 1791.0, 1955.0, 2119.0, 2283.0, 2447.0]
const CONNECT_X1000_NORTH: Array[float] = [1310.0, 1050.0, 790.0, 530.0, 270.0]
const CONNECT_X2000_NORTH: Array[float] = [1310.0, 790.0, 270.0]
## North-south roads that meet the south ring road (x): coast, market, interchange 9, Liberty, industrial.
const RING_SOUTH_JUNCTIONS_X: Array[float] = [230.0, 480.0, 760.0, 1560.0, 2400.0]
## North-south roads that meet the north ring road (x).
const RING_NORTH_JUNCTIONS_X: Array[float] = [230.0, 620.0, 1300.0, 1560.0, 2400.0]
## East-west roads that meet the east ring road (z).
const RING_EAST_JUNCTIONS_Z: Array[float] = [790.0, 1791.0, 2283.0]
## Interchange 9 (ring road -> Highway 9 link road).
const INTERCHANGE_9_X: float = 760.0

# --- Rail -------------------------------------------------------------------------------------------------
## Freight line polyline (x, y, z): rail yard, north over the East Bridge, west along the north bank, container
## terminal. "Water junction" (mission 2.5) is the stop on the north bank.
const FREIGHT_LINE: Array[Vector3] = [
	Vector3(2620.0, 0.4, 2230.0), Vector3(2620.0, 0.4, 1780.0), Vector3(2560.0, 2.0, 1680.0),
	Vector3(2412.0, 13.0, 1530.0), Vector3(2412.0, 13.0, 1360.0), Vector3(2360.0, 11.0, 1345.0),
	Vector3(2120.0, 0.4, 1350.0), Vector3(1000.0, 0.4, 1350.0), Vector3(640.0, 0.4, 1350.0),
	Vector3(560.0, 0.4, 1290.0), Vector3(540.0, 0.4, 1080.0),
]
const WATER_JUNCTION: Vector3 = Vector3(1960.0, 0.4, 1350.0)
## Red line: elevated over Cypress Avenue in the South Quarter, then underground below Liberty Avenue.
const METRO_X: float = 1560.0
const METRO_TRACK_Y: float = -12.0
const METRO_CENTRAL_SQUARE_Z: float = 660.0
const METRO_CITY_HALL_Z: float = 330.0

# --- Terrain ---------------------------------------------------------------------------------------------
const HILL_PEAK: Vector2 = Vector2(2560.0, 420.0)
const HILL_HEIGHT: float = 60.0
const HILL_RADIUS: float = 540.0
const RADIO_HILL_PEAK: Vector2 = Vector2(3260.0, 900.0)
const RADIO_HILL_HEIGHT: float = 80.0
const RADIO_HILL_RADIUS: float = 300.0
const QUARRY_CENTER: Vector2 = Vector2(1960.0, 2860.0)
const QUARRY_RADIUS: float = 125.0
const QUARRY_DEPTH: float = 40.0
## Old army base south of the quarry (chunks row 6).
const BASE_CENTER: Vector2 = Vector2(1990.0, 3190.0)
## Runway (north-south) of the small airport in the east wing.
const RUNWAY_X: float = 3270.0
const RUNWAY_Z0: float = 1650.0
const RUNWAY_Z1: float = 2550.0


## District index at a world point (outskirts for everything outside the inner rectangles).
static func district_at(p: Vector3) -> int:
	var q: Vector2 = Vector2(p.x, p.z)
	for d: int in DISTRICT_RECTS.keys():
		if DISTRICT_RECTS[d].has_point(q):
			return d
	if q.y >= RIVER_Z0 and q.y < RIVER_Z1 and q.x < 2940.0:
		# On a bridge / the river: the southern neighbour.
		return OLD_MARKET if q.x < 1000.0 else (SOUTH_QUARTER if q.x < 2000.0 else INDUSTRIAL)
	if q.x < SHORE_X:
		return HARBOR if q.y < RIVER_Z1 else OLD_MARKET
	return OUTSKIRTS


## District that owns chunk [param c] (-1 = no chunk there).
static func district_of_chunk(c: Vector2i) -> int:
	for d: int in DISTRICT_CHUNKS.keys():
		if DISTRICT_CHUNKS[d].has(c):
			return d
	return -1


## Every chunk of the city.
static func all_chunks() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d: int in DISTRICT_CHUNKS.keys():
		for c: Vector2i in DISTRICT_CHUNKS[d]:
			out.append(c)
	return out


static func chunk_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CHUNK_SIZE), floori(p.z / CHUNK_SIZE))


## Terrain height (m) of the bare ground at (x, z): 0 in the flat city, a smooth hill in the Hill district, the
## radio hill in the east wing and the terraced quarry pit. Roads and lots there follow it.
static func ground_height(x: float, z: float) -> float:
	var h: float = 0.0
	h += _bump(Vector2(x, z), HILL_PEAK, HILL_RADIUS, HILL_HEIGHT)
	h += _bump(Vector2(x, z), RADIO_HILL_PEAK, RADIO_HILL_RADIUS, RADIO_HILL_HEIGHT)
	var dq: float = Vector2(x, z).distance_to(QUARRY_CENTER)
	if dq < QUARRY_RADIUS:
		# Four terraces of 10 m each.
		var t: float = 1.0 - dq / QUARRY_RADIUS
		var level: float = clampf(t * 5.0, 0.0, 4.0)
		var step: float = floorf(level) + smoothstep(0.55, 1.0, level - floorf(level))
		h -= minf(step, 4.0) * QUARRY_DEPTH * 0.25
	return h


static func _bump(p: Vector2, center: Vector2, radius: float, height: float) -> float:
	var d: float = p.distance_to(center) / radius
	if d >= 1.0:
		return 0.0
	var k: float = 1.0 - d * d
	return height * k * k
