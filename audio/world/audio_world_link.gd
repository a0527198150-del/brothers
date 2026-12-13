class_name AudioWorldLink
extends Node
## GameWorld extension (data/world/game_world_extensions.tres lists audio/world/audio_world_link.tscn):
## tells AudioDirector what the music and the ambience need from the world, and starts the first-run voice
## generation once the world is ready (CLAUDE.md §7.10). Pushes with AudioDirector.set_world_fact():
## in_world, in_station (player inside a StationBuilding footprint), in_vehicle, siren_on, speed_kmh.
## Also: the player's shout (G) plays its voice line on the Voice bus when that line was made, and an arrest
## in free patrol plays the success sting. Duck-typed: works with any world node that has the GameWorld
## API (player, get_player_position(), get_player_vehicle(), signals player_entered/exited_vehicle).
## If the world does not list it, AudioDirector.check_world_link() adds one after a moment (fallback); a
## second link in the same tree removes itself, so listing it as well is harmless.

var _world: Node = null
var _player: Node = null
var _vehicle: Node = null
var _stations: Array[Node] = []
var _update_left_s: float = 0.0
var _scan_left_s: float = 0.0


func _enter_tree() -> void:
	add_to_group(AudioDirector.WORLD_LINK_GROUP)


## True once bind_world() accepted a world.
func is_bound() -> bool:
	return _world != null


## GameWorld calls this after adding the extension.
func bind_world(world: Node) -> void:
	for other: Node in get_tree().get_nodes_in_group(AudioDirector.WORLD_LINK_GROUP):
		if other != self and other.has_method(&"is_bound") and bool(other.call(&"is_bound")):
			queue_free()
			return
	_world = world
	if world.has_signal(&"player_entered_vehicle"):
		world.connect(&"player_entered_vehicle", _on_player_entered_vehicle)
	if world.has_signal(&"player_exited_vehicle"):
		world.connect(&"player_exited_vehicle", _on_player_exited_vehicle)
	if world.has_signal(&"world_ready"):
		world.connect(&"world_ready", _on_world_ready)
	_bind_player(world.get(&"player") as Node)
	if world.has_method(&"get_player_vehicle"):
		_vehicle = world.call(&"get_player_vehicle") as Node
	AudioDirector.set_world_fact(&"in_world", true)
	_scan_stations()
	update_facts()
	AudioDirector.notify_game_world_ready()


func _exit_tree() -> void:
	if _world == null:
		return
	for key: StringName in [&"in_world", &"in_station", &"in_vehicle", &"siren_on"]:
		AudioDirector.set_world_fact(key, false)
	AudioDirector.set_world_fact(&"speed_kmh", 0.0)


func _process(delta: float) -> void:
	if _world == null:
		return
	_update_left_s -= delta
	if _update_left_s > 0.0:
		return
	_update_left_s = AudioTuning.UPDATE_INTERVAL_S
	if _stations.is_empty():
		_scan_left_s -= AudioTuning.UPDATE_INTERVAL_S
		if _scan_left_s <= 0.0:
			_scan_stations()
	update_facts()


## Reads the world once and pushes the facts (called every AudioTuning.UPDATE_INTERVAL_S).
func update_facts() -> void:
	var position: Vector3 = _player_position()
	AudioDirector.set_world_fact(&"in_station", is_inside_any(position, _station_rects()))
	var car: Node = _vehicle if is_instance_valid(_vehicle) else null
	AudioDirector.set_world_fact(&"in_vehicle", car != null)
	var siren: bool = car != null and car.has_method(&"is_siren_on") and bool(car.call(&"is_siren_on"))
	AudioDirector.set_world_fact(&"siren_on", siren)
	var speed: float = float(car.call(&"get_speed_kmh")) if car != null and car.has_method(&"get_speed_kmh") else 0.0
	AudioDirector.set_world_fact(&"speed_kmh", speed)


## True if the ground position (x, z) of [param position] is inside one of [param rects] (world XZ), with
## AudioTuning.STATION_MARGIN_M around them.
static func is_inside_any(position: Vector3, rects: Array[Rect2]) -> bool:
	var point: Vector2 = Vector2(position.x, position.z)
	for rect: Rect2 in rects:
		if rect.grow(AudioTuning.STATION_MARGIN_M).has_point(point):
			return true
	return false


func _bind_player(player: Node) -> void:
	_player = player
	if player == null:
		return
	if player.has_signal(&"shouted") and not player.is_connected(&"shouted", _on_player_shouted):
		player.connect(&"shouted", _on_player_shouted)
	if player.has_signal(&"suspect_cuffed") and not player.is_connected(&"suspect_cuffed", _on_suspect_cuffed):
		player.connect(&"suspect_cuffed", _on_suspect_cuffed)


func _player_position() -> Vector3:
	if _world != null and _world.has_method(&"get_player_position"):
		return _world.call(&"get_player_position")
	var body: Node3D = _player as Node3D
	return body.global_position if body != null and body.is_inside_tree() else Vector3.ZERO


func _station_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for station: Node in _stations:
		if is_instance_valid(station) and station.is_inside_tree() and station.has_method(&"get_footprint_world"):
			rects.append(station.call(&"get_footprint_world"))
	return rects


func _scan_stations() -> void:
	_scan_left_s = AudioTuning.STATION_SCAN_INTERVAL_S
	_stations.clear()
	if _world == null:
		return
	var direct: Node = _world.get(&"station") as Node if &"station" in _world else null
	if direct != null and direct.has_method(&"get_footprint_world"):
		_stations.append(direct)
		return
	for node: Node in _world.find_children("*", "Node3D", true, false):
		if node is StationBuilding:
			_stations.append(node)


func _on_world_ready() -> void:
	_bind_player(_world.get(&"player") as Node)
	_scan_stations()
	AudioDirector.notify_game_world_ready()


func _on_player_entered_vehicle(vehicle: Node) -> void:
	_vehicle = vehicle
	update_facts()


func _on_player_exited_vehicle(_vehicle_left: Node) -> void:
	_vehicle = null
	update_facts()


func _on_player_shouted(_origin: Vector3, _radius_m: float, line_key: String, _kneel_command: bool) -> void:
	AudioDirector.play_voice_for_key(line_key, Constants.BUS_VOICE)


func _on_suspect_cuffed(_target: Node) -> void:
	if not MissionManager.has_active_mission():
		AudioDirector.play_music_sting()
