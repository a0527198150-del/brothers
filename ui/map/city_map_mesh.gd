class_name CityMapMesh
extends RefCounted
## The city map as flat 2D meshes in world metres (x = east, y = z = south), one per 1000 m tile, built once from the
## layouts and the road network: land, water, parks and fields, building blocks, roads by kind, bridges, the tunnel, the
## rails. The minimap and the big maps draw them with one transform, so a map costs one draw call per visible tile.

const TILE_M: float = 1000.0
const LAND: Color = Color(0.15, 0.165, 0.19)
const WATER: Color = Color(0.09, 0.19, 0.32)
const OUTSIDE: Color = Color(0.1, 0.125, 0.11)
const GREEN: Color = Color(0.17, 0.25, 0.17)
const FOREST: Color = Color(0.12, 0.2, 0.14)
const FIELD: Color = Color(0.29, 0.27, 0.16)
const PAVED: Color = Color(0.21, 0.22, 0.24)
const ROAD: Color = Color(0.42, 0.44, 0.48)
const MAIN_ROAD: Color = Color(0.83, 0.67, 0.25)
const AVENUE: Color = Color(0.56, 0.56, 0.55)
const TRACK_ROAD: Color = Color(0.45, 0.37, 0.27)
const TUNNEL: Color = Color(0.5, 0.41, 0.17)
const RAIL_DARK: Color = Color(0.07, 0.07, 0.08)
const RAIL_LIGHT: Color = Color(0.62, 0.64, 0.68)
const BUILDING: Color = Color(0.25, 0.27, 0.31)
const LOT_COLORS: Dictionary[StringName, Color] = {
	&"station": Color(0.2, 0.37, 0.75), &"yard": Color(0.3, 0.31, 0.33), &"court": Color(0.27, 0.48, 0.33), &"tower": Color(0.36, 0.33, 0.4),
	&"warehouse": Color(0.45, 0.35, 0.24), &"garage": Color(0.43, 0.38, 0.3), &"tunnel": Color(0.08, 0.08, 0.1), &"club": Color(0.4, 0.33, 0.52),
	&"grocery": Color(0.24, 0.47, 0.5), &"lookout": Color(0.3, 0.3, 0.36), &"park": GREEN, &"grass": GREEN, &"forest": FOREST,
	&"field_wheat": FIELD, &"field_corn": Color(0.24, 0.29, 0.15), &"plaza": PAVED, &"parking": PAVED, &"concrete": PAVED, &"gravel": Color(0.25, 0.24, 0.22),
	&"dirt": Color(0.27, 0.23, 0.18), &"sand": Color(0.42, 0.38, 0.27), &"planks": Color(0.33, 0.27, 0.2), &"containers": Color(0.35, 0.25, 0.22),
	&"tanks": Color(0.4, 0.41, 0.43), &"reserved": Color(0.3, 0.3, 0.36)}
const LANDMARK: Color = Color(0.44, 0.38, 0.55)
const DASH_M: float = 26.0
const RAIL_WIDTH_M: float = 7.0
const NODE_SIDES: int = 10

static var _tiles: Array[Dictionary] = []


## Every tile: {rect (world metres), mesh}.
static func get_tiles() -> Array[Dictionary]:
	if _tiles.is_empty():
		_build()
	return _tiles


## Forgets the meshes (after layouts changed; end of the game).
static func clear_cache() -> void:
	_tiles.clear()


## Vertices of one tile.
class Sink:
	var v: PackedVector2Array = PackedVector2Array()
	var c: PackedColorArray = PackedColorArray()
	var i: PackedInt32Array = PackedInt32Array()

	func quad(a: Vector2, b: Vector2, d: Vector2, e: Vector2, color: Color) -> void:
		var n: int = v.size()
		v.append_array(PackedVector2Array([a, b, d, e]))
		c.append_array(PackedColorArray([color, color, color, color]))
		i.append_array(PackedInt32Array([n, n + 1, n + 2, n, n + 2, n + 3]))

	func rect(r: Rect2, color: Color) -> void:
		if r.size.x > 0.0 and r.size.y > 0.0:
			quad(r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), color)

	func disc(at: Vector2, radius: float, color: Color) -> void:
		var n: int = v.size()
		v.append(at)
		c.append(color)
		for k: int in NODE_SIDES:
			v.append(at + Vector2.from_angle(TAU * float(k) / float(NODE_SIDES)) * radius)
			c.append(color)
			i.append_array(PackedInt32Array([n, n + 1 + k, n + 1 + (k + 1) % NODE_SIDES]))

	## A strip of [param width] along the points a and b.
	func line(a: Vector2, b: Vector2, width: float, color: Color) -> void:
		var d: Vector2 = b - a
		if d.length_squared() < 0.0001:
			return
		var s: Vector2 = d.normalized().orthogonal() * width * 0.5
		quad(a + s, b + s, b - s, a - s, color)


static func _build() -> void:
	var city: CityLayout = CityLayout.get_city()
	var net: RoadNetwork = city.get_network()
	var sinks: Dictionary[Vector2i, Sink] = {}
	for ty: int in range(0, 4):
		for tx: int in range(-1, 4):
			var s: Sink = Sink.new()
			sinks[Vector2i(tx, ty)] = s
			var tile: Rect2 = Rect2(Vector2(tx, ty) * TILE_M, Vector2.ONE * TILE_M)
			s.rect(tile.intersection(Rect2(0.0, 0.0, 3500.0, 3000.0)), LAND)
			s.rect(tile.intersection(Rect2(1500.0, 3000.0, 1000.0, 500.0)), LAND)
			for w: Rect2 in CityFrame.water_rects():
				s.rect(tile.intersection(w), WATER)
	for lay: DistrictLayout in city.layouts:
		for lot: Dictionary in lay.lots:
			var r: Rect2 = lot["rect"]
			var kind: StringName = StringName(str(lot.get("kind", "building")))
			_for_tiles(sinks, r, func(s: Sink, tile: Rect2) -> void: s.rect(r.intersection(tile), LOT_COLORS.get(kind, BUILDING)))
		for m: Dictionary in lay.landmarks:
			var r2: Rect2 = LayoutKit.landmark_rect(m)
			_for_tiles(sinks, r2, func(s: Sink, tile: Rect2) -> void: s.rect(r2.intersection(tile), LANDMARK))
	# Roads: the small ones first, so avenues and highways lie on top; the tunnel lies under everything.
	for pass_no: int in 4:
		for l: RoadNetwork.Link in net.links:
			if not l.road.cars and l.road.kind != RoadNetwork.KIND_ALLEY:
				continue
			if _pass_of(l.road) == pass_no:
				_link(sinks, l)
	var track: PackedVector3Array = CityFrame.freight_track(net)
	_rail(sinks, track, RAIL_DARK, RAIL_LIGHT)
	for lay2: DistrictLayout in city.layouts:
		for e: Dictionary in lay2.elevated:
			_rail(sinks, PackedVector3Array([e.get("from", Vector3.ZERO), e.get("to", Vector3.ZERO)]), Color(RAIL_LIGHT, 0.55), Color(RAIL_LIGHT, 0.9))
	for t: Vector2i in sinks.keys():
		var sink: Sink = sinks[t]
		if sink.v.is_empty():
			continue
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = sink.v
		arrays[Mesh.ARRAY_COLOR] = sink.c
		arrays[Mesh.ARRAY_INDEX] = sink.i
		var mesh: ArrayMesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
		_tiles.append({"rect": Rect2(Vector2(t) * TILE_M, Vector2.ONE * TILE_M), "mesh": mesh})


static func _pass_of(r: RoadNetwork.Road) -> int:
	if r.tunnel:
		return 0
	if r.rank <= RoadNetwork.RANKS[RoadNetwork.KIND_LANE]:
		return 1
	return 2 if r.rank < RoadNetwork.RANKS[RoadNetwork.KIND_AVENUE] else 3


## Colour of a road on the map.
static func road_color(r: RoadNetwork.Road) -> Color:
	if r.tunnel:
		return TUNNEL
	if r.kind == RoadNetwork.KIND_HIGHWAY or r.name_key == "CITY_ROAD_COAST":
		return MAIN_ROAD
	match r.surface:
		&"gravel", &"dirt":
			return TRACK_ROAD
	return AVENUE if r.kind == RoadNetwork.KIND_AVENUE else ROAD


static func _tile_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / TILE_M), floori(p.y / TILE_M))


static func _for_tiles(sinks: Dictionary[Vector2i, Sink], r: Rect2, f: Callable) -> void:
	var a: Vector2i = _tile_of(r.position)
	var b: Vector2i = _tile_of(r.end)
	for ty: int in range(a.y, b.y + 1):
		for tx: int in range(a.x, b.x + 1):
			var key: Vector2i = Vector2i(tx, ty)
			if sinks.has(key):
				f.call(sinks[key], Rect2(Vector2(key) * TILE_M, Vector2.ONE * TILE_M))


static func _link(sinks: Dictionary[Vector2i, Sink], l: RoadNetwork.Link) -> void:
	var color: Color = road_color(l.road)
	var width: float = l.road.half * 2.0
	for i: int in l.pts.size() - 1:
		var a: Vector2 = Vector2(l.pts[i].x, l.pts[i].z)
		var b: Vector2 = Vector2(l.pts[i + 1].x, l.pts[i + 1].z)
		_piece(sinks, a, b, width, color, DASH_M if l.road.tunnel else 0.0)
		# Round joints in bends.
		if i > 0 and not l.road.tunnel:
			_put_disc(sinks, a, width * 0.5, color)
	if not l.road.tunnel:
		for p: Vector3 in [l.pts[0], l.pts[l.pts.size() - 1]]:
			_put_disc(sinks, Vector2(p.x, p.z), width * 0.5, color)


static func _put_disc(sinks: Dictionary[Vector2i, Sink], at: Vector2, radius: float, color: Color) -> void:
	var key: Vector2i = _tile_of(at)
	if sinks.has(key):
		sinks[key].disc(at, radius, color)


## A straight piece, cut at the tile borders; dashed when [param dash] > 0.
static func _piece(sinks: Dictionary[Vector2i, Sink], a: Vector2, b: Vector2, width: float, color: Color, dash: float = 0.0) -> void:
	var len: float = a.distance_to(b)
	var step: float = dash if dash > 0.0 else 250.0
	var n: int = maxi(1, ceili(len / step))
	for k: int in n:
		if dash > 0.0 and k % 2 == 1:
			continue
		var p: Vector2 = a.lerp(b, float(k) / float(n))
		var q: Vector2 = a.lerp(b, float(k + 1) / float(n))
		var key: Vector2i = _tile_of((p + q) * 0.5)
		if sinks.has(key):
			sinks[key].line(p, q, width, color)


static func _rail(sinks: Dictionary[Vector2i, Sink], line: PackedVector3Array, dark: Color, light: Color) -> void:
	for i: int in line.size() - 1:
		var a: Vector2 = Vector2(line[i].x, line[i].z)
		var b: Vector2 = Vector2(line[i + 1].x, line[i + 1].z)
		_piece(sinks, a, b, RAIL_WIDTH_M, dark)
		_piece(sinks, a, b, RAIL_WIDTH_M * 0.45, light, 12.0)
