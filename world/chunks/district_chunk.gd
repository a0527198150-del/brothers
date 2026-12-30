class_name DistrictChunk
extends Node3D
## One loaded chunk (500 x 500 m) of the city, built from a cooked ChunkData in small steps: collision and ground
## first, then buildings, boxes, props, signs. ChunkStreamer calls build_step() with a time budget every frame, or
## build_all() at the start of the game. Registers its camera points with CameraSystem (undone on exit).
##
## Drawing: every 125 m tile has one mesh per layer (flat, solid, detail) and one MultiMesh of big boxes; every
## 62.5 m square one MultiMesh of small boxes and one merged mesh of small props. update_lod() shows only the boxes
## that are thick enough to be seen from the camera's distance.

const TILE_HALF_M: float = 88.4
const SUB_HALF_M: float = 44.2
## A box is drawn while its thickness is at least distance / this (low, medium, high).
const BOX_DETAIL: Array[float] = [760.0, 1200.0, 2000.0]
const TREE_NEAR_M: Array[float] = [70.0, 110.0, 160.0]
const PARKED_NEAR_M: Array[float] = [34.0, 55.0, 90.0]
const PARKED_FAR_M: Array[float] = [170.0, 260.0, 380.0]
const LAMP_VIEW_M: Array[float] = [200.0, 280.0, 380.0]
const SIGN_VIEW_M: Array[float] = [90.0, 140.0, 200.0]
const LARGE_PROP_VIEW_M: Array[float] = [150.0, 230.0, 330.0]
const DETAIL_VIEW_RATIO: float = 0.5
const SMALL_BOX_RATIO: float = 0.62
const GRAFFITI_VIEW_M: float = 110.0
const STEAM_VIEW_M: float = 90.0
const COLLISION_STEP: int = 160
const BLADE_SIZE: Vector2 = Vector2(1.5, 0.24)
const BLADE_Y: Array[float] = [3.18, 2.9]


## A box MultiMesh with what its level of detail needs.
class BoxNode:
	var mm: MultiMesh
	var counts: PackedInt32Array
	var center: Vector3
	var radius: float
	var shown: int = -1


## Growing quads of one merged mesh.
class Quads:
	var v: PackedVector3Array = PackedVector3Array()
	var n: PackedVector3Array = PackedVector3Array()
	var uv: PackedVector2Array = PackedVector2Array()
	var uv2: PackedVector2Array = PackedVector2Array()


## Growing instance floats of one MultiMesh.
class Floats:
	var a: PackedFloat32Array = PackedFloat32Array()


var coord: Vector2i = Vector2i.ZERO
var data: ChunkData = null
## Full-detail distance; the far tiles take over behind it.
var view_distance: float = 300.0
## When false (tests, previews) nothing is registered with the autoloads.
var register_with_systems: bool = true
var is_built: bool = false

var _cooked: ChunkCooker.Cooked = null
var _steps: Array[Callable] = []
var _quality: int = 0
var _body: RID = RID()
var _in_space: bool = false
var _shapes: Dictionary = {}
var _box_nodes: Array[BoxNode] = []
var _lamp_holder: Node3D = null
var _lit_lamps: PackedVector3Array = PackedVector3Array()
var _registered_cameras: Array[StringName] = []

static var _unit_box: ArrayMesh = null


## Gives the chunk its data. Then add it to the tree and call build_step() or build_all().
func setup(cooked: ChunkCooker.Cooked, quality: int, distance: float) -> void:
	_cooked = cooked
	data = cooked.data
	coord = data.coord
	_quality = clampi(quality, 0, BOX_DETAIL.size() - 1)
	view_distance = distance
	name = "Chunk_%d_%d" % [coord.x, coord.y]
	position = Vector3(float(coord.x) * CityPlan.CHUNK_SIZE, 0.0, float(coord.y) * CityPlan.CHUNK_SIZE)
	_steps.clear()
	var boxes: int = data.col_boxes.size() / 7
	var from: int = 0
	_steps.append(_begin_body)
	while from < boxes:
		_steps.append(_add_boxes.bind(from, mini(from + COLLISION_STEP, boxes)))
		from += COLLISION_STEP
	_steps.append(_add_poles)
	for t: int in cooked.faces.size():
		if not cooked.faces[t].is_empty():
			_steps.append(_add_faces.bind(t))
	_steps.append(_finish_body)
	for layer: int in ChunkData.LAYER_COUNT:
		for i: int in data.meshes.size():
			if data.mesh_ids[i] % ChunkData.LAYER_COUNT == layer:
				_steps.append(_add_mesh.bind(i))
		if layer == ChunkData.LAYER_FLAT:
			for t2: int in data.far_tiles.size():
				_steps.append(_add_far_tile.bind(t2))
	for b: int in cooked.boxes.size():
		_steps.append(_add_box_batch.bind(b))
	_steps.append(_build_lamps)
	for p: int in cooked.trees.size():
		_steps.append(_add_tree_batch.bind(p))
	for p2: int in cooked.small_props.size():
		_steps.append(_add_prop_mesh.bind(p2, true))
	for p3: int in cooked.large_props.size():
		_steps.append(_add_prop_mesh.bind(p3, false))
	for p4: int in cooked.parked_near.size():
		_steps.append(_add_parked.bind(p4, true))
	for p5: int in cooked.parked_far.size():
		_steps.append(_add_parked.bind(p5, false))
	_steps.append(_add_graffiti)
	_steps.append(_add_steam)
	_steps.append(_add_signs)
	_steps.append(_register)


## Works on the building list for at most [param budget_us] microseconds (at least one step). True when done.
func build_step(budget_us: int) -> bool:
	var t0: int = Time.get_ticks_usec()
	while not _steps.is_empty():
		var step: Callable = _steps.pop_front()
		step.call()
		if Time.get_ticks_usec() - t0 >= budget_us:
			break
	if _steps.is_empty() and not is_built:
		is_built = true
		_cooked = null
	return is_built


## Builds the rest at once.
func build_all() -> void:
	build_step(1 << 60)


## Collision only, at once (the player is about to arrive before the rest is there).
func build_collision_now() -> void:
	while not _steps.is_empty() and not has_collision():
		var step: Callable = _steps.pop_front()
		step.call()


func has_collision() -> bool:
	return _body.is_valid() and _in_space


func _exit_tree() -> void:
	var cams: Node = get_node_or_null(^"/root/CameraSystem")
	for id: StringName in _registered_cameras:
		if cams != null:
			cams.call(&"clear_point_transform", id)
	_registered_cameras.clear()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		if _body.is_valid():
			PhysicsServer3D.free_rid(_body)
			_body = RID()
		for s: Variant in _shapes.values():
			PhysicsServer3D.free_rid(s)
		_shapes.clear()


# --- Collision -------------------------------------------------------------------------------------------------------

func _begin_body() -> void:
	_body = PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(_body, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_set_collision_layer(_body, Constants.PHYSICS_LAYER_WORLD)
	PhysicsServer3D.body_set_collision_mask(_body, 0)
	PhysicsServer3D.body_attach_object_instance_id(_body, get_instance_id())
	PhysicsServer3D.body_set_state(_body, PhysicsServer3D.BODY_STATE_TRANSFORM, Transform3D(Basis.IDENTITY, position))


func _box_shape(size: Vector3) -> RID:
	var key: Vector3i = Vector3i((size * 50.0).round())
	if _shapes.has(key):
		return _shapes[key]
	var s: RID = PhysicsServer3D.box_shape_create()
	PhysicsServer3D.shape_set_data(s, (Vector3(key) / 100.0).max(Vector3(0.01, 0.01, 0.01)))
	_shapes[key] = s
	return s


func _add_boxes(from: int, to: int) -> void:
	var a: PackedFloat32Array = data.col_boxes
	for i: int in range(from, to):
		var o: int = i * 7
		var b: Basis = Basis.IDENTITY if a[o + 6] == 0.0 else Basis(Vector3.UP, a[o + 6])
		PhysicsServer3D.body_add_shape(_body, _box_shape(Vector3(a[o + 3], a[o + 4], a[o + 5])), Transform3D(b, Vector3(a[o], a[o + 1], a[o + 2])))


func _add_poles() -> void:
	var a: PackedFloat32Array = data.col_poles
	for i: int in a.size() / 5:
		var o: int = i * 5
		var key: Vector2i = Vector2i(roundi(a[o + 3] * 100.0), roundi(a[o + 4] * 20.0))
		if not _shapes.has(key):
			var s: RID = PhysicsServer3D.cylinder_shape_create()
			PhysicsServer3D.shape_set_data(s, {"radius": maxf(float(key.x) / 100.0, 0.03), "height": maxf(float(key.y) / 20.0, 0.1)})
			_shapes[key] = s
		PhysicsServer3D.body_add_shape(_body, _shapes[key], Transform3D(Basis.IDENTITY, Vector3(a[o], a[o + 1] + a[o + 4] * 0.5, a[o + 2])))


func _add_faces(tile: int) -> void:
	var s: RID = PhysicsServer3D.concave_polygon_shape_create()
	PhysicsServer3D.shape_set_data(s, {"faces": _cooked.faces[tile], "backface_collision": true})
	_shapes["faces_%d" % tile] = s
	PhysicsServer3D.body_add_shape(_body, s)


func _finish_body() -> void:
	PhysicsServer3D.body_set_space(_body, get_world_3d().space)
	_in_space = true


# --- Drawing ---------------------------------------------------------------------------------------------------------

func _tile_aabb(tile: int) -> AABB:
	var y0: float = minf(data.tile_bottom[tile], -1.0)
	var y1: float = maxf(data.tile_top[tile], 1.0)
	return AABB(Vector3(-ChunkData.TILE_M * 0.5 - 3.0, y0, -ChunkData.TILE_M * 0.5 - 3.0), Vector3(ChunkData.TILE_M + 6.0, y1 - y0, ChunkData.TILE_M + 6.0))


func _place(mi: GeometryInstance3D, center: Vector3, range_end: float, layer: int = Constants.RENDER_LAYER_WORLD, shadow: bool = false,
		range_begin: float = 0.0, parent: Node3D = null) -> void:
	mi.position = center
	mi.visibility_range_begin = range_begin
	mi.visibility_range_end = range_end
	mi.layers = layer
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if parent != null:
		parent.add_child(mi)
	else:
		add_child(mi)


## The meshes have chunk-local vertices: the node stays at the chunk's origin, only its culling box is the tile's.
func _add_mesh(i: int) -> void:
	var id: int = data.mesh_ids[i]
	var tile: int = id / ChunkData.LAYER_COUNT
	var layer: int = id % ChunkData.LAYER_COUNT
	var mesh: ArrayMesh = data.meshes[i]
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Tile_%d_%d" % [tile, layer]
	mi.mesh = mesh
	for s: int in mesh.get_surface_count():
		var key: StringName = StringName(mesh.surface_get_name(s))
		if key == MaterialPalette.SURFACE_SHOP:
			key = StringName("shop_mix:%d" % data.district)
		mi.set_surface_override_material(s, WorldMaterials.get_material(key))
	var box: AABB = _tile_aabb(tile)
	box.position += ChunkContext._tile_center(tile)
	mi.custom_aabb = box
	mi.set_meta(&"tile", tile)
	_place(mi, Vector3.ZERO, view_distance if layer != ChunkData.LAYER_DETAIL else view_distance * DETAIL_VIEW_RATIO,
			Constants.RENDER_LAYER_WORLD, layer == ChunkData.LAYER_SOLID)


func _add_far_tile(tile: int) -> void:
	var mesh: ArrayMesh = data.far_tiles[tile]
	if mesh.get_surface_count() == 0:
		return
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Far_%d" % tile
	mi.mesh = mesh
	mi.material_override = WorldMaterials.get_material(&"hlod")
	var box: AABB = _tile_aabb(tile)
	box.position += ChunkContext._tile_center(tile)
	mi.custom_aabb = box
	_place(mi, Vector3.ZERO, 0.0, Constants.RENDER_LAYER_HLOD, false, view_distance)


static func _multimesh(mesh: Mesh, buffer: PackedFloat32Array, count: int) -> MultiMesh:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = count
	mm.buffer = buffer
	return mm


func _add_box_batch(i: int) -> void:
	var b: ChunkCooker.BoxBatch = _cooked.boxes[i]
	if b.count == 0:
		return
	if _unit_box == null:
		_unit_box = KitMesh.unit_box()
	var big: bool = b.id >= 0
	var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mi.name = "Boxes_%d" % b.id if big else "Small_%d" % (-1 - b.id)
	mi.multimesh = _multimesh(_unit_box, b.buffer, b.count)
	mi.material_override = WorldMaterials.get_material(&"kit")
	mi.custom_aabb = _tile_aabb(b.id) if big else b.bounds
	# On the low preset small parts (window frames, ledges) throw no shadow of their own: half the shadow pass for a hint.
	_place(mi, b.center, view_distance if big else view_distance * SMALL_BOX_RATIO, Constants.RENDER_LAYER_WORLD, big or _quality > 0)
	var bn: BoxNode = BoxNode.new()
	bn.mm = mi.multimesh
	bn.counts = b.counts
	bn.center = b.center + position
	bn.radius = TILE_HALF_M if big else SUB_HALF_M
	_box_nodes.append(bn)


func _add_tree_batch(i: int) -> void:
	var b: ChunkCooker.PropBatch = _cooked.trees[i]
	var near: float = TREE_NEAR_M[_quality] + TILE_HALF_M * 0.6
	for far: bool in [false, true]:
		var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mi.name = "Trees_%s_%d%s" % [b.kind, i, "_far" if far else ""]
		mi.multimesh = _multimesh(PropCatalog.mesh_of(b.kind, far), b.buffer, b.count)
		mi.material_override = WorldMaterials.get_material(&"foliage")
		mi.custom_aabb = AABB(Vector3(-66.0, minf(data.tile_bottom[ChunkContext._tile_of(b.center)], 0.0) - 2.0, -66.0),
				Vector3(132.0, maxf(data.tile_top[ChunkContext._tile_of(b.center)], 8.0) - minf(data.tile_bottom[ChunkContext._tile_of(b.center)], 0.0) + 14.0, 132.0))
		_place(mi, b.center, view_distance if far else near, Constants.RENDER_LAYER_WORLD, not far, near if far else 0.0)


func _add_prop_mesh(i: int, small: bool) -> void:
	var b: ChunkCooker.PropBatch = _cooked.small_props[i] if small else _cooked.large_props[i]
	if b.v.is_empty():
		return
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = b.v
	arrays[Mesh.ARRAY_NORMAL] = b.n
	arrays[Mesh.ARRAY_COLOR] = b.c
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "%s_%d" % ["SmallProps" if small else "LargeProps", i]
	mi.mesh = mesh
	mi.material_override = WorldMaterials.get_material(&"kit")
	if small:
		var preset: Dictionary = Constants.get_quality_preset(_quality)
		_place(mi, b.center, float(preset["small_detail_distance_m"]) + SUB_HALF_M, Constants.RENDER_LAYER_SMALL_DETAILS)
	else:
		_place(mi, b.center, LARGE_PROP_VIEW_M[_quality] + TILE_HALF_M * 0.5, Constants.RENDER_LAYER_WORLD, true)


func _add_parked(i: int, near: bool) -> void:
	var b: ChunkCooker.PropBatch = _cooked.parked_near[i] if near else _cooked.parked_far[i]
	var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mi.name = "%s_%d" % ["Parked" if near else "ParkedFar", i]
	mi.multimesh = _multimesh(ParkedCarKit.near_mesh(int(String(b.kind))) if near else ParkedCarKit.far_mesh(), b.buffer, b.count)
	mi.material_override = WorldMaterials.get_material(&"kit")
	var turn: float = PARKED_NEAR_M[_quality] + SUB_HALF_M * 0.7
	mi.custom_aabb = AABB(Vector3(-34.0, _ground_offset(b) - 6.0, -34.0), Vector3(68.0, 14.0, 68.0))
	_place(mi, b.center, turn if near else PARKED_FAR_M[_quality], Constants.RENDER_LAYER_WORLD, near, 0.0 if near else turn)


## Height of the first instance (batches on a hill).
static func _ground_offset(b: ChunkCooker.PropBatch) -> float:
	return b.buffer[7] if b.buffer.size() > 7 else 0.0


# --- Lamps -----------------------------------------------------------------------------------------------------------

## Lamps per tile, kind and state; broken ones by the district's crime tier.
func _build_lamps() -> void:
	if _lamp_holder != null:
		_lamp_holder.queue_free()
	_lamp_holder = Node3D.new()
	_lamp_holder.name = "Lamps"
	add_child(_lamp_holder)
	_lit_lamps = PackedVector3Array()
	var share: float = DistrictLook.broken_lamp_share(data.district) if register_with_systems else 0.0
	var groups: Dictionary = {}
	var a: PackedFloat32Array = data.lamps
	for i: int in a.size() / 6:
		var o: int = i * 6
		var p: Vector3 = Vector3(a[o], a[o + 1], a[o + 2])
		var kind: int = int(a[o + 4])
		if kind == LampKit.LIGHT_ONLY:
			_lit_lamps.append(position + p)
			continue
		var lit: bool = a[o + 5] >= share
		var tile: int = ChunkContext._tile_of(p)
		var center: Vector3 = ChunkContext._tile_center(tile)
		var key: int = tile * 8 + kind * 2 + (1 if lit else 0)
		var basis: Basis = Basis(Vector3.UP, a[o + 3])
		if not groups.has(key):
			groups[key] = Floats.new()
		var q: Vector3 = p - center
		(groups[key] as Floats).a.append_array(PackedFloat32Array([basis.x.x, basis.y.x, basis.z.x, q.x, basis.x.y, basis.y.y, basis.z.y, q.y,
				basis.x.z, basis.y.z, basis.z.z, q.z, 1.0, 1.0, 1.0, 1.0]))
		if lit:
			_lit_lamps.append(position + p + basis * LampKit.light_offset(kind))
	for key2: Variant in groups.keys():
		var k: int = key2
		var buf: PackedFloat32Array = (groups[key2] as Floats).a
		var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mi.name = "Lamps_%d" % k
		mi.multimesh = _multimesh(LampKit.mesh((k % 8) / 2, k % 2 == 1), buf, buf.size() / 16)
		mi.material_override = WorldMaterials.get_material(&"kit")
		_place(mi, ChunkContext._tile_center(k / 8), LAMP_VIEW_M[_quality] + TILE_HALF_M * 0.5, Constants.RENDER_LAYER_WORLD, false, 0.0, _lamp_holder)


## The crime tier of the district changed: other lamps are broken now.
func refresh_lamps() -> void:
	if _lamp_holder != null and data != null:
		_build_lamps()


## World positions of the working lamps' lights.
func get_lamp_positions() -> PackedVector3Array:
	return _lit_lamps


# --- Walls, steam, signs ----------------------------------------------------------------------------------------------

static func _quad_mesh(g: Quads) -> ArrayMesh:
	var idx: PackedInt32Array = PackedInt32Array()
	for q: int in g.v.size() / 4:
		var b: int = q * 4
		idx.append_array(PackedInt32Array([b, b + 2, b + 1, b, b + 3, b + 2]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = g.v
	arrays[Mesh.ARRAY_NORMAL] = g.n
	arrays[Mesh.ARRAY_TEX_UV] = g.uv
	if g.uv2.size() == g.v.size():
		arrays[Mesh.ARRAY_TEX_UV2] = g.uv2
	arrays[Mesh.ARRAY_INDEX] = idx
	var m: ArrayMesh = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


## Four corners of an upright quad (bottom left, bottom right, top right, top left seen from its front).
static func _corners(at: Vector3, yaw: float, size: Vector2) -> Array[Vector3]:
	var r: Vector3 = Basis(Vector3.UP, yaw) * Vector3(size.x * 0.5, 0.0, 0.0)
	var u: Vector3 = Vector3(0.0, size.y * 0.5, 0.0)
	return [at - r - u, at + r - u, at + r + u, at - r + u]


func _add_graffiti() -> void:
	var tiles: Dictionary = {}
	var a: PackedFloat32Array = data.graffiti
	for i: int in a.size() / 7:
		var o: int = i * 7
		var tile: int = ChunkContext._tile_of(Vector3(a[o], 0.0, a[o + 2]))
		if not tiles.has(tile):
			tiles[tile] = Quads.new()
		var t: Quads = tiles[tile]
		var c: Vector3 = ChunkContext._tile_center(tile)
		var n: Vector3 = Basis(Vector3.UP, a[o + 3]) * Vector3.BACK
		for p: Vector3 in _corners(Vector3(a[o], a[o + 1], a[o + 2]) - c + n * 0.015, a[o + 3], Vector2(a[o + 4], a[o + 5])):
			t.v.append(p)
			t.n.append(n)
			t.uv2.append(Vector2(a[o + 6], fposmod(a[o + 6] * 7.13, 1.0)))
		t.uv.append_array(PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]))
	for tile2: Variant in tiles.keys():
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "Graffiti_%d" % int(tile2)
		mi.mesh = _quad_mesh(tiles[tile2])
		mi.material_override = WorldMaterials.get_material(StringName("graffiti:%d" % data.district))
		_place(mi, ChunkContext._tile_center(tile2), GRAFFITI_VIEW_M + TILE_HALF_M * 0.5)


func _add_steam() -> void:
	var a: PackedFloat32Array = data.steam
	if a.is_empty():
		return
	var g: Quads = Quads.new()
	for i: int in a.size() / 3:
		var p: Vector3 = Vector3(a[i * 3], a[i * 3 + 1], a[i * 3 + 2])
		for k: int in 4:
			g.v.append(p)
			g.n.append(Vector3.UP)
			g.uv2.append(Vector2(fposmod(p.x * 0.137 + p.z * 0.071, 1.0), 0.0))
		g.uv.append_array(PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]))
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Steam"
	mi.mesh = _quad_mesh(g)
	mi.material_override = WorldMaterials.get_material(&"steam")
	mi.extra_cull_margin = 5.0
	_place(mi, Vector3.ZERO, 0.0)


## Street-name blades and Hebrew boards, merged per tile and atlas page.
func _add_signs() -> void:
	if data.sign_positions.is_empty() and data.boards.is_empty():
		return
	var atlas: SignAtlas = SignAtlas.get_atlas(get_tree())
	var groups: Dictionary = {}
	for i: int in data.sign_positions.size():
		var keys: PackedStringArray = data.sign_keys[i]
		var yaws: Vector2 = data.sign_yaws[i]
		for k: int in mini(keys.size(), 2):
			var yaw: float = yaws.x if k == 0 else yaws.y
			var at: Vector3 = data.sign_positions[i] + Vector3(0.0, BLADE_Y[k], 0.0)
			for back: float in [0.0, PI]:
				_sign_quad(groups, atlas, keys[k], SignAtlas.BLADE_STYLE, at + Basis(Vector3.UP, yaw + back) * Vector3(0.0, 0.0, 0.02), yaw + back, BLADE_SIZE)
	for b: Dictionary in data.boards:
		_sign_quad(groups, atlas, str(b["text_key"]), StringName(str(b["style"])), b["position"], float(b["yaw"]), b["size"])
	for key: Variant in groups.keys():
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "Signs_%d" % int(key)
		mi.mesh = _quad_mesh(groups[key])
		mi.material_override = atlas.material_of(int(key) / 100)
		_place(mi, ChunkContext._tile_center(int(key) % 100), SIGN_VIEW_M[_quality] + TILE_HALF_M * 0.5)


func _sign_quad(groups: Dictionary, atlas: SignAtlas, text_key: String, style: StringName, at: Vector3, yaw: float, size: Vector2) -> void:
	var aspect: float = size.x / maxf(size.y, 0.05)
	var r: Vector4 = atlas.region(text_key, style, aspect)
	var tile: int = ChunkContext._tile_of(at)
	var key: int = atlas.page_of(text_key, style, aspect) * 100 + tile
	if not groups.has(key):
		groups[key] = Quads.new()
	var g: Quads = groups[key]
	var c: Vector3 = ChunkContext._tile_center(tile)
	g.v.append_array(PackedVector3Array(_corners(at - c, yaw, size)))
	var n: Vector3 = Basis(Vector3.UP, yaw) * Vector3.BACK
	g.n.append_array(PackedVector3Array([n, n, n, n]))
	g.uv.append_array(PackedVector2Array([Vector2(r.x, r.y + r.w), Vector2(r.x + r.z, r.y + r.w), Vector2(r.x + r.z, r.y), Vector2(r.x, r.y)]))


# --- Level of detail ---------------------------------------------------------------------------------------------------

## Shows, per box batch, the boxes that are thick enough for the distance to [param eye] (a few times a second).
func update_lod(eye: Vector3) -> void:
	var detail: float = BOX_DETAIL[_quality]
	var sizes: Array[float] = ChunkData.LOD_SIZES
	for b: BoxNode in _box_nodes:
		var d: float = maxf(Vector2(b.center.x - eye.x, b.center.z - eye.z).length() - b.radius * 0.8, 0.0)
		var need: float = d / detail
		var k: int = 0
		while k < sizes.size() - 1 and sizes[k + 1] <= need:
			k += 1
		var n: int = b.counts[k]
		if n != b.shown:
			b.shown = n
			b.mm.visible_instance_count = n


func _register() -> void:
	if not register_with_systems:
		return
	var cams: Node = get_node_or_null(^"/root/CameraSystem")
	if cams == null:
		return
	for k: int in mini(data.camera_ids.size(), data.camera_transforms.size()):
		cams.call(&"set_point_transform", data.camera_ids[k], data.camera_transforms[k])
		_registered_cameras.append(data.camera_ids[k])
