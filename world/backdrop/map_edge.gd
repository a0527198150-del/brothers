class_name MapEdge
extends Node3D
## The real limits of the map (partA "גבולות המפה"), always loaded: wooded hills behind the northern ring road, thick pine
## forest behind the airfield and the radio hill in the east, a rocky ridge in the south round the old base. A steep rock
## foot that nobody can climb or drive up follows the border, with collision; behind it the ground rises out of sight. The
## river leaves through a gorge in the east. In the west there is the sea (CityFrameRuntime turns boats back).

## The playable area, clockwise from the north-west shore; the outside is on the left of every side.
const BORDER: Array[Vector2] = [Vector2(40.0, 8.0), Vector2(3492.0, 8.0), Vector2(3492.0, 1372.0), Vector2(4000.0, 1372.0), Vector2(4000.0, 1508.0),
		Vector2(3492.0, 1508.0), Vector2(3492.0, 2992.0), Vector2(2492.0, 2992.0), Vector2(2492.0, 3492.0), Vector2(1508.0, 3492.0),
		Vector2(1508.0, 2992.0), Vector2(40.0, 2992.0)]
## Look of every side: 0 hills with mixed trees, 1 pine forest, 2 rocky ridge, 3 gorge.
const LOOKS: Array[int] = [0, 1, 3, 3, 3, 1, 2, 2, 2, 2, 2]
## Distance from the border and height above the ground there.
const ROWS: Array[Vector2] = [Vector2(-2.0, -0.5), Vector2(0.0, 0.3), Vector2(0.9, 3.6), Vector2(1.9, 7.5), Vector2(8.0, 11.0), Vector2(26.0, 18.0),
		Vector2(75.0, 38.0), Vector2(160.0, 66.0), Vector2(310.0, 92.0), Vector2(560.0, 70.0)]
const COLLISION_ROWS: int = 6
const STEP_M: float = 25.0
const SECTION_M: float = 500.0
const VIEW_M: Array[float] = [1500.0, 2300.0, 3500.0]
const TREE_VIEW_M: Array[float] = [330.0, 480.0, 700.0]
const TREES_PER_M: Array[float] = [0.55, 1.1, 0.22, 0.5]
const TREE_BAND: Vector2 = Vector2(5.0, 62.0)
const ROCK: Color = Color(0.36, 0.34, 0.31)
const RIDGE: Color = Color(0.42, 0.37, 0.3)
const HILL_GREEN: Color = Color(0.2, 0.27, 0.13)
const FOREST_GREEN: Color = Color(0.11, 0.17, 0.09)
const SHORE_X: Vector2 = Vector2(40.0, 150.0)

var _noise: FastNoiseLite = FastNoiseLite.new()
var _quality: int = 0


func _ready() -> void:
	name = "MapEdge"
	_noise.seed = 77
	_noise.frequency = 0.006
	_noise.fractal_octaves = 3
	_quality = clampi(GameState.quality_level, 0, 2)
	for side: int in BORDER.size() - 1:
		_build_side(side)


## True when (x, z) is inside the border (or over the sea).
static func is_inside(x: float, z: float) -> bool:
	if x < BORDER[0].x:
		return true
	return Geometry2D.is_point_in_polygon(Vector2(x, z), PackedVector2Array(BORDER))


func _build_side(side: int) -> void:
	var a: Vector2 = BORDER[side]
	var b: Vector2 = BORDER[side + 1]
	var t: Vector2 = (b - a).normalized()
	var n: Vector2 = Vector2(t.y, -t.x)
	var len: float = a.distance_to(b)
	var start: int = _corner(side)
	var end: int = _corner(side + 1)
	var sections: int = maxi(1, roundi(len / SECTION_M))
	for k: int in sections:
		_section(side, a, t, n, len, len * float(k) / float(sections), len * float(k + 1) / float(sections), start, end)


## Corner [param i]: 1 = the outside spreads (both sides reach round it), -1 = the outside narrows, 0 = open end.
static func _corner(i: int) -> int:
	if i <= 0 or i >= BORDER.size() - 1:
		return 0
	var t0: Vector2 = BORDER[i] - BORDER[i - 1]
	var t1: Vector2 = BORDER[i + 1] - BORDER[i]
	return 1 if t0.cross(t1) > 0.0 else -1


func _section(side: int, a: Vector2, t: Vector2, n: Vector2, len: float, s0: float, s1: float, start: int, end: int) -> void:
	var cols: int = maxi(1, roundi((s1 - s0) / STEP_M))
	var look: int = LOOKS[side]
	var v: PackedVector3Array = PackedVector3Array()
	var c: PackedColorArray = PackedColorArray()
	for i: int in cols + 1:
		var s: float = lerpf(s0, s1, float(i) / float(cols))
		for row: Vector2 in ROWS:
			var d: float = row.x
			var along: float = s
			if d > 0.0:
				# Where the outside narrows, both sides stop at the diagonal; where it spreads, the last column reaches out.
				if start < 0:
					d = minf(d, s)
				if end < 0:
					d = minf(d, len - s)
				if start > 0 and i == 0 and s0 <= 0.0:
					along -= d
				if end > 0 and i == cols and s1 >= len - 0.01:
					along += d
			var p: Vector2 = a + t * along + n * d
			v.append(_height(p, row, d, look))
			c.append(_color(p, row, look))
	var nr: int = ROWS.size()
	var normals: PackedVector3Array = PackedVector3Array()
	normals.resize(v.size())
	var idx: PackedInt32Array = PackedInt32Array()
	for i2: int in cols:
		for r: int in nr - 1:
			var q: Array[int] = [i2 * nr + r, (i2 + 1) * nr + r, (i2 + 1) * nr + r + 1, i2 * nr + r + 1]
			for tri: Array in [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]:
				var pa: Vector3 = v[tri[0]]
				var pb: Vector3 = v[tri[1]]
				var pc: Vector3 = v[tri[2]]
				var face: Vector3 = (pc - pa).cross(pb - pa)
				if face.length_squared() < 0.0001:
					continue
				# The faces look up and to the inside.
				if face.y < 0.0:
					idx.append_array(PackedInt32Array([tri[0], tri[2], tri[1]]))
					face = -face
				else:
					idx.append_array(PackedInt32Array([tri[0], tri[1], tri[2]]))
				for k: int in 3:
					normals[tri[k]] += face
	for k2: int in normals.size():
		normals[k2] = normals[k2].normalized() if normals[k2].length_squared() > 0.0 else Vector3.UP
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, KitMesh._arrays(v, normals, c, idx))
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Edge_%d_%d" % [side, roundi(s0)]
	mi.mesh = mesh
	mi.material_override = WorldMaterials.get_material(&"kit")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = VIEW_M[_quality]
	add_child(mi)
	_collision(v, cols, nr)
	_trees(side, a, t, n, len, s0, s1, start, end, look)


func _height(p: Vector2, row: Vector2, d: float, look: int) -> Vector3:
	var base: float = CityPlan.ground_height(p.x, p.y)
	var rise: float = row.y
	if d < row.x:
		# Pushed back to the diagonal: the height of the row that is really there.
		rise = _rise_at(maxf(d, 0.0))
	var wild: float = clampf((d - 3.0) / 60.0, 0.0, 1.0)
	rise *= 1.0 + _noise.get_noise_2d(p.x, p.y) * 0.75 * wild
	if look == 3 and d > 2.0:
		rise = maxf(rise, 9.0) * 0.85
	if d > 0.5:
		rise += _noise.get_noise_2d(p.x * 9.0, p.y * 9.0) * 1.3
	# The capes run out into the sea.
	var land: float = smoothstep(SHORE_X.x - 60.0, SHORE_X.y, p.x)
	return Vector3(p.x, lerpf(-6.0, base + rise, land), p.y)


static func _rise_at(d: float) -> float:
	for i: int in ROWS.size() - 1:
		if d <= ROWS[i + 1].x:
			return remap(d, ROWS[i].x, ROWS[i + 1].x, ROWS[i].y, ROWS[i + 1].y)
	return ROWS[ROWS.size() - 1].y


func _color(p: Vector2, row: Vector2, look: int) -> Color:
	var shade: float = 0.9 + 0.35 * _noise.get_noise_2d(p.x * 6.0, p.y * 6.0)
	var top: Color = [HILL_GREEN, FOREST_GREEN, RIDGE, FOREST_GREEN][look]
	var base: Color = ROCK if look != 2 else RIDGE.darkened(0.15)
	var col: Color = base.lerp(top, smoothstep(1.5, 9.0, row.x) if look != 2 else smoothstep(1.5, 60.0, row.x))
	return Color(col.r * shade, col.g * shade, col.b * shade, 0.0)


func _collision(v: PackedVector3Array, cols: int, nr: int) -> void:
	var faces: PackedVector3Array = PackedVector3Array()
	for i: int in cols:
		for r: int in COLLISION_ROWS - 1:
			var a: Vector3 = v[i * nr + r]
			var b: Vector3 = v[(i + 1) * nr + r]
			var c: Vector3 = v[(i + 1) * nr + r + 1]
			var d: Vector3 = v[i * nr + r + 1]
			faces.append_array(PackedVector3Array([a, b, c, a, c, d]))
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = Constants.PHYSICS_LAYER_WORLD
	body.collision_mask = 0
	var shape: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)


func _trees(side: int, a: Vector2, t: Vector2, n: Vector2, len: float, s0: float, s1: float, start: int, end: int, look: int) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5000 + side * 97 + roundi(s0)
	var half: float = (s1 - s0) * 0.5
	for part: int in 2:
		var from: float = s0 + half * float(part)
		var spots: Array[Transform3D] = []
		var tries: int = roundi(half * TREES_PER_M[look])
		for k: int in tries:
			var s: float = from + rng.randf() * half
			var d: float = lerpf(TREE_BAND.x, TREE_BAND.y, pow(rng.randf(), 1.4))
			if (start < 0 and d > s) or (end < 0 and d > len - s):
				continue
			var p: Vector2 = a + t * s + n * d
			if p.x < SHORE_X.y - 20.0:
				continue
			var h: Vector3 = _height(p, Vector2(d, _rise_at(d)), d, look)
			var size: float = rng.randf_range(0.85, 1.7)
			spots.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(size, size * rng.randf_range(0.9, 1.2), size)), h - Vector3(0.0, 0.5, 0.0)))
		if spots.is_empty():
			continue
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = PropCatalog.mesh_of(&"tree_round" if look == 0 and part == 0 else &"pine", true)
		mm.instance_count = spots.size()
		for i: int in spots.size():
			mm.set_instance_transform(i, spots[i])
			mm.set_instance_color(i, Color.WHITE * rng.randf_range(0.8, 1.1))
		var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
		node.multimesh = mm
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = TREE_VIEW_M[_quality]
		add_child(node)
