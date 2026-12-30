class_name StageCombat
extends RefCounted
## The seam between the missions and the combat area (PlayerGear, PlayerLoadout, CombatBus): one file knows both. Works
## without that area too - then PlayerTools and MissionStage do the few things missions need by themselves.

const BUS: String = "res://core/combat/combat_bus.gd"
const VIEW_NONE: int = 0
const HANDS: StringName = &"hands"

var stage: MissionStage = null
## PlayerGear (keys, views, weapons), null when this build has none.
var gear: Node = null


func _init(owner_stage: MissionStage) -> void:
	stage = owner_stage
	gear = stage.world.player.get(&"gear") as Node
	if gear == null or not ResourceLoader.exists(BUS):
		return
	var bus: Object = (load(BUS) as GDScript).call(&"get_bus") as Object
	bus.connect(&"noise_made", stage.on_combat_noise)
	bus.connect(&"civilian_hit", stage.on_combat_civilian_hit)


## True when the combat area runs the officer's hands: weapons, binoculars, camera, torch, marks, wounds, hospital.
func is_there() -> bool:
	return gear != null


## A tool or weapon for this mission before its rank (GearCatalog ids); it goes back at the end by itself.
func lend(item_id: StringName) -> void:
	if gear != null:
		(gear.get(&"loadout") as Node).call(&"grant_temporary", item_id)


## No weapon to be seen.
func undercover(on: bool) -> void:
	if gear != null:
		(gear.get(&"loadout") as Node).call(&"set_undercover", on)


## No weapon or tool in his hands (then a crouching officer throws a can).
func has_bare_hands() -> bool:
	return gear != null and (gear.get(&"loadout") as Node).get(&"current") == HANDS


## A suspect fights or runs from now on. The combat area's suspect starts his own fight.
func set_mode(suspect: Suspect, mode: Suspect.Mode) -> void:
	if suspect.has_method(&"enter_mode"):
		suspect.call(&"enter_mode", mode)
		return
	suspect.mode = mode
	suspect.arrestable.force_state(ArrestableComponent.State.FLEEING)
