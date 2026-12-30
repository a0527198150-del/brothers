class_name NeighbourhoodRules
extends RefCounted
## The plan's table of how a district looks at every crime level (partA), from data/districts/neighbourhood.json: share
## of graffiti, of burning lamps, of open shops, how many people walk, and what stands in the street. Static reads.

const PATH: String = "res://data/districts/neighbourhood.json"

## Lower part of a level where its look goes over to the next level's.
const CHANGE_BAND: float = 0.4

static var _data: Dictionary = {}


static func get_data() -> Dictionary:
	if _data.is_empty():
		_data = StationData.read(PATH)
	return _data


## Row of the table for a crime value: {"id", "graffiti", "lamps", "shops", "people"}.
static func get_row(crime: float) -> Dictionary:
	var tiers: Array = StationData.list(get_data()["tiers"])
	for row: Dictionary in tiers:
		if crime >= StationData.f(row["from"]) and crime > 0.0:
			return row
	return tiers[-1]


## Share 0..1 of [param what] (&"graffiti", &"lamps", &"shops") or the factor of &"people". Between two levels the value
## moves with the crime meter, so every percent changes something.
static func get_share(what: StringName, crime: float) -> float:
	var tiers: Array = StationData.list(get_data()["tiers"])
	var upper: float = 100.0
	for index: int in tiers.size():
		var from: float = StationData.f(tiers[index]["from"])
		if crime >= from and (crime > 0.0 or index == tiers.size() - 1):
			var here: float = StationData.f(tiers[index][String(what)])
			if index == tiers.size() - 1:
				return here
			var next: float = StationData.f(tiers[index + 1][String(what)])
			# Most of a level holds its value; near its lower end it goes over to the next one, so nothing jumps.
			var place: float = clampf((crime - from) / maxf(upper - from, 1.0), 0.0, 1.0)
			return lerpf(next, here, clampf(place / CHANGE_BAND, 0.0, 1.0))
		upper = from
	return 1.0


## Factor of the people in the street of a district now.
static func get_people_factor(district: int) -> float:
	return get_share(&"people", CrimeSystem.get_crime(district))


## Text key: what changed in the street at the present level.
static func get_change_key(district: int) -> String:
	var keys: Array = StationData.list(StationData.dict(get_data()["changes"]).get(str(district), []))
	return str(keys[clampi(CrimeSystem.get_tier(district), 0, keys.size() - 1)]) if not keys.is_empty() else ""


static func get_props(district: int) -> Array:
	return StationData.list(StationData.dict(get_data()["props"]).get(str(district), []))


## Crime value at which one thing of a prop row changes: [param roll] 0..1 spreads them, so they come one after another
## and not all at once (up to 12 points below or above the level).
static func get_threshold(row: Dictionary, roll: float) -> float:
	if row.has("below"):
		var below: float = StationData.f(row["below"])
		return below if below <= 0.0 else maxf(below - roll * 12.0, 1.0)
	return StationData.f(row["above"]) + roll * 12.0


static func is_wanted(row: Dictionary, threshold: float, crime: float) -> bool:
	return crime <= threshold if row.has("below") else crime >= threshold
