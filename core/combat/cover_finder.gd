class_name CoverFinder
extends RefCounted
## Looks for a place where a wall, a crate or a car stands between a person and whoever shoots at him (partE §1.4,
## §1.6). Used by suspects and partners. Rays only, at most once every few seconds per man (AILod).
## Result: {found, spot, low (he can shoot over it standing up), peek (where he steps out to shoot; = spot when low)}.

const EYE_M: float = 1.45
const BODY_M: float = 0.75
const STAND_M: float = 1.5
const HUG_M: float = 1.9
const NEAREST_M: float = 6.5
const STAND_OFF_M: float = 0.55
const DIRECTIONS: int = 14
const PEEK_STEP_M: float = 0.95
const MASK: int = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES
const RINGS: Array[float] = [0.0, 1.5, 3.0, 4.5, 6.5, 9.0, 12.0]


## Best cover within [param reach] of [param from] against [param threat]. [param away] > 0 prefers places
## farther from the threat (retreat), < 0 nearer ones; [param taken] = spots of others to stay clear of.
static func find(space: PhysicsDirectSpaceState3D, from: Vector3, threat: Vector3, reach: float, away: float = 0.0,
		taken: Array[Vector3] = [], own: Array[RID] = []) -> Dictionary:
	var best: Dictionary = {"found": false}
	var best_score: float = -INF
	var eye: Vector3 = threat + Vector3.UP * EYE_M
	for ring: float in RINGS:
		if ring > reach:
			break
		var count: int = 1 if ring == 0.0 else DIRECTIONS
		for i: int in count:
			var spot: Vector3 = from + Vector3.FORWARD.rotated(Vector3.UP, TAU * float(i) / float(count) + ring) * ring
			var score: float = -ring * 0.45 + away * 0.35 * (_flat(spot, threat) - _flat(from, threat))
			# Never the crate the other one hides behind.
			if _flat(spot, threat) < NEAREST_M:
				continue
			if score <= best_score:
				continue
			var hit: Dictionary = _ray(space, eye, spot + Vector3.UP * BODY_M, own)
			if hit.is_empty():
				continue
			var hug: float = _flat(hit["position"] as Vector3, spot)
			if hug > HUG_M:
				continue
			# Close to the thing itself, an arm's length from its surface.
			var near: Dictionary = _ray(space, spot + Vector3.UP * BODY_M, eye, own)
			if not near.is_empty() and absf((near["normal"] as Vector3).y) < 0.5:
				var normal: Vector3 = near["normal"] as Vector3
				normal.y = 0.0
				var snapped: Vector3 = (near["position"] as Vector3) + normal.normalized() * STAND_OFF_M
				spot = Vector3(snapped.x, spot.y, snapped.z)
				if _ray(space, eye, spot + Vector3.UP * BODY_M, own).is_empty():
					continue
				hug = STAND_OFF_M
			if not _is_free(space, spot, own):
				continue
			# Something thick enough to stop rounds: not a carton, not the thin edge of the thing.
			score -= hug * 0.8
			if hit["collider"] is BreakableCover:
				score -= 1.5
			for other: Vector3 in taken:
				if _flat(other, spot) < 1.4:
					score -= 5.0
			if score <= best_score or not _is_reachable(space, from, spot, own):
				continue
			var low: bool = _ray(space, eye, spot + Vector3.UP * STAND_M, own).is_empty()
			var peek: Vector3 = spot
			if not low:
				var side: Variant = _find_peek(space, eye, spot, threat, own)
				if side == null:
					score -= 3.0
				else:
					peek = side as Vector3
				if score <= best_score:
					continue
			best_score = score
			best = {"found": true, "spot": spot, "low": low, "peek": peek, "collider": hit["collider"]}
		if best_score > -ring * 0.45 + 0.4:
			break
	return best


## True while the thing between [param threat] and [param spot] still protects a crouching man.
static func is_covered(space: PhysicsDirectSpaceState3D, spot: Vector3, threat: Vector3, own: Array[RID] = []) -> bool:
	return not _ray(space, threat + Vector3.UP * EYE_M, spot + Vector3.UP * BODY_M, own).is_empty()


# A step to one side from where he sees the threat, or null.
static func _find_peek(space: PhysicsDirectSpaceState3D, eye: Vector3, spot: Vector3, threat: Vector3, own: Array[RID]) -> Variant:
	var to_threat: Vector3 = threat - spot
	to_threat.y = 0.0
	var side: Vector3 = to_threat.normalized().cross(Vector3.UP)
	for step: float in [1.0, 2.0]:
		for sign_value: float in [1.0, -1.0]:
			var point: Vector3 = spot + side * sign_value * PEEK_STEP_M * step
			if _ray(space, eye, point + Vector3.UP * 1.2, own).is_empty() and _is_free(space, point, own):
				return point
	return null


static func _is_free(space: PhysicsDirectSpaceState3D, spot: Vector3, own: Array[RID]) -> bool:
	var query: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()
	query.position = spot + Vector3.UP * 0.6
	query.collision_mask = MASK
	query.exclude = own
	if not space.intersect_point(query, 1).is_empty():
		return false
	# Ground under his feet (no cover over the edge of a roof or a pier).
	var down: Dictionary = _ray(space, spot + Vector3.UP * 0.9, spot + Vector3.DOWN * 0.9, own)
	return not down.is_empty()


# Not behind a wall he cannot get round: the straight way at chest height is free, or blocked only near the spot.
static func _is_reachable(space: PhysicsDirectSpaceState3D, from: Vector3, spot: Vector3, own: Array[RID]) -> bool:
	if _flat(from, spot) < 0.4:
		return true
	var hit: Dictionary = _ray(space, from + Vector3.UP * 1.9, spot + Vector3.UP * 1.9, own)
	return hit.is_empty()


## True when a man can walk straight from [param from] to [param to] (knee height, both free): the last steps to a
## cover, where the obstacle avoidance would keep him away from the very thing he wants to hide behind.
static func is_straight_way(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, own: Array[RID] = []) -> bool:
	return _ray(space, from + Vector3.UP * 0.5, to + Vector3.UP * 0.5, own).is_empty()


static func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, own: Array[RID]) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, MASK, own))


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
