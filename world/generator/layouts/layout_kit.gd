class_name LayoutKit
extends RefCounted
## Short helpers for the district layout builders (world/generator/layouts/layout_<district_id>.gd). Every
## function writes one of DistrictLayout's dictionaries; docs/handoff/city.md explains every field. All positions
## are world coordinates; yaw 0 = the front looks south (+Z), PI = north, PI/2 = east, -PI/2 = west.

## Bounds of the outskirts (an L round the other districts).
const WHOLE_CITY: Rect2 = Rect2(0.0, 0.0, 3500.0, 3500.0)
const LOT_GAP: float = 0.3
const PATH_STEP_M: float = 6.0


## An empty layout of district [param index] (CityPlan order) with its chunks and bounds filled in.
static func start(index: int, seed_value: int, style: StringName, ground: StringName = &"ground") -> DistrictLayout:
	var lay: DistrictLayout = DistrictLayout.new()
	lay.district_index = index
	lay.district_id = CityPlan.DISTRICT_IDS[index]
	lay.seed = seed_value
	lay.style = style
	lay.ground = ground
	lay.chunk_size = CityPlan.CHUNK_SIZE
	for c: Vector2i in CityPlan.DISTRICT_CHUNKS[index]:
		lay.chunks.append(c)
	lay.bounds = CityPlan.DISTRICT_RECTS.get(index, WHOLE_CITY)
	return lay


## A straight east-west street (centre line at [param z] from [param x0] to [param x1]).
static func street_x(lay: DistrictLayout, id: String, name_key: String, z: float, x0: float, x1: float, half: float = 7.0,
		options: Dictionary = {}) -> void:
	var d: Dictionary = {"id": StringName(id), "name_key": name_key, "axis": DistrictLayout.AXIS_X, "coord": z, "from": x0,
			"to": x1, "half_road": half}
	d.merge(options, true)
	lay.streets.append(d)


## A straight north-south street (centre line at [param x] from [param z0] to [param z1]).
static func street_z(lay: DistrictLayout, id: String, name_key: String, x: float, z0: float, z1: float, half: float = 7.0,
		options: Dictionary = {}) -> void:
	var d: Dictionary = {"id": StringName(id), "name_key": name_key, "axis": DistrictLayout.AXIS_Z, "coord": x, "from": z0,
			"to": z1, "half_road": half}
	d.merge(options, true)
	lay.streets.append(d)


## A curved road through [param points] (y ignored: it follows the ground unless options.keep_y). Smoothed.
static func path(lay: DistrictLayout, id: String, name_key: String, points: PackedVector3Array, half: float = 5.0,
		options: Dictionary = {}) -> void:
	var pts: PackedVector3Array = smooth(points, PATH_STEP_M)
	if not bool(options.get("keep_y", false)):
		pts = on_ground(pts)
	var d: Dictionary = {"id": StringName(id), "name_key": name_key, "points": pts, "half_road": half}
	d.merge(options, true)
	lay.paths.append(d)


## Catmull-Rom curve through the points, one point about every [param step] metres. Two points stay straight.
static func smooth(points: PackedVector3Array, step: float) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for i: int in points.size() - 1:
		var p0: Vector3 = points[maxi(i - 1, 0)]
		var p1: Vector3 = points[i]
		var p2: Vector3 = points[i + 1]
		var p3: Vector3 = points[mini(i + 2, points.size() - 1)]
		var n: int = maxi(1, ceili(p1.distance_to(p2) / step))
		for k: int in n:
			out.append(p1.cubic_interpolate(p2, p0, p3, float(k) / float(n)))
	out.append(points[points.size() - 1])
	return out


## The points put on the ground of CityPlan.ground_height, with the slope smoothed a little.
static func on_ground(points: PackedVector3Array) -> PackedVector3Array:
	var out: PackedVector3Array = points.duplicate()
	for i: int in out.size():
		out[i].y = CityPlan.ground_height(out[i].x, out[i].z)
	for pass_i: int in 3:
		var copy: PackedVector3Array = out.duplicate()
		for i2: int in range(1, out.size() - 1):
			out[i2].y = (copy[i2 - 1].y + copy[i2].y * 2.0 + copy[i2 + 1].y) * 0.25
	return out


## One lot. [param facing] = yaw of its front. Options: any lot field or style value (docs/handoff/city.md).
static func lot(lay: DistrictLayout, id: String, kind: StringName, rect: Rect2, facing: float = 0.0, options: Dictionary = {}) -> Dictionary:
	var d: Dictionary = {"id": StringName(id), "kind": kind, "rect": rect, "facing": facing}
	d.merge(options, true)
	lay.lots.append(d)
	return d


## True when [param r] touches a lot of the layout, a street, a path or a strip the city frame needs.
static func is_taken(lay: DistrictLayout, r: Rect2, margin: float = 0.3) -> bool:
	var g: Rect2 = r.grow(margin)
	for l: Dictionary in lay.lots:
		if (l["rect"] as Rect2).intersects(g):
			return true
	for q: Rect2 in _frame_strips():
		if q.intersects(g):
			return true
	for s: Dictionary in lay.streets:
		if lay.street_rect(s).intersects(r):
			return true
	for p: Dictionary in lay.paths:
		var w: float = float(p["half_road"]) + float(p.get("sidewalk", 0.0)) + 1.5
		var pts: PackedVector3Array = p["points"]
		for i: int in pts.size():
			var c: Vector2 = Vector2(clampf(pts[i].x, r.position.x, r.end.x), clampf(pts[i].z, r.position.y, r.end.y))
			if c.distance_to(Vector2(pts[i].x, pts[i].z)) < w:
				return true
	for lm: Dictionary in lay.landmarks:
		if landmark_rect(lm).intersects(g):
			return true
	return false


static var _strips: Array[Rect2] = []


static func _frame_strips() -> Array[Rect2]:
	if _strips.is_empty():
		_strips = CityFrame.reserved_rects()
	return _strips


## Ground rectangle of a landmark entry (its `size`, turned by its yaw).
static func landmark_rect(l: Dictionary) -> Rect2:
	var size: Vector2 = l.get("size", Vector2(30.0, 30.0))
	if not l.has("size") and ResourceLoader.exists(str(l.get("script", ""))):
		var script: GDScript = load(str(l["script"])) as GDScript
		if script != null:
			size = script.call(&"get_size")
	var b: Basis = Basis(Vector3.UP, float(l.get("yaw", 0.0)))
	var at: Vector3 = l["position"]
	var r: Rect2 = Rect2(at.x, at.z, 0.0, 0.0)
	for q: Vector3 in [Vector3(-size.x * 0.5, 0, 0), Vector3(size.x * 0.5, 0, 0), Vector3(-size.x * 0.5, 0, -size.y), Vector3(size.x * 0.5, 0, -size.y)]:
		var w: Vector3 = at + b * q
		r = r.expand(Vector2(w.x, w.z))
	return r


## A row of building lots from [param x0] to [param x1] (or z0..z1 when facing east / west), front line at
## [param front], going [param depth] m back. Lots that would touch something are left out.
static func row(lay: DistrictLayout, rng: RandomNumberGenerator, prefix: String, from: float, to: float, front: float, depth: float,
		facing: float, min_w: float, max_w: float, options: Dictionary = {}) -> void:
	var at: float = from
	var k: int = 0
	var f: Vector3 = Basis(Vector3.UP, facing) * Vector3(0.0, 0.0, 1.0)
	while to - at >= min_w:
		var w: float = rng.randf_range(min_w, max_w)
		if to - (at + w) < min_w:
			w = to - at
		var d: float = depth - rng.randf_range(0.0, depth * 0.2)
		var r: Rect2
		if absf(f.z) > 0.5:
			r = Rect2(at + LOT_GAP, front - d if f.z > 0.0 else front, w - LOT_GAP * 2.0, d)
		else:
			r = Rect2(front - d if f.x > 0.0 else front, at + LOT_GAP, d, w - LOT_GAP * 2.0)
		if not is_taken(lay, r):
			lot(lay, "%s_%d" % [prefix, k], &"building", r, facing, options)
		at += w
		k += 1


## Fills the block [param r] (inside the sidewalks) with rows of buildings facing its four streets. Options:
## depth (row depth), min_w, max_w, sides (which rows: any of "n", "s", "e", "w"), center (kind of the lot in
## the middle: &"yard", &"park", &"parking", "" = leave the ground), lot (options for every building).
static func fill_block(lay: DistrictLayout, prefix: String, r: Rect2, options: Dictionary = {}) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash("%d/%s" % [lay.seed, prefix])
	var depth: float = minf(float(options.get("depth", 26.0)), r.size.y * 0.5 - 1.0)
	var min_w: float = float(options.get("min_w", 16.0))
	var max_w: float = float(options.get("max_w", 28.0))
	var sides: Array = options.get("sides", ["n", "s", "e", "w"])
	var lo: Dictionary = options.get("lot", {})
	if sides.has("n"):
		row(lay, rng, prefix + "_n", r.position.x, r.end.x, r.position.y, depth, PI, min_w, max_w, lo)
	if sides.has("s"):
		row(lay, rng, prefix + "_s", r.position.x, r.end.x, r.end.y, depth, 0.0, min_w, max_w, lo)
	var z0: float = r.position.y + (depth + 1.5 if sides.has("n") else 0.0)
	var z1: float = r.end.y - (depth + 1.5 if sides.has("s") else 0.0)
	if z1 - z0 >= min_w and r.size.x > depth * 2.0 + 4.0:
		if sides.has("w"):
			row(lay, rng, prefix + "_w", z0, z1, r.position.x, depth, -PI * 0.5, min_w, max_w, lo)
		if sides.has("e"):
			row(lay, rng, prefix + "_e", z0, z1, r.end.x, depth, PI * 0.5, min_w, max_w, lo)
	var center: StringName = StringName(str(options.get("center", "")))
	if center != &"":
		var c: Rect2 = Rect2(r.position.x + (depth + 2.0 if sides.has("w") else 1.0), z0 + 1.0, 0.0, 0.0)
		c.end = Vector2(r.end.x - (depth + 2.0 if sides.has("e") else 1.0), z1 - 1.0)
		if c.size.x > 8.0 and c.size.y > 6.0 and not is_taken(lay, c):
			lot(lay, prefix + "_c", center, c, 0.0, options.get("center_options", {}))


## Fills every block between neighbouring streets of the grid ([param xs], [param zs] = street ids) with
## fill_block; blocks whose key "i_j" is in [param skip] stay empty. Returns the block rectangles by key.
static func fill_grid(lay: DistrictLayout, xs: Array[StringName], zs: Array[StringName], options: Dictionary = {},
		skip: Array[String] = []) -> Dictionary[String, Rect2]:
	var out: Dictionary[String, Rect2] = {}
	for i: int in xs.size() - 1:
		var a: Rect2 = lay.street_rect(lay.get_street(xs[i]))
		var b: Rect2 = lay.street_rect(lay.get_street(xs[i + 1]))
		for j: int in zs.size() - 1:
			var c: Rect2 = lay.street_rect(lay.get_street(zs[j]))
			var d: Rect2 = lay.street_rect(lay.get_street(zs[j + 1]))
			var r: Rect2 = Rect2(a.end.x, c.end.y, b.position.x - a.end.x, d.position.y - c.end.y)
			var key: String = "%d_%d" % [i, j]
			out[key] = r
			if not skip.has(key) and r.size.x > 12.0 and r.size.y > 12.0:
				fill_block(lay, "%s_%s" % [xs[i], zs[j]], r, options)
	return out


## Lots along a path: every [param step] m on [param side] (1 = right of the direction of travel, -1 = left), the
## front [param gap] m from the road's edge. Lots on slopes: the building stands on a plinth.
static func along_path(lay: DistrictLayout, path_id: StringName, prefix: String, side: float, step: float, size: Vector2,
		gap: float = 2.0, options: Dictionary = {}, from_m: float = 20.0, to_m: float = INF) -> void:
	var p: Dictionary = lay.get_path_by_id(path_id)
	var pts: PackedVector3Array = p["points"]
	var half: float = float(p["half_road"]) + float(p.get("sidewalk", 0.0)) + gap
	var acc: float = 0.0
	var next: float = from_m
	var k: int = 0
	for i: int in pts.size() - 1:
		var l: float = pts[i].distance_to(pts[i + 1])
		while next <= acc + l and next <= to_m:
			var at: Vector3 = pts[i].lerp(pts[i + 1], (next - acc) / l)
			var d: Vector3 = (pts[i + 1] - pts[i])
			d.y = 0.0
			d = d.normalized()
			var right: Vector3 = Vector3(-d.z, 0.0, d.x) * side
			var front: Vector3 = at + right * half
			var yaw: float = atan2(-right.x, -right.z)
			var c: Vector3 = front + right * size.y * 0.5
			var reach: float = maxf(absf(right.x) * size.y + absf(right.z) * size.x, 1.0) * 0.5
			var reach_z: float = maxf(absf(right.z) * size.y + absf(right.x) * size.x, 1.0) * 0.5
			var box: Rect2 = Rect2(c.x - reach, c.z - reach_z, reach * 2.0, reach_z * 2.0)
			if not is_taken(lay, box, 0.0):
				var o: Dictionary = {"position": Vector3(front.x, 0.0, front.z), "size": size}
				o.merge(options, true)
				lot(lay, "%s_%d" % [prefix, k], &"building", box, yaw, o)
				k += 1
			next += step
		acc += l


## A mission location at street level.
static func location(lay: DistrictLayout, id: String, at: Vector3, provided_by: String = "district") -> void:
	lay.locations.append({"id": StringName(id), "position": at, "provided_by": provided_by})


## A camera point (at least 4 m up; a pole is built unless options.pole = false).
static func camera(lay: DistrictLayout, id: String, at: Vector3, target: Vector3, options: Dictionary = {}) -> void:
	var d: Dictionary = {"id": StringName(id), "position": at, "target": target, "fov_deg": 62.0}
	d.merge(options, true)
	lay.cameras.append(d)


## A landmark built at runtime by LandmarkManager: the script (extends Landmark), front centre and yaw.
static func landmark(lay: DistrictLayout, id: String, script: String, at: Vector3, yaw: float = 0.0, options: Dictionary = {}) -> void:
	var d: Dictionary = {"id": StringName(id), "script": script, "position": at, "yaw": yaw, "district": lay.district_index}
	d.merge(options, true)
	lay.landmarks.append(d)


static func prop(lay: DistrictLayout, kind: StringName, at: Vector3, yaw: float = 0.0, scale: float = 1.0) -> void:
	lay.props.append({"kind": kind, "position": at, "yaw": yaw, "scale": scale})


static func fence(lay: DistrictLayout, kind: StringName, points: PackedVector3Array, height: float = 2.0) -> void:
	lay.fences.append({"kind": kind, "points": points, "height": height})


static func sign_board(lay: DistrictLayout, text_key: String, at: Vector3, yaw: float, size: Vector2, style: StringName = &"shop") -> void:
	lay.signs.append({"text_key": text_key, "position": at, "yaw": yaw, "size": size, "style": style})


## A hot spot (partA): a named place where crime gathers.
static func hot_spot(lay: DistrictLayout, id: String, name_key: String, at: Vector3) -> void:
	lay.hot_spots.append({"id": StringName(id), "name_key": name_key, "position": at})


## Lets another script add to the layout when it exists: `static func <method>(lay: DistrictLayout) -> void`. (The
## landmarks area keeps its lists in data/districts/landmarks_<district>.gd with apply_lots() and apply_locations().)
static func call_extra(lay: DistrictLayout, path: String, method: StringName) -> void:
	if not ResourceLoader.exists(path):
		return
	var script: GDScript = load(path) as GDScript
	if script != null and script.has_method(method):
		script.call(method, lay)


## Path of the landmark list of [param lay]'s district (data/districts/landmarks_<id>.gd; may not exist).
static func landmark_list_path(lay: DistrictLayout) -> String:
	return "res://data/districts/landmarks_%s.gd" % String(lay.district_id)
