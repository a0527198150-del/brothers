class_name CombatMath
extends RefCounted
## The combat formulas as pure functions (unit-tested): sway, spread, damage, hit zones, enemy hit chance,
## vest, shield, morale decision, photo score. Numbers: CombatTuning, GearItemData, DifficultyTable.

const ZONE_BODY: StringName = &"body"
const ZONE_ARM: StringName = &"arm"
const ZONE_LEG: StringName = &"leg"

const DECIDE_FIGHT: StringName = &"fight"
const DECIDE_FLEE: StringName = &"flee"
const DECIDE_SURRENDER: StringName = &"surrender"


## Radius (degrees) of the weapon's slow circle (partE §1.2). [param since_run_s] = seconds since the last
## sprint, [param breath] = 1 normal, < 1 holding, > 1 after holding too long.
static func sway_deg(tuning: CombatTuning, crouched: bool, moving: bool, since_run_s: float, suppressed: float,
		breath: float, item_mult: float) -> float:
	var base: float = tuning.sway_crouch_deg if crouched else tuning.sway_stand_deg
	if moving:
		base = tuning.sway_move_deg
	if since_run_s < tuning.after_run_s:
		base = lerpf(maxf(tuning.sway_after_run_deg, base), base, clampf(since_run_s / tuning.after_run_s, 0.0, 1.0))
	return base * lerpf(1.0, tuning.suppressed_sway_factor, clampf(suppressed, 0.0, 1.0)) * breath * item_mult


## Spread (degrees) of the next shot: the first aimed one is exact, each quick follow-up +15 % (partE §1.2).
static func spread_deg(tuning: CombatTuning, item_spread: float, quick_shots: int, moving: bool, aimed: bool,
		blind: bool) -> float:
	var spread: float = item_spread
	if blind:
		return (item_spread + tuning.blind_fire_base_deg) * tuning.blind_fire_factor
	if not aimed:
		spread += tuning.spread_hip_deg
	if moving:
		spread += tuning.spread_move_deg
	var factor: float = minf(1.0 + tuning.spread_per_shot * float(maxi(quick_shots, 0)), tuning.spread_max_factor)
	return spread * factor


## Damage multiplier at [param distance]: near_mult at the muzzle, 1 at the exact range, far_mult at the end.
static func falloff(item: GearItemData, distance: float) -> float:
	if distance >= item.max_range_m and item.max_range_m > 0.0:
		return item.far_mult
	if distance <= item.range_m:
		return lerpf(item.near_mult, 1.0, clampf(distance / maxf(item.range_m, 0.01), 0.0, 1.0))
	return lerpf(1.0, item.far_mult, clampf((distance - item.range_m) / maxf(item.max_range_m - item.range_m, 0.01), 0.0, 1.0))


## Zone of a hit: [param height_ratio] = height of the hit / height of the person, [param side_m] = sideways
## distance from his middle. There is no head zone: a hit there counts as the body (partE §2.1).
static func hit_zone(tuning: CombatTuning, height_ratio: float, side_m: float) -> StringName:
	if height_ratio < tuning.leg_height_ratio:
		return ZONE_LEG
	if absf(side_m) >= tuning.arm_offset_m and height_ratio < 0.86:
		return ZONE_ARM
	return ZONE_BODY


## Damage of one round in [param zone] (before falloff).
static func zone_damage(tuning: CombatTuning, zone: StringName, has_vest: bool) -> float:
	match zone:
		ZONE_ARM:
			return tuning.damage_arm
		ZONE_LEG:
			return tuning.damage_leg
	return tuning.damage_body_vest if has_vest else tuning.damage_body


## Chance of an enemy's (or an officer's) round to hit. [param skill] 0..1 = his own accuracy up close.
static func enemy_hit_chance(tuning: CombatTuning, skill: float, distance: float, target_speed: float,
		target_crouched: bool, suppression: float, in_smoke: bool, difficulty_factor: float) -> float:
	var chance: float = skill * difficulty_factor
	chance *= lerpf(1.0, 0.35, clampf((distance - tuning.hit_chance_near_m)
			/ maxf(tuning.hit_chance_far_m - tuning.hit_chance_near_m, 0.01), 0.0, 1.0))
	if target_speed > 3.5:
		chance *= tuning.hit_chance_running
	elif target_speed > 0.6:
		chance *= tuning.hit_chance_moving
	if target_crouched:
		chance *= tuning.hit_chance_crouched
	if suppression >= tuning.suppression_duck:
		chance *= tuning.hit_chance_suppressed
	if in_smoke:
		chance *= tuning.hit_chance_smoke
	return clampf(chance, 0.0, 0.85)


## What the vest takes off [param amount]: returns Vector2(damage that gets through, vest condition used).
static func vest_split(amount: float, reduction: float, condition: float) -> Vector2:
	if reduction <= 0.0 or condition <= 0.0 or amount <= 0.0:
		return Vector2(maxf(amount, 0.0), 0.0)
	var soaked: float = minf(amount * reduction, condition)
	return Vector2(amount - soaked, soaked)


## True when a shield held toward [param facing] stops something coming from [param from_direction]
## (a unit vector pointing from the officer to the shooter): 70 degrees to each side.
static func shield_blocks(facing: Vector3, from_direction: Vector3) -> bool:
	var a: Vector3 = Vector3(facing.x, 0.0, facing.z)
	var b: Vector3 = Vector3(from_direction.x, 0.0, from_direction.z)
	if a.length() < 0.001 or b.length() < 0.001:
		return false
	return a.normalized().dot(b.normalized()) >= cos(deg_to_rad(70.0))


## Decision of a fighter (partE §1.6): below 25 with no way out he gives up, below 40 with a way out he
## runs, else he fights. [param tried_escape] = a boss never gives up before he tried to get away.
static func morale_decision(tuning: CombatTuning, morale: int, free_way: bool, is_boss: bool,
		tried_escape: bool) -> StringName:
	if morale < tuning.morale_surrender and not free_way:
		if is_boss and not tried_escape:
			return DECIDE_FLEE
		return DECIDE_SURRENDER
	if morale < tuning.morale_flee:
		if free_way:
			return DECIDE_FLEE
		if morale < tuning.morale_surrender + 5 and not is_boss:
			return DECIDE_SURRENDER
	return DECIDE_FIGHT


## Quality 0..100 of a photo of one subject. [param fill] = share of the picture height he fills,
## [param center_offset] = 0 middle .. 1 at the edge, [param visible_share] 0..1 not hidden, [param blur]
## 0 steady .. 1 shaken, [param light] 0 dark .. 1 lit.
static func photo_quality(fill: float, center_offset: float, visible_share: float, blur: float, light: float) -> int:
	if visible_share <= 0.0 or fill <= 0.0:
		return 0
	var size_score: float = clampf(fill / 0.35, 0.0, 1.0)
	if fill > 1.1:
		size_score *= clampf(1.6 - (fill - 1.1), 0.3, 1.0)
	var frame_score: float = clampf(1.15 - center_offset, 0.0, 1.0)
	var score: float = 100.0 * (0.5 * size_score + 0.3 * frame_score + 0.2 * clampf(light, 0.0, 1.0))
	score *= clampf(visible_share, 0.0, 1.0) * lerpf(1.0, 0.35, clampf(blur, 0.0, 1.0))
	return clampi(roundi(score), 0, 100)


## How far a noise is heard (partE §1.9).
static func noise_radius(tuning: CombatTuning, speed: float, crouched: bool, loud_surface: bool) -> float:
	if speed < 0.3:
		return 0.0
	var radius: float = tuning.noise_walk_m
	if crouched:
		radius = tuning.noise_crouch_m
	elif speed > 3.6:
		radius = tuning.noise_run_m
	return radius * (tuning.noise_loud_surface_factor if loud_surface else 1.0)


## How far a guard sees the officer: 8 m in the dark, 25 m in the light, 40 m with a lit torch in hand.
static func view_range(tuning: CombatTuning, lit: float, torch_on: bool) -> float:
	if torch_on:
		return tuning.view_flashlight_m
	return lerpf(tuning.view_dark_m, tuning.view_light_m, clampf(lit, 0.0, 1.0))


## Start speed for a throw from [param from] that lands at [param to] with a launch angle that suits the
## distance (a flat underarm throw up close, 40 degrees far away).
static func throw_velocity(from: Vector3, to: Vector3, gravity: float = 9.8, max_speed: float = 17.0) -> Vector3:
	var flat: Vector3 = Vector3(to.x - from.x, 0.0, to.z - from.z)
	var distance: float = maxf(flat.length(), 0.5)
	var drop: float = to.y - from.y
	var angle: float = deg_to_rad(lerpf(20.0, 42.0, clampf(distance / 22.0, 0.0, 1.0)))
	var denominator: float = 2.0 * pow(cos(angle), 2.0) * (distance * tan(angle) - drop)
	if denominator <= 0.01:
		denominator = 0.01
	var speed: float = minf(sqrt(gravity * distance * distance / denominator), max_speed)
	return flat.normalized() * cos(angle) * speed + Vector3.UP * sin(angle) * speed


## Turns [param direction] by a random angle inside a cone of [param spread] degrees.
static func spread_direction(direction: Vector3, spread: float, rng: RandomNumberGenerator) -> Vector3:
	if spread <= 0.0:
		return direction.normalized()
	var forward: Vector3 = direction.normalized()
	var side: Vector3 = forward.cross(Vector3.UP)
	if side.length() < 0.01:
		side = Vector3.RIGHT
	side = side.normalized()
	var up: Vector3 = side.cross(forward).normalized()
	var radius: float = tan(deg_to_rad(spread)) * sqrt(rng.randf())
	var angle: float = rng.randf() * TAU
	return (forward + side * cos(angle) * radius + up * sin(angle) * radius).normalized()
