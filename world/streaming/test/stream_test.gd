extends Node3D
## Flies a camera across the South Quarter (north-west to south-east and back) while the ChunkStreamer
## loads / unloads chunks around it; prints every load / unload. With the user argument --load_all=1
## (used by world_capture.gd for overview shots) every chunk is loaded at once and the camera stays.

const FLY_HEIGHT_M: float = 32.0
const FLY_SPEED_MPS: float = 60.0
const PATH_A: Vector3 = Vector3(1040.0, FLY_HEIGHT_M, 1520.0)
const PATH_B: Vector3 = Vector3(1980.0, FLY_HEIGHT_M, 2480.0)

var streamer: ChunkStreamer
var cam: Camera3D
var env_rig: WorldEnvironmentRig
var _t: float = 0.0
var _flying: bool = true
var _no_fog: bool = false


func _ready() -> void:
	env_rig = WorldEnvironmentRig.new()
	env_rig.name = "EnvironmentRig"
	add_child(env_rig)
	cam = Camera3D.new()
	cam.name = "FlyCamera"
	cam.far = 1500.0
	cam.cull_mask = Constants.PLAYER_CAMERA_CULL_MASK
	add_child(cam)
	cam.global_position = PATH_A
	streamer = ChunkStreamer.new()
	streamer.name = "ChunkStreamer"
	streamer.target = cam
	add_child(streamer)
	streamer.chunk_loaded.connect(_on_loaded)
	streamer.chunk_unloaded.connect(_on_unloaded)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--view="):
			streamer.view_distance = a.trim_prefix("--view=").to_float()
	for a2: String in OS.get_cmdline_user_args():
		if a2 == "--load_all=1":
			_flying = false
			streamer.use_threads = false
			streamer.load_all_now()
	cam.current = true


func _process(delta: float) -> void:
	if _no_fog and env_rig.environment != null:
		env_rig.environment.fog_enabled = false
	if not _flying:
		return
	_t += delta * FLY_SPEED_MPS / PATH_A.distance_to(PATH_B)
	var f: float = pingpong(_t, 1.0)
	var p: Vector3 = PATH_A.lerp(PATH_B, f)
	var ahead: Vector3 = PATH_B if fmod(_t, 2.0) < 1.0 else PATH_A
	cam.global_position = p
	cam.look_at(Vector3(ahead.x, 0.0, ahead.z), Vector3.UP)


func _on_loaded(c: Vector2i) -> void:
	print("stream_test: loaded %s" % str(c))


func _on_unloaded(c: Vector2i) -> void:
	print("stream_test: unloaded %s" % str(c))


## Called by world_capture.gd before a shot: the high overview turns the distance fog off (it would grey
## out a view from 1.3 km).
func apply_capture_shot(shot: Dictionary) -> void:
	_no_fog = String(shot.get("name", "")).begins_with("district_overview")


## Shots for world_capture.gd (--shot=district_overview): a high view of the whole quarter (needs a far
## plane longer than the capture default, so it is given here).
func get_capture_shots() -> Array[Dictionary]:
	return [
		{"name": "district_overview", "from": Vector3(1500.0, 900.0, 2900.0), "to": Vector3(1500.0, 0.0, 1960.0),
				"fov": 55.0, "far": 3500.0, "night": false, "rain": false, "wet": 0.0},
		{"name": "district_overview_night", "from": Vector3(1500.0, 900.0, 2900.0), "to": Vector3(1500.0, 0.0, 1960.0),
				"fov": 55.0, "far": 3500.0, "night": true, "rain": false, "wet": 0.0},
	]
