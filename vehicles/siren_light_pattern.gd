class_name SirenLightPattern
extends RefCounted
## Flash patterns of the roof light bar. Levels 0..1 for the four lamp groups
## (x = red A, y = red B, z = blue A, w = blue B). Pure functions (unit-tested).

enum Pattern { ALTERNATE_TRIPLE, WIG_WAG, QUAD_ALTERNATE, TRIPLE_STEADY }

const TRIPLE_CYCLE_S: float = 0.8
const WIG_WAG_CYCLE_S: float = 0.36
const QUAD_CYCLE_S: float = 1.0
const FLASHES_TRIPLE: int = 3
const FLASHES_QUAD: int = 4
## Part of each flash slot that is lit.
const FLASH_DUTY: float = 0.55
const STEADY_LEVEL: float = 0.3
## Reduced flashing (accessibility, partF §12): slower and dimmer.
const REDUCED_TIME_SCALE: float = 0.5
const REDUCED_MAX_LEVEL: float = 0.5


## Pattern used for a siren tone (0 = lights only, 1 = wail, 2 = yelp, 3 = hi-lo, 4 = rumbler).
static func pattern_for_tone(tone: int) -> int:
	match tone:
		2:
			return Pattern.WIG_WAG
		3:
			return Pattern.QUAD_ALTERNATE
		4:
			return Pattern.TRIPLE_STEADY
		_:
			return Pattern.ALTERNATE_TRIPLE


## Lamp levels at time [param t] (seconds since the lights came on).
static func levels(pattern: int, t: float, reduced: bool = false) -> Vector4:
	var time: float = t * (REDUCED_TIME_SCALE if reduced else 1.0)
	var out: Vector4 = Vector4.ZERO
	match pattern:
		Pattern.WIG_WAG:
			var first: bool = fmod(time, WIG_WAG_CYCLE_S) < WIG_WAG_CYCLE_S * 0.5
			out = Vector4(1.0, 0.0, 0.0, 1.0) if first else Vector4(0.0, 1.0, 1.0, 0.0)
		Pattern.QUAD_ALTERNATE:
			out = _alternate(time, QUAD_CYCLE_S, FLASHES_QUAD)
		Pattern.TRIPLE_STEADY:
			out = _alternate(time, TRIPLE_CYCLE_S, FLASHES_TRIPLE)
			out.y = maxf(out.y, STEADY_LEVEL)
			out.w = maxf(out.w, STEADY_LEVEL)
		_:
			out = _alternate(time, TRIPLE_CYCLE_S, FLASHES_TRIPLE)
	if reduced:
		out *= REDUCED_MAX_LEVEL
	return out


static func _alternate(time: float, cycle: float, flashes: int) -> Vector4:
	var phase: float = fmod(time, cycle) / cycle
	var red_half: bool = phase < 0.5
	var half_phase: float = fmod(phase * 2.0, 1.0)
	var slot: float = fmod(half_phase * float(flashes), 1.0)
	var lit: float = 1.0 if slot < FLASH_DUTY else 0.0
	return Vector4(lit, lit, 0.0, 0.0) if red_half else Vector4(0.0, 0.0, lit, lit)
