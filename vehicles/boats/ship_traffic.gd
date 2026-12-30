class_name ShipTraffic
extends Node3D
## Every four game hours (partA) a cargo ship comes in from the sea, sounds its horn, waits for the Harbour Bridge to
## rise, passes under it to the river quay, and goes out again later. The bridge itself belongs to the city: it
## listens to [signal bridge_wanted] and answers with [method set_bridge_open]; without an answer the ship goes on
## after [constant BRIDGE_WAIT_S]. Group "ship_traffic". Challenge "boat against the clock" uses call_ship().

signal bridge_wanted(open: bool)
signal ship_passing(ship: CargoShip)
signal ship_gone

const GROUP: StringName = &"ship_traffic"
const EVERY_GAME_H: float = 4.0
const BRIDGE_WAIT_S: float = 25.0
const STAY_S: float = 90.0
const FAIRWAY_Z: float = 1440.0
const SEA: Vector3 = Vector3(-760.0, CityPlan.WATER_Y, FAIRWAY_Z - 90.0)
const WAIT_AT: Vector3 = Vector3(105.0, CityPlan.WATER_Y, FAIRWAY_Z)
const QUAY: Vector3 = Vector3(420.0, CityPlan.WATER_Y, FAIRWAY_Z)
const NAMES: Array[String] = ["SHIP_SOUTH_WIND", "SHIP_IRON_GULL", "SHIP_LONG_ROAD"]
const PAINTS: Array[StringName] = [&"hull_red_ship", &"hull_blue_old", &"hull_green_old"]

enum Phase { NONE, COMING, WAITING, PASSING, AT_QUAY, WAITING_OUT, LEAVING }

var phase: Phase = Phase.NONE
var ship: CargoShip = null
var bridge_open: bool = false
var enabled: bool = true
## A real bridge answers: the ship waits for it as long as it takes.
var has_bridge: bool = false
var _wait_s: float = 0.0
var _last_slot: int = -1
var _count: int = 0


func _ready() -> void:
	name = "ShipTraffic"
	add_to_group(GROUP)
	_last_slot = _slot()


static func _slot() -> int:
	return int(floorf(TimeWeather.hour / EVERY_GAME_H))


func _physics_process(delta: float) -> void:
	if enabled and phase == Phase.NONE and _slot() != _last_slot and not SpecialWeather.is_storm():
		_last_slot = _slot()
		call_ship()
	if ship == null:
		return
	match phase:
		Phase.WAITING, Phase.WAITING_OUT:
			_wait_s -= delta
			if bridge_open or (not has_bridge and _wait_s <= 0.0):
				_pass()
		Phase.AT_QUAY:
			_wait_s -= delta
			if _wait_s <= 0.0:
				_ask_bridge(Phase.WAITING_OUT)
		Phase.PASSING:
			if ship.global_position.x > CityPlan.HARBOR_BRIDGE_X + CargoShip.LENGTH * 0.5 + 16.0:
				bridge_wanted.emit(false)
				phase = Phase.COMING
		Phase.LEAVING:
			if ship.global_position.x < CityPlan.HARBOR_BRIDGE_X - CargoShip.LENGTH * 0.5 - 16.0 and bridge_open:
				bridge_wanted.emit(false)


## A ship comes now (tests, the challenge): from the sea or already waiting before the bridge.
func call_ship(at_the_bridge: bool = false) -> CargoShip:
	if ship != null:
		return ship
	_count += 1
	ship = CargoShip.create(NAMES[_count % NAMES.size()], PAINTS[_count % PAINTS.size()])
	add_child(ship)
	ship.berth(WAIT_AT if at_the_bridge else SEA, PI * 0.5)
	ship.arrived.connect(_on_arrived)
	if at_the_bridge:
		_ask_bridge(Phase.WAITING)
	else:
		phase = Phase.COMING
		ship.sail(PackedVector3Array([Vector3(-250.0, CityPlan.WATER_Y, FAIRWAY_Z), WAIT_AT]))
	return ship


## The bridge says that it is up (true) or down again.
func set_bridge_open(open: bool) -> void:
	bridge_open = open


func is_waiting() -> bool:
	return phase == Phase.WAITING or phase == Phase.WAITING_OUT


func _ask_bridge(new_phase: Phase) -> void:
	phase = new_phase
	_wait_s = BRIDGE_WAIT_S
	ship.blow_horn()
	bridge_wanted.emit(true)


func _pass() -> void:
	ship_passing.emit(ship)
	if phase == Phase.WAITING:
		phase = Phase.PASSING
		ship.sail(PackedVector3Array([QUAY]))
	else:
		phase = Phase.LEAVING
		# Backs out with tugs' help: it simply turns its way round.
		ship.berth(ship.global_position * Vector3(1.0, 0.0, 1.0) + Vector3.UP * CityPlan.WATER_Y, -PI * 0.5)
		ship.sail(PackedVector3Array([WAIT_AT, SEA]))


func _on_arrived() -> void:
	match phase:
		Phase.COMING:
			if ship.global_position.x < CityPlan.HARBOR_BRIDGE_X:
				_ask_bridge(Phase.WAITING)
			else:
				phase = Phase.AT_QUAY
				_wait_s = STAY_S
		Phase.PASSING:
			phase = Phase.AT_QUAY
			_wait_s = STAY_S
		Phase.LEAVING:
			ship.queue_free()
			ship = null
			phase = Phase.NONE
			ship_gone.emit()
