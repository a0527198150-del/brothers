class_name CombatBridge
extends Node
## Listens to the combat and forensic systems (CombatBus, EvidenceLog), when they are in the game, and writes what they
## say into the case files and the statistics: a trace that was collected goes to the evidence store and waits for the
## laboratory, a good photo is evidence, a life saved and a shooting prevented are counted.

const BUS_PATH: String = "res://core/combat/combat_bus.gd"
const LOG_PATH: String = "res://core/combat/evidence_log.gd"
## Kinds of EvidenceLog -> evidence of the case files.
const KINDS: Dictionary[StringName, StringName] = {
	&"fingerprint": &"fingerprint", &"footprint": &"footprint", &"tire_track": &"tire_track", &"shell_case": &"shell", &"counterfeit": &"fake_bill",
	&"document": &"document", &"sample": &"sample", &"weapon": &"weapon",
}
const GOOD_PHOTO: int = 60
## The story evidence of a mission carries its points; what is picked up on the way adds one.
const MISSION_POINTS: int = 1

var link: StationLink = null
var _photo_days: Dictionary[StringName, int] = {}


func setup(station_link: StationLink) -> void:
	link = station_link
	if not ResourceLoader.exists(BUS_PATH):
		return
	var bus: Object = (load(BUS_PATH) as GDScript).call(&"get_bus")
	_hook(bus, &"trace_collected", on_trace)
	_hook(bus, &"photo_taken", on_photo)
	# Methods, not lambdas: the bus outlives this node, and a lambda without self stays connected (it counted twice in the
	# next world, and Godot crashed at exit when the bus was freed after the script).
	_hook(bus, &"life_saved", _on_life_saved)
	_hook(bus, &"shot_prevented", _on_shot_prevented)


static func _hook(bus: Object, signal_name: StringName, target: Callable) -> void:
	if bus != null and bus.has_signal(signal_name):
		bus.connect(signal_name, target)


func _on_life_saved(_suspect: Variant) -> void:
	StationOps.stats.add(&"lives_saved")


func _on_shot_prevented(_suspect: Variant) -> void:
	StationOps.stats.add(&"shootings_prevented")


## A trace was put in a bag. Returns the id of the evidence ("" when it is of no use for a case).
func on_trace(trace_id: StringName, kind: StringName) -> String:
	if not KINDS.has(kind):
		return ""
	var entry: Dictionary = {}
	if ResourceLoader.exists(LOG_PATH):
		entry = (load(LOG_PATH) as GDScript).call(&"find", trace_id)
	var info: Dictionary = _place_of(entry)
	info["quality"] = StationData.i(entry.get("quality", 70))
	if MissionManager.has_active_mission():
		info["points"] = MISSION_POINTS
	return CaseFiles.add_evidence(KINDS[kind], info)


## A photo with something in it. The same thing is evidence once a day.
func on_photo(subjects: Array, quality: int) -> void:
	if quality < GOOD_PHOTO:
		return
	for subject: Variant in subjects:
		var id: StringName = StringName(str(subject))
		if id == &"" or _photo_days.get(id, 0) == TimeWeather.day:
			continue
		_photo_days[id] = TimeWeather.day
		var info: Dictionary = _place_of({})
		info["quality"] = quality
		if MissionManager.has_active_mission():
			info["points"] = MISSION_POINTS
		CaseFiles.add_evidence(&"photo", info)
		return


func _place_of(entry: Dictionary) -> Dictionary:
	var at: Vector3 = Vector3(StationData.f(entry["x"]), 0.0, StationData.f(entry["z"])) if entry.has("x") else link.get_player_position()
	var district: int = CityPlan.district_at(at)
	return {"district": district, "place_key": CrimeSystem.get_district_name_key(district)}
