class_name BusLines
extends RefCounted
## The three yellow bus lines (partA): 1 Liberty Avenue from the south interchange to the city hall, 2 the coast
## road from the Old Market to the harbour, 3 the South Quarter - industrial - East Bridge - the Hill. `ends` are
## the turning points; `stops` are on the road's centre line, a shelter stands on both sides of the road there.

const LINES: Array[Dictionary] = [
	{"id": 1, "ends": [Vector3(1560.0, 0.0, 2480.0), Vector3(1560.0, 0.0, 300.0)],
			"stops": [Vector3(1560.0, 0.0, 2406.0), Vector3(1560.0, 0.0, 2160.0), Vector3(1560.0, 0.0, 1914.0),
			Vector3(1560.0, 0.0, 1668.0), Vector3(1560.0, 0.0, 1180.0), Vector3(1560.0, 0.0, 920.0),
			Vector3(1560.0, 0.0, 700.0), Vector3(1560.0, 0.0, 400.0)]},
	{"id": 2, "ends": [Vector3(230.0, 0.0, 2430.0), Vector3(230.0, 0.0, 180.0)],
			"stops": [Vector3(230.0, 0.0, 2380.0), Vector3(230.0, 0.0, 2040.0), Vector3(230.0, 0.0, 1710.0),
			Vector3(230.0, 0.0, 1180.0), Vector3(230.0, 0.0, 900.0), Vector3(230.0, 0.0, 620.0), Vector3(230.0, 0.0, 330.0)]},
	{"id": 3, "ends": [Vector3(1330.0, 0.0, 1791.0), Vector3(2400.0, 0.0, 740.0)],
			"stops": [Vector3(1440.0, 0.0, 1791.0), Vector3(1690.0, 0.0, 1791.0), Vector3(1900.0, 0.0, 1791.0),
			Vector3(2120.0, 0.0, 1791.0), Vector3(2310.0, 0.0, 1791.0), Vector3(2400.0, 0.0, 1200.0), Vector3(2400.0, 0.0, 900.0)]},
]
const STOP_SECONDS: float = 15.0


## Every stop once: {line, position}.
static func all_stops() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for l: Dictionary in LINES:
		for p: Vector3 in l["stops"]:
			out.append({"line": int(l["id"]), "position": p})
	return out


## The line with [param id] (empty = none).
static func get_line(id: int) -> Dictionary:
	for l: Dictionary in LINES:
		if int(l["id"]) == id:
			return l
	return {}
