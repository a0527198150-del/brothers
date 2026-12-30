class_name ChunkCooker
extends RefCounted
## Turns a baked ChunkData into arrays the renderer can take as they are: MultiMesh buffers of the boxes, one merged
## mesh per square for the small props, MultiMesh buffers for trees and parked cars, collision per tile. Runs on a
## worker thread (no nodes, no RenderingServer calls); DistrictChunk then only hands the arrays over, a few per
## frame. Call prepare() once on the main thread before the first cook().

const FLOATS: int = 16
const TILES: int = ChunkData.TILES_PER_SIDE * ChunkData.TILES_PER_SIDE


## One box MultiMesh: instance floats (row-major transform + colour), biggest boxes first.
class BoxBatch:
	var id: int = 0
	var center: Vector3 = Vector3.ZERO
	var buffer: PackedFloat32Array = PackedFloat32Array()
	var count: int = 0
	## counts[k] = boxes at least ChunkData.LOD_SIZES[k] thick.
	var counts: PackedInt32Array = PackedInt32Array()
	var bounds: AABB = AABB()


## A merged mesh of props (not indexed) or an instance list of one mesh.
class PropBatch:
	var kind: StringName = &""
	var center: Vector3 = Vector3.ZERO
	var v: PackedVector3Array = PackedVector3Array()
	var n: PackedVector3Array = PackedVector3Array()
	var c: PackedColorArray = PackedColorArray()
	var buffer: PackedFloat32Array = PackedFloat32Array()
	var count: int = 0


## Everything of one chunk, ready to show.
class Cooked:
	var data: ChunkData
	var boxes: Array[BoxBatch] = []
	var small_props: Array[PropBatch] = []
	var large_props: Array[PropBatch] = []
	var trees: Array[PropBatch] = []
	var parked_near: Array[PropBatch] = []
	var parked_far: Array[PropBatch] = []
	## Collision triangles per 125 m tile.
	var faces: Array[PackedVector3Array] = []


class PropArrays:
	var v: PackedVector3Array = PackedVector3Array()
	var n: PackedVector3Array = PackedVector3Array()
	var c: PackedColorArray = PackedColorArray()


static var _bank: Dictionary[StringName, PropArrays] = {}
static var _colors: PackedColorArray = PackedColorArray()


## Builds the shared prop arrays and colours (main thread, once, some tens of milliseconds).
static func prepare() -> void:
	if not _bank.is_empty():
		return
	for k: int in MaterialPalette.kit_count():
		_colors.append(MaterialPalette.kit_color(k))
	for kind: StringName in PropCatalog.DEFS.keys():
		if PropCatalog.is_tree(kind):
			PropCatalog.mesh_of(kind)
			PropCatalog.mesh_of(kind, true)
			continue
		var src: Array = PropCatalog.mesh_of(kind).surface_get_arrays(0)
		var pa: PropArrays = PropArrays.new()
		var sv: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
		var sn: PackedVector3Array = src[Mesh.ARRAY_NORMAL]
		var sc: PackedColorArray = src[Mesh.ARRAY_COLOR]
		for i: int in (src[Mesh.ARRAY_INDEX] as PackedInt32Array):
			pa.v.append(sv[i])
			pa.n.append(sn[i])
			pa.c.append(sc[i])
		_bank[kind] = pa


static func cook(data: ChunkData) -> Cooked:
	var out: Cooked = Cooked.new()
	out.data = data
	for i: int in data.batch_ids.size():
		out.boxes.append(_boxes(data.batch_ids[i], data.batch_boxes[i], data.batch_turned[i]))
	_props(data, out)
	_parked(data, out)
	_faces(data, out)
	return out


static func _boxes(id: int, packed: PackedByteArray, turned: PackedFloat32Array) -> BoxBatch:
	var b: BoxBatch = BoxBatch.new()
	b.id = id
	b.center = ChunkContext._tile_center(id) if id >= 0 else ChunkContext._sub_center(-1 - id)
	var n: int = packed.size() / ChunkData.BOX_BYTES
	var m: int = turned.size() / ChunkData.TURNED_FLOATS
	b.count = n + m
	b.buffer.resize((n + m) * FLOATS)
	var lo: Vector3 = Vector3(INF, INF, INF)
	var hi: Vector3 = -lo
	var sizes: Array[float] = ChunkData.LOD_SIZES
	b.counts.resize(sizes.size())
	# Turned boxes come first and always show; the straight ones follow, big to small.
	var o: int = 0
	for k: int in m:
		var t: int = k * ChunkData.TURNED_FLOATS
		for j: int in 12:
			b.buffer[o + j] = turned[t + j]
		var tc: Color = _colors[int(turned[t + 12])]
		var br: float = turned[t + 13]
		b.buffer[o + 12] = tc.r * br
		b.buffer[o + 13] = tc.g * br
		b.buffer[o + 14] = tc.b * br
		b.buffer[o + 15] = tc.a
		var p: Vector3 = Vector3(turned[t + 3], turned[t + 7], turned[t + 11])
		var r: Vector3 = Vector3(absf(turned[t]) + absf(turned[t + 1]) + absf(turned[t + 2]), absf(turned[t + 4]) + absf(turned[t + 5]) + absf(turned[t + 6]),
				absf(turned[t + 8]) + absf(turned[t + 9]) + absf(turned[t + 10])) * 0.5
		lo = lo.min(p - r)
		hi = hi.max(p + r)
		o += FLOATS
	var lod: int = sizes.size() - 1
	for i: int in n:
		var s: int = i * ChunkData.BOX_BYTES
		var px: float = float(packed.decode_s16(s)) * ChunkData.POS_STEP
		var py: float = float(packed.decode_s16(s + 2)) * ChunkData.POS_STEP
		var pz: float = float(packed.decode_s16(s + 4)) * ChunkData.POS_STEP
		var sx: float = float(packed.decode_u16(s + 6)) * ChunkData.SIZE_STEP
		var sy: float = float(packed.decode_u16(s + 8)) * ChunkData.SIZE_STEP
		var sz: float = float(packed.decode_u16(s + 10)) * ChunkData.SIZE_STEP
		var col: Color = _colors[packed[s + 12]]
		var bright: float = float(packed[s + 13]) / ChunkData.BRIGHT_ONE
		b.buffer[o] = sx
		b.buffer[o + 3] = px
		b.buffer[o + 5] = sy
		b.buffer[o + 7] = py
		b.buffer[o + 10] = sz
		b.buffer[o + 11] = pz
		b.buffer[o + 12] = col.r * bright
		b.buffer[o + 13] = col.g * bright
		b.buffer[o + 14] = col.b * bright
		b.buffer[o + 15] = col.a
		o += FLOATS
		var mid: float = maxf(minf(sx, sy), minf(maxf(sx, sy), sz))
		while lod > 0 and mid < sizes[lod]:
			b.counts[lod] = m + i
			lod -= 1
		lo = lo.min(Vector3(px - sx * 0.5, py - sy * 0.5, pz - sz * 0.5))
		hi = hi.max(Vector3(px + sx * 0.5, py + sy * 0.5, pz + sz * 0.5))
	while lod >= 0:
		b.counts[lod] = m + n
		lod -= 1
	b.bounds = AABB(lo, hi - lo) if m + n > 0 else AABB()
	return b


static func _xform(list: PackedFloat32Array, i: int, center: Vector3) -> Transform3D:
	var s: float = list[i + 4]
	return Transform3D(Basis(Vector3.UP, list[i + 3]).scaled(Vector3(s, s, s)), Vector3(list[i], list[i + 1], list[i + 2]) - center)


static func _put(b: PropBatch, xf: Transform3D, color: Color) -> void:
	b.buffer.append_array(PackedFloat32Array([xf.basis.x.x, xf.basis.y.x, xf.basis.z.x, xf.origin.x, xf.basis.x.y, xf.basis.y.y,
			xf.basis.z.y, xf.origin.y, xf.basis.x.z, xf.basis.y.z, xf.basis.z.z, xf.origin.z, color.r, color.g, color.b, color.a]))
	b.count += 1


static func _batch(groups: Dictionary, key: Variant, kind: StringName, center: Vector3, list: Array[PropBatch]) -> PropBatch:
	if not groups.has(key):
		var b: PropBatch = PropBatch.new()
		b.kind = kind
		b.center = center
		groups[key] = b
		list.append(b)
	return groups[key]


static func _props(data: ChunkData, out: Cooked) -> void:
	var small: Dictionary = {}
	var large: Dictionary = {}
	var trees: Dictionary = {}
	for kind: StringName in data.props.keys():
		var list: PackedFloat32Array = data.props[kind]
		var group: int = PropCatalog.group_of(kind)
		var i: int = 0
		while i < list.size():
			var p: Vector3 = Vector3(list[i], 0.0, list[i + 2])
			if group == PropCatalog.GROUP_TREE:
				var t: int = ChunkContext._tile_of(p)
				var center: Vector3 = ChunkContext._tile_center(t)
				var b: PropBatch = _batch(trees, "%d/%s" % [t, kind], kind, center, out.trees)
				# Shade differs a little from tree to tree.
				var shade: float = 0.82 + 0.36 * fposmod(p.x * 0.371 + p.z * 0.713, 1.0)
				_put(b, _xform(list, i, center), Color(shade, shade, shade * 0.95, 1.0))
			else:
				var is_small: bool = group == PropCatalog.GROUP_SMALL
				var sub: int = ChunkContext._sub_of(p) if is_small else ChunkContext._tile_of(p)
				var c: Vector3 = ChunkContext._sub_center(sub) if is_small else ChunkContext._tile_center(sub)
				var m: PropBatch = _batch(small if is_small else large, sub, &"", c, out.small_props if is_small else out.large_props)
				_merge(m, kind, _xform(list, i, c))
			i += 5
	# The posts of the street-name signs.
	for sp: Vector3 in data.sign_positions:
		var s2: int = ChunkContext._sub_of(sp)
		var m2: PropBatch = _batch(small, s2, &"", ChunkContext._sub_center(s2), out.small_props)
		_merge(m2, &"sign_post", Transform3D(Basis.IDENTITY, sp - m2.center))


static func _merge(b: PropBatch, kind: StringName, xf: Transform3D) -> void:
	if not _bank.has(kind):
		return
	var a: PropArrays = _bank[kind]
	b.v.append_array(xf * a.v)
	b.n.append_array(Transform3D(xf.basis.orthonormalized(), Vector3.ZERO) * a.n)
	b.c.append_array(a.c)
	b.count += 1


static func _parked(data: ChunkData, out: Cooked) -> void:
	var near: Dictionary = {}
	var far: Dictionary = {}
	var list: PackedFloat32Array = data.parked
	var i: int = 0
	while i < list.size():
		var p: Vector3 = Vector3(list[i], list[i + 1], list[i + 2])
		var body: int = int(list[i + 4])
		var paint: Color = ParkedCarKit.paint(int(list[i + 5]))
		var sub: int = ChunkContext._sub_of(p)
		var c: Vector3 = ChunkContext._sub_center(sub)
		var basis: Basis = Basis(Vector3.UP, list[i + 3])
		_put(_batch(near, sub * ParkedCarKit.BODY_COUNT + body, StringName(str(body)), c, out.parked_near), Transform3D(basis, p - c), paint)
		_put(_batch(far, sub, &"far", c, out.parked_far), Transform3D(basis, p - c), paint)
		i += 6


static func _faces(data: ChunkData, out: Cooked) -> void:
	if data.col_faces.is_empty():
		return
	for t: int in TILES:
		out.faces.append(PackedVector3Array())
	var f: PackedVector3Array = data.col_faces
	for i: int in f.size() / 3:
		var k: int = i * 3
		out.faces[ChunkContext._tile_of((f[k] + f[k + 1] + f[k + 2]) / 3.0)].append_array(f.slice(k, k + 3))
