class_name VehicleKit
extends VehicleMeshKit
## Collects every part of one vehicle into ONE body surface (shaders/vehicle_body.gdshader) plus one glass
## surface, so a whole car - paint, trim, chrome, lamps, badges, plates, seats, people, wheels - costs one or two
## draw calls. What a vertex is made of travels in the vertex data:
##   COLOR.rgb  own colour (fixed parts) or shade (paint)      UV   decal / plate coordinates
##   UV2.x      Part id     UV2.y  parameter of the part (lamp side, seat, light-bar lamp, finish)
##   CUSTOM0    wheels: centre xyz + wheel number 1..8 (odd = left, 1/2 = front axle)
##              body:   position in the body box (-1..1 per axis, for dents), w = 0
## The part functions of VehicleMeshKit (append_mesh / add_box / add_cylinder with a surface id) work too: the
## id picks the part and colour, so CarShapeBuilder's wheels and rounded boxes can be used as they are.

enum Part { PAINT_A, PAINT_B, FIXED, CHROME, HEAD, TAIL, REVERSE, TURN, BAR, DECAL, TINT_DECAL, PLATE, NUMBER,
		PERSON, GLASS }
## Finish (UV2.y) of FIXED parts.
enum Finish { MATTE, SATIN, METAL, CLOTH, GLOSS }

const RUBBER: Color = Color(0.035, 0.035, 0.038)
const PLASTIC: Color = Color(0.05, 0.05, 0.055)
const INTERIOR: Color = Color(0.09, 0.085, 0.08)
const STEEL: Color = Color(0.55, 0.56, 0.58)
const WHITE: Color = Color(1.0, 1.0, 1.0)

## True while the simple far mesh is built: small parts are skipped, curves get fewer steps.
var far: bool = false
## Half size and centre of the body box (dents are measured in it).
var body_half: Vector3 = Vector3(0.95, 0.75, 2.4)
var body_center: Vector3 = Vector3(0.0, 0.75, 0.0)

var _v: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
var _n: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
var _c: Array[PackedColorArray] = [PackedColorArray(), PackedColorArray()]
var _uv: Array[PackedVector2Array] = [PackedVector2Array(), PackedVector2Array()]
var _uv2: Array[PackedVector2Array] = [PackedVector2Array(), PackedVector2Array()]
var _w: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]
var _i: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]
var _part: int = Part.FIXED
var _color: Color = PLASTIC
var _param: float = 0.0
var _wheel: int = 0
var _wheel_center: Vector3 = Vector3.ZERO


## Selects what the next parts are made of.
func use(part: int, color: Color = WHITE, param: float = 0.0) -> void:
	_part = part
	_color = color
	_param = param


## The next parts belong to wheel [param number] (1..8) with its centre at [param center]; 0 ends it.
func begin_wheel(number: int, center: Vector3) -> void:
	_wheel = number
	_wheel_center = center


func end_wheel() -> void:
	_wheel = 0


# --- VehicleMeshKit interface ----------------------------------------------------------------------------

func append_mesh(id: StringName, mesh: Mesh, xform: Transform3D) -> void:
	_select(id)
	add_mesh(mesh, xform)


func _select(id: StringName) -> void:
	match id:
		&"paint", &"black":
			use(Part.PAINT_A)
		&"paint2", &"white":
			use(Part.PAINT_B)
		&"trim":
			use(Part.FIXED, PLASTIC, Finish.MATTE)
		&"rubber":
			use(Part.FIXED, RUBBER, Finish.MATTE)
		&"steel":
			use(Part.FIXED, STEEL, Finish.METAL)
		&"chrome":
			use(Part.CHROME)
		&"rim":
			use(Part.FIXED, Color(0.62, 0.63, 0.65), Finish.METAL)
		&"glass":
			use(Part.GLASS)
		_:
			pass # &"": keep the current part


# --- parts ------------------------------------------------------------------------------------------------

## Appends surface 0 of [param mesh] with the current part.
func add_mesh(mesh: Mesh, xform: Transform3D) -> void:
	var arrays: Array = mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var s: int = _surface()
	var base: int = _v[s].size()
	var normal_basis: Basis = xform.basis.inverse().transposed()
	for k: int in verts.size():
		_vertex(s, xform * verts[k], (normal_basis * normals[k]).normalized(), Vector2.ZERO)
	if idx.is_empty():
		for k: int in verts.size():
			_i[s].append(base + k)
	else:
		var mirrored: bool = xform.basis.determinant() < 0.0
		for k: int in range(0, idx.size(), 3):
			_i[s].append(base + idx[k])
			_i[s].append(base + idx[k + (2 if mirrored else 1)])
			_i[s].append(base + idx[k + (1 if mirrored else 2)])


## A box of [param size] centred at [param xform].
func box(size: Vector3, xform: Transform3D) -> void:
	var h: Vector3 = size * 0.5
	var s: int = _surface()
	for axis: int in 3:
		for side: float in [1.0, -1.0]:
			var n: Vector3 = Vector3.ZERO
			n[axis] = side
			var a: int = (axis + 1) % 3
			var b: int = (axis + 2) % 3
			var base: int = _v[s].size()
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p: Vector3 = Vector3.ZERO
				p[axis] = h[axis] * side
				p[a] = h[a] * corner.x
				p[b] = h[b] * corner.y
				_vertex(s, xform * p, (xform.basis * n).normalized(), Vector2.ZERO)
			_quad_indices(s, base, side < 0.0)


## A box at [param center] without rotation (rounded by [param radius] when > 0 and not far).
func slab(center: Vector3, size: Vector3, radius: float = 0.0, basis: Basis = Basis.IDENTITY) -> void:
	if radius > 0.0 and not far:
		add_mesh(CarShapeBuilder.rounded_box(size, radius), Transform3D(basis, center))
	else:
		box(size, Transform3D(basis, center))


## A bar with a square section from [param a] to [param b].
func bar(a: Vector3, b: Vector3, thickness: float, width: float = -1.0) -> void:
	var d: Vector3 = b - a
	var length: float = d.length()
	if length < 0.001:
		return
	var up: Vector3 = Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT
	var basis: Basis = Basis.looking_at(d / length, up)
	box(Vector3(width if width > 0.0 else thickness, thickness, length), Transform3D(basis, (a + b) * 0.5))


## A cylinder from [param a] to [param b] (radius [param r0] at a, [param r1] at b; closed ends).
func rod(a: Vector3, b: Vector3, r0: float, r1: float = -1.0, segments: int = 8, caps: bool = true) -> void:
	var d: Vector3 = b - a
	var length: float = d.length()
	if length < 0.0001:
		return
	var up: Vector3 = d / length
	var side: Vector3 = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.UP).normalized()
	var other: Vector3 = up.cross(side)
	var top: float = r1 if r1 >= 0.0 else r0
	var segs: int = maxi(4, segments / 2) if far else segments
	var s: int = _surface()
	var base: int = _v[s].size()
	var slope: float = (r0 - top) / length
	for k: int in segs + 1:
		var ang: float = TAU * float(k) / float(segs)
		var dir: Vector3 = side * cos(ang) + other * sin(ang)
		var n: Vector3 = (dir + up * slope).normalized()
		_vertex(s, a + dir * r0, n, Vector2.ZERO)
		_vertex(s, b + dir * top, n, Vector2.ZERO)
	for k: int in segs:
		var q: int = base + k * 2
		_tri_facing(s, q, q + 1, q + 3)
		_tri_facing(s, q, q + 3, q + 2)
	if not caps:
		return
	for cap: int in 2:
		var center: Vector3 = a if cap == 0 else b
		var r: float = r0 if cap == 0 else top
		if r < 0.001:
			continue
		var n2: Vector3 = -up if cap == 0 else up
		var c0: int = _v[s].size()
		_vertex(s, center, n2, Vector2.ZERO)
		for k: int in segs + 1:
			var ang2: float = TAU * float(k) / float(segs)
			_vertex(s, center + (side * cos(ang2) + other * sin(ang2)) * r, n2, Vector2.ZERO)
		for k: int in segs:
			_tri_facing(s, c0, c0 + 1 + k, c0 + 2 + k)


## A ball (low-poly, [param segments] around), scaled by [param radii].
func ball(center: Vector3, radii: Vector3, segments: int = 8, from_y: float = -1.0) -> void:
	var rings: int = maxi(3, segments / 2)
	var grid: Array[PackedVector3Array] = []
	for r: int in rings + 1:
		var t: float = lerpf(asin(clampf(from_y, -1.0, 1.0)), PI * 0.5, float(r) / float(rings))
		var row: PackedVector3Array = PackedVector3Array()
		for k: int in segments + 1:
			var a: float = TAU * float(k) / float(segments)
			row.append(center + Vector3(cos(t) * cos(a) * radii.x, sin(t) * radii.y, cos(t) * sin(a) * radii.z))
		grid.append(row)
	grid_surface(grid, center)


## A ring (torus) in the plane of [param xform]'s X/Y axes.
func ring(xform: Transform3D, radius: float, thickness: float, segments: int = 14, sides: int = 5) -> void:
	var grid: Array[PackedVector3Array] = []
	for k: int in segments + 1:
		var a: float = TAU * float(k) / float(segments)
		var row: PackedVector3Array = PackedVector3Array()
		var c: Vector3 = Vector3(cos(a), sin(a), 0.0)
		for j: int in sides + 1:
			var b: float = TAU * float(j) / float(sides)
			row.append(xform * (c * (radius + cos(b) * thickness) + Vector3(0.0, 0.0, sin(b) * thickness)))
		grid.append(row)
	# Orientation: away from the ring's own core.
	_grid(grid, func(p: Vector3) -> Vector3:
		var local: Vector3 = xform.affine_inverse() * p
		var flat: Vector3 = Vector3(local.x, local.y, 0.0)
		return xform.basis * (local - flat.normalized() * radius), Callable(), PackedVector2Array())


## A smooth surface through a grid of points (rows x columns, all rows the same length). The surface faces away
## from [param inside]. [param cell_part]: optional func(row, column) -> Vector2i(part, param) that overrides the
## part per cell (Vector2i(-1, 0) = no face there); colours stay the current one.
func grid_surface(rows: Array[PackedVector3Array], inside: Vector3, cell_part: Callable = Callable()) -> void:
	_grid(rows, func(p: Vector3) -> Vector3: return p - inside, cell_part, PackedVector2Array())


## Like grid_surface(), but facing along [param direction].
func grid_facing(rows: Array[PackedVector3Array], direction: Vector3, cell_part: Callable = Callable()) -> void:
	_grid(rows, func(_p: Vector3) -> Vector3: return direction, cell_part, PackedVector2Array())


## A flat quad with texture coordinates: [param center], half axes [param right] and [param up] (as seen by the
## reader: right = reading right). [param uv_rect] in atlas coordinates (0..1).
func decal(center: Vector3, right: Vector3, up: Vector3, uv_rect: Rect2) -> void:
	var s: int = _surface()
	var n: Vector3 = right.cross(up).normalized()
	var base: int = _v[s].size()
	_vertex(s, center - right - up, n, Vector2(uv_rect.position.x, uv_rect.end.y))
	_vertex(s, center + right - up, n, uv_rect.end)
	_vertex(s, center + right + up, n, Vector2(uv_rect.end.x, uv_rect.position.y))
	_vertex(s, center - right + up, n, uv_rect.position)
	_tri_facing(s, base, base + 1, base + 2)
	_tri_facing(s, base, base + 2, base + 3)


# --- build -------------------------------------------------------------------------------------------------

## The mesh: surface 0 = body, surface 1 = glass (only when there is any).
func build_mesh() -> ArrayMesh:
	var mesh: ArrayMesh = ArrayMesh.new()
	var flags: int = Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	for s: int in 2:
		if _i[s].is_empty():
			continue
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _v[s]
		arrays[Mesh.ARRAY_NORMAL] = _n[s]
		arrays[Mesh.ARRAY_COLOR] = _c[s]
		arrays[Mesh.ARRAY_TEX_UV] = _uv[s]
		arrays[Mesh.ARRAY_TEX_UV2] = _uv2[s]
		arrays[Mesh.ARRAY_CUSTOM0] = _pack_half(_w[s])
		arrays[Mesh.ARRAY_INDEX] = _i[s]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		mesh.surface_set_name(mesh.get_surface_count() - 1, "body" if s == 0 else "glass")
	return mesh


## Triangles collected so far (both surfaces).
func get_triangle_count() -> int:
	return (_i[0].size() + _i[1].size()) / 3


static func _pack_half(values: PackedFloat32Array) -> PackedByteArray:
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(values.size() * 2)
	for k: int in values.size():
		bytes.encode_half(k * 2, values[k])
	return bytes


# --- internals ----------------------------------------------------------------------------------------------

func _surface() -> int:
	return 1 if _part == Part.GLASS and not far else 0


func _vertex(s: int, p: Vector3, n: Vector3, uv: Vector2) -> void:
	_v[s].append(p)
	_n[s].append(n)
	_c[s].append(_color)
	_uv[s].append(uv)
	_uv2[s].append(Vector2(float(_part), _param))
	if _wheel > 0:
		_w[s].append_array(PackedFloat32Array([_wheel_center.x, _wheel_center.y, _wheel_center.z, float(_wheel)]))
	else:
		var q: Vector3 = (p - body_center) / body_half
		_w[s].append_array(PackedFloat32Array([q.x, q.y, q.z, 0.0]))


func _quad_indices(s: int, base: int, flip: bool) -> void:
	for t: PackedInt32Array in [PackedInt32Array([0, 1, 2]), PackedInt32Array([0, 2, 3])]:
		_tri_facing(s, base + t[0], base + t[2 if flip else 1], base + t[1 if flip else 2])


## Adds a triangle wound so that it faces along its vertex normals (Godot front faces are clockwise).
func _tri_facing(s: int, a: int, b: int, c: int) -> void:
	var v: PackedVector3Array = _v[s]
	var face: Vector3 = (v[c] - v[a]).cross(v[b] - v[a])
	if face.length_squared() < 1.0e-14:
		return
	_i[s].append(a)
	if face.dot(_n[s][a] + _n[s][b] + _n[s][c]) >= 0.0:
		_i[s].append(b)
		_i[s].append(c)
	else:
		_i[s].append(c)
		_i[s].append(b)


func _grid(rows: Array[PackedVector3Array], outward: Callable, cell_part: Callable, _uvs: PackedVector2Array) -> void:
	var row_count: int = rows.size()
	if row_count < 2:
		return
	var cols: int = rows[0].size()
	var normals: PackedVector3Array = PackedVector3Array()
	normals.resize(row_count * cols)
	for r: int in row_count - 1:
		for c: int in cols - 1:
			var p00: Vector3 = rows[r][c]
			var p01: Vector3 = rows[r][c + 1]
			var p10: Vector3 = rows[r + 1][c]
			var p11: Vector3 = rows[r + 1][c + 1]
			var f: Vector3 = (p11 - p00).cross(p10 - p01)
			for q: int in [r * cols + c, r * cols + c + 1, (r + 1) * cols + c, (r + 1) * cols + c + 1]:
				normals[q] += f
	# Closed grids (first column = last column) share their seam normals.
	if rows[0][0].distance_to(rows[0][cols - 1]) < 0.0001 and rows[row_count - 1][0].distance_to(
			rows[row_count - 1][cols - 1]) < 0.0001:
		for r: int in row_count:
			var sum: Vector3 = normals[r * cols] + normals[r * cols + cols - 1]
			normals[r * cols] = sum
			normals[r * cols + cols - 1] = sum
	var vote: float = 0.0
	for r: int in row_count:
		for c: int in cols:
			var o: Vector3 = outward.call(rows[r][c])
			vote += normals[r * cols + c].dot(o)
	var flip: float = 1.0 if vote >= 0.0 else -1.0
	for k: int in normals.size():
		normals[k] = (normals[k] * flip).normalized() if normals[k].length_squared() > 1.0e-16 else Vector3.UP
	var saved_part: int = _part
	var saved_param: float = _param
	var maps: Dictionary = {}
	for r: int in row_count - 1:
		for c: int in cols - 1:
			var kind: Vector2i = Vector2i(saved_part, roundi(saved_param))
			if cell_part.is_valid():
				kind = cell_part.call(r, c)
				if kind.x < 0:
					continue
				_part = kind.x
				_param = float(kind.y)
			var s: int = _surface()
			var ids: PackedInt32Array = PackedInt32Array()
			for q: Vector2i in [Vector2i(r, c), Vector2i(r, c + 1), Vector2i(r + 1, c + 1), Vector2i(r + 1, c)]:
				var key: Vector4i = Vector4i(kind.x, kind.y, q.x, q.y)
				if not maps.has(key):
					maps[key] = _v[s].size()
					_vertex(s, rows[q.x][q.y], normals[q.x * cols + q.y], Vector2.ZERO)
				ids.append(maps[key])
			_tri_facing(s, ids[0], ids[1], ids[2])
			_tri_facing(s, ids[0], ids[2], ids[3])
	_part = saved_part
	_param = saved_param
