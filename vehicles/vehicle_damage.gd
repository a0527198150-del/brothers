class_name VehicleDamage
extends Node3D
## Damage of one vehicle (partE §6.2): the points of the body per side, the five stages, broken lamps, tyres, smoke
## and what it does to the driving. Never an explosion. Child of a DrivableVehicle at its origin.
##   stage 0 fine - 1 scratches - 2 broken lamps, top speed -5 % - 3 white smoke, -20 %, pulls to a side -
##   4 black smoke, the engine is dead.
## A flat tyre pulls to its side; after 10 s of driving the rubber is gone: rim, sparks, 30 % grip.

signal stage_changed(stage: int)
signal tire_burst(wheel_number: int)
signal damaged(amount: float, zone: int)
signal repaired

enum Zone { FRONT, REAR, LEFT, RIGHT }

const STAGE_COUNT: int = 5
## Damage share (0..1 of the body points) where every stage begins.
const STAGE_AT: Array[float] = [0.0, 0.12, 0.32, 0.6, 1.0]
const SPEED_FACTOR: Array[float] = [1.0, 1.0, 0.95, 0.8, 0.0]
const POINTS_PER_DURABILITY: float = 22.0
## A crash below this change of speed (m/s) only scratches the paint; damage grows with the square above it.
const SAFE_DV: float = 2.6
const DV_DAMAGE: float = 1.05
const DENT_PER_POINT: float = 0.016
const TIRE_GRIP: float = 0.6
const RIM_GRIP: float = 0.3
const RIM_AFTER_S: float = 10.0
const TIRE_HIT_RADIUS_M: float = 0.5
const STAGE_3_PULL: float = 0.05
const TIRE_PULL: float = 0.09
const LAMP_BREAK_DENT: float = 0.3
const SMOKE_AMOUNT: int = 14

var vehicle: Node3D = null
var spec: VehicleSpec = null
var model: VehicleModel = null
var max_points: float = 110.0
var points_lost: float = 0.0
var stage: int = 0
## Dents 0..1 per Zone.
var dents: Array[float] = [0.0, 0.0, 0.0, 0.0]
## Extra protection from Buddy's armour (0.2 = 20 % less damage) and the push bar (front not hurt).
var armor_reduction: float = 0.0
var push_bar: bool = false
var puncture_proof: bool = false
## Seconds driven on each flat tyre; -1 = the tyre is fine. Index 0..3 = wheel 1..4.
var flat_s: Array[float] = [-1.0, -1.0, -1.0, -1.0]
var broken_lamps: int = 0
## False = nothing hurts it (mission cars that must survive).
var enabled: bool = true
## Puncture-proof tyres still roll this many metres (partD: 1 km slowly).
var run_flat_m: float = 0.0

var _smoke: CPUParticles3D = null
var _sparks: CPUParticles3D = null
var _pull_side: float = 1.0


func setup(owner_vehicle: Node3D, vehicle_spec: VehicleSpec, vehicle_model: VehicleModel) -> void:
	vehicle = owner_vehicle
	spec = vehicle_spec
	model = vehicle_model
	max_points = float(spec.durability_rating) * POINTS_PER_DURABILITY


## Zone of a point in car space.
func zone_of(local_point: Vector3) -> int:
	var nz: float = local_point.z / (spec.length * 0.5)
	var nx: float = local_point.x / (spec.width * 0.5)
	if absf(nz) > 0.62 or absf(nz) > absf(nx):
		return Zone.FRONT if nz > 0.0 else Zone.REAR
	return Zone.LEFT if nx > 0.0 else Zone.RIGHT


## A crash that changed the speed by [param dv] m/s, hit at [param local_point]. Returns the damage done.
func apply_impact(local_point: Vector3, dv: float) -> float:
	var over: float = dv - SAFE_DV
	if over <= 0.0:
		return 0.0
	return apply_damage(over * over * DV_DAMAGE + over * 1.5, zone_of(local_point))


## Takes [param amount] points on a side (before armour). Returns what was really lost.
func apply_damage(amount: float, zone: int = Zone.FRONT) -> float:
	if not enabled or amount <= 0.0:
		return 0.0
	var real: float = amount * spec.damage_factor * (1.0 - armor_reduction)
	if zone == Zone.FRONT and push_bar:
		real *= 0.35
	points_lost = minf(points_lost + real, max_points)
	dents[zone] = minf(dents[zone] + real * DENT_PER_POINT * (110.0 / max_points), 1.0)
	_break_lamps(zone)
	_show()
	damaged.emit(real, zone)
	_update_stage()
	return real


## A bullet that hits the vehicle at a world point: a tyre near the point bursts, else a little body damage.
## Armoured types only spark. Returns true when it did something.
func apply_bullet(world_point: Vector3, power: float = 4.0) -> bool:
	if not enabled:
		return false
	var number: int = wheel_near(world_point)
	if number > 0 and not spec.bullet_proof:
		return burst_tire(number)
	if spec.bullet_proof:
		return false
	apply_damage(power, zone_of(vehicle.global_transform.affine_inverse() * world_point))
	return true


## Wheel number (1..4) whose centre is within reach of the world point (0 = none).
func wheel_near(world_point: Vector3) -> int:
	var local: Vector3 = vehicle.global_transform.affine_inverse() * world_point
	var best: int = 0
	var best_d: float = TIRE_HIT_RADIUS_M
	for number: int in range(1, 5):
		var d: float = local.distance_to(wheel_center(number))
		if d < best_d:
			best_d = d
			best = number
	return best


func wheel_center(number: int) -> Vector3:
	var z: float = spec.axle_z[0] if number <= 2 else spec.axle_z[spec.axle_z.size() - 1]
	return Vector3(spec.track * (1.0 if number % 2 == 1 else -1.0), spec.wheel_radius, z)


## Bursts the tyre of wheel [param number] (1 front left, 2 front right, 3 rear left, 4 rear right). Two-wheelers
## have two (1 and 3). False when it was flat already or the tyres are puncture-proof and still rolling.
func burst_tire(number: int) -> bool:
	if not enabled or number < 1 or number > 4 or flat_s[number - 1] >= 0.0:
		return false
	flat_s[number - 1] = 0.0
	model.set_tire_flat(number, true)
	tire_burst.emit(number)
	return true


func is_tire_flat(number: int) -> bool:
	return flat_s[number - 1] >= 0.0


func flat_count() -> int:
	var n: int = 0
	for s: float in flat_s:
		if s >= 0.0:
			n += 1
	return n


func is_engine_dead() -> bool:
	return stage >= STAGE_COUNT - 1


## 0..1 of the body points lost.
func get_ratio() -> float:
	return points_lost / max_points


# --- effects on the driving ------------------------------------------------------------------------------------

func get_speed_factor() -> float:
	var factor: float = SPEED_FACTOR[stage]
	var flats: int = flat_count()
	if flats > 0:
		factor *= 0.75 if puncture_proof else maxf(0.55 - 0.12 * float(flats - 1), 0.2)
	return factor


## Grip factor of wheel [param number] (1..4).
func get_tire_grip(number: int) -> float:
	var s: float = flat_s[clampi(number - 1, 0, 3)]
	if s < 0.0:
		return 1.0
	if puncture_proof and run_flat_m > 0.0:
		return 0.85
	return RIM_GRIP if s >= RIM_AFTER_S else TIRE_GRIP


## Steering pull (+ = left), added to the driver's steering.
func get_steer_pull() -> float:
	var pull: float = STAGE_3_PULL * _pull_side if stage == 3 else 0.0
	for number: int in range(1, 5):
		if is_tire_flat(number) and not (puncture_proof and run_flat_m > 0.0):
			pull += TIRE_PULL * (1.0 if number % 2 == 1 else -1.0) * (1.0 if number <= 2 else 0.5)
	return pull


## Advances the tyres and the smoke; the vehicle calls it while it drives.
func step(delta: float, speed_mps: float) -> void:
	var moving: bool = speed_mps > 2.0
	if puncture_proof and run_flat_m > 0.0 and flat_count() > 0:
		run_flat_m = maxf(run_flat_m - speed_mps * delta, 0.0)
	var on_rim: bool = false
	for i: int in 4:
		if flat_s[i] >= 0.0 and moving:
			flat_s[i] += delta
			if flat_s[i] >= RIM_AFTER_S:
				on_rim = true
	_set_sparks(on_rim and speed_mps > 4.0)


# --- repair and saving --------------------------------------------------------------------------------------------

## Repairs everything (Buddy) - or only [param stages] stages.
func repair(stages: int = STAGE_COUNT) -> void:
	var target: int = maxi(stage - stages, 0)
	points_lost = 0.0 if target == 0 else max_points * STAGE_AT[target]
	var keep: float = 0.0 if target == 0 else get_ratio()
	for i: int in 4:
		dents[i] = minf(dents[i], keep)
		flat_s[i] = -1.0
		model.set_tire_flat(i + 1, false)
	if target < 2:
		broken_lamps = 0
	_show()
	_set_sparks(false)
	_update_stage()
	repaired.emit()


## Cost of the full repair from the station's account (10 % of the price per stage; tyres $80 each).
func get_repair_cost() -> int:
	return EconomySystem.compute_vehicle_repair_cost(spec.repair_value, stage) + flat_count() * 80


func get_state() -> Dictionary:
	return {"lost": points_lost, "dents": dents.duplicate(), "flat": flat_s.duplicate(), "lamps": broken_lamps}


func apply_state(state: Dictionary) -> void:
	points_lost = clampf(float(state.get("lost", 0.0)), 0.0, max_points)
	var d: Array = state.get("dents", [])
	var f: Array = state.get("flat", [])
	for i: int in 4:
		dents[i] = clampf(float(d[i]), 0.0, 1.0) if i < d.size() else 0.0
		flat_s[i] = float(f[i]) if i < f.size() else -1.0
		model.set_tire_flat(i + 1, flat_s[i] >= 0.0)
	broken_lamps = int(state.get("lamps", 0))
	_show()
	_update_stage()


# --- looks ------------------------------------------------------------------------------------------------------

func _break_lamps(zone: int) -> void:
	if zone == Zone.FRONT and not push_bar:
		if dents[zone] > LAMP_BREAK_DENT:
			broken_lamps |= VehicleModel.HEAD_LEFT if _pull_side > 0.0 else VehicleModel.HEAD_RIGHT
		if dents[zone] > LAMP_BREAK_DENT * 2.0:
			broken_lamps |= VehicleModel.HEAD_LEFT | VehicleModel.HEAD_RIGHT
	elif zone == Zone.REAR:
		if dents[zone] > LAMP_BREAK_DENT:
			broken_lamps |= VehicleModel.TAIL_LEFT if _pull_side > 0.0 else VehicleModel.TAIL_RIGHT
		if dents[zone] > LAMP_BREAK_DENT * 2.0:
			broken_lamps |= VehicleModel.TAIL_LEFT | VehicleModel.TAIL_RIGHT


func _show() -> void:
	model.set_dents(Vector4(dents[0], dents[1], dents[2], dents[3]))
	model.set_broken_lamps(broken_lamps)


func _update_stage() -> void:
	var ratio: float = get_ratio()
	var now: int = 0
	for i: int in STAGE_COUNT:
		if ratio >= STAGE_AT[i] - 0.0001 and (i == 0 or ratio > 0.0):
			now = i
	if now == stage:
		return
	if now == 3:
		_pull_side = 1.0 if dents[Zone.LEFT] >= dents[Zone.RIGHT] else -1.0
	stage = now
	_set_smoke()
	stage_changed.emit(stage)


## White smoke from the hood at stage 3, black at stage 4.
func _set_smoke() -> void:
	if stage < 3:
		if _smoke != null:
			_smoke.emitting = false
		return
	if _smoke == null:
		_smoke = make_puffs(SMOKE_AMOUNT, 1.9, 0.55)
		_smoke.name = "Smoke"
		_smoke.position = Vector3(0.0, minf(spec.height * 0.62, 1.4), spec.length * 0.36)
		add_child(_smoke)
	var color: Color = Color(0.85, 0.85, 0.87, 0.35) if stage == 3 else Color(0.06, 0.06, 0.065, 0.6)
	_smoke.color = color
	_smoke.emitting = true


func is_smoking() -> bool:
	return _smoke != null and _smoke.emitting


func _set_sparks(on: bool) -> void:
	if not on:
		if _sparks != null:
			_sparks.emitting = false
		return
	if _sparks == null:
		_sparks = CPUParticles3D.new()
		_sparks.name = "Sparks"
		_sparks.amount = 16
		_sparks.lifetime = 0.35
		_sparks.local_coords = false
		_sparks.direction = Vector3(0.0, 0.6, -1.0)
		_sparks.spread = 30.0
		_sparks.initial_velocity_min = 2.0
		_sparks.initial_velocity_max = 5.0
		var streak: BoxMesh = BoxMesh.new()
		streak.size = Vector3(0.015, 0.015, 0.09)
		var glow: StandardMaterial3D = StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.albedo_color = Color(1.0, 0.72, 0.25)
		streak.material = glow
		_sparks.mesh = streak
		_sparks.visibility_range_end = 70.0
		add_child(_sparks)
	for number: int in range(1, 5):
		if flat_s[number - 1] >= RIM_AFTER_S:
			_sparks.position = wheel_center(number) * Vector3(1.0, 0.1, 1.0)
			break
	_sparks.emitting = true


## Soft smoke / dust puffs (camera-facing quads), used for engine smoke and dust on dirt roads.
static func make_puffs(amount: int, lifetime: float, size: float) -> CPUParticles3D:
	var puffs: CPUParticles3D = CPUParticles3D.new()
	puffs.amount = amount
	puffs.lifetime = lifetime
	puffs.local_coords = false
	puffs.direction = Vector3.UP
	puffs.spread = 18.0
	puffs.gravity = Vector3(0.0, 0.7, 0.0)
	puffs.initial_velocity_min = 0.7
	puffs.initial_velocity_max = 1.4
	puffs.scale_amount_min = 0.7
	puffs.scale_amount_max = 1.4
	var growth: Curve = Curve.new()
	growth.add_point(Vector2(0.0, 0.35))
	growth.add_point(Vector2(1.0, 1.6))
	growth.max_value = 2.0
	puffs.scale_amount_curve = growth
	var fade: Gradient = Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.9))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	puffs.color_ramp = fade
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = _puff_material()
	puffs.mesh = quad
	puffs.visibility_range_end = 130.0
	return puffs


static func _puff_material() -> StandardMaterial3D:
	var material: StandardMaterial3D = VehicleCache.get_value(&"puff_material") as StandardMaterial3D
	if material != null:
		return material
	var gradient: GradientTexture2D = GradientTexture2D.new()
	gradient.width = 32
	gradient.height = 32
	gradient.fill = GradientTexture2D.FILL_RADIAL
	gradient.fill_from = Vector2(0.5, 0.5)
	gradient.fill_to = Vector2(0.5, 0.0)
	var ramp: Gradient = Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.75))
	ramp.set_color(1, Color(1, 1, 1, 0.0))
	gradient.gradient = ramp
	material = StandardMaterial3D.new()
	material.albedo_texture = gradient
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	material.disable_receive_shadows = true
	VehicleCache.set_value(&"puff_material", material)
	return material
