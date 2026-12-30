class_name CriminalCars
extends RefCounted
## The kinds of criminal cars (partA "רכבי הפושעים" and its decision table): which vehicles, who sits in them, how
## they drive, what can be seen from outside, what the plate check says, and what the driver does when the police
## lights go on behind him. Every number of that lives here.

const STOLEN: StringName = &"stolen_car"
const GANG: StringName = &"gang_car"
const SMUGGLER: StringName = &"smuggling_van"
const COUNTERFEIT: StringName = &"counterfeit_truck"
const GETAWAY: StringName = &"getaway_car"

## What the driver does (decision table).
const DECIDE_STOP: StringName = &"stop"
const DECIDE_FLEE: StringName = &"flee"
const DECIDE_RAM: StringName = &"ram"

## Results of a plate check.
const PLATE_CLEAN: StringName = &"clean"
const PLATE_STOLEN: StringName = &"stolen"
const PLATE_WANTED: StringName = &"wanted"
const PLATE_FAKE: StringName = &"fake"
const PLATE_FAMILY: StringName = &"family"

## stop / flee / ram in percent. district = weight per district (CrimeSystem order: south quarter, market, industrial,
## port, downtown, hillside, outskirts); night = factor after dark; speed = of the lane's limit; people = min, max;
## results = weights of the plate check; stress = how fast his nerves go; suspect = archetype of the people inside.
const TABLE: Dictionary[StringName, Dictionary] = {
	STOLEN: {
		"stop": 20, "flee": 75, "ram": 5, "district": [3.0, 3.0, 1.5, 1.5, 2.5, 3.0, 2.0], "night": 1.0, "speed": 1.25, "people": [1, 2],
		"vehicles": [&"hatchback", &"sedan", &"old_sedan", &"sports_car", &"luxury_sedan"],
		"results": {PLATE_STOLEN: 0.8, PLATE_FAKE: 0.2}, "stress": 1.2, "driver": &"nervous", "suspect": &"petty", "red": 0.5,
	},
	GANG: {
		"stop": 30, "flee": 55, "ram": 15, "district": [4.0, 3.0, 2.0, 2.0, 1.0, 0.5, 3.0], "night": 1.4, "speed": 0.8, "people": [2, 4],
		"vehicles": [&"muscle_car", &"old_sedan", &"black_suv", &"sedan"],
		"results": {PLATE_FAMILY: 0.55, PLATE_WANTED: 0.25, PLATE_CLEAN: 0.2}, "stress": 0.9, "driver": &"criminal", "suspect": &"gang_member",
		"red": 0.2,
	},
	SMUGGLER: {
		"stop": 25, "flee": 70, "ram": 5, "district": [0.5, 0.8, 1.0, 4.0, 0.5, 0.2, 2.5], "night": 3.0, "speed": 1.15, "people": [1, 2],
		"vehicles": [&"small_van", &"box_truck", &"pickup"],
		"results": {PLATE_FAKE: 0.6, PLATE_FAMILY: 0.4}, "stress": 1.0, "driver": &"criminal", "suspect": &"gang_member", "red": 0.15,
	},
	COUNTERFEIT: {
		"stop": 50, "flee": 50, "ram": 0, "district": [0.2, 0.5, 4.0, 0.8, 0.8, 0.2, 0.8], "night": 1.2, "speed": 0.7, "people": [1, 2],
		"vehicles": [&"box_truck", &"flour_truck", &"refrigerated_truck"],
		"results": {PLATE_FAMILY: 0.5, PLATE_CLEAN: 0.35, PLATE_FAKE: 0.15}, "stress": 1.3, "driver": &"nervous", "suspect": &"petty", "red": 0.0,
	},
	GETAWAY: {
		"stop": 0, "flee": 95, "ram": 5, "district": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0], "night": 1.0, "speed": 1.9, "people": [2, 3],
		"vehicles": [&"muscle_car", &"sports_car", &"black_suv"],
		"results": {PLATE_STOLEN: 0.7, PLATE_FAKE: 0.3}, "stress": 0.7, "driver": &"getaway", "suspect": &"gang_member", "red": 1.0,
	},
}
## Above this crime level more of them flee (percentage points).
const HIGH_CRIME: float = 75.0
const HIGH_CRIME_FLEE_BONUS: int = 10
## Chance of every sign on a criminal car (dark windows, dirty plate, broken lamp, a missing hubcap).
const SIGN_CHANCES: Dictionary[StringName, float] = {&"tint": 0.55, &"dirty_plate": 0.4, &"broken_lamp": 0.3, &"no_hubcap": 0.25}
## The crime family behind the cars of each district.
const FAMILIES: Array[StringName] = [&"snake", &"snake", &"baron", &"captain", &"fox", &"fox", &"shadow"]


static func get_type(type: StringName) -> Dictionary:
	return TABLE.get(type, TABLE[STOLEN])


## Picks a kind for a district and hour (never the getaway car: that one follows a robbery).
static func pick(rng: RandomNumberGenerator, district: int, night: bool) -> StringName:
	var total: float = 0.0
	var weights: PackedFloat32Array = PackedFloat32Array()
	for id: StringName in TABLE.keys():
		var w: float = float((TABLE[id]["district"] as Array)[clampi(district, 0, 6)]) * (float(TABLE[id]["night"]) if night else 1.0)
		weights.append(w)
		total += w
	var roll: float = rng.randf() * total
	var i: int = 0
	for id: StringName in TABLE.keys():
		roll -= weights[i]
		if roll <= 0.0 and weights[i] > 0.0:
			return id
		i += 1
	return STOLEN


static func pick_vehicle(rng: RandomNumberGenerator, type: StringName) -> StringName:
	var list: Array = get_type(type)["vehicles"]
	return list[rng.randi_range(0, list.size() - 1)]


## What the driver decides when the lights go on behind him.
static func decide(rng: RandomNumberGenerator, type: StringName, crime: float) -> StringName:
	var row: Dictionary = get_type(type)
	var flee: int = int(row["flee"])
	var stop: int = int(row["stop"])
	if crime > HIGH_CRIME:
		var extra: int = mini(HIGH_CRIME_FLEE_BONUS, stop)
		flee += extra
		stop -= extra
	var roll: int = rng.randi_range(0, 99)
	if roll < stop:
		return DECIDE_STOP
	return DECIDE_FLEE if roll < stop + flee else DECIDE_RAM


static func pick_result(rng: RandomNumberGenerator, type: StringName) -> StringName:
	var results: Dictionary = get_type(type)["results"]
	var roll: float = rng.randf()
	for id: StringName in results.keys():
		roll -= float(results[id])
		if roll <= 0.0:
			return id
	return PLATE_CLEAN


static func family_of(district: int) -> StringName:
	return FAMILIES[clampi(district, 0, FAMILIES.size() - 1)]
