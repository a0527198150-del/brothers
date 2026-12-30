class_name VehicleLink
extends Node
## The car the player drives is a vehicle of the yard: its upgrades change how it drives, its paint and siren tones
## are the ones that were bought, and dents go back to the yard's books. Works with the plain PoliceCar (its tuning)
## and with vehicles that have their own upgrades object (`upgrades.install(id)` + `refresh_upgrades()`).

const STEP_S: float = 0.5
## Our upgrade ids -> the ids of a vehicle's own upgrades object.
const VEHICLE_IDS: Dictionary[StringName, StringName] = {
	&"upg_engine_1": &"engine_1", &"upg_engine_2": &"engine_2", &"upg_engine_3": &"engine_3", &"upg_brakes_1": &"brakes_1", &"upg_brakes_2": &"brakes_2",
	&"upg_brakes_3": &"brakes_3", &"upg_tires_street": &"tires_street", &"upg_tires_pursuit": &"tires_pursuit", &"upg_tires_runflat": &"tires_runflat",
	&"upg_armor_1": &"armor_1", &"upg_armor_2": &"armor_2", &"upg_push_bumper": &"push_bar", &"upg_spotlight": &"side_spotlight", &"upg_computer": &"car_computer",
	&"siren_yelp": &"siren_yelp", &"siren_hilo": &"siren_hilo", &"siren_rumbler": &"siren_rumbler", &"paint_classic": &"paint_classic",
	&"paint_city_blue": &"paint_city", &"paint_unmarked": &"paint_covert", &"paint_seven": &"paint_seven",
}
## Paint -> [main colour, doors]. The classic is black and white.
const PAINTS: Dictionary[StringName, Array] = {
	&"paint_classic": [Color(0.012, 0.012, 0.016), Color(0.86, 0.87, 0.88)],
	&"paint_city_blue": [Color(0.86, 0.88, 0.9), Color(0.05, 0.17, 0.5)],
	&"paint_unmarked": [Color(0.1, 0.11, 0.13), Color(0.1, 0.11, 0.13)],
	&"paint_seven": [Color(0.02, 0.05, 0.17), Color(0.78, 0.6, 0.16)],
}

var link: StationLink = null
var car: Node3D = null
var vehicle_id: int = -1
## The real fleet of the yard, when the vehicles area is there.
var bridge: FleetBridge = FleetBridge.new()

var _base_tuning: Resource = null
var _step_left_s: float = 0.0
var _last_at: Vector3 = Vector3.INF


func setup(station_link: StationLink) -> void:
	link = station_link
	StationOps.fleet.active_changed.connect(func(id: int) -> void:
		apply()
		bridge.bring_out(id))
	StationOps.fleet.job_done.connect(bridge.note_job)
	StationOps.fleet.vehicle_changed.connect(func(id: int) -> void:
		if id == vehicle_id:
			apply())
	StationOps.state_loaded.connect(apply)
	apply.call_deferred()


func _process(delta: float) -> void:
	_step_left_s -= delta
	if _step_left_s > 0.0:
		return
	_step_left_s = STEP_S
	step()


## Counts the driven way and brings damage of the car into the books.
func step() -> void:
	if not is_instance_valid(link.world):
		return
	if bridge.connect_to(get_tree()):
		bridge.sync()
	elif car != link.world.get(&"car"):
		apply()
	var driven: Node3D = link.get_vehicle()
	if driven == null:
		_last_at = Vector3.INF
		return
	var at: Vector3 = driven.global_position
	if _last_at.is_finite() and at.distance_to(_last_at) < 60.0:
		StationOps.stats.add_distance(at.distance_to(_last_at))
	_last_at = at
	if driven == car and car.has_method(&"get_damage_stage") and vehicle_id > 0:
		StationOps.fleet.report_damage(vehicle_id, int(car.call(&"get_damage_stage")))


## Puts the active vehicle's upgrades, paint, number and tones on the car in the world.
func apply() -> void:
	if not is_inside_tree() or not is_instance_valid(link.world):
		return
	if bridge.connect_to(get_tree()):
		bridge.sync()
		return
	var active: Dictionary = StationOps.fleet.get_active()
	if active.is_empty():
		return
	vehicle_id = StationData.i(active["id"])
	if link.world.has_method(&"set_player_vehicle_type"):
		link.world.call(&"set_player_vehicle_type", StringName(str(active["type"])))
	var now: Node3D = link.world.get(&"car") as Node3D
	if now == null:
		return
	if now != car:
		car = now
		_base_tuning = car.get(&"tuning") as Resource
	if car.get(&"upgrades") is Object and car.has_method(&"refresh_upgrades"):
		_apply_own_upgrades(active)
	elif car is PoliceCar:
		_apply_to_police_car(active)
	if car.has_method(&"set_fleet_number"):
		car.call(&"set_fleet_number", StationData.i(active["side"]))


func _apply_own_upgrades(active: Dictionary) -> void:
	var own: Object = car.get(&"upgrades")
	own.call(&"apply_state", {"installed": [], "paint": String(VEHICLE_IDS[StationOps.fleet.get_paint(vehicle_id)])})
	for id: Variant in StationData.list(active["upgrades"]):
		if VEHICLE_IDS.has(StringName(str(id))):
			own.call(&"install", VEHICLE_IDS[StringName(str(id))])
	car.call(&"refresh_upgrades")


func _apply_to_police_car(active: Dictionary) -> void:
	var police_car: PoliceCar = car as PoliceCar
	var tuning: VehicleTuning = (_base_tuning as VehicleTuning).duplicate() as VehicleTuning
	var mods: Dictionary = StationOps.fleet.get_modifiers(vehicle_id)
	var torque: PackedFloat32Array = PackedFloat32Array()
	for value: float in tuning.torque_curve_nm:
		torque.append(value * StationData.f(mods["accel"]))
	tuning.torque_curve_nm = torque
	tuning.max_speed_kmh *= StationData.f(mods["top_speed"])
	tuning.brake_force_n /= maxf(StationData.f(mods["brake_distance"]), 0.1)
	tuning.front_grip *= StationData.f(mods["grip"])
	tuning.rear_grip *= StationData.f(mods["grip"])
	tuning.wet_grip_factor = minf(tuning.wet_grip_factor * StationData.f(mods["wet_grip"]), 1.0)
	tuning.mass_kg *= StationData.f(mods["mass"])
	police_car.tuning = tuning
	police_car.mass = tuning.mass_kg
	if police_car.drivetrain != null:
		police_car.drivetrain.tuning = tuning
	police_car.available_tones = StationOps.fleet.get_siren_tones(vehicle_id)
	if not police_car.available_tones.has(police_car.siren_tone):
		police_car.set_siren_tone(PoliceCar.SirenTone.WAIL)
	var paint: Array = PAINTS[StationOps.fleet.get_paint(vehicle_id)]
	if police_car.materials.has(&"black"):
		police_car.materials[&"black"].albedo_color = paint[0]
		police_car.materials[&"white"].albedo_color = paint[1]
	for wheel: VehicleWheel3D in police_car.wheels:
		wheel.wheel_friction_slip = tuning.front_grip if wheel.use_as_steering else tuning.rear_grip
