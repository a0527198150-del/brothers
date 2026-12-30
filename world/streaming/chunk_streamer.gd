class_name ChunkStreamer
extends Node3D
## Streams the whole city around a target (CLAUDE.md §7.2): the 3x3 chunks around it plus one chunk ahead in the
## direction of travel. A chunk file (ChunkData) is read and cooked on a worker thread, then shown by DistrictChunk
## in small steps (build_budget_us per frame), collision and ground first; chunks farther than [member keep_radius]
## are freed. The far mesh of every chunk (one draw call each) stays loaded all the time on the render layer
## RENDER_LAYER_HLOD, which security cameras never draw; while a chunk is loaded its own far tiles take over behind
## the full-detail distance. Chunks without a file are simply left out.

signal chunk_loaded(coord: Vector2i)
signal chunk_unloaded(coord: Vector2i)

## The node the chunks follow (player, car or camera).
@export var target: Node3D
## false = load and build on the main thread at once (tests, captures, the start of the game).
@export var use_threads: bool = true
## Seconds between two decisions.
@export var update_interval_s: float = 0.25
## Below this speed (m/s) no chunk ahead is added.
@export var ahead_min_speed: float = 2.0
## Chunks farther than this (Chebyshev, in chunks) are unloaded.
@export var keep_radius: int = 2
## Nothing is unloaded (load_all_now()).
var keep_all: bool = false
## Main-thread time for building chunks, per frame (microseconds).
@export var build_budget_us: int = 2500
## Real lamp lights near the camera (LampLightPool; the rest are halos / fake pools). 0 = no pool,
## -1 = WorldEnvironmentRig.get_pool_light_count() (6 at REGULAR, more at HIGH).
@export var lamp_lights: int = -1
## Register cameras, crime looks and so on with the autoloads (false: previews without the game).
@export var register_with_systems: bool = true
## Far meshes end here (low, medium, high), in metres.
@export var far_view_m: Array[float] = [1600.0, 2400.0, 3600.0]

const GROUND_AHEAD_M: float = 45.0
const GROUND_PROBES: Array[Vector2] = [Vector2.ZERO, Vector2(1.0, 0.0), Vector2(-1.0, 0.0), Vector2(0.0, 1.0), Vector2(0.0, -1.0), Vector2(1.0, 1.0),
		Vector2(-1.0, 1.0), Vector2(1.0, -1.0), Vector2(-1.0, -1.0)]

## One chunk on its way: read by the resource loader's threads, then cooked by a worker.
class Job:
	var coord: Vector2i = Vector2i.ZERO
	var path: String = ""
	## True while the file is being read.
	var reading: bool = false
	var task: int = -1
	var data: ChunkData = null
	var cooked: ChunkCooker.Cooked = null

	func cook() -> void:
		if data != null and data.version == ChunkData.VERSION:
			cooked = ChunkCooker.cook(data)


## The city (all districts). Set before adding the node, or CityLayout.get_city() is used.
var city: CityLayout
## The South Quarter's layout (older callers).
var layout: DistrictLayout
var view_distance: float = 300.0
var loaded: Dictionary = {}
var pending: Dictionary = {}
var hlods: Dictionary = {}
## Chunks whose file could not be used (not tried again).
var _broken: Dictionary = {}
var lamp_pool: LampLightPool
var look: DistrictLook
var _quality: int = 0
var _timer: float = 0.0
var _lod_timer: float = 0.0
var _last_pos: Vector3 = Vector3.ZERO
var _has_last: bool = false
var _velocity: Vector3 = Vector3.ZERO
var _lamps_dirty: bool = false


func _ready() -> void:
	if city == null:
		city = CityLayout.get_city()
	if layout == null:
		layout = city.get_layout(CityPlan.SOUTH_QUARTER)
	var gs: Node = get_node_or_null(^"/root/GameState")
	_quality = 0 if gs == null else clampi(int(gs.get(&"quality_level")), 0, Constants.QUALITY_LEVEL_COUNT - 1)
	view_distance = Constants.QUALITY_VIEW_DISTANCE_M[_quality]
	ChunkCooker.prepare()
	_build_hlods()
	if lamp_lights < 0:
		lamp_lights = WorldEnvironmentRig.get_pool_light_count()
	if lamp_lights > 0:
		lamp_pool = LampLightPool.new()
		lamp_pool.name = "LampLightPool"
		add_child(lamp_pool)
	if register_with_systems:
		look = DistrictLook.new()
		look.name = "DistrictLook"
		look.lamps_changed.connect(_on_lamps_changed)
		add_child(look)


func _exit_tree() -> void:
	for job: Variant in pending.values():
		_wait_for(job)
	pending.clear()


func _process(delta: float) -> void:
	if city == null:
		return
	if target != null and is_instance_valid(target) and delta > 0.0:
		var p: Vector3 = target.global_position
		if _has_last:
			_velocity = _velocity.lerp((p - _last_pos) / delta, 0.2)
		_last_pos = p
		_has_last = true
	_timer -= delta
	if _timer <= 0.0:
		_timer = update_interval_s
		update_now()
	_poll_pending()
	_build_some()
	_lod_timer -= delta
	if _lod_timer <= 0.0:
		_lod_timer = update_interval_s
		update_lod()
	if _lamps_dirty:
		_lamps_dirty = false
		_refresh_lamps()


## Chunks wanted around chunk [param center] when moving along [param dir] (x, z; zero = standing):
## the 3x3 block plus the chunk two steps ahead (unfiltered).
static func wanted_coords(center: Vector2i, dir: Vector2) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			out.append(center + Vector2i(dx, dy))
	if dir.length() > 0.001:
		var n: Vector2 = dir.normalized()
		var step: Vector2i = Vector2i(roundi(n.x), roundi(n.y))
		if step != Vector2i.ZERO:
			out.append(center + step * 2)
	return out


## Wanted chunks of the city for a target at [param pos] moving with [param velocity].
func wanted_for(pos: Vector3, velocity: Vector3) -> Array[Vector2i]:
	var dir: Vector2 = Vector2(velocity.x, velocity.z)
	if dir.length() < ahead_min_speed:
		dir = Vector2.ZERO
	var out: Array[Vector2i] = []
	for c: Vector2i in wanted_coords(CityPlan.chunk_of(pos), dir):
		if city.layout_of_chunk(c) != null:
			out.append(c)
	return out


## One decision now: request missing wanted chunks (the target's own first), free far ones.
func update_now() -> void:
	if city == null or target == null or not is_instance_valid(target):
		return
	var pos: Vector3 = target.global_position
	var center: Vector2i = CityPlan.chunk_of(pos)
	var wanted: Array[Vector2i] = wanted_for(pos, _velocity)
	wanted.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _chunk_distance(a, pos) < _chunk_distance(b, pos))
	for c: Vector2i in wanted:
		if not loaded.has(c) and not pending.has(c):
			_request(c)
	for c2: Variant in loaded.keys():
		var cc: Vector2i = c2
		var dist: int = maxi(absi(cc.x - center.x), absi(cc.y - center.y))
		if dist > keep_radius and not wanted.has(cc) and not keep_all:
			_unload(cc)
	_ensure_ground(pos)


static func _chunk_distance(c: Vector2i, p: Vector3) -> float:
	return Vector2((float(c.x) + 0.5) * CityPlan.CHUNK_SIZE - p.x, (float(c.y) + 0.5) * CityPlan.CHUNK_SIZE - p.z).length_squared()


## The target must never stand on or roll into a chunk without collision (after a jump across the city, or when the
## disk is slow): wait for the ground within GROUND_AHEAD_M of it.
func _ensure_ground(pos: Vector3) -> void:
	for off: Vector2 in GROUND_PROBES:
		var c: Vector2i = CityPlan.chunk_of(pos + Vector3(off.x, 0.0, off.y) * GROUND_AHEAD_M)
		if pending.has(c):
			_finish(pending[c])
		if loaded.has(c):
			(loaded[c] as DistrictChunk).build_collision_now()


## Loads everything round [param at] now, on this thread (start of the game, teleports, pictures).
func load_around_now(at: Vector3) -> void:
	for c: Vector2i in wanted_for(at, Vector3.ZERO):
		if pending.has(c):
			_finish(pending[c])
		elif not loaded.has(c):
			var was: bool = use_threads
			use_threads = false
			_request(c)
			use_threads = was
		if loaded.has(c):
			_complete(loaded[c])
	update_lod()


## Loads every chunk of the city now, on this thread, and keeps them all (overviews, checks).
func load_all_now() -> void:
	keep_all = true
	var was: bool = use_threads
	use_threads = false
	for c: Vector2i in city.all_chunks():
		if not loaded.has(c):
			_request(c)
	use_threads = was
	update_lod()


## Loaded chunk coordinates, sorted.
func get_loaded_coords() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c: Variant in loaded.keys():
		out.append(c as Vector2i)
	out.sort()
	return out


## The loaded chunk at [param c] (null = not loaded).
func get_chunk(c: Vector2i) -> DistrictChunk:
	return loaded.get(c, null)


## True when nothing is loading or half built.
func is_idle() -> bool:
	if not pending.is_empty():
		return false
	for c: Variant in loaded.values():
		if not (c as DistrictChunk).is_built:
			return false
	return true


## Sets the target's velocity used for the chunk ahead (tests; normally measured from the target).
func set_velocity(v: Vector3) -> void:
	_velocity = v


func _request(c: Vector2i) -> void:
	var path: String = ChunkData.path_of(c)
	if _broken.has(c) or not ResourceLoader.exists(path):
		return
	var job: Job = Job.new()
	job.coord = c
	job.path = path
	if use_threads and _can_read_in_threads():
		if ResourceLoader.load_threaded_request(path, "", false, ResourceLoader.CACHE_MODE_IGNORE) == OK:
			job.reading = true
			pending[c] = job
			return
	job.data = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as ChunkData
	if use_threads:
		job.task = WorkerThreadPool.add_task(job.cook, false, "chunk %d,%d" % [c.x, c.y])
		pending[c] = job
	else:
		job.cook()
		_attach(job)
		if loaded.has(c):
			_complete(loaded[c])


## Without a screen (tests, servers) Godot's stand-in renderer cannot take meshes from other threads.
static func _can_read_in_threads() -> bool:
	return DisplayServer.get_name() != "headless"


func _poll_pending() -> void:
	for c: Variant in pending.keys():
		var job: Job = pending[c]
		if job.reading:
			if ResourceLoader.load_threaded_get_status(job.path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				continue
			job.reading = false
			job.data = ResourceLoader.load_threaded_get(job.path) as ChunkData
			job.task = WorkerThreadPool.add_task(job.cook, false, "chunk %d,%d" % [job.coord.x, job.coord.y])
		elif WorkerThreadPool.is_task_completed(job.task):
			_finish(job)
			return


## Blocks until [param job] is read and cooked.
func _wait_for(job: Job) -> void:
	if job.reading:
		job.reading = false
		job.data = ResourceLoader.load_threaded_get(job.path) as ChunkData
		job.cook()
	elif job.task >= 0:
		WorkerThreadPool.wait_for_task_completion(job.task)
		job.task = -1


func _finish(job: Job) -> void:
	_wait_for(job)
	pending.erase(job.coord)
	if not loaded.has(job.coord):
		_attach(job)


func _attach(job: Job) -> void:
	if job.cooked == null:
		_broken[job.coord] = true
		push_warning("ChunkStreamer: %s cannot be used (rebuild it with tools/build_city.sh)" % job.path)
		return
	var chunk: DistrictChunk = DistrictChunk.new()
	chunk.register_with_systems = register_with_systems
	chunk.setup(job.cooked, _quality, view_distance)
	add_child(chunk)
	loaded[job.coord] = chunk


func _build_some() -> void:
	var best: DistrictChunk = null
	var best_d: float = INF
	for c: Variant in loaded.values():
		var chunk: DistrictChunk = c
		if chunk.is_built:
			continue
		var d: float = _chunk_distance(chunk.coord, _last_pos)
		if d < best_d:
			best_d = d
			best = chunk
	if best != null and best.build_step(build_budget_us):
		_on_built(best)


func _complete(chunk: DistrictChunk) -> void:
	if chunk.is_built:
		return
	chunk.build_all()
	_on_built(chunk)


func _on_built(chunk: DistrictChunk) -> void:
	_show_far(chunk.coord, false)
	chunk.update_lod(_eye())
	_lamps_dirty = true
	chunk_loaded.emit(chunk.coord)


func _unload(c: Vector2i) -> void:
	var chunk: Node = loaded[c]
	loaded.erase(c)
	chunk.queue_free()
	_show_far(c, true)
	_lamps_dirty = true
	chunk_unloaded.emit(c)


func _eye() -> Vector3:
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam != null:
		return cam.global_position
	return target.global_position if target != null and is_instance_valid(target) else _last_pos


## Box detail of the loaded chunks for the camera's place.
func update_lod() -> void:
	var eye: Vector3 = _eye()
	for c: Variant in loaded.values():
		(c as DistrictChunk).update_lod(eye)


## World positions of the working lamps of the loaded chunks.
func get_lamp_light_positions() -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for c: Variant in loaded.values():
		out.append_array((c as DistrictChunk).get_lamp_positions())
	return out


func _refresh_lamps() -> void:
	if lamp_pool != null:
		lamp_pool.setup(get_lamp_light_positions(), lamp_lights)


func _on_lamps_changed(district: int) -> void:
	for c: Variant in loaded.values():
		var chunk: DistrictChunk = c
		if chunk.data.district == district:
			chunk.refresh_lamps()
	_lamps_dirty = true


# --- Far city ----------------------------------------------------------------------------------------------------------

func _show_far(c: Vector2i, on: bool) -> void:
	if hlods.has(c):
		(hlods[c] as MeshInstance3D).visible = on


func _build_hlods() -> void:
	var holder: Node3D = Node3D.new()
	holder.name = "HLOD"
	add_child(holder)
	for c: Vector2i in city.all_chunks():
		var path: String = ChunkData.far_path_of(c)
		if not ResourceLoader.exists(path):
			continue
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "Far_%d_%d" % [c.x, c.y]
		mi.mesh = load(path) as Mesh
		mi.material_override = WorldMaterials.get_material(&"hlod")
		mi.layers = Constants.RENDER_LAYER_HLOD
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = far_view_m[_quality]
		mi.position = Vector3(float(c.x) * CityPlan.CHUNK_SIZE, 0.0, float(c.y) * CityPlan.CHUNK_SIZE)
		holder.add_child(mi)
		hlods[c] = mi
