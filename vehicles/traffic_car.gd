class_name TrafficCar
extends Node3D
## A car of the street traffic without physics (TrafficManager moves it): the same VehicleModel as every other
## vehicle - one or two draw calls near, one far - with people inside, turning wheels, lamps and indicators.
## Car forward = +Z, origin on the ground. set_vehicle_type() picks the type; without it a node picks an ordinary
## car by its name, so a row of plain nodes shows a mix.

## Kept for the first streets (stage 0): an ordinary car or a taxi.
enum Variant { SEDAN, TAXI }

const PLAIN_TYPES: Array[StringName] = [&"sedan", &"old_sedan", &"hatchback", &"pickup", &"small_van", &"sedan"]

@export var vehicle_type: StringName = &""
@export var variant: int = Variant.SEDAN

var spec: VehicleSpec = null
var model: VehicleModel = null
var paint_color: Color = Color(-1.0, 0.0, 0.0)
var _spin: float = 0.0
var _people: int = 1
var _who: int = VehicleModel.Who.CIVILIAN
var _view_m: float = 0.0


func _ready() -> void:
	_build()


## Changes the vehicle ([param paint] with r < 0 = the first paint of the type).
func set_vehicle_type(type: StringName, paint: Color = Color(-1.0, 0.0, 0.0)) -> void:
	vehicle_type = type
	paint_color = paint
	if is_inside_tree():
		_build()


## 0 = an ordinary car, 1 = a taxi.
func set_variant(value: int) -> void:
	variant = value
	vehicle_type = &"taxi" if value == Variant.TAXI else &""
	if is_inside_tree():
		_build()


func _build() -> void:
	var type: StringName = vehicle_type
	if type == &"":
		type = &"taxi" if variant == Variant.TAXI else PLAIN_TYPES[absi(String(name).hash()) % PLAIN_TYPES.size()]
	spec = VehicleCatalog.get_spec(type)
	if model != null:
		model.free()
	model = VehicleModel.new()
	model.name = "Model"
	add_child(model)
	model.setup(spec)
	model.set_people_seed(absi(String(name).hash()))
	if paint_color.r >= 0.0:
		model.set_paint(paint_color, spec.paint_b)
	elif not spec.palette.is_empty():
		model.set_paint(spec.palette[absi(String(name).hash()) % spec.palette.size()], spec.paint_b)
	set_people(_people, _who)
	if _view_m > 0.0:
		model.set_view_distance(_view_m)


## How many people sit in it (the driver first).
func set_people(count: int, who: int = VehicleModel.Who.CIVILIAN) -> void:
	_people = count
	_who = who
	if model == null:
		return
	for i: int in spec.seat_count():
		model.set_seat(i, i < count, who)


func get_people_count() -> int:
	return mini(_people, spec.seat_count()) if spec != null else _people


## Paint colour (a taxi stays yellow).
func set_paint_color(color: Color) -> void:
	paint_color = color
	if model != null and spec.id != &"taxi":
		model.set_paint(color, spec.paint_b)


func set_brake_lights(on: bool) -> void:
	if model != null:
		model.set_brake(on)


## 0 none, 1 left, 2 right, 3 hazard lights.
func set_indicator(state: int) -> void:
	if model != null:
		model.set_indicator(state)


## Turns the wheels by the way driven.
func roll(metres: float, steer: float = 0.0) -> void:
	_spin += metres / spec.wheel_radius
	model.set_wheels(_spin, steer)


## Draws it only within [param distance] metres (its near mesh keeps its own, shorter range).
func set_view_distance(distance: float) -> void:
	_view_m = distance
	if model != null:
		model.set_view_distance(distance)


## Number of draw calls of this car up close.
func get_draw_call_count() -> int:
	return VehicleModel.get_mesh(spec, false).get_surface_count() if spec != null else 0
