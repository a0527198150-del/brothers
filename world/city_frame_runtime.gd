class_name CityFrameRuntime
extends Node3D
## The connecting world at run time, always loaded: the water (WaterSurface), the opening Harbor Bridge (HarborBridge),
## the hills, forest and ridge round the map (MapEdge), storms (StormEffects), and the places that change how it feels:
## the river tunnel (dark, orange lamps, static on the radio), thick fog in the harbour and on the river, and the end of
## the sea, where boats are turned back. GameWorld keeps it as `frame`.

## In or out of the river tunnel (the officer or his car).
signal tunnel_changed(inside: bool)
## The radio only gives static now (deep in the tunnel).
signal radio_static_changed(active: bool)
## The boat came to the end of the map and is being turned back.
signal sea_limit_reached

const TUNNEL_HALF_M: float = 8.6
const STATIC_DEPTH_M: float = 40.0
const DARK_BLEND_M: float = 34.0
const CHECK_S: float = 0.1
const SEA_WARN_S: float = 12.0
const SEA_PUSH_MPS2: float = 9.0
const SEA_PUSH_FULL_M: float = 60.0
const RIVER_END_X: float = 3440.0
const SEA_SOUTH_Z: float = 2990.0
const STATIC_PATH: String = "res://audio/sfx/radio_static.wav"
const STATIC_DB: float = -12.0
const HARBOR_FOG_BLEND_M: float = 140.0

var water: WaterSurface
var bridge: HarborBridge
var edge: MapEdge
var storm: StormEffects
## True while the player is in the tunnel, and while the radio has nothing but static there.
var in_tunnel: bool = false
var radio_static: bool = false
## Set by GameWorld: the rig to darken, the lamps to switch on, whom to follow.
var rig: WorldEnvironmentRig = null
var lamp_pool: LampLightPool = null
var player: Node3D = null

var _timer: float = 0.0
var _warn_s: float = 0.0
var _static: AudioStreamPlayer


func _ready() -> void:
	water = WaterSurface.new()
	add_child(water)
	edge = MapEdge.new()
	add_child(edge)
	bridge = HarborBridge.new()
	add_child(bridge)
	storm = StormEffects.new()
	storm.rig = rig
	storm.listener = _listener
	add_child(storm)
	_static = AudioStreamPlayer.new()
	_static.name = "RadioStatic"
	_static.stream = load(STATIC_PATH) as AudioStream
	_static.bus = &"Radio"
	_static.volume_db = STATIC_DB
	add_child(_static)
	if rig != null:
		rig.water = water


## Wires the frame to the game: [param target] = the officer or the car he drives.
func set_player(target: Node3D) -> void:
	player = target
	bridge.player = target


func _listener() -> Vector3:
	return player.global_position if player != null and is_instance_valid(player) else Vector3.ZERO


func _process(delta: float) -> void:
	_timer -= delta
	_warn_s = maxf(0.0, _warn_s - delta)
	if _timer <= 0.0:
		_timer = CHECK_S
		_check()
	# Static only while somebody talks on the radio (the set itself is quiet).
	var noisy: bool = radio_static and RadioSystem.is_busy()
	if noisy and not _static.playing:
		_static.play()
	elif not noisy and _static.playing:
		_static.stop()


func _physics_process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	var push: Vector3 = sea_push(player.global_position)
	if push == Vector3.ZERO:
		return
	if player is RigidBody3D:
		(player as RigidBody3D).linear_velocity += push * delta
	if _warn_s <= 0.0:
		_warn_s = SEA_WARN_S
		sea_limit_reached.emit()
		RadioSystem.say(&"dispatch", "CITY_RADIO_SEA_LIMIT")


## Current that turns boats round at the end of the map (m/s², zero inside it). For every boat, not only the player's.
static func sea_push(p: Vector3) -> Vector3:
	if not CityFrame.is_water(p.x, p.z):
		return Vector3.ZERO
	var out: Vector3 = Vector3.ZERO
	if p.x < CityPlan.SEA_LIMIT_X:
		out.x = clampf((CityPlan.SEA_LIMIT_X - p.x) / SEA_PUSH_FULL_M, 0.15, 1.5)
	elif p.x > RIVER_END_X:
		out.x = -clampf((p.x - RIVER_END_X) / SEA_PUSH_FULL_M, 0.15, 1.5)
	if p.x < CityPlan.SHORE_X:
		if p.z < 0.0:
			out.z = clampf(-p.z / SEA_PUSH_FULL_M, 0.15, 1.5)
		elif p.z > SEA_SOUTH_Z:
			out.z = -clampf((p.z - SEA_SOUTH_Z) / SEA_PUSH_FULL_M, 0.15, 1.5)
	return out * SEA_PUSH_MPS2


## How deep [param p] is inside the river tunnel: 0 outside, else metres from the nearer portal.
static func tunnel_depth(p: Vector3) -> float:
	if absf(p.x - CityPlan.TUNNEL_X) > TUNNEL_HALF_M or p.y > TunnelBuilder.ceiling_y(p.z) or p.y < CityPlan.TUNNEL_FLOOR_Y - 2.0:
		return 0.0
	return maxf(0.0, minf(TunnelBuilder.PORTAL_SOUTH_Z - p.z, p.z - TunnelBuilder.PORTAL_NORTH_Z))


## 0..1: thick fog lies here when it is foggy (harbour, river, the sea in front of them).
static func harbor_factor(p: Vector3) -> float:
	var out: float = 0.0
	for r: Rect2 in [CityPlan.DISTRICT_RECTS[CityPlan.HARBOR], CityFrame.RIVER_RECT, Rect2(-1200.0, 0.0, 1350.0, 1500.0)]:
		var q: Vector2 = Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.z, r.position.y, r.end.y))
		out = maxf(out, 1.0 - clampf(q.distance_to(Vector2(p.x, p.z)) / HARBOR_FOG_BLEND_M, 0.0, 1.0))
	return out


func _check() -> void:
	var at: Vector3 = _listener()
	var depth: float = tunnel_depth(at + Vector3.UP)
	if (depth > 0.0) != in_tunnel:
		in_tunnel = depth > 0.0
		tunnel_changed.emit(in_tunnel)
	if (depth > STATIC_DEPTH_M) != radio_static:
		radio_static = depth > STATIC_DEPTH_M
		radio_static_changed.emit(radio_static)
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var eye: Vector3 = cam.global_position if cam != null else at + Vector3.UP * 1.6
	var dark: float = clampf(tunnel_depth(eye) / DARK_BLEND_M, 0.0, 1.0)
	if lamp_pool != null and is_instance_valid(lamp_pool):
		lamp_pool.cave = dark
	if rig != null:
		rig.cave_factor = dark
		rig.harbor_fog = harbor_factor(eye)
