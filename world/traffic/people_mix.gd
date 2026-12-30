class_name PeopleMix
extends Resource
## How many people are in the street around the player: by quality preset, hour, district, crime level and weather (partA:
## by day 25-40, at night 5-15; crime x0.5 .. x1.2; rain half; storm a fifth). data/traffic/people_mix.tres.

## People by day per quality preset (all crowds together; the preset's cap still applies).
@export var by_quality: Array[int] = [24, 34, 40]
## Share by hour: points (hour, share), straight lines between.
@export var hour_curve: PackedVector2Array = PackedVector2Array([Vector2(0.0, 0.25), Vector2(5.0, 0.22), Vector2(6.0, 0.4), Vector2(7.0, 0.9), Vector2(8.0, 1.0),
		Vector2(18.5, 1.0), Vector2(20.0, 0.6), Vector2(22.0, 0.4), Vector2(24.0, 0.25)])
## Share per district (CityPlan order).
@export var district_share: PackedFloat32Array = PackedFloat32Array([1.0, 1.0, 0.6, 0.6, 1.0, 0.55, 0.15])
## The market's rush (10:00-13:00) and the factory shifts (a quarter of an hour round 07:00, 15:00 and 23:00).
@export var market_hours: Vector2 = Vector2(10.0, 13.0)
@export var market_factor: float = 1.25
@export var shift_hours: PackedFloat32Array = PackedFloat32Array([7.0, 15.0, 23.0])
@export var shift_length_h: float = 0.25
@export var shift_share: float = 1.0
## Crime 75+ / 50+ / 25+ / 1+ / 0.
@export var crime_factor: PackedFloat32Array = PackedFloat32Array([0.5, 0.7, 0.9, 1.0, 1.2])

const PATH: String = "res://data/traffic/people_mix.tres"


static func load_default() -> PeopleMix:
	return load(PATH) as PeopleMix if ResourceLoader.exists(PATH) else PeopleMix.new()


## People wanted around the player.
func count(quality: int, hour: float, district: int, crime: float, weather_factor: float) -> int:
	var h: float = fposmod(hour, 24.0)
	var v: float = 1.0
	for i: int in hour_curve.size() - 1:
		if h >= hour_curve[i].x and h <= hour_curve[i + 1].x:
			v = remap(h, hour_curve[i].x, hour_curve[i + 1].x, hour_curve[i].y, hour_curve[i + 1].y)
			break
	v *= district_share[clampi(district, 0, district_share.size() - 1)]
	if district == CityPlan.OLD_MARKET and h >= market_hours.x and h < market_hours.y:
		v *= market_factor
	if district == CityPlan.INDUSTRIAL:
		for s: float in shift_hours:
			if h >= s and h < s + shift_length_h:
				v = shift_share
	v *= crime_factor[_tier(crime)] * weather_factor
	var cap: int = Constants.QUALITY_PEDESTRIAN_CAP[clampi(quality, 0, 2)]
	return clampi(roundi(float(by_quality[clampi(quality, 0, by_quality.size() - 1)]) * v), 0, cap)


static func _tier(crime: float) -> int:
	if crime >= 75.0:
		return 0
	if crime >= 50.0:
		return 1
	if crime >= 25.0:
		return 2
	return 3 if crime > 0.0 else 4
