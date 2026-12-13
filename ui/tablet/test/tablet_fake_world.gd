class_name TabletFakeWorld
extends Node3D
## A stand-in for GameWorld (session 2 world contract) for the tablet demo and tests: a player node, a
## police car with a settable speed, the South Quarter layout and its locations. Only what the tablet and
## the map read is here.

signal player_entered_vehicle(vehicle: Node3D)
signal player_exited_vehicle(vehicle: Node3D)
signal world_ready

const LAYOUT_PATH: String = "res://data/districts/layout/south_quarter_layout.tres"
const START_LOCATION: StringName = &"loc_station_door"
const CAR_OFFSET: Vector3 = Vector3(9.0, 0.0, 6.0)

var player: Node3D = null
## The police car (GameWorld names it "car").
var car: Node3D = null
var layout: DistrictLayout = null
var world_root: Node3D = null
var hud_root: Control = null
## Fake speed of the police car (km/h) and whether the player sits in it.
var driving: bool = false
## Last value GameWorld got from the tablet / map (tests read it).
var gameplay_input_enabled: bool = true
## Something the tablet must not open over (the monitor wall seat in the real GameWorld).
var ui_blocked: bool = false


func _init() -> void:
	add_to_group(&"game_world")
	layout = load(LAYOUT_PATH) as DistrictLayout
	world_root = Node3D.new()
	world_root.name = "WorldRoot"
	add_child(world_root)
	player = FakePlayer.new()
	player.name = "Player"
	add_child(player)
	car = FakeCar.new()
	car.name = "PoliceCar"
	add_child(car)
	var start: Transform3D = get_location(START_LOCATION)
	player.position = start.origin
	car.position = start.origin + CAR_OFFSET


## GameWorld API: player position.
func get_player_position() -> Vector3:
	return player.global_position if player.is_inside_tree() else player.position


## GameWorld API: the vehicle the player drives, or null on foot.
func get_player_vehicle() -> Node3D:
	return car if driving else null


## GameWorld API: transform of a mission location (identity when unknown).
func get_location(location_id: StringName) -> Transform3D:
	var entry: Dictionary = layout.get_location(location_id) if layout != null else {}
	if entry.is_empty():
		return Transform3D()
	return Transform3D(Basis(), entry.get("position", Vector3.ZERO) as Vector3)


## Optional GameWorld hook: true while the tablet and the map must not open.
func is_tablet_blocked() -> bool:
	return ui_blocked


## Optional GameWorld hook the tablet calls while it is open.
func set_gameplay_input_enabled(enabled: bool) -> void:
	gameplay_input_enabled = enabled


## Puts the player in the car at [param speed_kmh] (or on foot when [param in_car] is false).
func set_driving(in_car: bool, speed_kmh: float = 0.0) -> void:
	driving = in_car
	(car as FakeCar).speed_kmh = speed_kmh
	if in_car:
		player_entered_vehicle.emit(car)
	else:
		player_exited_vehicle.emit(car)


## The player: input switch and a facing model, like PlayerController.
class FakePlayer:
	extends Node3D

	var input_enabled: bool = true
	var model: Node3D = null

	func _init() -> void:
		model = Node3D.new()
		model.name = "Model"
		add_child(model)


## The police car: speed in km/h, front is +Z like vehicles/police_car.gd.
class FakeCar:
	extends Node3D

	var speed_kmh: float = 0.0

	func get_speed_kmh() -> float:
		return speed_kmh
