class_name TrafficMix
extends Resource
## What drives where and when (partA, the living city): how many cars a district has at an hour (rush hours 07:30-09:00 and
## 16:30-18:30 are 1.5 times a normal day, after 23:00 the roads are almost empty) and which kinds: taxis, lorries round
## the factories and the harbour, garbage lorries at dawn, delivery vans by day, tow trucks, ambulances, fire engines.
## data/traffic/traffic_mix.tres holds the values. District order = CityPlan (South Quarter first).

## Share of the preset's traffic cap by hour: points (hour, share), straight lines between them.
@export var hour_density: PackedVector2Array = PackedVector2Array([Vector2(0.0, 0.2), Vector2(4.5, 0.14), Vector2(5.5, 0.34), Vector2(7.0, 0.62),
		Vector2(7.5, 1.0), Vector2(9.0, 1.0), Vector2(9.25, 0.667), Vector2(16.25, 0.667), Vector2(16.5, 1.0), Vector2(18.5, 1.0),
		Vector2(18.8, 0.667), Vector2(20.0, 0.55), Vector2(22.75, 0.4), Vector2(23.0, 0.22), Vector2(24.0, 0.2)])
## Share per district.
@export var district_density: PackedFloat32Array = PackedFloat32Array([0.95, 0.85, 0.85, 0.75, 1.0, 0.7, 0.55])
## Cars stay in the garage in bad weather (clear, cloudy, rain, fog, storm).
@export var weather_density: PackedFloat32Array = PackedFloat32Array([1.0, 1.0, 0.9, 0.85, 0.65])
## Weight per model and district.
@export var weights: Dictionary[StringName, PackedFloat32Array] = {
	&"sedan": PackedFloat32Array([30.0, 26.0, 18.0, 16.0, 34.0, 40.0, 16.0]),
	&"hatchback": PackedFloat32Array([18.0, 20.0, 12.0, 12.0, 18.0, 16.0, 8.0]),
	&"van": PackedFloat32Array([10.0, 14.0, 14.0, 16.0, 6.0, 6.0, 8.0]),
	&"pickup": PackedFloat32Array([10.0, 10.0, 14.0, 12.0, 4.0, 5.0, 26.0]),
	&"taxi": PackedFloat32Array([14.0, 12.0, 4.0, 5.0, 28.0, 9.0, 3.0]),
	&"truck": PackedFloat32Array([2.0, 2.0, 22.0, 20.0, 1.0, 1.0, 12.0]),
	&"delivery": PackedFloat32Array([6.0, 9.0, 9.0, 8.0, 7.0, 4.0, 4.0]),
	&"garbage": PackedFloat32Array([8.0, 8.0, 6.0, 4.0, 8.0, 7.0, 1.0]),
	&"tow": PackedFloat32Array([1.0, 0.8, 1.2, 0.8, 1.0, 0.6, 1.4]),
	&"ambulance": PackedFloat32Array([0.8, 0.6, 0.6, 0.6, 1.2, 0.8, 0.4]),
	&"fire": PackedFloat32Array([0.35, 0.3, 0.6, 0.5, 0.5, 0.35, 0.3]),
}
## Hours in which a model drives: [from, to, weight factor]; outside them the factor is 0. Models that are missing drive all
## day.
@export var hours: Dictionary[StringName, Vector3] = {
	&"garbage": Vector3(5.0, 7.0, 4.0), &"delivery": Vector3(6.5, 18.5, 1.0), &"truck": Vector3(5.5, 23.0, 1.0)}
## Share of nervous drivers (faster, close up, change lanes) and of drivers who stop dead when they hear a siren.
@export var nervous_chance: float = 0.05
@export var panic_chance: float = 0.1
## Yellow buses: at most this many around the player, and the hours they run.
@export var bus_max: int = 2
@export var bus_hours: Vector2 = Vector2(5.0, 25.0)
@export var bus_chance: float = 0.3
## Stops on the way: model -> (seconds between two stops, seconds standing).
@export var halts: Dictionary[StringName, Vector2] = {
	&"garbage": Vector2(9.0, 6.0), &"taxi": Vector2(45.0, 6.0), &"delivery": Vector2(70.0, 14.0)}
## Speed factor per model (missing = 1).
@export var speed: Dictionary[StringName, float] = {&"bus": 0.8, &"truck": 0.82, &"garbage": 0.7, &"fire": 0.95, &"tow": 0.9}
## Criminal cars that are not ordinary cars: smuggling vans (harbour, at night), counterfeit lorries (industrial).
@export var smuggler_van_chance: float = 0.45
@export var fake_truck_chance: float = 0.25
## At least this many ordinary cars drive besides the criminal ones.
@export var min_honest: int = 3


const PATH: String = "res://data/traffic/traffic_mix.tres"


## The game's table (or the defaults).
static func load_default() -> TrafficMix:
	return load(PATH) as TrafficMix if ResourceLoader.exists(PATH) else TrafficMix.new()


## Share of the traffic cap at [param hour] in [param district] with weather state [param weather] (TimeWeather.Weather).
func density(hour: float, district: int, weather: int = 0) -> float:
	var h: float = fposmod(hour, 24.0)
	var v: float = hour_density[hour_density.size() - 1].y
	for i: int in hour_density.size() - 1:
		if h >= hour_density[i].x and h <= hour_density[i + 1].x:
			v = remap(h, hour_density[i].x, hour_density[i + 1].x, hour_density[i].y, hour_density[i + 1].y)
			break
	return v * _of(district_density, district) * _of(weather_density, weather)


static func _of(values: PackedFloat32Array, index: int) -> float:
	return values[clampi(index, 0, values.size() - 1)] if not values.is_empty() else 1.0


## Weight of [param model] in [param district] at [param hour].
func weight(model: StringName, district: int, hour: float) -> float:
	if not weights.has(model):
		return 0.0
	var w: float = _of(weights[model], district)
	if hours.has(model):
		var span: Vector3 = hours[model]
		w *= span.z if hour >= span.x and hour < span.y else 0.0
	return w


## A model for a new car.
func pick(rng: RandomNumberGenerator, district: int, hour: float) -> StringName:
	var total: float = 0.0
	for m: StringName in weights.keys():
		total += weight(m, district, hour)
	var r: float = rng.randf() * total
	for m2: StringName in weights.keys():
		r -= weight(m2, district, hour)
		if r <= 0.0:
			return m2
	return &"sedan"


## What a criminal car looks like (an ordinary car most of the time).
func pick_criminal(rng: RandomNumberGenerator, district: int, night: bool) -> StringName:
	if district == CityPlan.HARBOR and night and rng.randf() < smuggler_van_chance:
		return &"van"
	if district == CityPlan.INDUSTRIAL and rng.randf() < fake_truck_chance:
		return &"truck"
	return [&"sedan", &"sedan", &"sedan", &"hatchback", &"pickup"][rng.randi() % 5]


## Whether buses run at [param hour] (05:00 until 01:00).
func buses_run(hour: float) -> bool:
	return hour >= bus_hours.x and hour < bus_hours.y or hour + 24.0 < bus_hours.y
