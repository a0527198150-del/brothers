class_name MetroTrain
extends Node3D
## The shown train of a run of the red line: three cars, their doors, lamps, sounds and passengers. MetroLine tells it
## every step where the run is. Missions reach it through MetroLine.get_train_at() or the signal train_shown.

signal doors_opened(station: StringName)
signal doors_closed(station: StringName)
## Somebody asked for the way in a car ("excuse me, police").
signal way_asked(car: MetroCar, who: Node3D)

const CAR_STEP_M: float = MetroCarBuilder.LENGTH + MetroCarBuilder.GAP
const FLICKER_ZONE_M: float = 26.0

var run: MetroRun = null
var track: RailTrack = null
var cars: Array[MetroCar] = []
var audio: SpecialAudio = null
var s: float = 0.0
var speed: float = 0.0
## Passengers per car wanted by a mission (-1 = by the hour of the day).
var crowd: int = -1
var _doors_open: bool = false
var _view_s: float = 0.0
var _t: float = 0.0
var _chimed: bool = false
var _heads: Array[Node3D] = []


static func create(for_run: MetroRun) -> MetroTrain:
	var t: MetroTrain = MetroTrain.new()
	t.name = "MetroTrain%d" % for_run.number
	t.run = for_run
	t.track = MetroPlan.track(for_run.direction)
	t.process_physics_priority = -60
	for i: int in RailNumbers.METRO_CARS:
		var cabs: int = (MetroCarBuilder.HAS_CAB_FRONT if i == 0 else 0) | (MetroCarBuilder.HAS_CAB_REAR if i == RailNumbers.METRO_CARS - 1 else 0)
		t.cars.append(MetroCar.create(i, cabs, t.track, 7000 + for_run.number * 3 + i))
	return t


func _ready() -> void:
	for car: MetroCar in cars:
		add_child(car)
		car.set_destination(tr(String(MetroPlan.STATIONS[run.profile.stations[run.profile.stations.size() - 1]]["name"])))
	audio = SpecialAudio.new()
	cars[1].add_child(audio)
	audio.add_sound(&"roll", "metro_roll", Constants.BUS_VEHICLES, 11.0, 200.0, -2.0)
	audio.add_sound(&"squeal", "rail_squeal", Constants.BUS_VEHICLES, 9.0, 160.0, -8.0)
	audio.add_sound(&"chime", "metro_chime", Constants.BUS_SFX, 7.0, 70.0, -3.0)
	audio.add_sound(&"doors", "metro_doors", Constants.BUS_SFX, 7.0, 60.0, -3.0)
	_add_lamps()
	advance(run.get_s(), 0.0, 0.0)


## Head lamps on the first car, tail lamps on the last, one soft beam.
func _add_lamps() -> void:
	for e: int in 2:
		var kit: SpecialMeshKit = SpecialMeshKit.new()
		var z: float = MetroCarBuilder.END + 0.07
		for x: float in [-0.98, 0.98]:
			if e == 0:
				kit.add_cylinder(&"head_lamp", 0.12, 0.03, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x, 1.05, z)), 14)
			else:
				kit.add_cylinder(&"tail_lamp", 0.075, 0.03, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x, 1.62, -z)), 12)
		cars[0 if e == 0 else cars.size() - 1].add_child(SpecialMaterials.commit(kit, "Lamps", false))
	var beam: SpotLight3D = SpotLight3D.new()
	beam.name = "Beam"
	beam.position = Vector3(0.0, 1.4, MetroCarBuilder.END + 0.2)
	beam.rotation = Vector3(-0.03, PI, 0.0)
	beam.spot_range = 45.0
	beam.spot_angle = 24.0
	beam.light_energy = 4.0
	beam.light_color = Color(1.0, 0.95, 0.85)
	beam.shadow_enabled = false
	cars[0].add_child(beam)
	_heads.append(beam)


## One step: [param at_s] = the middle of the train along its track.
func advance(at_s: float, v: float, delta: float) -> void:
	s = at_s
	speed = v
	_t += delta
	for i: int in cars.size():
		cars[i].place(at_s - (float(i) - float(cars.size() - 1) * 0.5) * CAR_STEP_M, v)
	var ratio: float = run.get_doors()
	for car: MetroCar in cars:
		car.set_doors(ratio)
	var station: StringName = run.get_station()
	if ratio > 0.05 and not _doors_open:
		_doors_open = true
		_chimed = false
		audio.play(&"doors")
		doors_opened.emit(station)
	elif ratio <= 0.05 and _doors_open:
		_doors_open = false
		doors_closed.emit(station)
	if _doors_open and not _chimed and run.get_time_to_departure() < RailNumbers.METRO_CHIME_BEFORE_S:
		_chimed = true
		audio.play(&"chime")
		audio.play(&"doors")
	_sounds()
	_lights()


func _sounds() -> void:
	var r: float = clampf(speed / RailNumbers.METRO_MAX_MPS, 0.0, 1.0)
	audio.set_loop(&"roll", sqrt(r) if r > 0.01 else 0.0, 0.6 + 0.55 * r)
	var curve: float = absf(track.curvature(s))
	audio.set_loop(&"squeal", clampf((curve - 0.012) * 40.0, 0.0, 0.8) * clampf(speed / 4.0, 0.0, 1.0))


## Daylight fades and the lamps flicker where the train goes underground.
func _lights() -> void:
	for i: int in cars.size():
		var y: float = cars[i].global_position.y
		var daylight: float = smoothstep(-5.0, 1.5, y) * (1.0 - SpecialWeather.night_factor())
		var level: float = 1.0
		var mouth: float = absf(y + 1.0)
		if mouth < 2.2 and speed > 1.0:
			level = 0.25 if fposmod(sin(_t * 37.0 + float(i) * 2.1) * 43.7, 1.0) > 0.55 else 1.0
		cars[i].set_light(level, daylight)


func _process(delta: float) -> void:
	_view_s -= delta
	if _view_s > 0.0:
		return
	_view_s = 0.25
	var camera: Camera3D = get_viewport().get_camera_3d()
	var player: Node3D = get_tree().get_first_node_in_group(&"player") as Node3D
	for car: MetroCar in cars:
		var near: bool = camera != null and camera.global_position.distance_to(car.global_position) < MetroCar.PASSENGER_RANGE_M
		if near and car.passengers.is_empty():
			car.set_passengers(_crowd_now(), _day_hours())
		elif car.passengers.size() > 0 and camera != null and camera.global_position.distance_to(car.global_position) > MetroCar.PASSENGER_RANGE_M * 1.3:
			car.set_passengers(0)
		car.update_ask_point(player)


static func _day_hours() -> bool:
	return TimeWeather.hour >= 7.0 and TimeWeather.hour < 19.0


func _crowd_now() -> int:
	if crowd >= 0:
		return crowd
	var share: float = RailNumbers.METRO_LOW_SHARE if GameState.quality_level == Constants.QUALITY_LOW else 1.0
	return int(roundf(float(_crowd_by_hour()) * share))


func _crowd_by_hour() -> int:
	for r: Vector2 in RailNumbers.RUSH_HOURS:
		if TimeWeather.hour >= r.x and TimeWeather.hour < r.y:
			return RailNumbers.METRO_PASSENGERS_RUSH
	return RailNumbers.METRO_PASSENGERS_DAY if _day_hours() else RailNumbers.METRO_PASSENGERS_NIGHT


# ------------------------------------------------------------------------------------------------- missions
## Car in which [param person] rides, or null.
func car_of(person: Node3D) -> MetroCar:
	for car: MetroCar in cars:
		if car.ride.is_riding(person):
			return car
	return null


## Everybody of the ride groups who is on the train now.
func get_riders() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for car: MetroCar in cars:
		out.append_array(car.ride.get_riders())
	return out


## A place inside car [param car_index] (0 = first in the way): [param z] -7..7 along the car, world.
func get_inside(car_index: int, z: float = 0.0, x: float = 0.0) -> Vector3:
	return cars[clampi(car_index, 0, cars.size() - 1)].to_global(Vector3(x, MetroCarBuilder.FLOOR_Y + 0.03, z))


## The middle of a platform-side door from outside / inside (world).
func get_door(car_index: int, door: int = 1, outside_m: float = 0.6) -> Vector3:
	return cars[clampi(car_index, 0, cars.size() - 1)].to_global(Vector3(-MetroCarBuilder.HALF_W - outside_m, MetroCarBuilder.FLOOR_Y + 0.03, MetroCarBuilder.DOORS_Z[clampi(door, 0, 2)]))
