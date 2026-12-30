class_name SuspectConfig
extends RefCounted
## Turns the config Dictionary of spawn_suspect(config) into a complete one: archetype defaults
## first, then the keys the caller gave. Every AI number of a suspect lives here or in the archetype
## table below (proposals for balancing; partE §1.6, §3.2, §3.5).
##
## Keys (all optional):
##   id: StringName            mission / radio id (default "suspect_<n>")
##   archetype: StringName     thief, gang_member, smuggler, boss_guard, professional, boss
##   armed: bool               carries a weapon (partE §3.2: -20 to the surrender score)
##   may_shoot: bool           only with armed; never at a kid or with a kid in the line (KidSafety)
##   courage: float 0..1       how willing he is to fight instead of running
##   preferred_flight: StringName  foot, car, hide, any
##   home_district: int        district index (CrimeSystem); -1 = unknown
##   severe_crime, professional: bool   partE §3.2 facts
##   position: Vector3, yaw: float      where he stands (radians, 0 = facing -Z)
##   look: HumanLook           a fixed look (a man somebody described)
##   look_seed: int            0 = random look (men only: HumanLook.random_suspect)
##   vehicle: Node3D           his getaway car (else the nearest node in group "suspect_vehicles")
##   items: Array[String]      what a search finds (mission item ids, e.g. "black_notebook")
##   flee_speed, walk_speed, stamina: float
##   escape_distance_m, escape_after_s: float   out of reach this long = escaped
##   flee_area_center: Vector3, flee_area_radius: float   keeps the run inside an arena (0 = off)
##   left_alone_flee_chance: float   uncuffed and alone for 20 s -> may run (partE §4.1)
##   aimed_at, dark_alley: bool   partE §3.2 facts the caller knows (a weapon is pointed at him, dark alley)
##   choice: StringName        the answer to the first shout, decided by the mission: surrender, flee_foot, flee_car,
##                             fight, hide ("" = the scored choice)
##   choice_after_car: StringName  surrender or flee_foot when his car was stopped ("" = by courage)
##   look: HumanLook           his look (else HumanLook.random_suspect)
##   route: Array[Vector3]     getaway route for the car (else straight away from the police)
##   weapon: StringName        pistol, shotgun, rifle (EnemyWeapon); only with armed; default by archetype
##   morale: int               courage points 0-100 (40 street, 60 soldier, 80 professional, 90 boss, partE §1.6);
##                             each man gets up to morale_spread more, so they do not all break at once
##   vest: bool, smoke_grenades: int, magazines: int   (-1 = the usual number)
##   group: StringName         men with the same group fight together (else those who stand close)
##   hostile: bool, hostile_range_m: float   opens fire when he sees the police (an ambush)
##   guard: bool               stealth: view cone, noises, suspicion (SuspectAwareness); patrol: Array[Vector3]
##   stands_ground: bool       never runs: fights on or gives up
##   reacts_to_shots: bool     default true: gunfire nearby makes him join in (armed) or run
##   shoot_damage: float       0 = by weapon; shoot_hit_chance = his skill up close 0..1
##   report_to_mission: bool   default true: arrest / escape / search finds go to MissionManager

const ARCHETYPES: Dictionary = {
	&"thief": {"courage": 0.25, "armed": false, "professional": false, "severe_crime": false,
			"preferred_flight": &"foot", "flee_speed": 5.0, "stamina": 120.0, "morale": 40, "shoot_hit_chance": 0.26,
			"weapon": &"pistol", "vest": false, "smoke_grenades": 0},
	&"gang_member": {"courage": 0.5, "armed": false, "professional": false, "severe_crime": false,
			"preferred_flight": &"any", "flee_speed": 4.8, "stamina": 120.0, "morale": 40, "shoot_hit_chance": 0.34,
			"weapon": &"pistol", "vest": false, "smoke_grenades": 0},
	&"smuggler": {"courage": 0.45, "armed": false, "professional": false, "severe_crime": true,
			"preferred_flight": &"car", "flee_speed": 4.6, "stamina": 100.0, "morale": 50, "shoot_hit_chance": 0.36,
			"weapon": &"pistol", "vest": false, "smoke_grenades": 0},
	&"boss_guard": {"courage": 0.8, "armed": true, "professional": true, "severe_crime": true,
			"preferred_flight": &"any", "flee_speed": 4.7, "stamina": 110.0, "morale": 60, "shoot_hit_chance": 0.46,
			"weapon": &"pistol", "vest": false, "smoke_grenades": 0},
	&"professional": {"courage": 0.75, "armed": true, "professional": true, "severe_crime": true,
			"preferred_flight": &"car", "flee_speed": 4.7, "stamina": 110.0, "morale": 80, "shoot_hit_chance": 0.6,
			"weapon": &"rifle", "vest": true, "smoke_grenades": 1},
	&"boss": {"courage": 0.9, "armed": false, "professional": true, "severe_crime": true,
			"preferred_flight": &"car", "flee_speed": 4.2, "stamina": 80.0, "morale": 90, "shoot_hit_chance": 0.52,
			"weapon": &"pistol", "vest": true, "smoke_grenades": 1},
}

const DEFAULTS: Dictionary = {
	"archetype": &"thief",
	"armed": false,
	"may_shoot": false,
	"courage": 0.3,
	"preferred_flight": &"any",
	"home_district": -1,
	"severe_crime": false,
	"professional": false,
	"position": Vector3.ZERO,
	"yaw": 0.0,
	"look_seed": 0,
	"items": [],
	"report_to_mission": true,
	"flee_speed": 4.8,
	"walk_speed": 1.5,
	"escort_speed": 1.7,
	"stamina": 120.0,
	"stamina_drain_per_s": 8.0,
	"stamina_regen_per_s": 6.0,
	"tired_stamina": 20.0,
	"tired_speed_factor": 0.7,
	"escape_distance_m": 60.0,
	"escape_after_s": 60.0,
	"flee_area_center": Vector3.ZERO,
	"flee_area_radius": 0.0,
	"car_search_radius_m": 15.0,
	"left_alone_s": 20.0,
	"left_alone_flee_chance": 0.5,
	"left_alone_radius_m": 6.0,
	"melee_range_m": 1.4,
	"melee_damage": 8.0,
	"melee_interval_s": 1.5,
	"weapon": &"pistol",
	"morale": 40,
	"morale_spread": 8,
	"vest": false,
	"smoke_grenades": 0,
	"magazines": -1,
	"group": &"",
	"hostile": false,
	"hostile_range_m": 24.0,
	"guard": false,
	"patrol": [],
	"stands_ground": false,
	"reacts_to_shots": true,
	"shoot_damage": 0.0,
	"shoot_hit_chance": 0.3,
	"fight_give_up_health": 0.5,
	"hide_wait_s": 30.0,
	"hide_found_m": 3.5,
}

const ARCHETYPE_IDS: Array[StringName] = [&"thief", &"gang_member", &"smuggler", &"boss_guard", &"professional", &"boss"]
const FLIGHT_IDS: Array[StringName] = [&"foot", &"car", &"hide", &"any"]

static var _counter: int = 0


## A complete config: DEFAULTS < archetype row < [param config]. Unknown archetypes fall back to thief.
static func build(config: Dictionary) -> Dictionary:
	var result: Dictionary = DEFAULTS.duplicate(true)
	var archetype: StringName = StringName(str(config.get("archetype", result["archetype"])))
	if not ARCHETYPES.has(archetype):
		archetype = &"thief"
	var row: Dictionary = ARCHETYPES[archetype] as Dictionary
	for key: Variant in row.keys():
		result[key] = row[key]
	for key: Variant in config.keys():
		result[str(key)] = config[key]
	result["archetype"] = archetype
	result["preferred_flight"] = StringName(str(result["preferred_flight"]))
	if not FLIGHT_IDS.has(result["preferred_flight"]):
		result["preferred_flight"] = &"any"
	result["courage"] = clampf(float(result["courage"]), 0.0, 1.0)
	if not bool(result["armed"]):
		result["may_shoot"] = false
	if not result.has("id") or str(result["id"]).is_empty():
		_counter += 1
		result["id"] = StringName("suspect_%d" % _counter)
	result["id"] = StringName(str(result["id"]))
	return result
