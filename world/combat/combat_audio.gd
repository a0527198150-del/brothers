class_name CombatAudio
extends Node3D
## Pool of 3D players for combat and gear sounds (audio/combat/*.wav, bus SFX). One per scene tree:
##   CombatAudio.play_at(self, &"pistol", muzzle)      # picks pistol_out / pistol_in by the roof overhead
##   CombatAudio.play_ui(self, &"click")
## Shots heard from far away get the soft "far" version. Never louder than the pool: the oldest is reused.

static var _current: CombatAudio = null

const GROUP: StringName = &"combat_audio"
const DIR: String = "res://audio/combat/"
const POOL_SIZE: int = 14
const UI_POOL_SIZE: int = 4
const FAR_SHOT_M: float = 90.0
const ROOF_PROBE_M: float = 7.0
const SHOTS: Array[StringName] = [&"pistol", &"shotgun", &"rifle"]
const VARIANTS: Dictionary[StringName, int] = {&"casing": 2, &"whiz": 2}
## unit_size (how far it carries) and volume of louder / softer sounds.
const LOUD: Dictionary[StringName, float] = {&"pistol": 26.0, &"shotgun": 32.0, &"rifle": 30.0, &"rubber": 16.0,
	&"stun_bang": 34.0, &"door_break": 16.0, &"ram_hit": 16.0, &"taser": 8.0, &"far_shot": 60.0}
const DEFAULT_UNIT_M: float = 5.0

static var _streams: Dictionary = {}

var _players: Array[AudioStreamPlayer3D] = []
var _ui_players: Array[AudioStreamPlayer] = []
var _next: int = 0
var _next_ui: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Last sounds played (ids), for tests.
var history: Array[StringName] = []


## The pool of [param node]'s tree (made on first use under the current scene).
static func get_pool(node: Node) -> CombatAudio:
	if node == null or not node.is_inside_tree():
		return null
	if is_instance_valid(_current) and not _current.is_queued_for_deletion():
		return _current
	var pool: CombatAudio = CombatAudio.new()
	_current = pool
	pool.name = "CombatAudio"
	pool.add_to_group(GROUP)
	node.get_tree().root.add_child.call_deferred(pool)
	return pool


## Plays [param id] at a world position. Shots choose the outdoor / indoor version themselves.
static func play_at(node: Node, id: StringName, at: Vector3, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var pool: CombatAudio = get_pool(node)
	if pool != null:
		pool.play_3d(node, id, at, volume_db, pitch)


## Plays [param id] without a place (in his own hands, HUD).
static func play_ui(node: Node, id: StringName, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var pool: CombatAudio = get_pool(node)
	if pool != null:
		pool.play_2d(id, volume_db, pitch)


static func get_stream(id: StringName) -> AudioStream:
	if not _streams.has(id):
		var path: String = DIR + String(id) + ".wav"
		_streams[id] = load(path) as AudioStream if ResourceLoader.exists(path) else null
	return _streams[id] as AudioStream


func _enter_tree() -> void:
	if not _players.is_empty():
		return
	for i: int in POOL_SIZE:
		var player: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		player.bus = Constants.BUS_SFX
		player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		player.max_distance = 260.0
		add_child(player)
		_players.append(player)
	for i: int in UI_POOL_SIZE:
		var flat: AudioStreamPlayer = AudioStreamPlayer.new()
		flat.bus = Constants.BUS_SFX
		add_child(flat)
		_ui_players.append(flat)


func play_3d(asker: Node, id: StringName, at: Vector3, volume_db: float, pitch: float) -> void:
	_note(id)
	if not is_inside_tree() or _players.is_empty():
		return
	var file_id: StringName = id
	if SHOTS.has(id):
		var camera: Camera3D = get_viewport().get_camera_3d()
		if camera != null and camera.global_position.distance_to(at) > FAR_SHOT_M:
			file_id = &"far_shot"
		else:
			file_id = StringName("%s_%s" % [id, "in" if _has_roof(asker, at) else "out"])
	elif VARIANTS.has(id):
		file_id = StringName("%s_%d" % [id, _rng.randi_range(1, VARIANTS[id])])
	var stream: AudioStream = get_stream(file_id)
	if stream == null:
		return
	var player: AudioStreamPlayer3D = _players[_next]
	_next = (_next + 1) % _players.size()
	player.stream = stream
	player.unit_size = LOUD.get(file_id if file_id == &"far_shot" else id, DEFAULT_UNIT_M)
	player.volume_db = volume_db
	player.pitch_scale = pitch * _rng.randf_range(0.96, 1.04)
	player.global_position = at
	player.play()


func play_2d(id: StringName, volume_db: float, pitch: float) -> void:
	_note(id)
	var stream: AudioStream = get_stream(id)
	if stream == null or _ui_players.is_empty() or not is_inside_tree():
		return
	var player: AudioStreamPlayer = _ui_players[_next_ui]
	_next_ui = (_next_ui + 1) % _ui_players.size()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.play()


func _note(id: StringName) -> void:
	history.append(id)
	if history.size() > 40:
		history.remove_at(0)


func _has_roof(asker: Node, at: Vector3) -> bool:
	var node: Node3D = asker as Node3D
	if node == null or not node.is_inside_tree():
		return false
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(at, at + Vector3.UP * ROOF_PROBE_M,
			Constants.PHYSICS_LAYER_WORLD)
	return not node.get_world_3d().direct_space_state.intersect_ray(query).is_empty()
