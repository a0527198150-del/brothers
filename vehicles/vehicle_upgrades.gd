class_name VehicleUpgrades
extends RefCounted
## What Buddy has fitted to one vehicle, and what it changes in the driving (partD "מוסך באדי"). The vehicle asks
## the factors; buying, prices and the time in the garage are VehicleFleet's.

var installed: Array[StringName] = []
## The paint in use (one of the owned paints).
var paint: StringName = &"paint_classic"


func has(id: StringName) -> bool:
	return installed.has(id)


## Highest level fitted in [param slot] (0 = nothing).
func level(slot: StringName) -> int:
	var best: int = 0
	for id: StringName in installed:
		var u: GarageUpgrade = GarageCatalog.get_default().find(id)
		if u != null and u.slot == slot:
			best = maxi(best, u.level)
	return best


## Effect of the best fitted upgrade of its slot (0 when none has it). In the tyre and brake slots both "wet"
## effects add up.
func effect(key: StringName) -> float:
	var per_slot: Dictionary = {}
	for id: StringName in installed:
		var u: GarageUpgrade = GarageCatalog.get_default().find(id)
		if u == null or not u.effects.has(key):
			continue
		if u.slot == &"paint" and id != paint:
			continue
		if u.level >= int(per_slot.get(u.slot, Vector2.ZERO).x):
			per_slot[u.slot] = Vector2(float(u.level), u.effects[key])
	var total: float = 0.0
	for v: Vector2 in per_slot.values():
		total += v.y
	return total


func install(id: StringName) -> void:
	if not installed.has(id):
		installed.append(id)
	var u: GarageUpgrade = GarageCatalog.get_default().find(id)
	if u != null and u.slot == &"paint":
		paint = id


## Siren tones the car has: lights only, the wail, and what was bought.
func get_siren_tones() -> Array[int]:
	var tones: Array[int] = [0, 1]
	for id: StringName in installed:
		var u: GarageUpgrade = GarageCatalog.get_default().find(id)
		if u != null and u.slot == &"siren" and not tones.has(int(u.effects.get(&"siren_tone", 1.0))):
			tones.append(int(u.effects[&"siren_tone"]))
	tones.sort()
	return tones


func get_state() -> Dictionary:
	var ids: Array[String] = []
	for id: StringName in installed:
		ids.append(String(id))
	return {"installed": ids, "paint": String(paint)}


func apply_state(state: Dictionary) -> void:
	installed.clear()
	for id: Variant in state.get("installed", []):
		installed.append(StringName(str(id)))
	paint = StringName(str(state.get("paint", "paint_classic")))
