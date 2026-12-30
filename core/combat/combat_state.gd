class_name CombatState
extends RefCounted
## What is happening now, shared by everybody (static): when a suspect last fired, whether a shot is justified,
## crimes with weapons that are going on (missions), where the fighting is (kids run home, no new kids come),
## and whether the running encounter had any shot. The CombatDirector drives it; without one it still works.

static var last_enemy_shot_s: float = -1000.0
static var last_enemy_shot_at: Vector3 = Vector3.ZERO
static var last_shot_s: float = -1000.0
static var last_fight_s: float = -1000.0
## Shots since the encounter began (police and suspects), and since when.
static var encounter_shots: int = 0
static var encounter_open: bool = false
## Fights close enough to matter: centre of the last one and whether it goes on.
static var combat_active: bool = false
static var combat_center: Vector3 = Vector3.ZERO
## id -> true (missions: a robbery, a kidnapping of goods ... "shooting during a crime is allowed").
static var crimes: Dictionary = {}
## Tests move the clock forward with it.
static var clock_offset_s: float = 0.0


## Game seconds (physics time, so it is right in fast simulations too).
static func now() -> float:
	return float(Engine.get_physics_frames()) / float(maxi(Engine.physics_ticks_per_second, 1)) + clock_offset_s


## Everything back to quiet (new world, tests).
static func reset() -> void:
	last_enemy_shot_s = -1000.0
	last_shot_s = -1000.0
	last_fight_s = -1000.0
	encounter_shots = 0
	encounter_open = false
	combat_active = false
	crimes.clear()


## A mission says that a serious crime is going on (until end_crime): shots at armed men are justified.
static func begin_crime(id: StringName) -> void:
	crimes[id] = true


static func end_crime(id: StringName) -> void:
	crimes.erase(id)


static func note_enemy_shot(at: Vector3) -> void:
	last_enemy_shot_s = now()
	last_enemy_shot_at = at
	note_shot(at)


static func note_shot(at: Vector3) -> void:
	last_shot_s = now()
	encounter_shots += 1
	note_fight(at)


## Somebody fights at [param at]: opens (or keeps open) the encounter and the area kids stay out of.
static func note_fight(at: Vector3) -> void:
	last_fight_s = now()
	if not encounter_open:
		encounter_open = true
	combat_center = at
	if not combat_active:
		combat_active = true
		CombatBus.get_bus().combat_started.emit(at)


## Closes the encounter when nothing happened for combat_over_s. Returns true when it just ended.
static func update() -> bool:
	if not encounter_open or now() - last_fight_s < CombatTuning.get_default().combat_over_s:
		return false
	encounter_open = false
	encounter_shots = 0
	combat_active = false
	CombatBus.get_bus().combat_ended.emit(combat_center)
	return true


## True when a shot of the police at this moment is justified: someone fired at them in the last seconds, an
## armed suspect stands against them near [param at], or a mission's crime is going on (partE §8.1).
static func is_in_danger(at: Vector3, tree: SceneTree = null) -> bool:
	var tuning: CombatTuning = CombatTuning.get_default()
	if not crimes.is_empty():
		return true
	if now() - last_enemy_shot_s <= tuning.danger_after_shot_s and last_enemy_shot_at.distance_to(at) <= tuning.danger_radius_m * 2.0:
		return true
	var scene_tree: SceneTree = tree if tree != null else Engine.get_main_loop() as SceneTree
	if scene_tree == null:
		return false
	for node: Node in scene_tree.get_nodes_in_group(&"suspects"):
		var suspect: Node3D = node as Node3D
		if suspect == null or not suspect.has_method("is_armed_threat"):
			continue
		if suspect.global_position.distance_to(at) <= tuning.danger_radius_m and bool(suspect.call("is_armed_threat")):
			return true
	return false


## True while there is fighting within [param radius] of [param at] (kids stay away, partE §1.7).
static func is_combat_near(at: Vector3, radius: float = -1.0) -> bool:
	if not combat_active:
		return false
	var limit: float = radius if radius > 0.0 else CombatTuning.get_default().kids_clear_radius_m
	return combat_center.distance_to(at) <= limit
