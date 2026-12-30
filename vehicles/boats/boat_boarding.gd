class_name BoatBoarding
extends RefCounted
## Jumping from boat to boat (missions 3.10, 3.4): the boats must lie side by side with about the same speed, and in
## a swell the jump only succeeds when the waves lift both together. Too early: the officer stays on his own boat, or,
## with a bad gap, lands in the water and his partner fishes him out (he is never hurt).

const REACH_M: float = 2.3
const MAX_RELATIVE_MPS: float = 2.6
## Waves lower than this need no timing.
const CALM_WAVE_M: float = 0.75
## Both decks must rise at least this fast (m/s) and be this close in height.
const RISING_MPS: float = 0.02
const MAX_HEIGHT_GAP_M: float = 1.1
const TOO_FAR_M: float = 1.7

enum Result { OK, WAIT, TOO_FAST, TOO_FAR, SPLASH }


## The nearest boat one may jump to from [param from], or null.
static func find_target(from: Boat) -> Boat:
	var best: Boat = null
	var best_gap: float = REACH_M
	if not from.is_inside_tree():
		return null
	for node: Node in from.get_tree().get_nodes_in_group(Boat.GROUP):
		var other: Boat = node as Boat
		if other == null or other == from or not other.boardable:
			continue
		var gap: float = get_gap(from, other)
		if gap < best_gap:
			best_gap = gap
			best = other
	return best


## Water between the two hulls (m), measured at the helm of [param from].
static func get_gap(from: Boat, to: Boat) -> float:
	var p: Vector3 = to.to_local(from.to_global(Vector3(0.0, 0.0, from.spec.helm.z)))
	var half: float = to.spec.beam_m * 0.5
	var along: float = maxf(0.0, absf(p.z) - to.spec.length_m * 0.45)
	var angle: float = absf(wrapf(to.global_rotation.y - from.global_rotation.y, -PI, PI))
	var lean: float = absf(sin(angle)) * from.spec.length_m * 0.4
	var side: float = absf(p.x) - half - from.spec.beam_m * 0.5 - lean
	return Vector2(maxf(side, 0.0), along).length()


## 0..1: how good the moment is (both boats going up together) - the ring round the [E] prompt.
static func get_timing(from: Boat, to: Boat) -> float:
	if WaterProbe.get_wave_height() * WaterProbe.wave_share(from.global_position.x, from.global_position.z) < CALM_WAVE_M:
		return 1.0
	var a: float = _rise(from)
	var b: float = _rise(to)
	var both: float = minf(a, b)
	return clampf(0.5 + both / 0.5, 0.0, 1.0) * clampf(1.4 - absf(_deck_gap(from, to)) / MAX_HEIGHT_GAP_M, 0.0, 1.0)


static func _rise(b: Boat) -> float:
	return b.linear_velocity.y if not b.simple else WaterProbe.get_vertical_speed(b.global_position.x, b.global_position.z)


static func _deck_gap(from: Boat, to: Boat) -> float:
	# How far the two boats are out of step with their usual height difference.
	return from.global_position.y - to.global_position.y


## What a jump right now would do.
static func check(from: Boat, to: Boat) -> int:
	if (from.get_velocity_now() - to.get_velocity_now()).slide(Vector3.UP).length() > MAX_RELATIVE_MPS:
		return Result.TOO_FAST
	var gap: float = get_gap(from, to)
	if gap > REACH_M:
		return Result.TOO_FAR
	if WaterProbe.get_wave_height() * WaterProbe.wave_share(from.global_position.x, from.global_position.z) < CALM_WAVE_M:
		return Result.OK
	if _rise(from) > RISING_MPS and _rise(to) > RISING_MPS and absf(_deck_gap(from, to)) < MAX_HEIGHT_GAP_M:
		return Result.OK
	return Result.SPLASH if gap > TOO_FAR_M else Result.WAIT


## A free spot on the deck of [param to] nearest to [param from_point] (world).
static func landing_point(to: Boat, from_point: Vector3) -> Vector3:
	var p: Vector3 = to.to_local(from_point)
	var side: float = signf(p.x) if absf(p.x) > 0.05 else 1.0
	match to.kind:
		BoatCatalog.YACHT:
			return to.to_global(Vector3(side * 2.0, to.spec.deck_y + 0.05, -6.4))
		BoatCatalog.BARGE:
			return to.to_global(Vector3(side * 3.9, to.spec.freeboard_m + 0.05, clampf(p.z, -9.0, 14.0)))
		BoatCatalog.TOUR:
			return to.to_global(Vector3(0.0, to.spec.deck_y + 0.05, 4.2))
	var z: float = clampf(p.z, -to.spec.length_m * 0.36, -to.spec.length_m * 0.2)
	return to.to_global(Vector3(side * to.spec.beam_m * 0.1, to.spec.deck_y + 0.05, z))
