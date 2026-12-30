class_name DistrictGenerator
extends RefCounted
## Turns a DistrictLayout into chunk scenes (world/chunks/chunk_x_y.tscn) and HLOD meshes
## (world/hlod/hlod_x_y_t<i>.res). Everything is built with the world kits (BuildingKit, StreetKit,
## PropKit, ElevatedTrainBuilder, WorldMeshBuilder), then merged per 250 m tile and per material
## (few draw calls). Materials are NOT saved: every surface is named with its WorldMaterials key and
## DistrictChunk puts the shared cached material back when the chunk enters the tree.
## Deterministic: the same layout seed gives the same chunks.

const TILES_PER_SIDE: int = 4
const CHUNK_DIR: String = "res://world/chunks/"
const MESH_DIR: String = "res://world/chunks/meshes/"
const HLOD_DIR: String = "res://world/hlod/"
const LAMP_SPACING_M: float = 30.0
## Materials of small building details (trims, sills, metal, fire escapes, awnings, ties): merged into a
## third mesh per tile that ends at DistrictChunk.DETAIL_VIEW_RATIO of the view distance.
const DETAIL_KEYS: Array[StringName] = [&"trim_stone", &"trim_dark", &"metal_dark", &"metal_grey", &"rail",
		&"door_wood", &"bulkhead", &"lamp_pole", &"awning_red", &"awning_green", &"awning_blue", &"awning_brown"]
const LAMP_CURB_OFFSET: float = 0.45
const DETAIL_SPACING_M: float = 23.0
const SIGN_CORNER_OFFSET: float = 1.2
const TOWER_FACADE: StringName = &"facade_stone_beige"
const WAREHOUSE_FACADE: StringName = &"facade_brick_dark"
const HLOD_GROUND_COLOR: Color = Color(0.32, 0.31, 0.3)
const HLOD_ROAD_COLOR: Color = Color(0.17, 0.17, 0.18)
const HLOD_KEY: StringName = &"roof"
const FACADE_HLOD_COLORS: Dictionary = {
	&"facade_brick_red": Color(0.48, 0.2, 0.16), &"facade_brick_brown": Color(0.4, 0.26, 0.19),
	&"facade_brick_dark": Color(0.27, 0.17, 0.15), &"facade_brick_orange": Color(0.56, 0.3, 0.18),
	&"facade_stone_beige": Color(0.62, 0.56, 0.46), &"facade_stone_grey": Color(0.5, 0.5, 0.5),
}


## Path of the scene of chunk [param coord].
static func chunk_scene_path(coord: Vector2i) -> String:
	return "%schunk_%d_%d.tscn" % [CHUNK_DIR, coord.x, coord.y]


## Path of HLOD tile [param tile] of chunk [param coord].
static func hlod_mesh_path(coord: Vector2i, tile: int) -> String:
	return "%shlod_%d_%d_t%d.res" % [HLOD_DIR, coord.x, coord.y, tile]


## Deterministic building plan of one chunk: one dictionary per lot whose centre is in the chunk,
## sorted by id. Same layout (and seed) -> same plan.
static func plan_chunk(lay: DistrictLayout, coord: Vector2i) -> Array[Dictionary]:
	var rect: Rect2 = lay.chunk_rect(coord)
	var out: Array[Dictionary] = []
	for lot: Dictionary in lay.lots:
		var r: Rect2 = lot["rect"]
		if not rect.has_point(r.get_center()):
			continue
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = hash("%d/%s" % [lay.seed, String(lot["id"])])
		var p: Dictionary = {"id": lot["id"], "kind": lot["kind"], "rect": r, "facing": lot["facing"]}
		if lot.has("landmark"):
			p["landmark"] = lot["landmark"]
		p["floors"] = rng.randi_range(int(lot.get("floors_min", 3)), maxi(int(lot.get("floors_max", 3)), int(lot.get("floors_min", 3))))
		p["facade"] = WorldMaterials.FACADE_KEYS[rng.randi() % 4]
		p["shop"] = rng.randf() < 0.75
		p["shop_open"] = rng.randf() < 0.65
		p["awning"] = WorldMaterials.AWNING_KEYS[rng.randi() % WorldMaterials.AWNING_KEYS.size()]
		p["has_awning"] = rng.randf() < 0.6
		p["fire_escape"] = rng.randf() < 0.45
		p["water_tank"] = rng.randf() < 0.45
		p["cornice"] = rng.randf() < 0.85
		p["random"] = rng.randf()
		p["floor_h"] = rng.randf_range(3.0, 3.4)
		p["ground_h"] = rng.randf_range(4.1, 4.6)
		p["win_w"] = rng.randf_range(0.34, 0.48)
		p["win_h"] = rng.randf_range(0.48, 0.58)
		out.append(p)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a["id"]) < String(b["id"]))
	return out


## BuildingKit spec for one plan entry (landmark kinds get their own look).
static func spec_for(p: Dictionary) -> BuildingKit.Spec:
	var r: Rect2 = p["rect"]
	var s: BuildingKit.Spec = BuildingKit.Spec.new()
	s.width = r.size.x
	s.depth = r.size.y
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
	s.shop_sign_keys = []
	match StringName(p["kind"]):
		&"grocery":
			s.has_shop = true
			s.shop_open = true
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
			s.facade_key = TOWER_FACADE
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


## Height of the roof of a plan entry (for collision and HLOD).
static func roof_height(p: Dictionary) -> float:
	var s: BuildingKit.Spec = spec_for(p)
	return s.ground_floor_height + float(maxi(s.floors - 1, 0)) * s.floor_height


## Transform of a building's local frame (front facade at z = 0 facing +Z) for its lot, chunk-local.
static func lot_transform(p: Dictionary, origin: Vector3) -> Transform3D:
	var r: Rect2 = p["rect"]
	var facing: float = float(p["facing"])
	var front_z: float = r.end.y if facing < 1.0 else r.position.y
	var pos: Vector3 = Vector3(r.get_center().x, 0.0, front_z) - origin
	return Transform3D(Basis(Vector3.UP, facing), pos)


## Builds chunk [param coord] as a node tree (not saved). [param save_meshes] writes the merged tile
## meshes to MESH_DIR and lets the scene refer to them.
static func build_chunk(lay: DistrictLayout, coord: Vector2i, save_meshes: bool) -> DistrictChunk:
	var origin: Vector3 = lay.chunk_origin(coord)
	var rect: Rect2 = lay.chunk_rect(coord)
	var raw: Node3D = Node3D.new()
	var flat: Node3D = Node3D.new()
	flat.name = "Flat"
	var solid: Node3D = Node3D.new()
	solid.name = "Solid"
	raw.add_child(flat)
	raw.add_child(solid)
	var root: DistrictChunk = DistrictChunk.new()
	root.name = "Chunk_%d_%d" % [coord.x, coord.y]
	root.coord = coord
	root.position = origin
	var col: WorldCollision = WorldCollision.new()
	col.name = "Collision"
	root.add_child(col)
	var half: float = lay.chunk_size * 0.5
	var ground_holder: Node3D = Node3D.new()
	ground_holder.position = Vector3(half, 0.0, half)
	flat.add_child(ground_holder)
	# The ground is open where a landmark or the station has a cellar.
	var holes: Array[Rect2] = ground_holes(lay, coord)
	if holes.is_empty():
		StreetKit.build_ground(ground_holder, Vector2(half, half))
		col.add_box(Vector3(half, -0.5, half), Vector3(lay.chunk_size, 1.0, lay.chunk_size))
	else:
		var gb: WorldMeshBuilder = WorldMeshBuilder.new()
		for piece: Rect2 in InteriorKit.cut_rect(rect, holes):
			var c: Vector2 = piece.get_center() - rect.position
			col.add_box(Vector3(c.x, -0.5, c.y), Vector3(piece.size.x, 1.0, piece.size.y))
			var h: Vector2 = piece.size * 0.5
			var g0: Vector3 = Vector3(c.x - half, -0.02, c.y - half)
			gb.add_quad_auto(&"ground", g0 + Vector3(-h.x, 0.0, -h.y), g0 + Vector3(h.x, 0.0, -h.y), g0 + Vector3(h.x, 0.0, h.y), g0 + Vector3(-h.x, 0.0, h.y), Vector3.UP)
		ground_holder.add_child(gb.commit_instance("Ground", false))
	var lamps: Array[Transform3D] = []
	var hydrants: Array[Transform3D] = []
	var cans: Array[Transform3D] = []
	_build_streets(lay, coord, rect, origin, flat, col, lamps, hydrants, cans, root)
	var plan: Array[Dictionary] = plan_chunk(lay, coord)
	for p: Dictionary in plan:
		if p.has("landmark"):
			# LandmarkManager puts the real place here; from far one sees its box and this slab.
			flat.add_child(_slab(p["rect"], holes, origin, 0.05, "LandmarkSlab"))
			continue
		_build_lot(p, origin, flat, solid, col, root, holes)
	for seg: Dictionary in lay.elevated:
		var a: Vector3 = seg["from"]
		var b: Vector3 = seg["to"]
		var mid: Vector3 = (a + b) * 0.5
		if rect.has_point(Vector2(mid.x, mid.z)):
			var line: Node3D = ElevatedTrainBuilder.build(a.distance_to(b), false, 0.0, "Elevated")
			line.position = mid - origin
			solid.add_child(line)
	# Locations and cameras of this chunk (markers; DistrictChunk registers them).
	for loc: Dictionary in lay.locations:
		var lp: Vector3 = loc["position"]
		if lay.chunk_of(lp) == coord:
			root.location_ids.append(loc["id"])
			root.location_positions.append(lp)
			root.location_owners.append(String(loc.get("provided_by", "district")))
	for cam: Dictionary in lay.cameras:
		var cp: Vector3 = cam["position"]
		if lay.chunk_of(cp) == coord:
			root.camera_ids.append(cam["id"])
			root.camera_transforms.append(lay.get_camera_transform(cam["id"]))
			# Pole under the camera.
			var mb: WorldMeshBuilder = WorldMeshBuilder.new()
			mb.add_cylinder(&"lamp_pole", Vector3(cp.x, 0.0, cp.z) - origin, 0.09, 0.07, cp.y - 0.2, 8)
			mb.add_box(&"metal_dark", Transform3D(Basis(Vector3.UP, lay.get_camera_yaw_pitch(cam["id"]).x / 57.29578),
					cp - origin), Vector3(0.22, 0.2, 0.42))
			solid.add_child(mb.commit_instance("CameraPole"))
	_merge(raw, root, coord, lay.chunk_size, save_meshes)
	raw.free()
	# MultiMesh instance data cannot be baked headless (the dummy renderer keeps no buffers), so the
	# chunk stores the transforms and builds its prop MultiMeshes when it enters the tree.
	root.lamp_transforms = lamps
	root.hydrant_transforms = hydrants
	root.can_transforms = cans
	return root


## World rectangles where chunk [param coord] must leave its ground and slabs open (cellars).
static func ground_holes(lay: DistrictLayout, coord: Vector2i) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var rect: Rect2 = lay.chunk_rect(coord)
	var all: Array[Rect2] = []
	for e: Dictionary in LandmarksSouthQuarter.ENTRIES:
		all.append_array(LandmarksSouthQuarter.world_holes(e))
	var st: Dictionary = lay.get_lot(&"lot_station")
	if not st.is_empty():
		for h: Rect2 in LandmarksSouthQuarter.STATION_HOLES:
			all.append(LandmarksSouthQuarter.turn_rect(lot_transform(st, Vector3.ZERO), h))
	for h2: Rect2 in all:
		if h2.intersects(rect):
			out.append(h2.intersection(rect))
	return out


## A thin paved box over [param r] (world) without the cellar holes.
static func _slab(r: Rect2, holes: Array[Rect2], origin: Vector3, y: float, node_name: String) -> MeshInstance3D:
	var mb: WorldMeshBuilder = WorldMeshBuilder.new()
	for piece: Rect2 in InteriorKit.cut_rect(r, holes):
		mb.add_box(&"sidewalk", Transform3D(Basis.IDENTITY, Vector3(piece.get_center().x, y * 0.5, piece.get_center().y) - origin), Vector3(piece.size.x, y, piece.size.y))
	return mb.commit_instance(node_name, false)


static func _clip(a: float, b: float, lo: float, hi: float) -> Vector2:
	return Vector2(maxf(a, lo), minf(b, hi))


static func _build_streets(lay: DistrictLayout, coord: Vector2i, rect: Rect2, origin: Vector3, flat: Node3D,
		col: WorldCollision, lamps: Array[Transform3D], hydrants: Array[Transform3D], cans: Array[Transform3D],
		root: DistrictChunk) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash("%d/streets/%d/%d" % [lay.seed, coord.x, coord.y])
	var crossings: Array[Vector3] = []
	for s: Dictionary in lay.streets:
		var axis: int = int(s["axis"])
		var c: float = float(s["coord"])
		var cross_lo: float = rect.position.y if axis == DistrictLayout.AXIS_X else rect.position.x
		var cross_hi: float = rect.end.y if axis == DistrictLayout.AXIS_X else rect.end.x
		if c < cross_lo or c >= cross_hi:
			continue
		var along_lo: float = rect.position.x if axis == DistrictLayout.AXIS_X else rect.position.y
		var along_hi: float = rect.end.x if axis == DistrictLayout.AXIS_X else rect.end.y
		var layout: StreetKit.Layout = StreetKit.Layout.new()
		layout.half_road = float(s["half_road"])
		layout.sidewalk_width = lay.sidewalk_width
		# Cut points: every crossing street of the other axis.
		var cuts: Array[float] = []
		for o: Dictionary in lay.streets:
			if int(o["axis"]) != axis and float(o["coord"]) > float(s["from"]) and float(o["coord"]) < float(s["to"]):
				cuts.append(float(o["coord"]))
		cuts.sort()
		var stops: Array[float] = [float(s["from"])]
		var hr: float = layout.half_road
		for k: float in cuts:
			stops.append(k - hr)
			stops.append(k + hr)
			if axis == DistrictLayout.AXIS_X and k >= along_lo and k < along_hi:
				crossings.append(Vector3(k, 0.0, c))
		stops.append(float(s["to"]))
		var i: int = 0
		while i + 1 < stops.size():
			var seg: Vector2 = _clip(stops[i], stops[i + 1], along_lo, along_hi)
			i += 2
			if seg.y - seg.x < 0.5:
				continue
			var side_c: float = c - (origin.z if axis == DistrictLayout.AXIS_X else origin.x)
			var a0: float = seg.x - (origin.x if axis == DistrictLayout.AXIS_X else origin.z)
			var a1: float = seg.y - (origin.x if axis == DistrictLayout.AXIS_X else origin.z)
			StreetKit.build_street(flat, axis, a0, a1, side_c, layout, "%s_%d" % [String(s["id"]), i])
			StreetKit.add_street_collision(col, axis, a0, a1, layout)
			# Street-side props: lamps both sides every 30 m, hydrants / cans now and then.
			var along: float = a0 + 8.0
			while along < a1 - 4.0:
				for side: float in [-1.0, 1.0]:
					var yaw: float = side * PI * 0.5 if axis == DistrictLayout.AXIS_X else (PI if side > 0.0 else 0.0)
					var lp: Vector3 = StreetKit.pos(axis, along + side * 4.0, side_c + side * (hr + LAMP_CURB_OFFSET),
							StreetKit.CURB_HEIGHT)
					lamps.append(Transform3D(Basis(Vector3.UP, yaw), lp))
					col.add_pole(lp, 0.15, PropKit.LAMP_HEIGHT)
				along += LAMP_SPACING_M
			along = a0 + 12.0
			while along < a1 - 6.0:
				var sd: float = -1.0 if rng.randf() < 0.5 else 1.0
				var dp: Vector3 = StreetKit.pos(axis, along, side_c + sd * (hr + 0.7), StreetKit.CURB_HEIGHT)
				if rng.randf() < 0.5:
					hydrants.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), dp))
				else:
					cans.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), dp))
				along += DETAIL_SPACING_M * rng.randf_range(0.7, 1.4)
	# Intersections (the one whose centre is in this chunk) and a street-name sign at one corner.
	for x: Vector3 in crossings:
		var st_x: Dictionary = {}
		var st_z: Dictionary = {}
		for s2: Dictionary in lay.streets:
			if int(s2["axis"]) == DistrictLayout.AXIS_X and is_equal_approx(float(s2["coord"]), x.z):
				st_x = s2
			elif int(s2["axis"]) == DistrictLayout.AXIS_Z and is_equal_approx(float(s2["coord"]), x.x):
				st_z = s2
		var lay_i: StreetKit.Layout = StreetKit.Layout.new()
		lay_i.half_road = float(st_x.get("half_road", 7.0))
		lay_i.sidewalk_width = lay.sidewalk_width
		StreetKit.build_intersection(flat, x - origin, lay_i)
		StreetKit.add_intersection_collision(col, x - origin, lay_i)
		var corner: float = lay_i.half_road + SIGN_CORNER_OFFSET
		root.sign_positions.append(x - origin + Vector3(corner, StreetKit.CURB_HEIGHT, corner))
		root.sign_keys.append(PackedStringArray([String(st_x.get("name_key", "")), String(st_z.get("name_key", ""))]))


static func _build_lot(p: Dictionary, origin: Vector3, flat: Node3D, solid: Node3D, col: WorldCollision,
		root: DistrictChunk, holes: Array[Rect2] = []) -> void:
	var kind: StringName = p["kind"]
	var r: Rect2 = p["rect"]
	var xf: Transform3D = lot_transform(p, origin)
	var center: Vector3 = Vector3(r.get_center().x, 0.0, r.get_center().y) - origin
	match kind:
		&"station":
			flat.add_child(_slab(r, holes, origin, 0.1, "StationLotSlab"))
			var lot: Node3D = Node3D.new()
			lot.name = "StationLot"
			lot.transform = xf
			lot.set_meta(&"lot_size", r.size)
			var anchor: Marker3D = Marker3D.new()
			anchor.name = "StationAnchor"
			lot.add_child(anchor)
			root.add_child(lot)
		&"yard":
			var yb: WorldMeshBuilder = WorldMeshBuilder.new()
			yb.add_box(&"sidewalk", Transform3D(Basis.IDENTITY, center + Vector3(0.0, 0.04, 0.0)),
					Vector3(r.size.x, 0.08, r.size.y))
			flat.add_child(yb.commit_instance("Yard", false))
			if r.size.x > 100.0:
				var tb: WorldMeshBuilder = WorldMeshBuilder.new()
				tb.add_cylinder(&"door_wood", center, 0.35, 0.28, 4.0, 8)
				tb.add_sphere(&"awning_green", center + Vector3(0.0, 5.5, 0.0), Vector3(3.4, 2.8, 3.4), 5, 8)
				for k: int in 4:
					var bx: Vector3 = center + Vector3(-30.0 + float(k) * 20.0, 0.25, 6.0)
					tb.add_box(&"door_wood", Transform3D(Basis.IDENTITY, bx), Vector3(1.8, 0.08, 0.5))
				solid.add_child(tb.commit_instance("YardTreeBenches"))
		&"court":
			_build_court(center, r, flat, solid)
		&"tunnel":
			_build_tunnel(center, r, solid, col)
		_:
			var b: Node3D = BuildingKit.build(spec_for(p), String(p["id"]))
			b.transform = xf
			solid.add_child(b)
			var h: float = roof_height(p)
			col.add_box(center + Vector3(0.0, h * 0.5, 0.0), Vector3(r.size.x, h, r.size.y))
			if kind == &"garage":
				var gb: WorldMeshBuilder = WorldMeshBuilder.new()
				gb.add_box(&"shutter", Transform3D(Basis.IDENTITY, Vector3(0.0, 1.7, 0.08)), Vector3(r.size.x * 0.6, 3.4, 0.1))
				var door: MeshInstance3D = gb.commit_instance("RollUpDoor")
				door.transform = xf
				solid.add_child(door)
			if kind == &"grocery":
				root.board_positions.append(xf * Vector3(0.0, (BuildingKit.SIGN_BOTTOM + BuildingKit.SIGN_TOP) * 0.5, 0.2))
				root.board_yaws.append(float(p["facing"]))
				root.board_keys.append("DISTRICT_SIGN_GROCERY")
				root.board_widths.append(r.size.x * 0.8)


static func _build_court(center: Vector3, r: Rect2, flat: Node3D, solid: Node3D) -> void:
	var mb: WorldMeshBuilder = WorldMeshBuilder.new()
	mb.add_box(&"asphalt", Transform3D(Basis.IDENTITY, center + Vector3(0.0, 0.03, 0.0)), Vector3(r.size.x, 0.06, r.size.y))
	var hx: float = r.size.x * 0.5 - 2.0
	var hz: float = r.size.y * 0.5 - 2.0
	for sz: float in [-1.0, 1.0]:
		mb.add_box(&"paint_white", Transform3D(Basis.IDENTITY, center + Vector3(0.0, 0.07, sz * hz)), Vector3(hx * 2.0, 0.01, 0.1))
	for sx: float in [-1.0, 0.0, 1.0]:
		mb.add_box(&"paint_white", Transform3D(Basis.IDENTITY, center + Vector3(sx * hx, 0.07, 0.0)), Vector3(0.1, 0.01, hz * 2.0))
	flat.add_child(mb.commit_instance("CourtFloor", false))
	var fb: WorldMeshBuilder = WorldMeshBuilder.new()
	var fx: float = r.size.x * 0.5
	var fz: float = r.size.y * 0.5
	for sz2: float in [-1.0, 1.0]:
		fb.add_box(&"metal_grey", Transform3D(Basis.IDENTITY, center + Vector3(0.0, 3.6, sz2 * fz)), Vector3(r.size.x, 0.06, 0.06))
	for sx2: float in [-1.0, 1.0]:
		fb.add_box(&"metal_grey", Transform3D(Basis.IDENTITY, center + Vector3(sx2 * fx, 3.6, 0.0)), Vector3(0.06, 0.06, r.size.y))
	var n: int = int(r.size.x / 3.0)
	for k: int in n + 1:
		for sz3: float in [-1.0, 1.0]:
			fb.add_cylinder(&"metal_grey", center + Vector3(-fx + float(k) * r.size.x / float(n), 0.0, sz3 * fz), 0.04, 0.04, 3.6, 6)
	var m: int = int(r.size.y / 3.0)
	for k2: int in m + 1:
		for sx3: float in [-1.0, 1.0]:
			fb.add_cylinder(&"metal_grey", center + Vector3(sx3 * fx, 0.0, -fz + float(k2) * r.size.y / float(m)), 0.04, 0.04, 3.6, 6)
	# Two hoops: post, board, ring.
	for sx4: float in [-1.0, 1.0]:
		var base: Vector3 = center + Vector3(sx4 * (hx + 1.0), 0.0, 0.0)
		fb.add_cylinder(&"metal_dark", base, 0.08, 0.08, 3.4, 8)
		fb.add_box(&"paint_white", Transform3D(Basis.IDENTITY, base + Vector3(-sx4 * 0.6, 3.3, 0.0)), Vector3(0.05, 1.05, 1.8))
		fb.add_cylinder(&"awning_red", base + Vector3(-sx4 * 0.95, 3.05, 0.0), 0.23, 0.23, 0.03, 10)
	solid.add_child(fb.commit_instance("CourtFence"))


static func _build_tunnel(center: Vector3, r: Rect2, solid: Node3D, col: WorldCollision) -> void:
	var mb: WorldMeshBuilder = WorldMeshBuilder.new()
	var front: float = center.z + r.size.y * 0.5
	var hw: float = 7.0
	for sx: float in [-1.0, 1.0]:
		mb.add_box(&"trim_stone", Transform3D(Basis.IDENTITY, Vector3(center.x + sx * (hw + 0.6), 3.5, center.z)),
				Vector3(1.2, 7.0, r.size.y))
		col.add_box(Vector3(center.x + sx * (hw + 0.6), 3.5, center.z), Vector3(1.2, 7.0, r.size.y))
	mb.add_box(&"trim_stone", Transform3D(Basis.IDENTITY, Vector3(center.x, 6.4, front - 1.0)), Vector3(hw * 2.0 + 2.4, 1.6, 2.0))
	mb.add_box(&"trim_dark", Transform3D(Basis.IDENTITY, Vector3(center.x, 3.0, front - 3.0)), Vector3(hw * 2.0, 5.8, 0.2))
	mb.add_box(&"asphalt", Transform3D(Basis.IDENTITY, Vector3(center.x, 0.02, center.z)), Vector3(hw * 2.0, 0.04, r.size.y))
	solid.add_child(mb.commit_instance("TunnelPortal"))


## Local transform of [param node] relative to [param ancestor] (works outside the scene tree).
static func _relative_xform(node: Node3D, ancestor: Node) -> Transform3D:
	var xf: Transform3D = node.transform
	var p: Node = node.get_parent()
	while p != null and p != ancestor:
		if p is Node3D:
			xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf


static func _collect(node: Node, raw: Node3D, is_solid: bool, groups: Dictionary, tile_size: float) -> void:
	for child: Node in node.get_children():
		var solid_here: bool = is_solid or child.name == &"Solid"
		if child is MeshInstance3D:
			var mi: MeshInstance3D = child
			if mi.mesh is ArrayMesh:
				var xf: Transform3D = _relative_xform(mi, raw)
				var c: Vector3 = xf * mi.mesh.get_aabb().get_center()
				var tx: int = clampi(floori(c.x / tile_size), 0, TILES_PER_SIDE - 1)
				var tz: int = clampi(floori(c.z / tile_size), 0, TILES_PER_SIDE - 1)
				var tile: int = tx + tz * TILES_PER_SIDE
				for s: int in mi.mesh.get_surface_count():
					var mat: Material = mi.get_active_material(s)
					var key: StringName = _material_key(mat)
					var flag: int = 0
					if solid_here:
						flag = 2 if DETAIL_KEYS.has(key) else 1
					var gk: String = "%d|%d|%s" % [tile, flag, String(key)]
					if not groups.has(gk):
						var st: SurfaceTool = SurfaceTool.new()
						st.begin(Mesh.PRIMITIVE_TRIANGLES)
						groups[gk] = st
					var stg: SurfaceTool = groups[gk]
					stg.append_from(mi.mesh, s, xf)
		_collect(child, raw, solid_here, groups, tile_size)


static func _material_key(mat: Material) -> StringName:
	for k: Variant in WorldMaterials._cache.keys():
		if WorldMaterials._cache[k] == mat:
			return StringName(k)
	return &"metal_grey"


static func _merge(raw: Node3D, root: DistrictChunk, coord: Vector2i, chunk_size: float, save_meshes: bool) -> void:
	var tile_size: float = chunk_size / float(TILES_PER_SIDE)
	var groups: Dictionary = {}
	_collect(raw, raw, false, groups, tile_size)
	var keys: Array = groups.keys()
	keys.sort()
	for tile: int in TILES_PER_SIDE * TILES_PER_SIDE:
		for solid_flag: int in [0, 1, 2]:
			var mesh: ArrayMesh = ArrayMesh.new()
			for gk: Variant in keys:
				var parts: PackedStringArray = String(gk).split("|")
				if int(parts[0]) != tile or int(parts[1]) != solid_flag:
					continue
				var st: SurfaceTool = groups[gk]
				st.commit(mesh)
				mesh.surface_set_name(mesh.get_surface_count() - 1, parts[2])
			if mesh.get_surface_count() == 0:
				continue
			var tag: String = ["flat", "solid", "detail"][solid_flag]
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.name = "Tile%d_%s" % [tile, tag]
			if save_meshes:
				var path: String = "%schunk_%d_%d_t%d_%s.res" % [MESH_DIR, coord.x, coord.y, tile, tag]
				ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
				mesh.take_over_path(path)
			mi.mesh = mesh
			if solid_flag == 0:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.set_meta(&"tile", tile)
			if solid_flag == 2:
				mi.set_meta(&"detail", true)
			root.add_child(mi)


## HLOD tile meshes of a chunk: one box per building lot (roof at its height), the ground and the
## streets as flat quads, vertex colours only (DistrictChunk.hlod_material()).
static func build_hlod(lay: DistrictLayout, coord: Vector2i) -> Array[ArrayMesh]:
	var origin: Vector3 = lay.chunk_origin(coord)
	var tile_size: float = lay.chunk_size / float(TILES_PER_SIDE)
	var builders: Array[WorldMeshBuilder] = []
	for t: int in TILES_PER_SIDE * TILES_PER_SIDE:
		var mb: WorldMeshBuilder = WorldMeshBuilder.new()
		var tx: int = t % TILES_PER_SIDE
		var tz: int = t / TILES_PER_SIDE
		var o: Vector3 = Vector3(float(tx) * tile_size, -0.05, float(tz) * tile_size)
		mb.add_quad_auto(HLOD_KEY, o, o + Vector3(tile_size, 0.0, 0.0), o + Vector3(tile_size, 0.0, tile_size),
				o + Vector3(0.0, 0.0, tile_size), Vector3.UP, HLOD_GROUND_COLOR)
		builders.append(mb)
	var rect: Rect2 = lay.chunk_rect(coord)
	for s: Dictionary in lay.streets:
		var r: Rect2 = lay.street_rect(s).intersection(rect)
		if r.has_area():
			_hlod_quad(builders, r, origin, tile_size, 0.0, HLOD_ROAD_COLOR)
	for e: Dictionary in LandmarksSouthQuarter.ENTRIES:
		if lay.chunk_of(e["position"]) != coord:
			continue
		for fb: Dictionary in Landmark.far_boxes_of(e):
			var fc: Vector3 = (fb["center"] as Vector3) - origin
			builders[_tile_of(fc, tile_size)].add_box(HLOD_KEY, Transform3D(Basis(Vector3.UP, float(e["yaw"])), fc), fb["size"] as Vector3,
					FACADE_HLOD_COLORS.get(fb["facade"], Color(0.45, 0.25, 0.2)))
	for p: Dictionary in plan_chunk(lay, coord):
		var kind: StringName = p["kind"]
		if p.has("landmark"):
			continue
		if kind == &"yard" or kind == &"court" or kind == &"tunnel":
			continue
		var r2: Rect2 = p["rect"]
		var h: float = 13.0 if kind == &"station" else roof_height(p) + 0.9
		var col: Color = FACADE_HLOD_COLORS.get(spec_for(p).facade_key, Color(0.45, 0.25, 0.2))
		var c: Vector3 = Vector3(r2.get_center().x, h * 0.5, r2.get_center().y) - origin
		var t2: int = _tile_of(c, tile_size)
		builders[t2].add_box(HLOD_KEY, Transform3D(Basis.IDENTITY, c), Vector3(r2.size.x, h, r2.size.y), col)
	var out: Array[ArrayMesh] = []
	for mb2: WorldMeshBuilder in builders:
		var m: ArrayMesh = mb2.commit()
		for k: int in m.get_surface_count():
			m.surface_set_material(k, null)
		out.append(m)
	return out


static func _tile_of(c: Vector3, tile_size: float) -> int:
	var tx: int = clampi(floori(c.x / tile_size), 0, TILES_PER_SIDE - 1)
	var tz: int = clampi(floori(c.z / tile_size), 0, TILES_PER_SIDE - 1)
	return tx + tz * TILES_PER_SIDE


static func _hlod_quad(builders: Array[WorldMeshBuilder], r: Rect2, origin: Vector3, tile_size: float, y: float,
		col: Color) -> void:
	# Split the street rectangle at tile borders so every piece goes to its own tile.
	var lo: Vector2 = r.position - Vector2(origin.x, origin.z)
	var hi: Vector2 = r.end - Vector2(origin.x, origin.z)
	for t: int in builders.size():
		var tx: float = float(t % TILES_PER_SIDE) * tile_size
		var tz: float = float(t / TILES_PER_SIDE) * tile_size
		var a: Vector2 = Vector2(maxf(lo.x, tx), maxf(lo.y, tz))
		var b: Vector2 = Vector2(minf(hi.x, tx + tile_size), minf(hi.y, tz + tile_size))
		if b.x - a.x <= 0.01 or b.y - a.y <= 0.01:
			continue
		builders[t].add_quad_auto(HLOD_KEY, Vector3(a.x, y, a.y), Vector3(b.x, y, a.y), Vector3(b.x, y, b.y),
				Vector3(a.x, y, b.y), Vector3.UP, col)
