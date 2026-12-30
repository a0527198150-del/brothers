class_name PlateRegistry
extends RefCounted
## What the police computer knows about a plate (partA "בדיקת לוחיות"): clean, stolen, owner wanted, a plate that
## belongs to another car, or a crime family's car - with the owner's name and, with the car computer, where the
## city cameras saw it last. Missions write their own cars in with register(); the rest is decided once per plate
## and then stays the same.

const _KEY: StringName = &"plate_registry"

const RESULT_KEYS: Dictionary[StringName, String] = {
	CriminalCars.PLATE_CLEAN: "PLATE_CLEAN", CriminalCars.PLATE_STOLEN: "PLATE_STOLEN", CriminalCars.PLATE_WANTED: "PLATE_WANTED",
	CriminalCars.PLATE_FAKE: "PLATE_FAKE", CriminalCars.PLATE_FAMILY: "PLATE_FAMILY"}

## plate -> {plate, result, family, owner, vehicle, last_seen}
var records: Dictionary[String, Dictionary] = {}
## Plates the spies photographed (שמוליק): their cars are marked at once.
var spied: Array[String] = []


static func get_shared() -> PlateRegistry:
	var shared: PlateRegistry = VehicleCache.get_value(_KEY) as PlateRegistry
	if shared == null:
		shared = PlateRegistry.new()
		VehicleCache.set_value(_KEY, shared)
	return shared


## Writes a mission's car in: [param result] a CriminalCars.PLATE_* id.
func register(plate: String, result: StringName, owner_name: String = "", family: StringName = &"", vehicle: StringName = &"") -> Dictionary:
	var record: Dictionary = {"plate": plate, "result": result, "owner": owner_name, "family": family, "vehicle": vehicle}
	records[plate] = record
	return record


## The answer for [param plate]. [param kind] = kind of criminal car (&"" = an honest one), [param vehicle] its type.
func check(plate: String, kind: StringName = &"", vehicle: StringName = &"", district: int = 0, wanted: bool = false) -> Dictionary:
	if records.has(plate):
		return records[plate]
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = plate.hash()
	var result: StringName = CriminalCars.PLATE_CLEAN
	var family: StringName = &""
	if kind != &"":
		result = CriminalCars.pick_result(rng, kind)
		if wanted and result == CriminalCars.PLATE_CLEAN:
			result = CriminalCars.PLATE_WANTED
		if result == CriminalCars.PLATE_FAMILY:
			family = CriminalCars.family_of(district)
	return register(plate, result, make_owner_name(rng), family, vehicle)


## True when the answer is a reason to arrest.
static func is_offence(record: Dictionary) -> bool:
	return StringName(str(record.get("result", ""))) != CriminalCars.PLATE_CLEAN


## A man's name from the string table (PLATE_FIRST_n / PLATE_LAST_n).
static func make_owner_name(rng: RandomNumberGenerator) -> String:
	const FIRST: int = 12
	const LAST: int = 12
	return "%s %s" % [TranslationServer.translate(StringName("PLATE_FIRST_%d" % rng.randi_range(1, FIRST))),
			TranslationServer.translate(StringName("PLATE_LAST_%d" % rng.randi_range(1, LAST)))]


func add_spied(plate: String) -> void:
	if not spied.has(plate):
		spied.append(plate)
