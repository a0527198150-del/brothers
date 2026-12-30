class_name VehicleSurface
extends RefCounted
## Grip of the ground under a wheel (partA "משטחים", partE §6.1). What the ground is comes, in this order, from the
## body the wheel touches (metadata "surface", a StringName below), from the provider the world registers
## (set_provider(func(position: Vector3) -> StringName)), else it is new asphalt.

const META: StringName = &"surface"
const ASPHALT: StringName = &"asphalt"
const OLD_ASPHALT: StringName = &"old_asphalt"
const COBBLE: StringName = &"cobble"
const GRAVEL: StringName = &"gravel"
const DIRT: StringName = &"dirt"
const RAIL: StringName = &"rail"
const GRASS: StringName = &"grass"
const PUDDLE: StringName = &"puddle"

## Dry grip.
const GRIP: Dictionary[StringName, float] = {ASPHALT: 1.0, OLD_ASPHALT: 0.95, COBBLE: 0.85, GRAVEL: 0.7, DIRT: 0.65,
		RAIL: 0.9, GRASS: 0.6, PUDDLE: 0.6}
## Loose ground: off-roaders keep more grip there.
const LOOSE: Array[StringName] = [GRAVEL, DIRT, GRASS]
## Rain: all grip x 0.8 (a storm 0.7); dirt turns to mud (0.65 -> 0.45).
const WET_FACTOR: float = 0.8
const WET_DIRT_GRIP: float = 0.45
## How much the wheels shake the car and the pad (0..1).
const ROUGHNESS: Dictionary[StringName, float] = {ASPHALT: 0.0, OLD_ASPHALT: 0.12, COBBLE: 0.6, GRAVEL: 0.45, DIRT: 0.4, RAIL: 0.8,
		GRASS: 0.35, PUDDLE: 0.0}
const _PROVIDER_KEY: StringName = &"surface_provider"


## Registers the world's answer to "what is the ground here" (an empty Callable removes it).
static func set_provider(provider: Callable) -> void:
	VehicleCache.set_value(_PROVIDER_KEY, provider)


## Surface at [param position]; [param ground] = the body the wheel stands on (may be null).
static func at(position: Vector3, ground: Object = null) -> StringName:
	if ground != null and ground.has_meta(META):
		return StringName(str(ground.get_meta(META)))
	var provider: Variant = VehicleCache.get_value(_PROVIDER_KEY)
	if provider is Callable and (provider as Callable).is_valid():
		return StringName(str((provider as Callable).call(position)))
	return ASPHALT


## Grip factor of [param surface] at [param wetness] 0..1. [param tire_wet] = the tyres' own wet factor (0.8 for
## ordinary tyres), [param offroad] = the vehicle's off-road factor.
static func grip(surface: StringName, wetness: float, tire_wet: float = WET_FACTOR, offroad: float = 1.0) -> float:
	var dry: float = GRIP.get(surface, 1.0)
	var wet: float = dry * tire_wet
	if surface == DIRT:
		wet = WET_DIRT_GRIP * tire_wet / WET_FACTOR
	var value: float = lerpf(dry, wet, clampf(wetness, 0.0, 1.0))
	if LOOSE.has(surface):
		value = minf(value * offroad, lerpf(1.0, tire_wet, clampf(wetness, 0.0, 1.0)))
	return value


static func roughness(surface: StringName) -> float:
	return ROUGHNESS.get(surface, 0.0)


## The usual ground of the city by district: old asphalt in the south, the market's cobbles, dirt off the road.
static func district_default(position: Vector3) -> StringName:
	match CityPlan.district_at(position):
		CityPlan.SOUTH_QUARTER, CityPlan.INDUSTRIAL:
			return OLD_ASPHALT
		CityPlan.OLD_MARKET:
			return COBBLE
	return ASPHALT
