class_name DistrictGenerator
extends RefCounted
## Turns the district layouts and the city frame into baked chunks (ChunkData) and far meshes. One chunk =
## ground or terrain + roads (RoadMesher, from the city's CityRoadNet) + street furniture + lots
## (CityBuildings, open land) + landmark slabs + fences, power lines, signs, camera poles + the pieces of the
## connecting world (FrameBuilder) + the district's custom builders. Deterministic: same layouts, same chunks.
## Run it with world/generator/district_build.gd.

const COURT_POST_M: float = 3.0
const HOUSING_FACADE: StringName = &"facade_stone_beige"
const WAREHOUSE_FACADE: StringName = &"facade_brick_dark"
const SLAB_H: float = 0.1
const LANDMARK_SLAB_H: float = 0.05
const STATION_SCRIPT: String = "res://world/landmarks/station_building.gd"
const FAR_GROUND: Color = Color(0.4, 0.4, 0.38, 0.0)
const TERRAIN_CELL_M: float = 10.0
const FAR_CELL_M: float = 41.6667
## Kinds of lots that are open land: ground key, height above the street.
const OPEN_KINDS: Dictionary[StringName, StringName] = {
	&"yard": &"sidewalk", &"grass": &"grass", &"park": &"grass", &"plaza": &"plaza", &"parking": &"asphalt_old",
	&"gravel": &"gravel", &"dirt": &"dirt", &"concrete": &"concrete", &"field_wheat": &"wheat", &"field_corn": &"corn",
	&"forest": &"dry_grass", &"sand": &"sand", &"planks": &"planks"}
const FAR_COLORS: Dictionary[StringName, Color] = {
	&"grass": Color(0.105, 0.14, 0.058, 0.0), &"wheat": Color(0.48, 0.36, 0.155, 0.0), &"corn": Color(0.16, 0.2, 0.07, 0.0),
	&"dry_grass": Color(0.26, 0.235, 0.12, 0.0), &"gravel": Color(0.48, 0.45, 0.39, 0.0), &"dirt": Color(0.38, 0.29, 0.19, 0.0),
	&"sand": Color(0.7, 0.62, 0.46, 0.0), &"rock": Color(0.46, 0.42, 0.35, 0.0), &"ground": Color(0.13, 0.125, 0.12, 0.0),
	&"concrete": Color(0.45, 0.45, 0.43, 0.0), &"plaza": Color(0.56, 0.52, 0.46, 0.0), &"sidewalk": Color(0.48, 0.47, 0.44, 0.0),
	&"asphalt_old": Color(0.17, 0.165, 0.16, 0.0), &"planks": Color(0.38, 0.31, 0.22, 0.0)}


# --- Lots (also used by the game world) --------------------------------------------------------------------------------

## Width along the street and depth of a lot (its rect turned to its facing).
static func lot_size(lot: Dictionary) -> Vector2:
	if lot.has("size"):
		return lot["size"]
	var r: Rect2 = lot["rect"]
	var f: float = absf(sin(float(lot.get("facing", 0.0))))
	return Vector2(r.size.y, r.size.x) if f > 0.7 else r.size


## Transform of a lot's local frame (front centre at the origin, front looking +Z, building toward -Z), relative
## to [param origin]. facing: 0 = the front looks south (+Z), PI = north, PI/2 = east (+X), -PI/2 = west.
static func lot_transform(lot: Dictionary, origin: Vector3) -> Transform3D:
	var facing: float = float(lot.get("facing", 0.0))
	var b: Basis = Basis(Vector3.UP, facing)
	if lot.has("position"):
		return Transform3D(b, (lot["position"] as Vector3) - origin)
	var r: Rect2 = lot["rect"]
	var c: Vector2 = r.get_center()
	var out: Vector3 = b * Vector3(0.0, 0.0, lot_size(lot).y * 0.5)
	return Transform3D(b, Vector3(c.x + out.x, 0.0, c.y + out.z) - origin)


## Deterministic building plan of one chunk: one dictionary per lot whose centre is in the chunk, sorted by id.
static func plan_chunk(lay: DistrictLayout, coord: Vector2i) -> Array[Dictionary]:
	var rect: Rect2 = lay.chunk_rect(coord)
	var out: Array[Dictionary] = []
	for lot: Dictionary in lay.lots:
		var c: Vector2 = (lot["rect"] as Rect2).get_center() if lot.has("rect") else Vector2((lot["position"] as Vector3).x, (lot["position"] as Vector3).z)
		if rect.has_point(c):
			out.append(plan_lot(lay, lot))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a["id"]) < String(b["id"]))
	return out


## Every choice of one lot resolved (style values, random picks from the layout's seed and the lot's id).
static func plan_lot(lay: DistrictLayout, lot: Dictionary) -> Dictionary:
	var style: Dictionary = DistrictStyle.get_style(StringName(str(lot.get("style", lay.style))))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash("%d/%s" % [lay.seed, String(lot["id"])])
	var p: Dictionary = lot.duplicate()
	var size: Vector2 = lot_size(lot)
	p["size"] = size
	p["facing"] = float(lot.get("facing", 0.0))
	p["kind"] = StringName(str(lot.get("kind", "building")))
	p["type"] = StringName(str(lot.get("type", style.get("type", &"walkup"))))
	var fl: Array = style.get("floors", [3, 6])
	var f0: int = int(lot.get("floors_min", fl[0]))
	var f1: int = int(lot.get("floors_max", maxi(int(fl[1]), f0)))
	var floors: int = rng.randi_range(f0, maxi(f0, f1))
	p["floors"] = int(lot.get("floors", floors))
	var facades: Array = style.get("facades", [&"facade_brick_red"])
	var pick: StringName = facades[rng.randi() % facades.size()]
	p["facade"] = StringName(str(lot.get("facade", pick)))
	p["shop"] = _share(rng, lot, style, "shop", 0.75)
	p["shop_open"] = rng.randf() < 0.65
	p["awning"] = WorldMaterials.AWNING_KEYS[rng.randi() % WorldMaterials.AWNING_KEYS.size()]
	p["has_awning"] = _share(rng, lot, style, "awning", 0.6)
	p["fire_escape"] = _share(rng, lot, style, "fire_escape", 0.45)
	p["water_tank"] = _share(rng, lot, style, "water_tank", 0.45)
	p["cornice"] = _share(rng, lot, style, "cornice", 0.85)
	p["random"] = rng.randf()
	var fh: Array = style.get("floor_h", [3.0, 3.4])
	p["floor_h"] = rng.randf_range(float(fh[0]), float(fh[1]))
	var gh: Array = style.get("ground_h", [4.1, 4.6])
	p["ground_h"] = rng.randf_range(float(gh[0]), float(gh[1]))
	p["win_w"] = rng.randf_range(0.34, 0.48)
	p["win_h"] = rng.randf_range(0.48, 0.58)
	if lot.has("floor_h"):
		p["floor_h"] = float(lot["floor_h"])
	if lot.has("ground_h"):
		p["ground_h"] = float(lot["ground_h"])
	p["graffiti"] = float(DistrictStyle.value(lot, style, "graffiti", 0.0))
	return p


## A share (0..1) or a fixed bool of the lot: true / false for this lot. Always draws one random number.
static func _share(rng: RandomNumberGenerator, lot: Dictionary, style: Dictionary, key: String, fallback: float) -> bool:
	var r: float = rng.randf()
	var v: Variant = DistrictStyle.value(lot, style, key, fallback)
	if v is bool:
		return v
	return r < float(v)


## BuildingKit spec for one plan entry (landmark-like kinds of the South Quarter get their own look).
static func spec_for(p: Dictionary) -> BuildingKit.Spec:
	var size: Vector2 = p["size"]
	var s: BuildingKit.Spec = BuildingKit.Spec.new()
	s.width = size.x
	s.depth = size.y
	s.floors = int(p["floors"])
	s.floor_height = float(p["floor_h"])
	s.ground_floor_height = float(p["ground_h"])
	s.facade_key = p["facade"]
	s.window_width = float(p["win_w"])
	s.window_height = float(p["win_h"])
	s.has_shop = bool(p["shop"])
	s.shop_open = bool(p["shop_open"])
	s.awning_key = p["awning"]
	s.has_awning = bool(p["has_awning"])
	s.has_fire_escape = s.floors >= 3 and bool(p["fire_escape"])
	s.has_water_tank = s.floors >= 4 and bool(p["water_tank"])
	s.has_cornice = bool(p["cornice"])
	s.random_value = float(p["random"])
	s.shop_threshold = fposmod(float(p["random"]) * 3.71, 1.0)
	s.shop_sign_keys = []
	match StringName(p["kind"]):
		&"grocery":
			s.has_shop = true
			s.shop_open = true
			s.shop_threshold = 0.0
			s.has_awning = true
			s.awning_key = &"awning_green"
		&"club":
			s.has_shop = false
			s.has_fire_escape = false
			s.facade_key = &"facade_brick_orange"
		&"tower":
			s.has_shop = false
			s.has_fire_escape = false
			s.has_water_tank = true
			s.facade_key = HOUSING_FACADE
		&"warehouse":
			s.has_shop = false
			s.has_fire_escape = false
			s.has_water_tank = false
			s.ground_floor_height = 5.6
			s.windowed_sides = false
			s.facade_key = WAREHOUSE_FACADE
		&"lookout":
			s.has_shop = false
			s.has_fire_escape = true
			s.has_water_tank = true
			s.facade_key = &"facade_brick_red"
		&"garage":
			s.has_shop = false
			s.has_fire_escape = false
			s.has_water_tank = false
			s.has_cornice = false
			s.ground_floor_height = 4.6
			s.facade_key = &"facade_brick_dark"
	return s


## Height of the roof of a walkup plan entry.
static func roof_height(p: Dictionary) -> float:
	var s: BuildingKit.Spec = spec_for(p)
	return s.ground_floor_height + float(maxi(s.floors - 1, 0)) * s.floor_height


# --- Chunks ------------------------------------------------------------------------------------------------------------

## Everything of chunk [param coord]. [param lay] = the layout that owns the chunk; [param net] = the city's roads;
## [param layouts] = all layouts by district index (for the street styles of roads that cross into this chunk).
static func build_context(lay: DistrictLayout, coord: Vector2i, net: CityRoadNet, layouts: Array[DistrictLayout]) -> ChunkContext:
	var ctx: ChunkContext = ChunkContext.new(coord, lay.chunk_size, lay.seed)
	ctx.data.district = lay.district_index
	WorldMeshBuilder.capture = true
	_ground(ctx, lay, net)
	RoadMesher.build(ctx, net)
	StreetFurniture.build(ctx, net, layouts)
	for p: Dictionary in plan_chunk(lay, coord):
		_lot(ctx, lay, p)
	for l: Dictionary in lay.landmarks:
		_landmark(ctx, lay, l)
	for pr: Dictionary in lay.props:
		var at: Vector3 = pr["position"]
		if ctx.owns(at):
			ctx.add_prop(pr["kind"], at, float(pr.get("yaw", 0.0)), float(pr.get("scale", 1.0)))
	for f: Dictionary in lay.fences:
		LandKit.fence(ctx, f)
	for pl: Dictionary in lay.power_lines:
		LandKit.power_line(ctx, pl["points"], float(pl.get("spacing", 34.0)))
	for s: Dictionary in lay.signs:
		if ctx.owns(s["position"]):
			ctx.add_board(str(s["text_key"]), s["position"], float(s.get("yaw", 0.0)), s.get("size", Vector2(3.0, 0.8)), StringName(str(s.get("style", "shop"))))
	_cameras(ctx, lay)
	_elevated(ctx, lay)
	WorldMeshBuilder.capture = true
	FrameBuilder.build_chunk(ctx, net)
	for c: Dictionary in lay.custom:
		if ctx.touches(c["rect"]):
			var script: GDScript = load(str(c["script"])) as GDScript
			if script != null:
				script.call(&"build_chunk", ctx, lay)
			else:
				push_error("DistrictGenerator: no custom builder at %s" % str(c["script"]))
	WorldMeshBuilder.capture = false
	return ctx


## Rectangles of [param area] left after cutting out [param holes].
static func cut_rects(area: Rect2, holes: Array[Rect2]) -> Array[Rect2]:
	var list: Array[Rect2] = [area]
	for h: Rect2 in holes:
		var next: Array[Rect2] = []
		for r: Rect2 in list:
			var x: Rect2 = r.intersection(h)
			if not x.has_area():
				next.append(r)
				continue
			if x.position.y > r.position.y:
				next.append(Rect2(r.position.x, r.position.y, r.size.x, x.position.y - r.position.y))
			if x.end.y < r.end.y:
				next.append(Rect2(r.position.x, x.end.y, r.size.x, r.end.y - x.end.y))
			if x.position.x > r.position.x:
				next.append(Rect2(r.position.x, x.position.y, x.position.x - r.position.x, x.size.y))
			if x.end.x < r.end.x:
				next.append(Rect2(x.end.x, x.position.y, r.end.x - x.end.x, x.size.y))
		list = next
	return list


## Where the ground (and the slab on it) stays open: cellars of landmarks and lots, whole lots with "hole": true. World
## rectangles.
static func cellar_holes(lay: DistrictLayout) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for l: Dictionary in lay.landmarks:
		if l.has("holes"):
			out.append_array(l["holes"] as Array)
		elif l.has("hole"):
			out.append(l["hole"])
		else:
			for h: Rect2 in _script_holes(str(l["script"])):
				out.append(_turn_rect(Transform3D(Basis(Vector3.UP, float(l.get("yaw", 0.0))), l["position"]), h))
	for lot: Dictionary in lay.lots:
		if bool(lot.get("hole", false)):
			out.append(lot["rect"])
		if lot.has("holes"):
			out.append_array(lot["holes"] as Array)
		elif lot.get("kind", &"") == &"station":
			for h2: Rect2 in _script_holes(STATION_SCRIPT):
				out.append(_turn_rect(lot_transform(lot, Vector3.ZERO), h2))
	return out


## Local rectangles a landmark script wants open (its optional `static func get_ground_holes() -> Array[Rect2]`).
static func _script_holes(path: String) -> Array[Rect2]:
	var script: GDScript = load(path) as GDScript if ResourceLoader.exists(path) else null
	var out: Array[Rect2] = []
	if script != null and script.has_method(&"get_ground_holes"):
		out.assign(script.call(&"get_ground_holes") as Array)
	return out


## A local x / z rectangle in the world (quarter turns).
static func _turn_rect(xf: Transform3D, r: Rect2) -> Rect2:
	var a: Vector3 = xf * Vector3(r.position.x, 0.0, r.position.y)
	var b: Vector3 = xf * Vector3(r.end.x, 0.0, r.end.y)
	return Rect2(Vector2(a.x, a.z), Vector2(b.x - a.x, b.z - a.z)).abs()


static func _ground(ctx: ChunkContext, lay: DistrictLayout, net: CityRoadNet) -> void:
	var holes: Array[Rect2] = CityFrame.ground_holes()
	holes.append_array(cellar_holes(lay))
	var key: StringName = lay.ground
	var far: Color = FAR_COLORS.get(key, FAR_GROUND)
	if not CityFrame.is_flat(ctx.rect):
		ctx.terrain = true
		LandKit.terrain(ctx, net, holes, key, float(lay.get_meta(&"terrain_cell", TERRAIN_CELL_M)))
		return
	for r: Rect2 in cut_rects(ctx.rect, holes):
		var y: float = -0.02
		# One quad per 125 m tile, so every tile culls on its own.
		for iz: int in ChunkData.TILES_PER_SIDE:
			for ix: int in ChunkData.TILES_PER_SIDE:
				var t: Rect2 = Rect2(ctx.rect.position + Vector2(ix, iz) * ChunkData.TILE_M, Vector2.ONE * ChunkData.TILE_M).intersection(r)
				if t.has_area():
					ctx.flat.add_quad_auto(key, Vector3(t.position.x, y, t.position.y), Vector3(t.end.x, y, t.position.y),
							Vector3(t.end.x, y, t.end.y), Vector3(t.position.x, y, t.end.y), Vector3.UP)
		# A finger's breadth wider than the piece: no seam between two chunks for a wheel's ray to slip through.
		ctx.col.add_box(Vector3(r.get_center().x, -0.5, r.get_center().y), Vector3(r.size.x + 0.04, 1.0, r.size.y + 0.04))
		ctx.far_rect(r, -0.06, far)


## A thin paved slab without the cellar holes.
static func _open_slab(ctx: ChunkContext, r: Rect2, key: StringName, h: float, holes: Array[Rect2]) -> void:
	for piece: Rect2 in cut_rects(r, holes):
		if piece.size.x > 0.05 and piece.size.y > 0.05:
			_slab(ctx, piece, key, h)


static func _slab(ctx: ChunkContext, r: Rect2, key: StringName, h: float) -> void:
	ctx.flat.add_quad_auto(key, Vector3(r.position.x, h, r.position.y), Vector3(r.end.x, h, r.position.y),
			Vector3(r.end.x, h, r.end.y), Vector3(r.position.x, h, r.end.y), Vector3.UP)
	for e: Array in [[Vector3(r.position.x, 0, r.position.y), Vector3(r.end.x, 0, r.position.y), Vector3.FORWARD],
			[Vector3(r.position.x, 0, r.end.y), Vector3(r.end.x, 0, r.end.y), Vector3.BACK],
			[Vector3(r.position.x, 0, r.position.y), Vector3(r.position.x, 0, r.end.y), Vector3.LEFT],
			[Vector3(r.end.x, 0, r.position.y), Vector3(r.end.x, 0, r.end.y), Vector3.RIGHT]]:
		ctx.flat.add_quad_auto(key, e[0], e[1], (e[1] as Vector3) + Vector3(0, h, 0), (e[0] as Vector3) + Vector3(0, h, 0), e[2])


static func _lot(ctx: ChunkContext, lay: DistrictLayout, p: Dictionary) -> void:
	var kind: StringName = p["kind"]
	if p.has("landmark") or kind == &"landmark":
		# LandmarkManager puts the real place here; from far one sees its box (_landmark) and this slab.
		_open_slab(ctx, p["rect"], StringName(str(p.get("ground", "sidewalk"))), LANDMARK_SLAB_H, cellar_holes(lay))
		return
	if OPEN_KINDS.has(kind):
		LandKit.open_lot(ctx, p, OPEN_KINDS[kind])
		return
	match kind:
		&"station":
			var r: Rect2 = p["rect"]
			_open_slab(ctx, r, &"sidewalk", SLAB_H, cellar_holes(lay))
			ctx.far_box(Vector3(r.get_center().x, 6.5, r.get_center().y), Vector3(r.size.x, 13.0, r.size.y), Color(0.42, 0.2, 0.15, 1.0))
			return
		&"court":
			_court(ctx, p["rect"])
			return
		&"reserved", &"tunnel":
			return
		&"containers":
			LandKit.containers(ctx, p)
			return
		&"tanks":
			LandKit.tanks(ctx, p)
			return
	var xf: Transform3D = lot_transform(p, Vector3.ZERO)
	_settle(p, xf)
	xf.origin.y = float(p["base_y"])
	CityBuildings.build(ctx, p, xf)
	var size: Vector2 = p["size"]
	if kind == &"garage":
		ctx.solid.add_box(&"shutter", xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.7, 0.08)), Vector3(size.x * 0.6, 3.4, 0.1))
	if kind == &"grocery":
		ctx.add_board("DISTRICT_SIGN_GROCERY", xf * Vector3(0.0, (BuildingKit.SIGN_BOTTOM + BuildingKit.SIGN_TOP) * 0.5, 0.2),
				float(p["facing"]), Vector2(size.x * 0.8, 0.62), &"grocery")
	if p.has("sign_key"):
		ctx.add_board(str(p["sign_key"]), xf * Vector3(0.0, float(p.get("sign_y", 3.5)), 0.24), float(p["facing"]),
				p.get("sign_size", Vector2(minf(size.x * 0.7, 6.0), 0.75)), StringName(str(p.get("sign_style", "shop"))))
	_graffiti(ctx, p, xf)


## Ground level of a lot on a slope: the building stands at the highest corner; plinth = down to the lowest.
static func _settle(p: Dictionary, xf: Transform3D) -> void:
	var size: Vector2 = p["size"]
	var lo: float = INF
	var hi: float = -INF
	for q: Vector3 in [Vector3(-size.x * 0.5, 0, 0), Vector3(size.x * 0.5, 0, 0), Vector3(-size.x * 0.5, 0, -size.y),
			Vector3(size.x * 0.5, 0, -size.y), Vector3(0, 0, -size.y * 0.5)]:
		var w: Vector3 = xf * q
		var h: float = CityPlan.ground_height(w.x, w.z)
		lo = minf(lo, h)
		hi = maxf(hi, h)
	p["base_y"] = float(p.get("base_y", hi))
	p["plinth"] = maxf(float(p["base_y"]) - lo, 0.0)


static func _graffiti(ctx: ChunkContext, p: Dictionary, xf: Transform3D) -> void:
	var share: float = float(p.get("graffiti", 0.0))
	if share <= 0.0:
		return
	var size: Vector2 = p["size"]
	for side: float in [-1.0, 1.0]:
		if ctx.rng.randf() > share * 0.6:
			continue
		var w: float = ctx.rng.randf_range(2.2, minf(size.y - 2.0, 6.0))
		var h: float = ctx.rng.randf_range(1.1, 2.0)
		var z: float = -ctx.rng.randf_range(w * 0.5 + 0.8, maxf(size.y - w * 0.5 - 0.8, w * 0.5 + 0.9))
		var at: Vector3 = xf * Vector3(side * (size.x * 0.5 + 0.03), 0.5 + h * 0.5, z)
		ctx.add_graffiti(at, float(p["facing"]) + side * PI * 0.5, w, h)
	if ctx.rng.randf() < share * 0.3:
		var at2: Vector3 = xf * Vector3(ctx.rng.randf_range(-0.3, 0.3) * size.x, 1.6, -size.y - 0.03)
		ctx.add_graffiti(at2, float(p["facing"]) + PI, 4.0, 1.7)


static func _landmark(ctx: ChunkContext, lay: DistrictLayout, l: Dictionary) -> void:
	var at: Vector3 = l["position"]
	var yaw: float = float(l.get("yaw", 0.0))
	var script: GDScript = load(str(l["script"])) as GDScript if ResourceLoader.exists(str(l["script"])) else null
	var size: Vector2 = l.get("size", Vector2(30.0, 30.0))
	var height: float = float(l.get("height", 8.0))
	if script != null:
		size = script.call(&"get_size")
		height = float(script.call(&"get_height"))
	var center: Vector3 = at + Basis(Vector3.UP, yaw) * Vector3(0.0, 0.0, -size.y * 0.5)
	if not ctx.owns(center):
		return
	if bool(l.get("slab", true)):
		var key: StringName = StringName(str(l.get("ground", "concrete")))
		var b: Basis = Basis(Vector3.UP, yaw)
		var h: Vector3 = Vector3(size.x * 0.5, 0.0, size.y * 0.5)
		if absf(sin(yaw * 2.0)) < 0.001:
			var turned: Rect2 = _turn_rect(Transform3D(b, at), Rect2(-h.x, -size.y, size.x, size.y))
			var y0: float = at.y
			for piece: Rect2 in cut_rects(turned, cellar_holes(lay)):
				if piece.size.x > 0.05 and piece.size.y > 0.05:
					var o: Vector3 = Vector3(piece.position.x, y0 + LANDMARK_SLAB_H, piece.position.y)
					ctx.flat.add_quad_auto(key, o, o + Vector3(piece.size.x, 0, 0), o + Vector3(piece.size.x, 0, piece.size.y), o + Vector3(0, 0, piece.size.y), Vector3.UP)
		else:
			var y: Vector3 = Vector3(0.0, LANDMARK_SLAB_H, 0.0)
			ctx.flat.add_quad_auto(key, center + b * Vector3(-h.x, 0, -h.z) + y, center + b * Vector3(h.x, 0, -h.z) + y,
					center + b * Vector3(h.x, 0, h.z) + y, center + b * Vector3(-h.x, 0, h.z) + y, Vector3.UP)
	# From far: the boxes the script describes, else one box of its size.
	var boxes: Array = script.call(&"get_far_boxes") if script != null and script.has_method(&"get_far_boxes") else []
	for fb: Dictionary in boxes:
		ctx.far_box(Transform3D(Basis(Vector3.UP, yaw), at) * (fb["center"] as Vector3), fb["size"], MaterialPalette.facade_far_color(StringName(str(fb.get("facade", "")))), yaw)
	if boxes.is_empty() and height > 0.5:
		ctx.far_box(center + Vector3(0.0, height * 0.5, 0.0), Vector3(size.x * 0.92, height, size.y * 0.92), l.get("far_color", Color(0.5, 0.48, 0.44, 1.0)), yaw)


static func _cameras(ctx: ChunkContext, lay: DistrictLayout) -> void:
	for cam: Dictionary in lay.cameras:
		var p: Vector3 = cam["position"]
		if not ctx.owns(p):
			continue
		ctx.data.camera_ids.append(cam["id"])
		ctx.data.camera_transforms.append(lay.get_camera_transform(cam["id"]))
		if bool(cam.get("pole", true)):
			var g: float = CityPlan.ground_height(p.x, p.z)
			ctx.solid.add_cylinder(&"lamp_pole", Vector3(p.x, g, p.z), 0.09, 0.07, p.y - g - 0.2, 8)
		ctx.solid.add_box(&"camera_body", Transform3D(Basis(Vector3.UP, deg_to_rad(lay.get_camera_yaw_pitch(cam["id"]).x)), p), Vector3(0.22, 0.2, 0.42))


static func _elevated(ctx: ChunkContext, lay: DistrictLayout) -> void:
	for seg: Dictionary in lay.elevated:
		var a: Vector3 = seg["from"]
		var b: Vector3 = seg["to"]
		var mid: Vector3 = (a + b) * 0.5
		if not ctx.owns(mid):
			continue
		var d: Vector3 = b - a
		var yaw: float = atan2(d.x, d.z)
		ctx.add_kit(func() -> Node3D: return ElevatedTrainBuilder.build(a.distance_to(b), false, 0.0, "Elevated"),
				Transform3D(Basis(Vector3.UP, yaw), mid), true)
		# Columns are solid.
		var length: float = a.distance_to(b)
		var n: int = int(length / ElevatedTrainBuilder.COLUMN_SPACING)
		for k: int in n + 1:
			for sx: float in [-1.0, 1.0]:
				var q: Vector3 = Transform3D(Basis(Vector3.UP, yaw), mid) * Vector3(sx * ElevatedTrainBuilder.TRACK_HALF_WIDTH, 0.0,
						-length * 0.5 + float(k) * ElevatedTrainBuilder.COLUMN_SPACING)
				ctx.col.add_box(q + Vector3(0.0, 4.0, 0.0), Vector3(0.6, 8.0, 0.6))
		ctx.far_box(mid + Vector3(0.0, 8.0, 0.0), Vector3(9.0, 1.6, length) if absf(d.z) > absf(d.x) else Vector3(length, 1.6, 9.0), Color(0.16, 0.28, 0.2, 0.0))


static func _court(ctx: ChunkContext, r: Rect2) -> void:
	var c: Vector3 = Vector3(r.get_center().x, 0.0, r.get_center().y)
	var hx: float = r.size.x * 0.5 - 2.0
	var hz: float = r.size.y * 0.5 - 2.0
	_slab(ctx, r, &"court_green", 0.04)
	_slab(ctx, Rect2(c.x - hx, c.z - hz, hx * 2.0, hz * 2.0), &"court_red", 0.05)
	for sz: float in [-1.0, 1.0]:
		_line(ctx, c + Vector3(-hx, 0.065, sz * hz), c + Vector3(hx, 0.065, sz * hz))
	for sx: float in [-1.0, 0.0, 1.0]:
		_line(ctx, c + Vector3(sx * hx, 0.065, -hz), c + Vector3(sx * hx, 0.065, hz))
	for sx2: float in [-1.0, 1.0]:
		# Key and three-point line of each half.
		var k0: float = sx2 * hx
		var k1: float = sx2 * (hx - 5.8)
		for z: float in [-1.8, 1.8]:
			_line(ctx, c + Vector3(k0, 0.065, z), c + Vector3(k1, 0.065, z))
		_line(ctx, c + Vector3(k1, 0.065, -1.8), c + Vector3(k1, 0.065, 1.8))
		var last: Vector3 = Vector3.INF
		for i: int in 13:
			var a: float = -PI * 0.5 + PI * float(i) / 12.0
			var q: Vector3 = c + Vector3(sx2 * (hx - 1.2 - cos(a) * 6.75), 0.065, sin(a) * 6.75)
			q.z = clampf(q.z, c.z - hz, c.z + hz)
			if last != Vector3.INF:
				_line(ctx, last, q)
			last = q
	# Hoops: post, arm, board, rim (the boys' game uses the east one: DistrictLife).
	for sx3: float in [-1.0, 1.0]:
		var base: Vector3 = c + Vector3(sx3 * (hx + 1.0), 0.0, 0.0)
		ctx.solid.add_cylinder(&"metal_dark", base, 0.1, 0.09, 3.6, 8)
		ctx.solid.add_box(&"barrier_white", Transform3D(Basis.IDENTITY, base + Vector3(-sx3 * 0.6, 3.45, 0.0)), Vector3(0.05, 1.05, 1.8))
		ctx.solid.add_box(&"paint_red", Transform3D(Basis.IDENTITY, base + Vector3(-sx3 * 0.632, 3.35, 0.0)), Vector3(0.02, 0.05, 0.6))
		ctx.solid.add_box(&"metal_dark", Transform3D(Basis.IDENTITY, base + Vector3(-sx3 * 0.3, 3.45, 0.0)), Vector3(0.6, 0.08, 0.08))
		ctx.solid.add_cylinder(&"container_orange", base + Vector3(-sx3 * 0.95, 3.05, 0.0), 0.23, 0.23, 0.03, 12)
		ctx.col.add_pole(base, 0.12, 3.6)
	# Fence with a gate gap on the street side (north).
	var x0: float = r.position.x
	var x1: float = r.end.x
	var z0: float = r.position.y
	var z1: float = r.end.y
	for e: Array in [[Vector3(x0, 0, z0), Vector3(c.x - 1.2, 0, z0)], [Vector3(c.x + 1.2, 0, z0), Vector3(x1, 0, z0)], [Vector3(x1, 0, z0), Vector3(x1, 0, z1)],
			[Vector3(x1, 0, z1), Vector3(x0, 0, z1)], [Vector3(x0, 0, z1), Vector3(x0, 0, z0)]]:
		LandKit.fence(ctx, {"kind": &"chain", "height": 3.6, "points": PackedVector3Array([e[0], e[1]])})


static func _line(ctx: ChunkContext, a: Vector3, b: Vector3) -> void:
	var d: Vector3 = (b - a).normalized()
	var s: Vector3 = Vector3(-d.z, 0.0, d.x) * 0.035
	ctx.flat.add_quad_auto(&"paint_white", a - s, b - s, b + s, a + s, Vector3.UP)
