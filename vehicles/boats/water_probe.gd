class_name WaterProbe
extends RefCounted
## The one place boats, swimmers and floating things ask about the water: surface height, slope, vertical speed,
## current and depth at a point. Default: five travelling waves whose height follows the weather (partE §6.6:
## 0.3 / 0.6 / 1 / 2.5 m), lower in the river and behind the breakwater, and a river current from east to west.
## The city's water surface plugs in with [method use_surface] (its get_height(x, z, t) then drives everything), a
## test basin with [method use_basin]. Time is the physics clock, so fast simulations stay exact.

## Direction (degrees), wave length (m), share of the amplitude, phase.
const WAVES: Array[Vector4] = [
	Vector4(14.0, 27.0, 0.42, 0.0), Vector4(-22.0, 15.5, 0.26, 1.7), Vector4(48.0, 9.3, 0.16, 4.1),
	Vector4(-61.0, 6.1, 0.09, 2.6), Vector4(3.0, 44.0, 0.07, 5.2),
]
const GRAVITY: float = 9.81
## Waves reach this share of the open-sea height in the river / behind the breakwater.
const RIVER_WAVES: float = 0.4
const HARBOR_WAVES: float = 0.6
## The harbour basin (inside the breakwater): x from here to the shore, in the harbour's z range.
const HARBOR_X: float = -260.0
## River current (m/s, toward the west); weaker near the banks.
const RIVER_CURRENT_MPS: float = 0.9
const RIVER_DEPTH_M: float = 5.0
const HARBOR_DEPTH_M: float = 9.0
const SEA_DEPTH_M: float = 30.0
## Amplitude eases toward the weather's value with this rate (1/s).
const EASE_RATE: float = 0.12
const PROBE_M: float = 0.6
const WATER_SURFACE_SCRIPT: String = "res://world/water/water_surface.gd"

static var _surface: Callable = Callable()
static var _surface_clock: Callable = Callable()
static var _flow: Callable = Callable()
static var _basin: Rect2 = Rect2()
static var _basin_depth: float = 6.0
static var _basin_flow: Vector3 = Vector3.ZERO
static var _wave_height: float = -1.0
static var _last_update_s: float = -1.0
static var _shallows: Array[Dictionary] = []
static var _checked_surface: bool = false


## The wave clock: the one the water is drawn with, or seconds of the physics clock (also right with --fixed-fps).
static func now() -> float:
	if _surface_clock.is_valid():
		return float(_surface_clock.call())
	return float(Engine.get_physics_frames()) / float(Engine.physics_ticks_per_second)


## Lets another surface drive the boats: func(x: float, z: float, t: float) -> float (world height, m).
## [param flow]: func(x: float, z: float) -> Vector3 (m/s). Empty callables = back to the default.
static func use_surface(height: Callable, flow: Callable = Callable()) -> void:
	_surface = height
	_surface_clock = Callable()
	_flow = flow
	_checked_surface = true


## Uses the city's WaterSurface (world/water/water_surface.gd, static get_height(x, z, t)) when it exists.
## Its static now() gives the time then. Returns true when it drives the boats.
static func use_city_surface() -> bool:
	_checked_surface = true
	if not ResourceLoader.exists(WATER_SURFACE_SCRIPT):
		return false
	var script: GDScript = load(WATER_SURFACE_SCRIPT) as GDScript
	if script == null:
		return false
	for m: Dictionary in script.get_script_method_list():
		if (int(m["flags"]) & METHOD_FLAG_STATIC) == 0:
			continue
		if m["name"] == "get_height" and (m["args"] as Array).size() == 3:
			_surface = Callable(script, &"get_height")
		elif m["name"] == "now" and (m["args"] as Array).is_empty():
			_surface_clock = Callable(script, &"now")
	return _surface.is_valid()


static func has_surface() -> bool:
	return _surface.is_valid()


## A test basin instead of the city: water only in [param area] (x, z), flat bottom. An empty rect ends it.
static func use_basin(area: Rect2, depth: float = 6.0, current: Vector3 = Vector3.ZERO) -> void:
	_basin = area
	_basin_depth = depth
	_basin_flow = current


## Shallow place (mission 3.5): the depth falls to [param depth] within [param radius]. Returns its id.
static func add_shallow(center: Vector3, radius: float, depth: float) -> int:
	_shallows.append({"at": Vector2(center.x, center.z), "radius": radius, "depth": depth})
	return _shallows.size() - 1


static func clear_shallows() -> void:
	_shallows.clear()


## Eases the waves toward the weather; cheap, safe to call from every boat (runs once per physics step).
static func update() -> void:
	var t: float = now()
	if _wave_height < 0.0:
		snap()
		return
	var dt: float = t - _last_update_s
	if dt <= 0.0:
		return
	_last_update_s = t
	_wave_height = lerpf(_wave_height, SpecialWeather.get_wave_height_m(), 1.0 - exp(-EASE_RATE * dt))


## The waves jump to the weather's height at once (loading, tests).
static func snap() -> void:
	_wave_height = SpecialWeather.get_wave_height_m()
	_last_update_s = now()


## Wave height (crest to trough) in the open now.
static func get_wave_height() -> float:
	if _wave_height < 0.0:
		snap()
	return _wave_height


## Water level at (x, z) now.
static func get_height(x: float, z: float) -> float:
	return get_height_at(x, z, now())


static func get_height_at(x: float, z: float, t: float) -> float:
	if _surface.is_valid():
		return float(_surface.call(x, z, t))
	var a: float = get_wave_height() * 0.5 * wave_share(x, z)
	var h: float = 0.0
	for w: Vector4 in WAVES:
		var angle: float = deg_to_rad(w.x)
		var k: float = TAU / w.y
		h += a * w.z * sin(k * (cos(angle) * x + sin(angle) * z) - sqrt(GRAVITY * k) * t + w.w)
	return CityPlan.WATER_Y + h


## How high the waves are here compared with the open sea.
static func wave_share(x: float, z: float) -> float:
	if _basin.has_area():
		return 1.0
	if x > CityPlan.SHORE_X:
		return RIVER_WAVES
	# Smooth from the breakwater into the open sea.
	return lerpf(1.0, HARBOR_WAVES, smoothstep(HARBOR_X - 60.0, HARBOR_X + 60.0, x)) if z < CityPlan.RIVER_Z1 else 1.0


## Upward normal of the surface.
static func get_normal(x: float, z: float) -> Vector3:
	var t: float = now()
	var dx: float = get_height_at(x + PROBE_M, z, t) - get_height_at(x - PROBE_M, z, t)
	var dz: float = get_height_at(x, z + PROBE_M, t) - get_height_at(x, z - PROBE_M, t)
	return Vector3(-dx, 2.0 * PROBE_M, -dz).normalized()


## How fast the surface rises here (m/s).
static func get_vertical_speed(x: float, z: float) -> float:
	var t: float = now()
	return (get_height_at(x, z, t + 0.05) - get_height_at(x, z, t - 0.05)) / 0.1


## Current of the water (m/s).
static func get_flow(x: float, z: float) -> Vector3:
	if _basin.has_area():
		return _basin_flow
	if _flow.is_valid():
		return _flow.call(x, z)
	if x > CityPlan.RIVER_X0 - 80.0 and z > CityPlan.RIVER_Z0 and z < CityPlan.RIVER_Z1:
		var across: float = (z - CityPlan.RIVER_Z0) / (CityPlan.RIVER_Z1 - CityPlan.RIVER_Z0)
		var k: float = clampf(sin(across * PI) * 1.25, 0.0, 1.0) * smoothstep(CityPlan.RIVER_X0 - 80.0, CityPlan.RIVER_X0 + 40.0, x)
		return Vector3(-RIVER_CURRENT_MPS * k, 0.0, 0.0)
	return Vector3.ZERO


## True where boats float: the sea, the harbour basin and the river (or the test basin).
static func is_water(x: float, z: float) -> bool:
	if _basin.has_area():
		return _basin.has_point(Vector2(x, z))
	if x < CityPlan.SHORE_X:
		return true
	return x < CityPlan.RIVER_X1 and z > CityPlan.RIVER_Z0 and z < CityPlan.RIVER_Z1


## Depth of the water (m), 0 on land. Shallows of a mission included.
static func get_depth(x: float, z: float) -> float:
	var depth: float = 0.0
	if _basin.has_area():
		depth = _basin_depth if _basin.has_point(Vector2(x, z)) else 0.0
	elif not is_water(x, z):
		return 0.0
	elif x > CityPlan.SHORE_X:
		depth = RIVER_DEPTH_M
	else:
		depth = lerpf(HARBOR_DEPTH_M, SEA_DEPTH_M, clampf((CityPlan.SHORE_X - x) / 900.0, 0.0, 1.0))
	for s: Dictionary in _shallows:
		var d: float = Vector2(x, z).distance_to(s["at"])
		var r: float = s["radius"]
		if d < r:
			depth = minf(depth, lerpf(float(s["depth"]), depth, smoothstep(0.55, 1.0, d / r)))
	return depth
