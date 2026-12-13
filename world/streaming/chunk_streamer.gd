class_name ChunkStreamer
extends Node3D
## Streams the generated chunk scenes around a target (CLAUDE.md §7.2): the 3×3 chunks around the
## target plus one chunk ahead in the direction of travel are loaded in the background with
## ResourceLoader.load_threaded_request(); chunks farther than [member keep_radius] are freed.
## The HLOD tiles of every chunk stay loaded all the time (render layer RENDER_LAYER_HLOD, which
## security cameras never draw); while a chunk is loaded its HLOD tiles only show beyond the
## full-detail view distance, where the chunk's own tile meshes end.

signal chunk_loaded(coord: Vector2i)
signal chunk_unloaded(coord: Vector2i)

const DEFAULT_LAYOUT_PATH: String = "res://data/districts/layout/south_quarter_layout.tres"

## Layout whose chunks are streamed.
@export var layout_path: String = DEFAULT_LAYOUT_PATH
## The node the chunks follow (player, car or camera).
@export var target: Node3D
## false = load on the main thread (tests, captures).
@export var use_threads: bool = true
## Seconds between two decisions.
@export var update_interval_s: float = 0.25
## Below this speed (m/s) no chunk ahead is added.
@export var ahead_min_speed: float = 2.0
## Chunks farther than this (Chebyshev, in chunks) are unloaded (hysteresis: 3×3 + 1 ahead = 2).
@export var keep_radius: int = 2
## At most this many finished chunks are added to the tree per frame.
@export var max_attach_per_frame: int = 1
## Real lamp lights near the camera (LampLightPool; the rest are halos / fake pools). 0 = no pool,
## -1 = WorldEnvironmentRig.get_pool_light_count() (6 at REGULAR, more at HIGH).
@export var lamp_lights: int = -1

var layout: DistrictLayout
var view_distance: float = 300.0
var loaded: Dictionary = {}
var pending: Dictionary = {}
var hlods: Dictionary = {}
var _timer: float = 0.0
var _last_pos: Vector3 = Vector3.ZERO
var _has_last: bool = false
var _velocity: Vector3 = Vector3.ZERO
var _hlod_material: StandardMaterial3D
var lamp_pool: LampLightPool


func _ready() -> void:
	if layout == null:
		layout = load(layout_path) as DistrictLayout
	if layout == null:
		push_error("ChunkStreamer: no layout at %s" % layout_path)
		return
	var gs: Node = get_node_or_null(^"/root/GameState")
	var level: int = 0 if gs == null else int(gs.get(&"quality_level"))
	var preset: Dictionary = Constants.get_quality_preset(level)
	view_distance = float(preset.get("view_distance_m", Constants.QUALITY_VIEW_DISTANCE_M[0]))
	_build_hlods()
	if lamp_lights < 0:
		lamp_lights = WorldEnvironmentRig.get_pool_light_count()
	if lamp_lights > 0:
		lamp_pool = LampLightPool.new()
		lamp_pool.name = "LampLightPool"
		add_child(lamp_pool)


func _process(delta: float) -> void:
	if layout == null:
		return
	if target != null and delta > 0.0:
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


## Chunks wanted around chunk [param center] when moving along [param dir] (x, z; zero = standing):
## the 3×3 block plus the chunk two steps ahead (unfiltered).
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


## Wanted chunks of this layout for a target at [param pos] moving with [param velocity].
func wanted_for(pos: Vector3, velocity: Vector3) -> Array[Vector2i]:
	var dir: Vector2 = Vector2(velocity.x, velocity.z)
	if dir.length() < ahead_min_speed:
		dir = Vector2.ZERO
	var out: Array[Vector2i] = []
	for c: Vector2i in wanted_coords(layout.chunk_of(pos), dir):
		if layout.has_chunk(c):
			out.append(c)
	return out


## One decision now: request missing wanted chunks, free far ones.
func update_now() -> void:
	if layout == null or target == null:
		return
	var pos: Vector3 = target.global_position
	var center: Vector2i = layout.chunk_of(pos)
	var wanted: Array[Vector2i] = wanted_for(pos, _velocity)
	for c: Vector2i in wanted:
		if not loaded.has(c) and not pending.has(c):
			_request(c)
	for c2: Variant in loaded.keys():
		var cc: Vector2i = c2
		var dist: int = maxi(absi(cc.x - center.x), absi(cc.y - center.y))
		if dist > keep_radius and not wanted.has(cc):
			_unload(cc)


## Loads every chunk of the layout now, on this thread (captures, overviews).
func load_all_now() -> void:
	for c: Vector2i in layout.chunks:
		if not loaded.has(c):
			var ps: PackedScene = load(DistrictGenerator.chunk_scene_path(c)) as PackedScene
			if ps != null:
				_attach(c, ps)


## Loaded chunk coordinates, sorted.
func get_loaded_coords() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c: Variant in loaded.keys():
		out.append(c as Vector2i)
	out.sort()
	return out


## Sets the target's velocity used for the chunk ahead (tests; normally measured from the target).
func set_velocity(v: Vector3) -> void:
	_velocity = v


func _request(c: Vector2i) -> void:
	var path: String = DistrictGenerator.chunk_scene_path(c)
	if not ResourceLoader.exists(path):
		return
	if use_threads:
		var err: Error = ResourceLoader.load_threaded_request(path, "PackedScene", false)
		if err == OK:
			pending[c] = path
	else:
		var ps: PackedScene = load(path) as PackedScene
		if ps != null:
			_attach(c, ps)


func _poll_pending() -> void:
	var attached: int = 0
	for c: Variant in pending.keys():
		var path: String = pending[c]
		var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			if attached >= max_attach_per_frame:
				continue
			pending.erase(c)
			var ps: PackedScene = ResourceLoader.load_threaded_get(path) as PackedScene
			if ps != null and not loaded.has(c):
				_attach(c as Vector2i, ps)
				attached += 1
		elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			pending.erase(c)
			push_warning("ChunkStreamer: could not load %s" % path)


func _attach(c: Vector2i, ps: PackedScene) -> void:
	var chunk: DistrictChunk = ps.instantiate() as DistrictChunk
	if chunk == null:
		return
	chunk.view_distance = view_distance
	add_child(chunk)
	loaded[c] = chunk
	_set_hlod_far_only(c, true)
	_refresh_lamps()
	chunk_loaded.emit(c)


func _unload(c: Vector2i) -> void:
	var chunk: Node = loaded[c]
	loaded.erase(c)
	chunk.queue_free()
	_set_hlod_far_only(c, false)
	_refresh_lamps()
	chunk_unloaded.emit(c)


## World positions of the lamp heads of the loaded chunks.
func get_lamp_light_positions() -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for c: Variant in loaded.keys():
		var chunk: DistrictChunk = loaded[c]
		for xf: Transform3D in chunk.lamp_transforms:
			out.append(chunk.position + xf * PropKit.LAMP_LIGHT_OFFSET)
	return out


func _refresh_lamps() -> void:
	if lamp_pool != null:
		lamp_pool.setup(get_lamp_light_positions(), lamp_lights)


func _set_hlod_far_only(c: Vector2i, far_only: bool) -> void:
	if not hlods.has(c):
		return
	for mi: MeshInstance3D in hlods[c]:
		mi.visibility_range_begin = view_distance if far_only else 0.0


func _build_hlods() -> void:
	_hlod_material = StandardMaterial3D.new()
	_hlod_material.vertex_color_use_as_albedo = true
	_hlod_material.roughness = 1.0
	var holder: Node3D = Node3D.new()
	holder.name = "HLOD"
	add_child(holder)
	var tiles: int = DistrictGenerator.TILES_PER_SIDE * DistrictGenerator.TILES_PER_SIDE
	for c: Vector2i in layout.chunks:
		var list: Array[MeshInstance3D] = []
		for t: int in tiles:
			var path: String = DistrictGenerator.hlod_mesh_path(c, t)
			if not ResourceLoader.exists(path):
				continue
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.name = "HLOD_%d_%d_t%d" % [c.x, c.y, t]
			mi.mesh = load(path) as Mesh
			mi.material_override = _hlod_material
			mi.layers = Constants.RENDER_LAYER_HLOD
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = layout.chunk_origin(c)
			holder.add_child(mi)
			list.append(mi)
		hlods[c] = list
