class_name SpecialCityHooks
extends Node
## Joins boats and trains to the parts of the city that other agents build. Everything is looked up when the world is
## bound and skipped when it isn't there, so this branch runs with and without them:
##  - WaterSurface: the waves that are drawn are the waves that carry the boats (same clock);
##  - CityFrame.freight_track(): the trains run on the track as it is really laid;
##  - CityRoads gates: a closed level crossing stops the traffic;
##  - CombatBus: rounds that hit a boat's engine stop it;
##  - HarborBridge: rises for the cargo ship and stays up until it has passed;
##  - GameWorld's "man in the water": not for somebody on a deck, at a helm or in the metro under the river.

const ROADS_PATH: String = "res://world/roads/city_roads.gd"
const FRAME_PATH: String = "res://world/generator/frame/city_frame.gd"
const RUNTIME_PATH: String = "res://world/city_frame_runtime.gd"
const COMBAT_PATH: String = "res://core/combat/combat_bus.gd"
const NEVER_M: float = 1000.0
## What a round does to a boat's engine (100 = a small outboard): by the police, by the others.
const SHOT_DAMAGE: float = 34.0
const SHOT_DAMAGE_THEIRS: float = 6.0
## Below this height (camera) the streets are hidden, and what is hidden (properties of GameWorld).
const HIDE_STREETS_Y: float = -8.4
const STREET_PARTS: Array[StringName] = [&"streamer", &"life", &"frame"]

var world: Node = null
var bridge: Node = null
var _roads: GDScript = null
var _runtime: GDScript = null
var _ships: ShipTraffic = null
var _settings: Resource = null
var _depth_m: float = 0.0
var _guarded: bool = false
var _streets_hidden: bool = false
var _hidden: Array[Node3D] = []


func _init() -> void:
	name = "CityHooks"


func bind_world(game_world: Node) -> void:
	world = game_world
	_roads = _script(ROADS_PATH, &"set_gate_closed")
	_runtime = _script(RUNTIME_PATH, &"sea_push")
	var combat: GDScript = _script(COMBAT_PATH, &"get_bus")
	if combat != null:
		(combat.call(&"get_bus") as Object).connect(&"shot_fired", on_shot)
	_settings = world.get(&"settings") as Resource
	if _settings != null and &"water_depth_m" in _settings:
		_depth_m = float(_settings.get(&"water_depth_m"))
	else:
		_settings = null


## A script of the city that has the static function [param method], or null.
static func _script(path: String, method: StringName) -> GDScript:
	if not ResourceLoader.exists(path):
		return null
	var script: GDScript = load(path) as GDScript
	if script == null:
		return null
	for m: Dictionary in script.get_script_method_list():
		if m["name"] == method and (int(m["flags"]) & METHOD_FLAG_STATIC) != 0:
			return script
	return null


# ------------------------------------------------------------------------------------------------- freight line
## The track as the city lays it (rounded, level with the roads at the crossings), or null = use the plan's line.
func get_freight_track() -> RailTrack:
	var frame: GDScript = _script(FRAME_PATH, &"freight_track")
	if frame == null or _roads == null:
		return null
	var points: PackedVector3Array = frame.call(&"freight_track", _roads.call(&"get_network"))
	return RailTrack.from_points(points) if points.size() > 2 else null


## Barriers where the city's roads cross the track; closing one stops the city's traffic there.
func connect_freight(line: FreightLine) -> void:
	if _roads == null:
		return
	var rows: Array[Dictionary] = _roads.call(&"get_rail_crossings")
	if not rows.is_empty():
		line.set_crossings(rows)
	line.crossing_changed.connect(_on_crossing_changed)


func _on_crossing_changed(id: StringName, closed: bool) -> void:
	_roads.call(&"set_gate_closed", id, closed)


# ------------------------------------------------------------------------------------------------- harbour bridge
func connect_ships(ships: ShipTraffic) -> void:
	_ships = ships
	_ships.bridge_wanted.connect(_on_bridge_wanted)


## The bridge is built after the extensions are bound, so it is looked up when it is first needed.
func _find_bridge() -> Node:
	if is_instance_valid(bridge):
		return bridge
	var frame: Variant = world.get(&"frame")
	var found: Variant = (frame as Node).get(&"bridge") if frame is Node else null
	if not (found is Node) or not (found as Node).has_method(&"request_open"):
		return null
	bridge = found
	# From now on it rises for the ship, not by its own clock.
	bridge.set(&"schedule_enabled", false)
	bridge.connect(&"state_changed", _on_bridge_state)
	_ships.has_bridge = true
	return bridge


func _on_bridge_wanted(open: bool) -> void:
	if _find_bridge() == null:
		return
	bridge.set(&"hold_open", open)
	if open and not bool(bridge.get(&"is_open")):
		bridge.call(&"request_open")
	_ships.set_bridge_open(bool(bridge.get(&"is_open")))


func _on_bridge_state(_state: int) -> void:
	_ships.set_bridge_open(bool(bridge.get(&"is_open")))
	# Asked for while it was still coming down from the last time.
	if _ships.is_waiting() and bool(bridge.get(&"hold_open")):
		bridge.call_deferred(&"request_open")


# ------------------------------------------------------------------------------------------------- water
## True when the city turns boats round at the end of the map itself (and says so on the radio).
func has_sea_limit() -> bool:
	return _runtime != null and world.get(&"frame") is Node


## Acceleration (m/s²) that turns a boat at [param at] back into the map.
func get_sea_push(at: Vector3) -> Vector3:
	return _runtime.call(&"sea_push", at) if _runtime != null else Vector3.ZERO


## Whether the world may take the officer for a man in the water ([param on] = he is safe, leave him alone).
func guard_player(on: bool) -> void:
	if _settings == null or on == _guarded:
		return
	_guarded = on
	_settings.set(&"water_depth_m", NEVER_M if on else _depth_m)


# ------------------------------------------------------------------------------------------------- shots
## Bullets that end in a boat, or pass through its engine, count there: a few into the engine stop the boat.
func on_shot(shooter: Node3D, _in_danger: bool, from: Vector3, to: Vector3, lethal: bool) -> void:
	if not lethal:
		return
	var under: RideFrame = RideFrame.frame_of(shooter) if shooter != null else null
	for node: Node in get_tree().get_nodes_in_group(Boat.GROUP):
		var b: Boat = node as Boat
		if b == null or (under != null and under.body == b):
			continue
		var near: Vector3 = Geometry3D.get_closest_point_to_segment(b.global_position, from, to)
		if near.distance_to(b.global_position) > b.spec.length_m * 0.5 + 2.0:
			continue
		var engine: AABB = AABB(b.spec.engine_position - b.spec.engine_size * 0.5, b.spec.engine_size).grow(0.2)
		var amount: float = SHOT_DAMAGE if shooter == null or not shooter.is_in_group(&"suspects") else SHOT_DAMAGE_THEIRS
		if engine.intersects_segment(b.to_local(from), b.to_local(to + (to - from).normalized() * 0.3)):
			b.take_hit(amount, shooter, b.get_engine_point())
		elif near.distance_to(to) < b.spec.length_m * 0.5:
			b.take_hit(amount, shooter, to)


# ------------------------------------------------------------------------------------------------- under the ground
## Deep in the metro nothing of the streets can be seen: they aren't drawn there (half the draw calls of a ride).
func update_streets(eye: Vector3) -> void:
	var below: bool = MetroPlan.in_tube(eye) and eye.y < HIDE_STREETS_Y
	if below == _streets_hidden:
		return
	_streets_hidden = below
	if below:
		for part: StringName in STREET_PARTS:
			var node: Node3D = world.get(part) as Node3D
			if node != null and node.visible:
				node.visible = false
				_hidden.append(node)
		return
	for node: Node3D in _hidden:
		if is_instance_valid(node):
			node.visible = true
	_hidden.clear()


func _exit_tree() -> void:
	guard_player(false)
