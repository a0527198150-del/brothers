extends SceneTree
## Writes data/vehicles/<id>.tres (VehicleSpec + VehicleTuning) from the tables below: partE §6.8 ratings, partD
## prices and ranks, sizes that fit the body shapes of VehicleBodies. Run after a change here:
##   godot --headless --path . -s res://vehicles/tools/build_vehicle_data.gd

## Top speed (km/h), seconds to 100 km/h for the ratings 1..10 (index 0 unused).
const TOP_KMH: Array[float] = [0.0, 32.0, 70.0, 88.0, 108.0, 132.0, 150.0, 168.0, 186.0, 204.0, 222.0]
const ZERO_TO_100_S: Array[float] = [0.0, 40.0, 26.0, 20.0, 14.5, 11.0, 9.0, 7.4, 6.1, 5.0, 4.3]
const GRAVITY: float = 9.8

const GREY: Color = Color(0.36, 0.37, 0.39)
const BLACK: Color = Color(0.022, 0.023, 0.027)
const WHITE: Color = Color(0.9, 0.91, 0.92)
const YELLOW: Color = Color(0.98, 0.72, 0.04)
const RED: Color = Color(0.62, 0.035, 0.03)
const NAVY: Color = Color(0.05, 0.08, 0.2)
const EVERYDAY: Array[Color] = [Color(0.75, 0.76, 0.78), Color(0.16, 0.17, 0.19), Color(0.86, 0.86, 0.85), Color(0.1, 0.17, 0.36),
		Color(0.42, 0.05, 0.05), Color(0.3, 0.32, 0.35), Color(0.09, 0.22, 0.14), Color(0.45, 0.4, 0.33), Color(0.03, 0.03, 0.035),
		Color(0.2, 0.33, 0.45)]
const OLD_PAINTS: Array[Color] = [Color(0.4, 0.33, 0.2), Color(0.18, 0.26, 0.2), Color(0.5, 0.48, 0.42), Color(0.33, 0.1, 0.08),
		Color(0.22, 0.3, 0.42), Color(0.5, 0.42, 0.28)]
const DARK_PAINTS: Array[Color] = [Color(0.02, 0.02, 0.024), Color(0.07, 0.075, 0.085), Color(0.09, 0.03, 0.035), Color(0.03, 0.05, 0.1)]
const BRIGHT: Array[Color] = [Color(0.75, 0.05, 0.03), Color(0.95, 0.62, 0.03), Color(0.05, 0.2, 0.62), Color(0.88, 0.89, 0.9),
		Color(0.03, 0.03, 0.035)]
const VAN_PAINTS: Array[Color] = [Color(0.9, 0.9, 0.89), Color(0.72, 0.73, 0.74), Color(0.16, 0.24, 0.42), Color(0.55, 0.42, 0.2)]
const TRUCK_PAINTS: Array[Color] = [Color(0.12, 0.22, 0.45), Color(0.55, 0.08, 0.06), Color(0.85, 0.86, 0.87), Color(0.1, 0.3, 0.2)]

var _count: int = 0


func _initialize() -> void:
	_police()
	_civil()
	_service_and_work()
	_family_cars()
	_open_vehicles()
	print("VEHICLE_DATA %d types" % _count)
	quit(0)


## Heads of the usual four or five people in a car.
func _car_seats(x: float, y: float, front_z: float, back_z: float, back: bool = true) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array([Vector3(x, y, front_z), Vector3(-x, y, front_z)])
	if back:
		out.append(Vector3(-x, y - 0.01, back_z))
		out.append(Vector3(x, y - 0.01, back_z))
	return out


func _police() -> void:
	var cruiser: Dictionary = {"group": &"police", "siren": true, "marked": true, "prisoners": [2], "paint_a": BLACK, "paint_b": WHITE}
	_add(&"old_cruiser", &"old_sedan", [5.2, 1.95, 1.62], [1.5, -1.46], 1780.0, [5, 5, 6], _with(cruiser, {
		"track": 0.8, "wheel_r": 0.35, "seats": _car_seats(0.4, 1.2, 0.08, -0.98), "price": &"old_cruiser_repair", "rank": 2,
		"repair": 8000, "brakes": 7.6, "roof_box": [1.44, 1.05, -1.65]}))
	_add(&"new_cruiser", &"sedan", [4.86, 1.86, 1.6], [1.46, -1.38], 1720.0, [7, 7, 7], _with(cruiser, {
		"seats": _car_seats(0.38, 1.22, 0.12, -0.86), "price": &"new_cruiser", "rank": 5, "repair": 8000, "roof_box": [1.45, 1.1, -1.7]}))
	_add(&"prisoner_van", &"large_van", [5.7, 2.06, 2.55], [1.86, -1.72], 2900.0, [4, 4, 8], {
		"group": &"police", "siren": true, "marked": true, "track": 0.86, "wheel_r": 0.37, "wheel_w": 0.24,
		"seats": PackedVector3Array([Vector3(0.44, 1.72, 1.12), Vector3(-0.44, 1.72, 1.12), Vector3(0.6, 1.62, 0.1), Vector3(-0.6, 1.62, 0.1),
				Vector3(0.6, 1.62, -0.9), Vector3(-0.6, 1.62, -0.9), Vector3(0.6, 1.62, -1.9), Vector3(-0.6, 1.62, -1.9)]),
		"prisoners": [2, 3, 4, 5, 6, 7], "paint_a": NAVY, "paint_b": WHITE, "price": &"prisoner_van", "rank": 6, "repair": 10000,
		"roof_box": [2.42, 1.75, -2.75], "pitch": 0.8})
	_add(&"k9_vehicle", &"suv", [4.92, 1.98, 1.93], [1.5, -1.44], 2150.0, [6, 6, 7], _with(cruiser, {
		"track": 0.84, "wheel_r": 0.385, "wheel_w": 0.25, "seats": _car_seats(0.42, 1.5, 0.22, -0.82), "price": &"k9_vehicle", "rank": 8,
		"repair": 11000, "roof_box": [1.78, 1.1, -2.3], "driven": 2, "offroad": 1.15}))
	_add(&"jeep", &"jeep", [4.3, 1.9, 1.96], [1.32, -1.28], 1900.0, [6, 6, 8], _with(cruiser, {
		"track": 0.79, "wheel_r": 0.42, "wheel_w": 0.28, "seats": _car_seats(0.36, 1.5, 0.0, -0.92), "price": &"jeep", "rank": 9,
		"repair": 15000, "roof_box": [1.83, 0.75, -1.95], "driven": 2, "offroad": 1.45, "paint_a": Color(0.03, 0.035, 0.045)}))
	_add(&"pursuit_cruiser", &"muscle", [4.95, 1.94, 1.5], [1.5, -1.42], 1760.0, [9, 8, 6], _with(cruiser, {
		"track": 0.82, "wheel_r": 0.36, "wheel_w": 0.27, "seats": _car_seats(0.39, 1.13, -0.12, -0.92), "price": &"pursuit_cruiser", "rank": 10,
		"repair": 18000, "roof_box": [1.36, 0.8, -1.6], "pitch": 0.94}))
	_add(&"unmarked_car", &"sedan", [4.86, 1.86, 1.48], [1.46, -1.38], 1680.0, [8, 7, 6], {
		"group": &"police", "siren": true, "marked": false, "prisoners": [2], "tail": 0.5, "seats": _car_seats(0.38, 1.22, 0.12, -0.86),
		"paint_a": Color(0.25, 0.26, 0.28), "price": &"unmarked_car", "rank": 11, "repair": 12000, "roof_box": [1.45, 1.1, -1.7]})
	_add(&"armored_cruiser", &"armored_truck", [6.1, 2.3, 2.6], [2.0, -1.85], 6200.0, [5, 4, 10], {
		"group": &"police", "siren": true, "marked": true, "track": 0.94, "wheel_r": 0.5, "wheel_w": 0.32,
		"seats": PackedVector3Array([Vector3(0.5, 1.94, 1.05), Vector3(-0.5, 1.94, 1.05), Vector3(-0.6, 1.9, -0.1), Vector3(0.6, 1.9, -0.1),
				Vector3(-0.6, 1.9, -1.1), Vector3(0.6, 1.9, -1.1)]), "prisoners": [4, 5],
		"paint_a": Color(0.035, 0.05, 0.1), "metal": 0.15, "price": &"armored_cruiser", "rank": 15, "repair": 40000, "armor": 0.2, "bullets": true,
		"roof_box": [2.42, 1.95, -2.9], "driven": 2, "offroad": 1.25, "pitch": 0.68, "accel": 13.0})
	_add(&"command_vehicle", &"command_truck", [8.0, 2.34, 3.0], [2.7, -2.2], 8200.0, [4, 3, 8], {
		"group": &"police", "siren": true, "marked": true, "kind": &"heavy", "track": 0.9, "wheel_r": 0.48, "wheel_w": 0.28, "dual": true,
		"seats": PackedVector3Array([Vector3(0.48, 1.84, 2.28), Vector3(-0.48, 1.84, 2.28)]), "paint_a": NAVY, "paint_b": WHITE,
		"price": &"command_vehicle", "rank": 16, "repair": 35000, "cargo_box": [1.7, -4.0, 0.98, 2.95], "pitch": 0.6})
	_add(&"hq_car", &"sedan", [4.86, 1.86, 1.6], [1.46, -1.38], 1750.0, [8, 8, 7], {
		"group": &"police", "siren": true, "marked": true, "prisoners": [2], "seats": _car_seats(0.38, 1.22, 0.12, -0.86),
		"paint_a": Color(0.03, 0.05, 0.13), "paint_b": WHITE, "metal": 0.5, "rank": 20, "repair": 20000, "roof_box": [1.45, 1.1, -1.7]})


func _civil() -> void:
	_add(&"sedan", &"sedan", [4.86, 1.86, 1.48], [1.46, -1.38], 1480.0, [5, 6, 5], {
		"seats": _car_seats(0.38, 1.22, 0.12, -0.86), "palette": EVERYDAY, "traffic": [5, 4, 4, 3, 6, 4, 4], "roof_box": [1.45, 1.1, -1.7],
		"driven": 1})
	_add(&"old_sedan", &"old_sedan", [5.2, 1.95, 1.47], [1.5, -1.46], 1650.0, [5, 4, 6], {
		"track": 0.8, "wheel_r": 0.35, "seats": _car_seats(0.4, 1.2, 0.08, -0.98), "palette": OLD_PAINTS, "traffic": [4, 3, 3, 2, 1, 0, 3],
		"roof_box": [1.44, 1.05, -1.65], "abs": false, "brakes": 6.8, "metal": 0.15})
	_add(&"hatchback", &"hatchback", [4.0, 1.77, 1.5], [1.22, -1.24], 1120.0, [4, 7, 3], {
		"track": 0.75, "wheel_r": 0.31, "wheel_w": 0.2, "seats": _car_seats(0.36, 1.24, 0.08, -0.72), "palette": EVERYDAY,
		"traffic": [3, 4, 2, 2, 4, 2, 2], "roof_box": [1.48, 0.95, -1.9], "driven": 1, "pitch": 1.2})
	_add(&"pickup", &"pickup", [5.5, 1.98, 1.83], [1.76, -1.66], 1950.0, [5, 5, 7], {
		"track": 0.83, "wheel_r": 0.385, "wheel_w": 0.25, "seats": _car_seats(0.42, 1.48, 0.28, 0.0, false), "palette": EVERYDAY,
		"traffic": [2, 2, 4, 3, 1, 1, 6], "roof_box": [1.8, 1.2, -0.7], "offroad": 1.2, "pitch": 0.88})
	_add(&"small_van", &"small_van", [4.5, 1.88, 1.95], [1.42, -1.42], 1700.0, [4, 4, 7], {
		"track": 0.79, "wheel_r": 0.33, "seats": _car_seats(0.4, 1.48, 0.62, 0.0, false), "palette": VAN_PAINTS,
		"traffic": [2, 4, 3, 3, 2, 2, 1], "hours": Vector2(6.0, 21.0), "roof_box": [1.9, 1.5, -2.2], "driven": 1, "pitch": 0.95})
	_add(&"luxury_sedan", &"luxury", [5.2, 1.93, 1.51], [1.62, -1.5], 1850.0, [7, 7, 6], {
		"track": 0.82, "wheel_r": 0.36, "wheel_w": 0.25, "seats": _car_seats(0.4, 1.23, 0.22, -0.95), "palette": DARK_PAINTS + [Color(0.62, 0.63,
				0.65)], "traffic": [0, 0, 0, 0, 2, 4, 0], "metal": 0.6, "roof_box": [1.48, 1.2, -1.85], "repair": 14000})
	_add(&"limousine", &"luxury", [7.0, 1.93, 1.51], [2.5, -2.4], 2500.0, [6, 4, 6], {
		"track": 0.82, "wheel_r": 0.36, "wheel_w": 0.25, "seats": _car_seats(0.4, 1.23, 1.12, -1.85), "palette": [Color(0.015, 0.015, 0.018), Color(
				0.85, 0.86, 0.87)], "traffic": [0, 0, 0, 0, 0.5, 0.7, 0], "metal": 0.6, "roof_box": [1.48, 2.1, -2.75], "repair": 18000})
	_add(&"sports_car", &"coupe", [4.52, 1.94, 1.27], [1.36, -1.36], 1380.0, [9, 8, 3], {
		"track": 0.82, "wheel_r": 0.35, "wheel_w": 0.28, "seats": _car_seats(0.37, 1.0, -0.3, 0.0, false), "palette": BRIGHT,
		"traffic": [0, 0, 0, 0, 0.8, 2, 0.2], "metal": 0.55, "roof_box": [1.24, 0.7, -1.5], "repair": 16000, "pitch": 1.15})
	_add(&"taxi", &"sedan", [4.86, 1.86, 1.6], [1.46, -1.38], 1500.0, [6, 6, 5], {
		"seats": _car_seats(0.38, 1.22, 0.12, -0.86), "paint_a": YELLOW, "metal": 0.1, "traffic": [2, 3, 1, 1.5, 6, 1.5, 0.3], "roof_box": [1.45, 1.1,
				-1.7]})


func _service_and_work() -> void:
	var bus_seats: PackedVector3Array = PackedVector3Array([Vector3(0.7, 1.92, 4.5)])
	for i: int in 9:
		var z: float = lerpf(3.1, -4.6, float(i) / 8.0)
		bus_seats.append(Vector3(0.75, 1.98, z + 0.2))
		if absf(z + 0.4) > 0.7:
			bus_seats.append(Vector3(-0.75, 1.98, z + 0.2))
	_add(&"city_bus", &"bus", [11.0, 2.5, 3.1], [3.25, -2.75], 11500.0, [3, 2, 9], {
		"kind": &"bus", "group": &"service", "track": 1.02, "wheel_r": 0.5, "wheel_w": 0.3, "dual": true, "seats": bus_seats, "paint_a": YELLOW, "metal":
		0.05, "traffic": [1, 0.8, 0.6, 0.4, 1.5, 0.4, 0], "hours": Vector2(5.0, 24.0), "player": false, "roof_box": [3.0, 5.4, -5.4], "pitch": 0.55})
	_add(&"box_truck", &"box_truck", [7.6, 2.34, 3.1], [2.55, -2.05], 5800.0, [4, 3, 8], {
		"kind": &"heavy", "track": 0.9, "wheel_r": 0.46, "wheel_w": 0.27, "dual": true, "seats": _car_seats(0.48, 1.84, 2.08, 0.0, false), "palette":
		TRUCK_PAINTS, "paint_b": Color(0.86, 0.87, 0.88), "traffic": [1, 1.5, 4, 4, 1, 0.6, 1.5], "hours": Vector2(6.0, 20.0), "cargo_box": [1.5, -3.8,
		0.98, 3.05], "pitch": 0.62})
	_add(&"long_hood_truck", &"long_hood", [9.6, 2.42, 3.4], [3.9, -2.3, -3.65], 9800.0, [4, 2, 10], {
		"kind": &"heavy", "group": &"criminal", "track": 0.98, "wheel_r": 0.52, "wheel_w": 0.3, "dual": true, "seats": PackedVector3Array([Vector3(0.52,
		2.2, 2.05), Vector3(-0.52, 2.2, 2.05)]), "palette": [Color(0.3, 0.05, 0.04), Color(0.06, 0.12, 0.3), Color(0.05, 0.05, 0.055)], "paint_b": Color(0.72,
		0.68, 0.6), "traffic": [0.2, 0.2, 2.5, 2.5, 0, 0, 1.5], "cargo_box": [1.1, -4.8, 1.14, 3.35], "roof_box": [2.66, 2.8, 1.3], "pitch": 0.5, "abs": false,
		"brakes": 4.4, "fade": 0.55})
	_add(&"tow_truck", &"tow_truck", [8.4, 2.34, 2.45], [2.95, -2.35], 6200.0, [4, 3, 9], {
		"kind": &"heavy", "group": &"service", "track": 0.9, "wheel_r": 0.46, "wheel_w": 0.27, "dual": true, "seats": _car_seats(0.48, 1.84, 2.48, 0.0,
		false), "palette": [Color(0.72, 0.16, 0.03), Color(0.5, 0.3, 0.02), Color(0.12, 0.16, 0.2)], "traffic": [0.4, 0.3, 1, 0.4, 0.3, 0.3, 0.5],
		"cargo_box": [1.78, -4.2, 0.92, 1.12], "pitch": 0.62})
	_add(&"refrigerated_truck", &"box_truck", [7.6, 2.34, 3.1], [2.55, -2.05], 6000.0, [4, 3, 8], {
		"kind": &"heavy", "track": 0.9, "wheel_r": 0.46, "wheel_w": 0.27, "dual": true, "seats": _car_seats(0.48, 1.84, 2.08, 0.0, false), "paint_a": Color(
		0.88, 0.89, 0.9), "paint_b": Color(0.9, 0.92, 0.94), "traffic": [0.1, 0.8, 0.2, 1.8, 0.3, 0.1, 0], "hours": Vector2(4.0, 18.0), "cargo_box": [1.5,
		-3.8, 0.98, 3.05], "pitch": 0.62})
	_add(&"flour_truck", &"box_truck", [7.6, 2.34, 3.1], [2.55, -2.05], 6000.0, [4, 3, 8], {
		"kind": &"heavy", "track": 0.9, "wheel_r": 0.46, "wheel_w": 0.27, "dual": true, "seats": _car_seats(0.48, 1.84, 2.08, 0.0, false), "paint_a": Color(
		0.72, 0.42, 0.12), "paint_b": Color(0.94, 0.9, 0.8), "metal": 0.05, "cargo_box": [1.5, -3.8, 0.98, 3.05], "pitch": 0.62})
	_add(&"garbage_truck", &"garbage_truck", [8.2, 2.42, 3.05], [2.85, -2.15], 9500.0, [2, 2, 10], {
		"kind": &"heavy", "group": &"service", "track": 0.94, "wheel_r": 0.48, "wheel_w": 0.28, "dual": true, "seats": _car_seats(0.48, 1.84, 2.38, 0.0,
		false), "paint_a": Color(0.88, 0.89, 0.86), "paint_b": Color(0.07, 0.3, 0.14), "metal": 0.05, "traffic": [1.5, 1.5, 1, 1, 1.5, 1, 0], "hours":
		Vector2(5.0, 7.0), "cargo_box": [1.7, -4.1, 0.9, 3.0], "pitch": 0.52})
	_add(&"money_transport", &"money_truck", [6.6, 2.2, 2.5], [2.1, -1.75], 6400.0, [4, 3, 9], {
		"kind": &"heavy", "group": &"service", "track": 0.9, "wheel_r": 0.46, "wheel_w": 0.27, "dual": true, "seats": _car_seats(0.48, 1.84, 1.58, 0.0,
		false), "paint_a": Color(0.1, 0.22, 0.16), "metal": 0.2, "armor": 0.35, "bullets": true, "repair": 20000, "cargo_box": [1.0, -3.3, 0.95, 2.42],
		"pitch": 0.62})
	_add(&"ambulance", &"large_van", [5.7, 2.06, 2.6], [1.86, -1.72], 2800.0, [6, 5, 6], {
		"group": &"service", "siren": true, "track": 0.86, "wheel_r": 0.37, "wheel_w": 0.24, "seats": PackedVector3Array([Vector3(0.44, 1.72, 1.12), Vector3(
		-0.44, 1.72, 1.12), Vector3(0.5, 1.7, -0.6)]), "paint_a": WHITE, "metal": 0.05, "roof_box": [2.42, 1.75, -2.75], "pitch": 0.85})
	_add(&"fire_engine", &"fire_engine", [8.8, 2.46, 2.95], [2.9, -2.35], 12500.0, [4, 3, 10], {
		"kind": &"heavy", "group": &"service", "siren": true, "track": 0.98, "wheel_r": 0.52, "wheel_w": 0.3, "dual": true, "seats": PackedVector3Array([
		Vector3(0.6, 2.0, 3.5), Vector3(-0.6, 2.0, 3.5), Vector3(0.6, 2.0, 2.1), Vector3(-0.6, 2.0, 2.1)]), "paint_a": Color(0.68, 0.02, 0.018), "paint_b":
		WHITE, "metal": 0.1, "cargo_box": [1.35, -4.4, 0.85, 2.45], "roof_box": [2.62, 4.2, 1.6], "pitch": 0.5})


func _family_cars() -> void:
	_add(&"race_car", &"coupe", [4.52, 1.94, 1.27], [1.36, -1.36], 1250.0, [10, 8, 3], {
		"group": &"criminal", "track": 0.82, "wheel_r": 0.35, "wheel_w": 0.29, "seats": _car_seats(0.37, 1.0, -0.3, 0.0, false), "palette": [Color(0.02, 0.02,
		0.025), Color(0.35, 0.02, 0.3), Color(0.02, 0.35, 0.3), Color(0.7, 0.25, 0.02), Color(0.05, 0.12, 0.5)], "metal": 0.6, "roof_box": [1.24, 0.7, -1.5],
		"repair": 15000, "pitch": 1.22})
	_add(&"meir_race_car", &"muscle", [4.95, 1.94, 1.42], [1.5, -1.42], 1480.0, [9, 7, 5], {
		"track": 0.82, "wheel_r": 0.36, "wheel_w": 0.28, "seats": _car_seats(0.39, 1.13, -0.12, 0.0, false), "paint_a": Color(0.05, 0.16, 0.42), "paint_b":
		Color(0.92, 0.9, 0.82), "metal": 0.4, "roof_box": [1.36, 0.8, -1.6], "repair": 12000, "abs": false, "pitch": 0.98})
	_add(&"muscle_car", &"muscle", [4.95, 1.94, 1.42], [1.5, -1.42], 1680.0, [8, 5, 6], {
		"group": &"criminal", "track": 0.82, "wheel_r": 0.36, "wheel_w": 0.26, "seats": _car_seats(0.39, 1.13, -0.12, 0.0, false), "palette": [Color(0.03, 0.03,
		0.035), Color(0.3, 0.03, 0.03), Color(0.1, 0.17, 0.08)], "paint_b": Color(0.75, 0.75, 0.74), "roof_box": [1.36, 0.8, -1.6], "abs": false, "brakes": 6.8,
		"pitch": 0.88})
	_add(&"baron_limousine", &"armored_limousine", [5.8, 2.06, 1.62], [1.78, -1.7], 4300.0, [6, 4, 10], {
		"group": &"criminal", "track": 0.86, "wheel_r": 0.38, "wheel_w": 0.27, "seats": _car_seats(0.44, 1.33, 0.24, -1.1), "paint_a": Color(0.02, 0.02,
		0.024), "metal": 0.4, "armor": 0.15, "bullets": true, "roof_box": [1.58, 1.3, -1.95], "repair": 30000, "pitch": 0.72, "accel": 14.0})
	_add(&"black_suv", &"suv", [4.92, 1.98, 1.83], [1.5, -1.44], 2250.0, [7, 6, 8], {
		"group": &"criminal", "track": 0.84, "wheel_r": 0.385, "wheel_w": 0.25, "seats": _car_seats(0.42, 1.5, 0.22, -0.82), "palette": [Color(0.015, 0.015,
		0.018)], "metal": 0.5, "traffic": [0, 0, 0, 0, 1, 1.5, 0.4], "roof_box": [1.78, 1.1, -2.3], "driven": 2, "offroad": 1.15, "pitch": 0.9})


func _open_vehicles() -> void:
	var bike: Dictionary = {"kind": &"motorcycle", "open": true, "track": 0.0, "wheel_r": 0.33, "wheel_w": 0.14, "lean": 38.0, "physics_track": 0.2,
			"pitch": 1.25, "boxes": [AABB(Vector3(-0.28, 0.32, -0.98), Vector3(0.56, 0.72, 2.0)), AABB(Vector3(-0.22, 1.0, -0.45), Vector3(0.44, 0.7, 0.6))]}
	_add(&"motorcycle", &"motorcycle", [2.2, 0.82, 1.72], [0.78, -0.76], 340.0, [8, 9, 2], _with(bike, {
		"group": &"police", "siren": true, "marked": true, "seats": PackedVector3Array([Vector3(0.0, 1.6, 0.0)]), "paint_a": Color(0.03, 0.035, 0.05),
		"paint_b": WHITE, "price": &"motorcycle", "rank": 7, "repair": 6000}))
	_add(&"civil_motorcycle", &"motorcycle", [2.2, 0.82, 1.72], [0.78, -0.76], 300.0, [7, 8, 2], _with(bike, {
		"seats": PackedVector3Array([Vector3(0.0, 1.6, 0.0)]), "palette": BRIGHT, "traffic": [0.6, 1.5, 0.3, 0.3, 1, 0.4, 0.4], "repair": 3000}))
	_add(&"dirt_bike", &"dirt_bike", [2.1, 0.8, 1.8], [0.74, -0.74], 220.0, [7, 9, 2], _with(bike, {
		"group": &"criminal", "seats": PackedVector3Array([Vector3(0.0, 1.72, -0.04)]), "palette": [Color(0.65, 0.3, 0.02), Color(0.05, 0.3, 0.1)],
		"offroad": 1.6, "wheel_w": 0.12, "repair": 2500, "pitch": 1.45}))
	_add(&"bicycle", &"bicycle", [1.75, 0.6, 1.7], [0.54, -0.52], 95.0, [1, 8, 1], _with(bike, {
		"kind": &"bicycle", "seats": PackedVector3Array([Vector3(0.0, 1.66, 0.0)]), "palette": BRIGHT, "wheel_w": 0.05, "player": false, "lean": 20.0,
		"repair": 100, "boxes": [AABB(Vector3(-0.22, 0.3, -0.8), Vector3(0.44, 1.2, 1.6))]}))
	_add(&"tractor", &"tractor", [3.5, 2.0, 2.52], [1.25, -0.75], 3400.0, [2, 3, 9], {
		"kind": &"slow", "group": &"service", "open": true, "track": 0.78, "wheel_r": 0.76, "wheel_w": 0.4, "seats": PackedVector3Array([Vector3(0.0, 1.95,
		-0.78)]), "palette": [Color(0.55, 0.08, 0.03), Color(0.06, 0.28, 0.1)], "metal": 0.05, "traffic": [0, 0, 0, 0, 0, 0, 1.2], "hours": Vector2(6.0, 19.0),
		"driven": 0, "offroad": 1.6, "pitch": 0.45, "repair": 9000, "boxes": [AABB(Vector3(-0.4, 0.55, -0.4), Vector3(0.8, 0.85, 2.0)), AABB(Vector3(-0.95,
		0.75, -1.5), Vector3(1.9, 0.8, 1.45))]})
	_add(&"forklift", &"forklift", [3.0, 1.1, 2.2], [0.52, -0.72], 2600.0, [1, 7, 8], {
		"kind": &"slow", "group": &"service", "open": true, "track": 0.45, "wheel_r": 0.27, "wheel_w": 0.2, "seats": PackedVector3Array([Vector3(0.0, 1.8,
		-0.36)]), "paint_a": Color(0.92, 0.6, 0.03), "metal": 0.05, "pitch": 0.8, "repair": 7000, "boxes": [AABB(Vector3(-0.53, 0.32, -1.25), Vector3(1.06,
		0.85, 2.15)), AABB(Vector3(-0.45, 1.15, -0.8), Vector3(0.9, 0.95, 1.0))]})


static func _with(base: Dictionary, more: Dictionary) -> Dictionary:
	var out: Dictionary = base.duplicate()
	out.merge(more, true)
	return out


## size = [length, width, height]; axles from the front; ratings = [speed, control, durability].
func _add(id: StringName, body: StringName, size: Array, axles: Array, mass: float, ratings: Array, o: Dictionary) -> void:
	var s: VehicleSpec = VehicleSpec.new()
	s.id = id
	s.name_key = "CAR_NAME_" + String(id).to_upper()
	s.body = body
	s.kind = o.get("kind", VehicleSpec.KIND_CAR)
	s.group = o.get("group", &"civil")
	s.length = size[0]
	s.width = size[1]
	s.height = size[2]
	s.axle_z = PackedFloat32Array(axles)
	s.track = o.get("track", 0.79)
	s.wheel_radius = o.get("wheel_r", 0.34)
	s.wheel_width = o.get("wheel_w", 0.23)
	s.dual_rear = o.get("dual", false)
	s.seats = o.get("seats", PackedVector3Array())
	s.prisoner_seats = PackedInt32Array(o.get("prisoners", []))
	s.open = o.get("open", false)
	s.speed_rating = ratings[0]
	s.control_rating = ratings[1]
	s.durability_rating = ratings[2]
	s.damage_factor = o.get("armor", 1.0)
	s.bullet_proof = o.get("bullets", false)
	s.price_item = o.get("price", &"")
	s.rank_required = o.get("rank", 1)
	s.repair_value = o.get("repair", 6000)
	s.has_siren = o.get("siren", false)
	s.marked_police = o.get("marked", false)
	s.tail_factor = o.get("tail", 1.0)
	s.player_may_drive = o.get("player", true)
	s.offroad_factor = o.get("offroad", 1.0)
	s.palette = PackedColorArray(o.get("palette", []))
	s.paint_a = o.get("paint_a", s.palette[0] if not s.palette.is_empty() else GREY)
	s.paint_b = o.get("paint_b", WHITE)
	s.metallic = o.get("metal", 0.35)
	s.traffic_share = PackedFloat32Array(o.get("traffic", []))
	s.traffic_hours = o.get("hours", Vector2(0.0, 24.0))
	s.engine_pitch = o.get("pitch", 1.0)
	s.boxes.assign(_boxes(s, o))
	s.tuning = _tuning(s, mass, o)
	var error: Error = ResourceSaver.save(s, VehicleCatalog.DIR + String(id) + ".tres")
	if error != OK:
		printerr("VEHICLE_DATA cannot save %s: %d" % [id, error])
	_count += 1


## Body box and cabin / cargo box.
func _boxes(s: VehicleSpec, o: Dictionary) -> Array[AABB]:
	var out: Array[AABB] = []
	if o.has("boxes"):
		out.assign(o["boxes"])
		return out
	var heavy: bool = o.has("cargo_box")
	var low: float = 0.36 if s.wheel_radius < 0.4 else 0.55
	var belt: float = minf(1.02 if s.height < 1.7 else 1.12, s.height * 0.68)
	if heavy:
		var c: Array = o["cargo_box"]
		out.append(AABB(Vector3(-s.width * 0.48, low, -s.length * 0.5), Vector3(s.width * 0.96, 0.6, s.length)))
		out.append(AABB(Vector3(-s.width * 0.5, c[2], c[1]), Vector3(s.width, c[3] - c[2], c[0] - c[1])))
		out.append(AABB(Vector3(-0.98, 1.1, c[0]), Vector3(1.96, 1.2 if not o.has("roof_box") else 1.5, s.length * 0.5 - c[0] - 0.7)))
		return out
	var roof: Array = o.get("roof_box", [s.height, s.length * 0.2, -s.length * 0.3])
	out.append(AABB(Vector3(-s.width * 0.5, low, -s.length * 0.5), Vector3(s.width, belt - low, s.length)))
	out.append(AABB(Vector3(-s.width * 0.4, belt, float(roof[2])), Vector3(s.width * 0.8, float(roof[0]) - belt, float(roof[1]) - float(roof[2]))))
	return out


func _tuning(s: VehicleSpec, mass: float, o: Dictionary) -> VehicleTuning:
	var t: VehicleTuning = VehicleTuning.new()
	var speed: int = s.speed_rating
	var control: float = float(s.control_rating)
	var heavy: bool = s.kind == VehicleSpec.KIND_HEAVY or s.kind == VehicleSpec.KIND_BUS
	var two_wheels: bool = s.kind == VehicleSpec.KIND_MOTORCYCLE or s.kind == VehicleSpec.KIND_BICYCLE
	var slow: bool = s.kind == VehicleSpec.KIND_SLOW
	t.mass_kg = mass
	t.center_of_mass = Vector3(0.0, 0.42 if not heavy else 0.6, -0.05)
	if two_wheels:
		t.center_of_mass = Vector3(0.0, 0.26, -0.05)
	elif slow:
		t.center_of_mass = Vector3(0.0, 0.45, (s.axle_z[0] + s.axle_z[1]) * 0.5)
	elif heavy:
		t.center_of_mass.z = (s.axle_z[0] + s.axle_z[s.axle_z.size() - 1]) * 0.5 + 0.2
	t.wheel_radius_m = s.wheel_radius
	t.max_speed_kmh = TOP_KMH[speed]
	t.governor_band_kmh = 8.0 if speed > 2 else 3.0
	t.max_reverse_kmh = 35.0 if not heavy else 18.0
	if s.kind == VehicleSpec.KIND_BICYCLE:
		t.max_speed_kmh = 28.0
		t.max_reverse_kmh = 4.0
	# Gearing: top speed at about 5700 rpm in top gear, first-gear pull from the 0-100 time.
	var top_mps: float = t.max_speed_kmh / 3.6
	t.final_drive = clampf(5700.0 / 60.0 * TAU * s.wheel_radius / (top_mps * 1.04) / t.gear_ratios[3], 2.6, 30.0)
	var pull: float = 100.0 / 3.6 / float(o.get("accel", ZERO_TO_100_S[speed])) * (1.55 if not heavy else 1.9)
	if slow or s.kind == VehicleSpec.KIND_BICYCLE:
		pull = 1.6
	var peak: float = mass * pull * s.wheel_radius / (t.gear_ratios[0] * t.final_drive * t.drivetrain_efficiency)
	t.torque_curve_nm = PackedFloat32Array([peak * 0.78, peak * 0.95, peak, peak * 0.96, peak * 0.8])
	t.drag_coefficient = clampf(0.0033 * s.width * s.height * 60.0, 0.12, 2.6)
	t.rolling_resistance = mass * 0.008
	t.downforce_coefficient = 1.3 * mass / 1750.0
	# Brakes and grip from the control rating.
	t.brake_force_n = mass * float(o.get("brakes", (5.4 if heavy else 7.2 + control * 0.18)))
	t.handbrake_force_n = mass * 5.2
	t.hold_brake_force_n = mass * 1.8
	t.has_abs = o.get("abs", true)
	t.brake_fade = o.get("fade", 0.0)
	t.front_grip = 1.92 + control * 0.1
	t.rear_grip = t.front_grip - 0.14
	if heavy:
		t.front_grip = 2.1 + control * 0.05
		t.rear_grip = t.front_grip
	t.max_steer_low_speed_rad = 0.6 if not heavy else 0.62
	t.max_steer_high_speed_rad = 0.062 + control * 0.0065
	t.steer_falloff_kmh = 140.0 if not heavy else 90.0
	t.steer_speed_rad_s = 1.4 + control * 0.15
	if two_wheels:
		t.max_steer_low_speed_rad = 0.7
		t.lean_max_deg = o.get("lean", 35.0)
		t.physics_track_m = o.get("physics_track", 0.2)
		t.roll_influence = 0.02
		t.anti_roll_angle_nm_per_kg = 30.0
		t.anti_roll_rate_nm_per_kg = 4.0
		t.handbrake_rear_grip = 0.6
	t.offroad_factor = s.offroad_factor
	t.driven = o.get("driven", 0)
	# Suspension force limits follow the weight.
	t.max_suspension_force_n = mass * 9.4
	t.suspension_rest_m = 0.2 if s.wheel_radius < 0.4 else 0.24
	t.suspension_travel_m = 0.22 if s.wheel_radius < 0.4 else 0.28
	if heavy:
		t.suspension_stiffness = 55.0
		t.anti_roll_angle_nm_per_kg = 14.0
		t.anti_roll_rate_nm_per_kg = 2.6
		t.roll_influence = 0.08
	assert(t.mass_kg * GRAVITY < t.max_suspension_force_n * 4.0)
	return t
