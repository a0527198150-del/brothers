class_name CombatBus
extends RefCounted
## One place where everything about shooting, injuries, gear and evidence is announced. Missions, scoring,
## radio, HUD, audio and other areas connect here instead of to every actor:
##   CombatBus.get_bus().photo_taken.connect(_on_photo)
## The object lives as long as the game; disconnect when your node leaves the tree (Godot does it for
## methods of freed objects).

## Any shot of a firearm. [param in_danger] = justified (a crime with weapons or someone fired at the police).
## [param lethal] = false for rubber rounds.
signal shot_fired(shooter: Node3D, in_danger: bool, from: Vector3, to: Vector3, lethal: bool)
## An armed suspect gave up and nobody fired in that encounter.
signal shot_prevented(suspect: Node3D)
## The player's trigger was blocked: &"kid", &"civilian", &"officer", &"surrendered", &"zone", &"allowed".
signal trigger_blocked(reason: StringName)
## Should never happen (the trigger is blocked); scoring still listens.
signal civilian_hit(victim: Node3D)
## A suspect was put out of action. [param cause] = GearItemData id, &"tackle", &"dog", &"fall".
signal suspect_neutralized(suspect: Node3D, cause: StringName, non_lethal: bool)
## A suspect is in cuffs (by anybody).
signal suspect_arrested(suspect: Node3D)
## A suspect was hit but goes on; [param zone] = CombatMath.ZONE_*.
signal suspect_hit(suspect: Node3D, zone: StringName, cause: StringName)
signal severe_injury_started(suspect: Node3D)
signal first_aid_given(suspect: Node3D, by: Node3D)
signal life_saved(suspect: Node3D)
## Told only by one radio line, never shown.
signal suspect_not_survived(suspect: Node3D)
signal ambulance_called(at: Vector3)
signal ambulance_arrived(at: Vector3)
## The player took damage from [param direction] (unit vector from him to the shooter).
signal player_hit(amount: float, direction: Vector3)
## Health 0; [param seconds] = time a partner has.
signal player_down(seconds: float)
signal player_helped_up(by: Node3D, health: float)
## Nobody came: hospital, fee paid. [param returned_to] = &"checkpoint" or &"patrol".
signal hospital_visit(fee: int, returned_to: StringName)
## A recruited officer (not Rafi / Meir) was hurt: level = &"light", &"wounded", &"severe" (partD: 1 / 3 / 7 days).
signal officer_injured(officer_id: StringName, level: StringName)
signal combat_started(center: Vector3)
signal combat_ended(center: Vector3)
## A fighter gave up because of his morale (not only the shout).
signal fighter_surrendered(suspect: Node3D)
## A guard noticed something / raised the alarm / lost interest.
signal guard_suspicious(guard: Node3D)
signal guard_alarmed(guard: Node3D)
signal silent_takedown(guard: Node3D, by: Node3D)
## A noise guards may hear.
signal noise_made(at: Vector3, radius_m: float, source: Node3D)
## A photo of the evidence camera: ids of everything in it and the quality 0..100 of the best one.
signal photo_taken(subjects: Array[StringName], quality: int)
signal trace_collected(trace_id: StringName, kind: StringName)
signal lab_result_ready(trace_id: StringName, kind: StringName)
signal door_opened(door: Node3D, how: StringName, by: Node3D)
signal cover_broken(at: Vector3, material: StringName)
signal spike_strip_placed(strip: Node3D)
signal spike_strip_hit(strip: Node3D, vehicle: Node3D)
signal gear_changed(item_id: StringName)
signal gear_refilled(where: StringName)

static var _bus: CombatBus = null


## The shared bus.
static func get_bus() -> CombatBus:
	if _bus == null:
		_bus = CombatBus.new()
	return _bus
