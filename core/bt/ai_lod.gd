class_name AILod
extends RefCounted
## Distance-staggered AI ticking (CLAUDE.md §9): within AI_NEAR_RADIUS_M (40 m) think every
## AI_NEAR_TICK_S (0.1 s), up to AI_MID_RADIUS_M (120 m) every AI_MID_TICK_S (0.5 s), beyond that
## the actor is "abstract": no tree ticks and no node work (the owner keeps only a cheap position).
## One instance per actor; a random start phase spreads actors over frames.

enum Level { NEAR, MID, FAR }

## A think never gets more than this much time at once (after a long abstract spell).
const MAX_THINK_DELTA_S: float = 1.0

## Camera of a cut-scene far from the player (ScenePlayer sets it, INF = none): who stands before it is near too.
static var scene_eye: Vector3 = Vector3.INF

## Level of the last update().
var level: Level = Level.NEAR
## Time gathered since the last think (passed to the tree as its delta).
var accumulated_s: float = 0.0


func _init(phase_s: float = 0.0) -> void:
	accumulated_s = clampf(phase_s, 0.0, Constants.AI_NEAR_TICK_S)


## LOD level for a distance to the focus (player or active camera).
static func level_for_distance(distance_m: float) -> Level:
	if distance_m <= Constants.AI_NEAR_RADIUS_M:
		return Level.NEAR
	if distance_m <= Constants.AI_MID_RADIUS_M:
		return Level.MID
	return Level.FAR


## The distance that counts for somebody at [param at]: to the player ([param distance_m]) or to the scene's camera.
static func with_scene(distance_m: float, at: Vector3) -> float:
	return minf(distance_m, at.distance_to(scene_eye)) if scene_eye.is_finite() else distance_m


## Think interval for a level; -1 = abstract (no thinking).
static func interval_for_level(lod_level: Level) -> float:
	match lod_level:
		Level.NEAR:
			return Constants.AI_NEAR_TICK_S
		Level.MID:
			return Constants.AI_MID_TICK_S
	return -1.0


## Adds [param delta]; returns true when the actor should think now. Read [member think_delta] after it.
func update(delta: float, distance_m: float) -> bool:
	level = level_for_distance(distance_m)
	var interval: float = interval_for_level(level)
	accumulated_s += delta
	if interval < 0.0:
		return false
	return accumulated_s + 0.000001 >= interval


## Takes the gathered time for one think (call after update() returned true).
func take_think_delta() -> float:
	var value: float = minf(accumulated_s, MAX_THINK_DELTA_S)
	accumulated_s = 0.0
	return value
