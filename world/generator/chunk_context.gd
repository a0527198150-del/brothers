class_name ChunkContext
extends RefCounted
## What a builder writes one chunk into. Everything is given in WORLD coordinates; the context sorts it into the
## chunk's tiles, merges it per material family and bakes a ChunkData. The generator, the city frame and the
## districts' custom builders all use it:
##
##     static func build_chunk(ctx: ChunkContext, layout: DistrictLayout) -> void:
##         ctx.solid.add_box(&"concrete_light", Transform3D(Basis.IDENTITY, Vector3(700, 3, 1200)), Vector3(8, 6, 4))
##         ctx.col.add_box(Vector3(700, 3, 1200), Vector3(8, 6, 4))
##         ctx.far_box(Vector3(700, 3, 1200), Vector3(8, 6, 4), Color(0.5, 0.5, 0.5))
##
## Mesh writers (WorldMeshBuilder API with world coordinates): `flat` (ground and roads, never casts shadows),
## `solid` (buildings), `detail` (small parts: end at half the view distance). A primitive belongs to the tile of
## its centre; use `owns()` to build only what lies in this chunk.


## Collects collision shapes (world coordinates in, chunk-local out). Same calls as WorldCollision.
class ColliderSet:
	var origin: Vector3 = Vector3.ZERO
	var boxes: PackedFloat32Array = PackedFloat32Array()
	var poles: PackedFloat32Array = PackedFloat32Array()
	var faces: PackedVector3Array = PackedVector3Array()

	func add_box(center: Vector3, size: Vector3, yaw: float = 0.0) -> void:
		var c: Vector3 = center - origin
		boxes.append_array(PackedFloat32Array([c.x, c.y, c.z, absf(size.x), absf(size.y), absf(size.z), yaw]))

	func add_box_between(corner_a: Vector3, corner_b: Vector3) -> void:
		add_box((corner_a + corner_b) * 0.5, (corner_b - corner_a).abs())

	func add_pole(base: Vector3, radius: float, height: float) -> void:
		var b: Vector3 = base - origin
		poles.append_array(PackedFloat32Array([b.x, b.y, b.z, radius, height]))

	## A triangle surface (roads, terrain). Seen from above the winding does not matter (both sides collide).
	func add_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
		for p: Vector3 in [a, b, c, a, c, d]:
			faces.append(p - origin)


## One growing surface: packed arrays in chunk-local coordinates.
class Surface:
	var v: PackedVector3Array = PackedVector3Array()
	var n: PackedVector3Array = PackedVector3Array()
	var uv: PackedVector2Array = PackedVector2Array()
	var uv2: PackedVector2Array = PackedVector2Array()
	var c: PackedColorArray = PackedColorArray()
	var i: PackedInt32Array = PackedInt32Array()


var coord: Vector2i = Vector2i.ZERO
var origin: Vector3 = Vector3.ZERO
var rect: Rect2 = Rect2()
var data: ChunkData = ChunkData.new()
var flat: WorldMeshBuilder = WorldMeshBuilder.new()
var solid: WorldMeshBuilder = WorldMeshBuilder.new()
var detail: WorldMeshBuilder = WorldMeshBuilder.new()
var col: ColliderSet = ColliderSet.new()
## True where the ground is a terrain mesh (it dips under the roads, so every road carries its own collision).
var terrain: bool = false
## Deterministic random numbers of this chunk.
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _far: Array[Surface] = []
var _surfaces: Dictionary = {}  # tile * LAYER_COUNT + layer -> {surface key -> Surface}
var _big: Dictionary = {}       # tile -> Array of [metric, kit, Transform3D (local), size, brightness]
var _small: Dictionary = {}     # sub tile -> same


func _init(chunk: Vector2i, chunk_size: float = CityPlan.CHUNK_SIZE, seed_value: int = 0) -> void:
	coord = chunk
	origin = Vector3(float(chunk.x) * chunk_size, 0.0, float(chunk.y) * chunk_size)
	rect = Rect2(Vector2(origin.x, origin.z), Vector2(chunk_size, chunk_size))
	col.origin = origin
	data.coord = chunk
	data.tile_top.resize(ChunkData.TILES_PER_SIDE * ChunkData.TILES_PER_SIDE)
	data.tile_bottom.resize(ChunkData.TILES_PER_SIDE * ChunkData.TILES_PER_SIDE)
	rng.seed = hash("%d/%d/%d" % [seed_value, chunk.x, chunk.y])
	for t: int in ChunkData.TILES_PER_SIDE * ChunkData.TILES_PER_SIDE:
		_far.append(Surface.new())


# --- For builders --------------------------------------------------------------------------------------------------

## True when the world point lies in this chunk (each thing is built by the chunk of its centre).
func owns(p: Vector3) -> bool:
	return rect.has_point(Vector2(p.x, p.z))


## True when the world rectangle touches this chunk.
func touches(r: Rect2) -> bool:
	return rect.intersects(r)


## Runs [param make] (a kit function that returns a Node3D tree) with capture on and adds its geometry placed at
## [param xform] (world). Example: ctx.add_kit(func() -> Node3D: return BuildingKit.build(spec, "shop"), xf)
func add_kit(make: Callable, xform: Transform3D, split: bool = false) -> void:
	var before: bool = WorldMeshBuilder.capture
	WorldMeshBuilder.capture = true
	var node: Node3D = make.call() as Node3D
	WorldMeshBuilder.capture = before
	if node == null:
		return
	_add_tree(node, xform * node.transform, split)
	node.free()


## Adds what [param mb] collected (made while WorldMeshBuilder.capture was on), placed at [param xform].
func add_builder(mb: WorldMeshBuilder, xform: Transform3D, layer: int, split: bool = true) -> void:
	var anchor: Vector3 = Vector3.INF
	if not split:
		anchor = _center_of(mb, xform) - origin
	for key: StringName in mb._order:
		_take_surface(key, mb._surfaces[key], xform, layer, anchor)
	for b: Array in mb.captured_boxes:
		_take_box(int(b[0]), xform * (b[1] as Transform3D), b[2], anchor, float(b[3]))


## A street lamp. kind 0 = cobra head, 1 = old lantern. Its arm points along the lamp's local +X.
func add_lamp(position: Vector3, yaw: float, kind: int = 0) -> void:
	var p: Vector3 = position - origin
	data.lamps.append_array(PackedFloat32Array([p.x, p.y, p.z, yaw, float(kind), rng.randf()]))
	col.add_pole(position, 0.15, 6.0)


## A place for one of the few real lights without a lamp of its own (the fitting is drawn by the builder).
func add_light(position: Vector3) -> void:
	var p: Vector3 = position - origin
	data.lamps.append_array(PackedFloat32Array([p.x, p.y, p.z, 0.0, float(LampKit.LIGHT_ONLY), 1.0]))


## A prop of PropCatalog. Its collision comes from the catalog.
func add_prop(kind: StringName, position: Vector3, yaw: float = 0.0, scale: float = 1.0) -> void:
	var list: PackedFloat32Array = data.props.get(kind, PackedFloat32Array())
	var p: Vector3 = position - origin
	list.append_array(PackedFloat32Array([p.x, p.y, p.z, yaw, scale]))
	data.props[kind] = list
	var shape: Array = PropCatalog.collision_of(kind)
	if shape.size() == 2:
		col.add_pole(position, float(shape[0]) * scale, float(shape[1]) * scale)
	elif shape.size() == 3:
		var size: Vector3 = Vector3(float(shape[0]), float(shape[1]), float(shape[2])) * scale
		col.add_box(position + Vector3(0.0, size.y * 0.5, 0.0), size, yaw)


## A parked car (body 0..3 = sedan, hatchback, van, pickup).
func add_parked_car(position: Vector3, yaw: float, body: int = -1, color: int = -1) -> void:
	var p: Vector3 = position - origin
	var b: int = body if body >= 0 else [0, 0, 0, 1, 1, 2, 3][rng.randi() % 7]
	var c: int = color if color >= 0 else rng.randi() % 12
	data.parked.append_array(PackedFloat32Array([p.x, p.y, p.z, yaw, float(b), float(c)]))
	col.add_box(position + Vector3(0.0, 0.72, 0.0), Vector3(1.84, 1.2, 4.6 if b != 1 else 4.1), yaw)


## A Hebrew sign board: text key, centre, yaw (0 = readable from +Z), size in metres, style (BoardStyle key).
func add_board(text_key: String, position: Vector3, yaw: float, size: Vector2, style: StringName = &"shop") -> void:
	data.boards.append({"text_key": text_key, "position": position - origin, "yaw": yaw, "size": size, "style": style})


## Graffiti on a wall: centre of the painting a little in front of the wall, yaw of the wall's face.
func add_graffiti(position: Vector3, yaw: float, width: float, height: float) -> void:
	var p: Vector3 = position - origin
	data.graffiti.append_array(PackedFloat32Array([p.x, p.y, p.z, yaw, width, height, rng.randf() * 100.0]))


## Steam from a street cover.
func add_steam(position: Vector3) -> void:
	var p: Vector3 = position - origin
	data.steam.append_array(PackedFloat32Array([p.x, p.y, p.z]))


## A box of the far city. Alpha of the colour: 1 = wall with windows, 0.5 = glass tower, 0 = plain.
func far_box(center: Vector3, size: Vector3, color: Color, yaw: float = 0.0) -> void:
	var s: Surface = _far[_tile_of(center - origin)]
	var h: Vector3 = size * 0.5
	var b: Basis = Basis(Vector3.UP, yaw)
	var c: Vector3 = center - origin
	for f: Array in [[Vector3.RIGHT, Vector3.BACK], [Vector3.LEFT, Vector3.FORWARD], [Vector3.BACK, Vector3.LEFT],
			[Vector3.FORWARD, Vector3.RIGHT]]:
		var n: Vector3 = f[0]
		var t: Vector3 = f[1]
		var o: Vector3 = n * h
		var side: Vector3 = t * h
		_far_quad(s, c + b * (o - side - Vector3(0, h.y, 0)), c + b * (o + side - Vector3(0, h.y, 0)),
				c + b * (o + side + Vector3(0, h.y, 0)), c + b * (o - side + Vector3(0, h.y, 0)), b * n, color)
	var top: Color = Color(color.r * 0.55, color.g * 0.55, color.b * 0.55, 0.0)
	_far_quad(s, c + b * Vector3(-h.x, h.y, -h.z), c + b * Vector3(h.x, h.y, -h.z), c + b * Vector3(h.x, h.y, h.z),
			c + b * Vector3(-h.x, h.y, h.z), Vector3.UP, top)


## A flat piece of the far city (world corners).
func far_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	var m: Vector3 = (a + b + c + d) * 0.25 - origin
	_far_quad(_far[_tile_of(m)], a - origin, b - origin, c - origin, d - origin, Vector3.UP, color)


## A flat rectangle of the far city, cut at the tile borders.
func far_rect(r: Rect2, y: float, color: Color) -> void:
	for tz: int in ChunkData.TILES_PER_SIDE:
		for tx: int in ChunkData.TILES_PER_SIDE:
			var tile: Rect2 = Rect2(rect.position + Vector2(tx, tz) * ChunkData.TILE_M, Vector2.ONE * ChunkData.TILE_M)
			var p: Rect2 = tile.intersection(r)
			if p.size.x > 0.05 and p.size.y > 0.05:
				far_quad(Vector3(p.position.x, y, p.position.y), Vector3(p.end.x, y, p.position.y),
						Vector3(p.end.x, y, p.end.y), Vector3(p.position.x, y, p.end.y), color)


# --- Baking ----------------------------------------------------------------------------------------------------------

## Merges everything into the ChunkData.
func bake() -> ChunkData:
	add_builder(flat, Transform3D.IDENTITY, ChunkData.LAYER_FLAT)
	add_builder(solid, Transform3D.IDENTITY, ChunkData.LAYER_SOLID)
	add_builder(detail, Transform3D.IDENTITY, ChunkData.LAYER_DETAIL)
	var ids: Array = _surfaces.keys()
	ids.sort()
	for id: Variant in ids:
		var group: Dictionary = _surfaces[id]
		var mesh: ArrayMesh = ArrayMesh.new()
		var keys: Array = group.keys()
		keys.sort()
		for key: Variant in keys:
			_commit_surface(mesh, StringName(str(key)), group[key])
		if mesh.get_surface_count() > 0:
			data.meshes.append(mesh)
			data.mesh_ids.append(int(id))
	_bake_boxes(_big, false)
	_bake_boxes(_small, true)
	for s: Surface in _far:
		var far_mesh: ArrayMesh = ArrayMesh.new()
		if s.v.size() > 0:
			_commit_surface(far_mesh, &"hlod", s)
		data.far_tiles.append(far_mesh)
	data.col_boxes = col.boxes
	data.col_poles = col.poles
	data.col_faces = col.faces
	return data


## The whole chunk's far geometry in one mesh (hlod_x_y.res).
func bake_far() -> ArrayMesh:
	var all: Surface = Surface.new()
	for s: Surface in _far:
		var base: int = all.v.size()
		all.v.append_array(s.v)
		all.n.append_array(s.n)
		all.c.append_array(s.c)
		for i: int in s.i:
			all.i.append(base + i)
	var m: ArrayMesh = ArrayMesh.new()
	if all.v.size() > 0:
		_commit_surface(m, &"hlod", all)
	return m


static func _commit_surface(mesh: ArrayMesh, key: StringName, s: Surface) -> void:
	if s.i.is_empty():
		return
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = s.v
	arrays[Mesh.ARRAY_NORMAL] = s.n
	arrays[Mesh.ARRAY_COLOR] = s.c
	if s.uv.size() == s.v.size():
		arrays[Mesh.ARRAY_TEX_UV] = s.uv
	if s.uv2.size() == s.v.size():
		arrays[Mesh.ARRAY_TEX_UV2] = s.uv2
	arrays[Mesh.ARRAY_INDEX] = s.i
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	mesh.surface_set_name(mesh.get_surface_count() - 1, String(key))


func _bake_boxes(groups: Dictionary, small: bool) -> void:
	var ids: Array = groups.keys()
	ids.sort()
	for id: Variant in ids:
		var list: Array = groups[id]
		list.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]))
		var center: Vector3 = _sub_center(int(id)) if small else _tile_center(int(id))
		var packed: PackedByteArray = PackedByteArray()
		var turned: PackedFloat32Array = PackedFloat32Array()
		for e: Array in list:
			var kit: int = e[1]
			var xf: Transform3D = e[2]
			var size: Vector3 = e[3]
			var p: Vector3 = xf.origin - center
			var axis_size: Vector3 = _axis_size(xf.basis, size)
			var fits: bool = p.abs()[p.abs().max_axis_index()] < 163.0 and axis_size.x >= 0.0 \
					and axis_size[axis_size.max_axis_index()] < 163.0
			if fits:
				var o: int = packed.size()
				packed.resize(o + ChunkData.BOX_BYTES)
				for k: int in 3:
					packed.encode_s16(o + k * 2, roundi(p[k] / ChunkData.POS_STEP))
					packed.encode_u16(o + 6 + k * 2, maxi(1, roundi(axis_size[k] / ChunkData.SIZE_STEP)))
				packed.encode_u8(o + 12, kit)
				packed.encode_u8(o + 13, clampi(roundi(float(e[4]) * ChunkData.BRIGHT_ONE), 1, 255))
			else:
				var b: Basis = xf.basis * Basis.from_scale(size)
				turned.append_array(PackedFloat32Array([b.x.x, b.y.x, b.z.x, p.x, b.x.y, b.y.y, b.z.y, p.y,
						b.x.z, b.y.z, b.z.z, p.z, float(kit), float(e[4])]))
		data.batch_ids.append(-1 - int(id) if small else int(id))
		data.batch_boxes.append(packed)
		data.batch_turned.append(turned)


## World-axis size of a box whose basis only swaps / flips axes; x = -1 when it is really turned.
static func _axis_size(b: Basis, size: Vector3) -> Vector3:
	var out: Vector3 = Vector3.ZERO
	for col_i: int in 3:
		var c: Vector3 = b[col_i]
		var a: Vector3 = c.abs()
		var k: int = a.max_axis_index()
		var rest: float = a.x + a.y + a.z - a[k]
		if rest > 0.002 or absf(a[k] - 1.0) > 0.002:
			return Vector3(-1.0, 0.0, 0.0)
		out[k] = size[col_i]
	return out


# --- Sorting into tiles ------------------------------------------------------------------------------------------------

static func _tile_of(p: Vector3) -> int:
	var n: int = ChunkData.TILES_PER_SIDE
	return clampi(floori(p.x / ChunkData.TILE_M), 0, n - 1) + clampi(floori(p.z / ChunkData.TILE_M), 0, n - 1) * n


static func _sub_of(p: Vector3) -> int:
	var n: int = ChunkData.SUB_PER_SIDE
	return clampi(floori(p.x / ChunkData.SUB_M), 0, n - 1) + clampi(floori(p.z / ChunkData.SUB_M), 0, n - 1) * n


## Chunk-local centre of a 125 m tile.
static func _tile_center(tile: int) -> Vector3:
	var n: int = ChunkData.TILES_PER_SIDE
	return Vector3((float(tile % n) + 0.5) * ChunkData.TILE_M, 0.0, (float(tile / n) + 0.5) * ChunkData.TILE_M)


## Chunk-local centre of a 62.5 m sub tile.
static func _sub_center(sub: int) -> Vector3:
	var n: int = ChunkData.SUB_PER_SIDE
	return Vector3((float(sub % n) + 0.5) * ChunkData.SUB_M, 0.0, (float(sub / n) + 0.5) * ChunkData.SUB_M)


func _note_height(tile: int, y0: float, y1: float) -> void:
	data.tile_top[tile] = maxf(data.tile_top[tile], y1)
	data.tile_bottom[tile] = minf(data.tile_bottom[tile], y0)


func _center_of(mb: WorldMeshBuilder, xform: Transform3D) -> Vector3:
	var box: AABB = AABB()
	var first: bool = true
	for key: StringName in mb._order:
		for p: Vector3 in (mb._surfaces[key] as WorldMeshBuilder.SurfaceData).v:
			if first:
				box = AABB(p, Vector3.ZERO)
				first = false
			else:
				box = box.expand(p)
	for b: Array in mb.captured_boxes:
		var o: Vector3 = (b[1] as Transform3D).origin
		if first:
			box = AABB(o, Vector3.ZERO)
			first = false
		else:
			box = box.expand(o)
	return xform * box.get_center()


func _add_tree(node: Node3D, xform: Transform3D, split: bool) -> void:
	if node.has_meta(&"builder"):
		add_builder(node.get_meta(&"builder"), xform, ChunkData.LAYER_SOLID, split)
	for child: Node in node.get_children():
		if child is Node3D:
			_add_tree(child as Node3D, xform * (child as Node3D).transform, split)


func _surface(tile: int, layer: int, key: StringName) -> Surface:
	var id: int = tile * ChunkData.LAYER_COUNT + layer
	if not _surfaces.has(id):
		_surfaces[id] = {}
	var group: Dictionary = _surfaces[id]
	if not group.has(key):
		group[key] = Surface.new()
	return group[key]


## Copies one kit surface (quads: 4 vertices + 6 indices each) into the tiles.
func _take_surface(raw_key: StringName, src: WorldMeshBuilder.SurfaceData, xform: Transform3D, layer: int,
		anchor: Vector3) -> void:
	var key: StringName = raw_key
	var use_layer: int = layer
	if String(raw_key).ends_with("~"):
		key = StringName(String(raw_key).trim_suffix("~"))
		use_layer = ChunkData.LAYER_DETAIL
	var family: StringName = key
	var ground: int = MaterialPalette.ground_index(key)
	var facade: int = MaterialPalette.facade_index(key)
	var kit: int = MaterialPalette.kit_index(key)
	var shop: bool = MaterialPalette.SHOPS.has(key)
	var fixed: Color = Color.WHITE
	if ground >= 0:
		family = MaterialPalette.SURFACE_GROUND
		use_layer = ChunkData.LAYER_FLAT
	elif facade >= 0:
		family = MaterialPalette.SURFACE_FACADE
		use_layer = ChunkData.LAYER_SOLID
	elif kit >= 0:
		family = MaterialPalette.SURFACE_KIT
		fixed = MaterialPalette.kit_color(kit)
	elif shop:
		family = MaterialPalette.SURFACE_SHOP
		use_layer = ChunkData.LAYER_SOLID
	var nb: Basis = xform.basis
	var quads: int = src.v.size() / 4
	for q: int in quads:
		var o: int = q * 4
		var p: Array[Vector3] = []
		var mid: Vector3 = Vector3.ZERO
		var y0: float = INF
		var y1: float = -INF
		for k: int in 4:
			var w: Vector3 = xform * src.v[o + k] - origin
			p.append(w)
			mid += w
			y0 = minf(y0, w.y)
			y1 = maxf(y1, w.y)
		var tile: int = _tile_of(mid * 0.25 if anchor.x == INF else anchor)
		_note_height(tile, y0, y1)
		var dst: Surface = _surface(tile, use_layer, family)
		var base: int = dst.v.size()
		for k: int in 4:
			dst.v.append(p[k])
			dst.n.append((nb * src.n[o + k]).normalized())
			var c: Color = src.c[o + k]
			if ground >= 0:
				# Brightness: white = normal; a darker colour darkens the ground.
				c = MaterialPalette.ground_color(key, c.g)
			elif facade >= 0:
				c = MaterialPalette.facade_color(key, c)
			elif kit >= 0:
				c = Color(fixed.r * c.r, fixed.g * c.g, fixed.b * c.b, fixed.a)
			elif shop:
				c = Color(c.r, c.g, 0.0, 1.0)
			dst.c.append(c)
			if facade >= 0 or shop or (ground < 0 and kit < 0):
				dst.uv.append(src.uv[o + k])
			if facade >= 0:
				dst.uv2.append(src.uv2[o + k])
		for k: int in 6:
			dst.i.append(base + src.i[q * 6 + k] - o)


func _take_box(kit: int, xf: Transform3D, size: Vector3, anchor: Vector3, bright: float) -> void:
	# Very long boxes (girders, rails) are cut so culling and the box format work.
	var long_axis: int = size.max_axis_index()
	if size[long_axis] > 70.0:
		var pieces: int = ceili(size[long_axis] / 60.0)
		var part: Vector3 = size
		part[long_axis] = size[long_axis] / float(pieces)
		for i: int in pieces:
			var off: Vector3 = Vector3.ZERO
			off[long_axis] = -size[long_axis] * 0.5 + part[long_axis] * (float(i) + 0.5)
			_take_box(kit, xf * Transform3D(Basis.IDENTITY, off), part, anchor, bright)
		return
	var local: Transform3D = Transform3D(xf.basis, xf.origin - origin)
	var at: Vector3 = local.origin if anchor.x == INF else anchor
	var sides: Array[float] = [size.x, size.y, size.z]
	sides.sort()
	var metric: float = sides[1]
	var reach: float = size.length() * 0.5
	_note_height(_tile_of(at), local.origin.y - reach, local.origin.y + reach)
	if metric >= 0.45:
		var t: int = _tile_of(at)
		if not _big.has(t):
			_big[t] = []
		(_big[t] as Array).append([metric, kit, local, size, bright])
	else:
		var s: int = _sub_of(local.origin)
		if not _small.has(s):
			_small[s] = []
		(_small[s] as Array).append([metric, kit, local, size, bright])


static func _far_quad(s: Surface, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, color: Color) -> void:
	var base: int = s.v.size()
	for p: Vector3 in [a, b, c, d]:
		s.v.append(p)
		s.n.append(n)
		s.c.append(color)
	if (b - a).cross(c - a).dot(n) < 0.0:
		s.i.append_array(PackedInt32Array([base, base + 1, base + 2, base, base + 2, base + 3]))
	else:
		s.i.append_array(PackedInt32Array([base, base + 2, base + 1, base, base + 3, base + 2]))
