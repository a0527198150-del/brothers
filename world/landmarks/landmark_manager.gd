class_name LandmarkManager
extends Node3D
## Builds the enterable places (Landmark scripts named in the layouts' `landmarks`) while the player is near and
## frees them when he is far. A GameWorld extension (data/world/game_world_extensions.tres).
## - A landmark is generated on a worker thread, one at a time, then put on the graphics card a few surfaces per
##   frame; until it is there a plain block with the same facade (get_far_boxes()) stands in its place.
## - Missions that need a place far from the player hold it: [method require] / [method release].
## - Every spot is a world location "loc_<id>_<spot>" from the start, built or not.
## - What missions switch (set_state: lights, doors, sets, own words) is remembered here and saved with the game.
## Missions: LandmarkManager.find(get_tree()) or world.find_child("LandmarkManager", true, false).

signal landmark_built(id: StringName, landmark: Landmark)
signal landmark_freed(id: StringName)
signal landmark_state_changed(id: StringName, key: StringName, value: Variant)

const GROUP: StringName = &"landmark_manager"
const FLAG: StringName = &"landmark_states"
const LOCATION_FORMAT: String = "loc_%s_%s"
const CITY_LAYOUT_PATH: String = "res://world/city_layout.gd"
## Distances from the player to the edge of the landmark's lot.
const BUILD_M: float = 160.0
const FREE_M: float = 230.0
## Nearer than this it is built at once, without waiting for the thread (a teleport, a loaded save).
const NOW_M: float = 45.0
const TICK_S: float = 0.25
const JUMP_M: float = 30.0
## Time per frame for meshes, signs and materials of a new landmark.
const DRESS_BUDGET_US: int = 2500
## The stand-in blocks end where the city's HLOD takes over (view distance of the highest preset).
const PROXY_END_M: float = 700.0

## Set false for captures and tests that want everything at once.
var threaded: bool = true

var _world: Node = null
var _entries: Dictionary[StringName, Dictionary] = {}
var _nodes: Dictionary[StringName, Landmark] = {}
var _proxies: Dictionary[StringName, MeshInstance3D] = {}
var _holds: Dictionary[StringName, int] = {}
var _states: Dictionary = {}
var _job_id: StringName = &""
var _job: Landmark = null
var _task: int = -1
var _dressing: Array[StringName] = []
var _tick_s: float = 0.0
var _last_position: Vector3 = Vector3.INF


## The manager of the running world, or null.
static func find(tree: SceneTree) -> LandmarkManager:
	return tree.get_first_node_in_group(GROUP) as LandmarkManager


func _ready() -> void:
	add_to_group(GROUP)


func _exit_tree() -> void:
	_drop_job()


## Called by GameWorld: reads the entries, registers every spot, builds what is close.
func bind_world(world: Node) -> void:
	_world = world
	setup(collect_entries(world))
	update_now()
	if not SaveSystem.loaded.is_connected(_on_game_loaded):
		SaveSystem.loaded.connect(_on_game_loaded)


## Another game was loaded into this world: its switches count, what stands is built anew.
func _on_game_loaded(_slot: int) -> void:
	_load_states()
	for id: StringName in _nodes.keys():
		_free(id)


## Uses these landmark entries (layout format). Tests and tools call it directly.
func setup(entries: Array[Dictionary]) -> void:
	_load_states()
	for e: Dictionary in entries:
		var id: StringName = StringName(str(e.get("id", "")))
		var script: GDScript = load(str(e["script"])) as GDScript if ResourceLoader.exists(str(e.get("script", ""))) else null
		if id == &"" or script == null:
			push_warning("LandmarkManager: landmark %s has no script (%s)" % [id, e.get("script", "")])
			continue
		var xf: Transform3D = Transform3D(Basis(Vector3.UP, float(e.get("yaw", 0.0))), e["position"])
		var size: Vector2 = script.call(&"get_size")
		var spots: Dictionary = script.call(&"get_spots")
		_entries[id] = {"entry": e, "script": script, "transform": xf, "size": size, "spots": spots, "yaws": script.call(&"get_spot_yaws")}
		_register_spots(id)
		_make_proxy(id)


## The landmark entries of the running world: of every layout of the city, of the world's own layout, or (a layout
## from before landmarks) the South Quarter's list.
static func collect_entries(world: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var layouts: Array = []
	if ResourceLoader.exists(CITY_LAYOUT_PATH):
		var city: Object = (load(CITY_LAYOUT_PATH) as GDScript).call(&"get_city")
		if city != null:
			layouts = city.get(&"layouts")
	if layouts.is_empty() and world != null and world.get(&"layout") != null:
		layouts = [world.get(&"layout")]
	var south: bool = false
	for lay: Variant in layouts:
		var list: Variant = (lay as Object).get(&"landmarks")
		if list is Array:
			for e: Variant in list as Array:
				out.append(e as Dictionary)
				south = south or not LandmarksSouthQuarter.get_entry(StringName(str((e as Dictionary).get("id", "")))).is_empty()
	if not south:
		out.append_array(LandmarksSouthQuarter.ENTRIES)
	return out


# --- For missions ----------------------------------------------------------------------------------------------------

## The built landmark, or null while it is only a block in the distance.
func get_landmark(id: StringName) -> Landmark:
	var lm: Landmark = _nodes.get(id)
	return lm if lm != null and lm.is_dressed else null


func has_landmark(id: StringName) -> bool:
	return _entries.has(id)


func get_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in _entries.keys():
		out.append(id)
	return out


## World transform of a spot, whether the landmark is built or not (IDENTITY when unknown).
func get_spot(id: StringName, spot: StringName) -> Transform3D:
	if not _entries.has(id) or not (_entries[id]["spots"] as Dictionary).has(spot):
		return Transform3D.IDENTITY
	var yaw: float = float((_entries[id]["yaws"] as Dictionary).get(spot, 0.0))
	return (_entries[id]["transform"] as Transform3D) * Transform3D(Basis(Vector3.UP, yaw), (_entries[id]["spots"] as Dictionary)[spot])


## Keeps the landmark built until [method release], however far the player is. Counts: every require needs its
## release. Returns it at once when [param now] (a short hitch), else listen to [signal landmark_built].
func require(id: StringName, now: bool = false) -> Landmark:
	if not _entries.has(id):
		push_warning("LandmarkManager: unknown landmark %s" % id)
		return null
	_holds[id] = int(_holds.get(id, 0)) + 1
	if now:
		_build_now(id)
	return get_landmark(id)


## Takes back one [method require].
func release(id: StringName) -> void:
	var n: int = int(_holds.get(id, 0)) - 1
	if n > 0:
		_holds[id] = n
	else:
		_holds.erase(id)


## Flips a switch of a landmark (see Landmark.set_state), also while it isn't built. Remembered and saved.
func set_state(id: StringName, key: StringName, value: Variant) -> void:
	_store(id, key, value)
	var lm: Landmark = _nodes.get(id)
	if lm != null and lm.is_dressed:
		lm.set_state(key, value)


func get_state(id: StringName, key: StringName, default_value: Variant = null) -> Variant:
	return (_states.get(String(id), {}) as Dictionary).get(String(key), default_value)


## Forgets what was switched in a landmark (a mission starts over); it is built anew when it stands.
func reset_states(id: StringName) -> void:
	_states.erase(String(id))
	GameState.set_flag(FLAG, _states)
	if _nodes.has(id):
		_free(id)


## Id of the landmark whose lot holds the world point, or &"".
func landmark_at(point: Vector3) -> StringName:
	for id: StringName in _entries.keys():
		if _distance(id, point) <= 0.0:
			return id
	return &""


# --- Building and freeing --------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_continue_job()
	if not _dressing.is_empty():
		var lm: Landmark = _nodes.get(_dressing[0])
		if lm == null or lm.dress_step(DRESS_BUDGET_US):
			var id: StringName = _dressing.pop_front()
			if lm != null:
				_finished(id)
	_tick_s -= delta
	if _tick_s > 0.0 or _world == null:
		return
	_tick_s = TICK_S
	var at: Vector3 = _world.call(&"get_player_position")
	if at.distance_to(_last_position) > JUMP_M:
		update_now()
		return
	_last_position = at
	update(at)


## Builds what stands right where the player is at once (after a teleport or a load) and lets the rest follow.
func update_now() -> void:
	if _world == null:
		return
	var at: Vector3 = _world.call(&"get_player_position")
	_last_position = at
	for id: StringName in _entries.keys():
		if _distance(id, at) < NOW_M:
			_build_now(id)
	update(at)


## One round: frees what is far, starts the nearest one that is missing.
func update(at: Vector3) -> void:
	var best: StringName = &""
	var best_d: float = BUILD_M
	for id: StringName in _entries.keys():
		var d: float = _distance(id, at)
		var held: bool = _holds.has(id)
		if _nodes.has(id):
			if d > FREE_M and not held:
				_free(id)
		elif id != _job_id:
			if held:
				d = minf(d, BUILD_M * 0.5)
			if d < best_d:
				best_d = d
				best = id
	if best != &"" and _job == null and _dressing.is_empty():
		if threaded:
			_start_job(best)
		else:
			_build_now(best)


func _distance(id: StringName, at: Vector3) -> float:
	var local: Vector3 = (_entries[id]["transform"] as Transform3D).affine_inverse() * at
	var size: Vector2 = _entries[id]["size"]
	var dx: float = maxf(absf(local.x) - size.x * 0.5, 0.0)
	var dz: float = maxf(maxf(local.z, -size.y - local.z), 0.0)
	return Vector2(dx, dz).length()


func _new_node(id: StringName) -> Landmark:
	var lm: Landmark = (_entries[id]["script"] as GDScript).new() as Landmark
	var e: Dictionary = _entries[id]["entry"]
	lm.name = String(id)
	lm.landmark_id = id
	lm.district = int(e.get("district", 0))
	lm.transform = _entries[id]["transform"]
	return lm


func _start_job(id: StringName) -> void:
	_job_id = id
	_job = _new_node(id)
	_job.dress_later = true
	_task = WorkerThreadPool.add_task(_job.build, false, "landmark %s" % id)


func _continue_job() -> void:
	if _job == null or not WorkerThreadPool.is_task_completed(_task):
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	var id: StringName = _job_id
	var lm: Landmark = _job
	_job = null
	_job_id = &""
	_task = -1
	_nodes[id] = lm
	add_child(lm)
	_dressing.append(id)


## Waits for the running job and throws its result away.
func _drop_job() -> void:
	if _job == null:
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_job.free()
	_job = null
	_job_id = &""
	_task = -1


func _build_now(id: StringName) -> void:
	if _job_id == id:
		WorkerThreadPool.wait_for_task_completion(_task)
		_continue_after_wait()
	if not _nodes.has(id):
		var lm: Landmark = _new_node(id)
		lm.dress_later = true
		_nodes[id] = lm
		add_child(lm)
	if not _nodes[id].is_dressed:
		_nodes[id].dress_step(0)
		_dressing.erase(id)
		_finished(id)


func _continue_after_wait() -> void:
	var id: StringName = _job_id
	var lm: Landmark = _job
	_job = null
	_job_id = &""
	_task = -1
	_nodes[id] = lm
	add_child(lm)


func _finished(id: StringName) -> void:
	var lm: Landmark = _nodes[id]
	var saved: Dictionary = _states.get(String(id), {})
	for key: String in saved.keys():
		lm.set_state(StringName(key), saved[key])
	lm.state_changed.connect(func(key: StringName, value: Variant) -> void:
		_store(id, key, value)
		landmark_state_changed.emit(id, key, value))
	if _proxies.has(id):
		_proxies[id].visible = false
	landmark_built.emit(id, lm)


func _free(id: StringName) -> void:
	var lm: Landmark = _nodes[id]
	_nodes.erase(id)
	_dressing.erase(id)
	lm.queue_free()
	if _proxies.has(id):
		_proxies[id].visible = true
	landmark_freed.emit(id)


# --- States, locations, blocks in the distance -----------------------------------------------------------------------

func _load_states() -> void:
	var saved: Variant = GameState.get_flag(FLAG, {})
	_states = (saved as Dictionary).duplicate(true) if saved is Dictionary else {}


func _store(id: StringName, key: StringName, value: Variant) -> void:
	var mine: Dictionary = _states.get(String(id), {})
	mine[String(key)] = String(value) if value is StringName else value
	_states[String(id)] = mine
	GameState.set_flag(FLAG, _states)


func _register_spots(id: StringName) -> void:
	for spot: StringName in (_entries[id]["spots"] as Dictionary).keys():
		var loc: StringName = StringName(LOCATION_FORMAT % [id, spot])
		var xf: Transform3D = get_spot(id, spot)
		if _world != null and _world.has_method(&"add_location"):
			_world.call(&"add_location", loc, xf)
		else:
			MissionManager.register_location_position(loc, xf.origin)


func _make_proxy(id: StringName) -> void:
	var e: Dictionary = _entries[id]["entry"]
	var boxes: Array[Dictionary] = Landmark.far_boxes_of(e)
	if boxes.is_empty():
		return
	var mb: WorldMeshBuilder = WorldMeshBuilder.new()
	var xf: Transform3D = _entries[id]["transform"]
	for b: Dictionary in boxes:
		_proxy_box(mb, xf.affine_inverse() * (b["center"] as Vector3), b)
	var mi: MeshInstance3D = mb.commit_instance("Far_%s" % id, true)
	mi.transform = xf
	mi.visibility_range_end = PROXY_END_M
	add_child(mi)
	_proxies[id] = mi


static func _proxy_box(mb: WorldMeshBuilder, center: Vector3, b: Dictionary) -> void:
	var s: Vector3 = b["size"]
	var key: StringName = b.get("facade", &"facade_brick_brown")
	var rows: int = int(b.get("rows", 1))
	var cols: int = int(b.get("cols", 0))
	var side_cols: int = roundi(float(cols) * s.z / maxf(s.x, 0.1)) if cols > 0 else 0
	var o: Vector3 = center - s * 0.5
	var e: Vector3 = center + s * 0.5
	for f: Array in [[Vector3(o.x, o.y, e.z), Vector3(e.x, o.y, e.z), Vector3.BACK, cols, s.x], [Vector3(e.x, o.y, o.z), Vector3(o.x, o.y, o.z), Vector3.FORWARD, cols, s.x],
			[Vector3(o.x, o.y, o.z), Vector3(o.x, o.y, e.z), Vector3.LEFT, side_cols, s.z], [Vector3(e.x, o.y, e.z), Vector3(e.x, o.y, o.z), Vector3.RIGHT, side_cols, s.z]]:
		var up: Vector3 = Vector3(0.0, s.y, 0.0)
		var n: int = int(f[3])
		var a: Vector3 = f[0]
		var c: Vector3 = f[1]
		var u0: float = a.x + a.z
		var len_m: float = float(f[4])
		mb.add_quad(key, a, c, c + up, a + up, f[2] as Vector3,
				PackedVector2Array([Vector2.ZERO, Vector2(maxi(n, 1), 0.0), Vector2(maxi(n, 1), rows), Vector2(0.0, rows)]),
				PackedVector2Array([Vector2(u0, a.y), Vector2(u0 + len_m, a.y), Vector2(u0 + len_m, a.y + s.y), Vector2(u0, a.y + s.y)]),
				Color(0.42, 0.52, 1.0 if n > 0 else 0.0, 0.4))
	mb.add_quad_auto(&"roof", Vector3(o.x, e.y, o.z), Vector3(e.x, e.y, o.z), Vector3(e.x, e.y, e.z), Vector3(o.x, e.y, e.z), Vector3.UP)
