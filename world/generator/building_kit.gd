class_name BuildingKit
extends RefCounted
## Modular American brick / stone buildings (2-6 floors): window grid (lit at night by the facade
## shader), stone trim, cornice, parapet, fire escapes, shop fronts with awnings and Hebrew signs,
## wooden water tanks. Each building becomes ONE MeshInstance3D (one surface per material).
## Local frame: the front facade is the plane z = 0 facing +Z, x from -width/2 to width/2,
## the building goes back to z = -depth, the ground is y = 0.

const PLAIN_WALL: Color = Color(0.5, 0.5, 0.0, 0.0)
const WINDOW_TOP_OFFSET: float = 0.2  # must match y0 in world_facade.gdshader
const CELL_WIDTH_TARGET: float = 3.1
const SHOP_GLASS_BOTTOM: float = 0.55
const SHOP_GLASS_TOP: float = 3.0
const SIGN_BOTTOM: float = 3.15
const SIGN_TOP: float = 3.85
const DOOR_WIDTH: float = 1.1
const DOOR_HEIGHT: float = 2.4
const FIRE_ESCAPE_DEPTH: float = 1.25
const RAIL_HEIGHT: float = 0.95
## Window air conditioners: share of upper front windows that have one, and the unit's size.
const AC_CHANCE: float = 0.1
const AC_SIZE: Vector3 = Vector3(0.62, 0.4, 0.52)
## Small balconies on buildings without a fire escape: share of upper front windows, depth.
const BALCONY_CHANCE: float = 0.12
const BALCONY_DEPTH: float = 0.85
const BALCONY_WALL_HEIGHT: float = 0.95
## Downpipe at one front corner (most buildings), with a hopper under the cornice.
const DOWNPIPE_CHANCE: float = 0.7
const DOWNPIPE_SIZE: float = 0.09


## Everything that describes one building. Fill it and call BuildingKit.build().
class Spec:
	var width: float = 14.0
	var depth: float = 16.0
	var floors: int = 4
	var floor_height: float = 3.2
	var ground_floor_height: float = 4.3
	var facade_key: StringName = &"facade_brick_red"
	var window_width: float = 0.42
	var window_height: float = 0.52
	var has_shop: bool = true
	var shop_open: bool = true
	var shop_sign_keys: Array[String] = []
	var awning_key: StringName = &"awning_red"
	var has_awning: bool = true
	var has_fire_escape: bool = true
	var fire_escape_column: int = 1
	var parapet_height: float = 0.9
	var has_cornice: bool = true
	var has_water_tank: bool = false
	var windowed_sides: bool = true
	var random_value: float = 0.5
	## City chunks only: the shop is open while the district's open share is above this (DistrictLook).
	var shop_threshold: float = 0.5
	## Sills, lintels and brackets on the front (off = fewer boxes, for plain modern buildings).
	var has_trim: bool = true


## Picks a varied spec from [param rng] for a lot of [param width] x [param depth].
static func random_spec(rng: RandomNumberGenerator, width: float, depth: float, min_floors: int,
		max_floors: int) -> Spec:
	var s: Spec = Spec.new()
	s.width = width
	s.depth = depth
	s.floors = rng.randi_range(min_floors, max_floors)
	s.floor_height = rng.randf_range(3.0, 3.4)
	s.ground_floor_height = rng.randf_range(4.1, 4.6)
	s.facade_key = WorldMaterials.FACADE_KEYS[rng.randi() % WorldMaterials.FACADE_KEYS.size()]
	s.window_width = rng.randf_range(0.34, 0.48)
	s.window_height = rng.randf_range(0.48, 0.58)
	s.has_shop = rng.randf() < 0.8
	s.shop_open = rng.randf() < 0.7
	s.awning_key = WorldMaterials.AWNING_KEYS[rng.randi() % WorldMaterials.AWNING_KEYS.size()]
	s.has_awning = rng.randf() < 0.65
	s.has_fire_escape = s.floors >= 3 and rng.randf() < 0.7
	s.has_cornice = rng.randf() < 0.85
	s.has_water_tank = s.floors >= 4 and rng.randf() < 0.45
	s.random_value = rng.randf()
	return s


## Builds the building node (mesh + sign viewports). [param name] names the node.
static func build(spec: Spec, node_name: String) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = node_name
	var mb: WorldMeshBuilder = WorldMeshBuilder.new()
	var w: float = spec.width
	var d: float = spec.depth
	var gf: float = spec.ground_floor_height
	var fh: float = spec.floor_height
	var upper: int = maxi(spec.floors - 1, 0)
	var top: float = gf + float(upper) * fh
	var cols: int = maxi(1, roundi(w / CELL_WIDTH_TARGET))
	var cell_w: float = w / float(cols)
	var wcol: Color = Color(spec.window_width, spec.window_height, 1.0, spec.random_value)
	var hw: float = w * 0.5

	# Front upper facade (windowed).
	if upper > 0:
		_wall(mb, spec.facade_key, Vector3(-hw, gf, 0.0), Vector3(hw, gf, 0.0), top - gf, Vector3.BACK,
				float(cols), float(upper), wcol)
	# Sides and back.
	var side_cols: float = float(maxi(1, roundi(d / 3.6)))
	var side_color: Color = wcol if spec.windowed_sides else Color(0.5, 0.5, 0.0, spec.random_value)
	_wall(mb, spec.facade_key, Vector3(hw, 0.0, 0.0), Vector3(hw, 0.0, -d), gf, Vector3.RIGHT, 1.0, 1.0, PLAIN_WALL)
	_wall(mb, spec.facade_key, Vector3(-hw, 0.0, -d), Vector3(-hw, 0.0, 0.0), gf, Vector3.LEFT, 1.0, 1.0, PLAIN_WALL)
	_wall(mb, spec.facade_key, Vector3(hw, 0.0, -d), Vector3(-hw, 0.0, -d), gf, Vector3.FORWARD, 1.0, 1.0, PLAIN_WALL)
	if upper > 0:
		_wall(mb, spec.facade_key, Vector3(hw, gf, 0.0), Vector3(hw, gf, -d), top - gf, Vector3.RIGHT,
				side_cols, float(upper), side_color)
		_wall(mb, spec.facade_key, Vector3(-hw, gf, -d), Vector3(-hw, gf, 0.0), top - gf, Vector3.LEFT,
				side_cols, float(upper), side_color)
		_wall(mb, spec.facade_key, Vector3(hw, gf, -d), Vector3(-hw, gf, -d), top - gf, Vector3.FORWARD,
				float(cols), float(upper), wcol)
	# Roof and parapet.
	mb.add_quad_auto(&"roof", Vector3(-hw, top, 0.0), Vector3(hw, top, 0.0), Vector3(hw, top, -d),
			Vector3(-hw, top, -d), Vector3.UP)
	var ph: float = spec.parapet_height
	var pt: float = 0.3
	var plain: Color = Color(0.5, 0.5, 0.0, spec.random_value)
	mb.add_box(spec.facade_key, _at(Vector3(0.0, top + ph * 0.5, -pt * 0.5)), Vector3(w, ph, pt), plain)
	mb.add_box(spec.facade_key, _at(Vector3(0.0, top + ph * 0.5, -d + pt * 0.5)), Vector3(w, ph, pt), plain)
	mb.add_box(spec.facade_key, _at(Vector3(-hw + pt * 0.5, top + ph * 0.5, -d * 0.5)), Vector3(pt, ph, d), plain)
	mb.add_box(spec.facade_key, _at(Vector3(hw - pt * 0.5, top + ph * 0.5, -d * 0.5)), Vector3(pt, ph, d), plain)
	mb.add_box(&"trim_stone", _at(Vector3(0.0, top + ph + 0.05, -pt * 0.5)), Vector3(w + 0.1, 0.1, pt + 0.12))
	# Cornice and belt course.
	if spec.has_cornice:
		mb.add_box(&"trim_dark" if spec.random_value > 0.5 else &"trim_stone",
				_at(Vector3(0.0, top - 0.25, 0.22)), Vector3(w + 0.5, 0.5, 0.45))
		var brackets: int = cols * 2 + 1
		for k: int in brackets:
			var bx: float = -hw + w * float(k) / float(brackets - 1)
			mb.add_box(&"trim_stone", _at(Vector3(bx, top - 0.7, 0.1)), Vector3(0.18, 0.4, 0.22))
	if upper > 0:
		mb.add_box(&"trim_stone", _at(Vector3(0.0, gf + 0.1, 0.06)), Vector3(w + 0.1, 0.22, 0.14))
	# Sills and lintels on the front windows.
	for f: int in (upper if spec.has_trim else 0):
		for k: int in cols:
			var cx: float = -hw + (float(k) + 0.5) * cell_w
			var ww: float = cell_w * spec.window_width
			var y_sill: float = gf + (float(f) + WINDOW_TOP_OFFSET) * fh
			var y_lintel: float = y_sill + spec.window_height * fh
			mb.add_box(&"trim_stone", _at(Vector3(cx, y_sill - 0.05, 0.07)), Vector3(ww + 0.3, 0.1, 0.16))
			mb.add_box(&"trim_stone", _at(Vector3(cx, y_lintel + 0.12, 0.04)), Vector3(ww + 0.36, 0.22, 0.1))
	_window_units(mb, spec, cols, cell_w, upper)
	if not (spec.has_fire_escape and upper >= 2):
		_balconies(mb, spec, cols, cell_w, upper)
	if _hash01(spec.random_value, -1, -1) < DOWNPIPE_CHANCE:
		var px: float = (hw - 0.14) * (1.0 if spec.random_value > 0.5 else -1.0)
		mb.add_box(&"metal_dark", _at(Vector3(px, top * 0.5, 0.07)), Vector3(DOWNPIPE_SIZE, top, DOWNPIPE_SIZE))
		mb.add_box(&"metal_dark", _at(Vector3(px, top - 0.9, 0.09)), Vector3(0.2, 0.22, 0.16))
		mb.add_box(&"metal_dark", _at(Vector3(px, 0.12, 0.16)), Vector3(0.14, 0.08, 0.26))
	# Ground floor.
	if spec.has_shop:
		_shop_front(mb, spec, root)
	else:
		_residential_ground(mb, spec, cols, cell_w)
	if spec.has_fire_escape and upper >= 2:
		_fire_escape(mb, spec, cols, cell_w)
	if spec.has_water_tank:
		_water_tank(mb, Vector3(hw * 0.35, top, -d * 0.6))
	# Roof clutter: stair bulkhead and a chimney.
	mb.add_box(spec.facade_key, _at(Vector3(-hw * 0.4, top + 1.2, -d * 0.45)), Vector3(3.0, 2.4, 3.5), plain)
	mb.add_box(&"roof", _at(Vector3(-hw * 0.4, top + 2.45, -d * 0.45)), Vector3(3.3, 0.1, 3.8))
	mb.add_box(&"metal_grey", _at(Vector3(hw * 0.6, top + 0.5, -d * 0.25)), Vector3(1.4, 1.0, 1.0))
	var mi: MeshInstance3D = mb.commit_instance("Mesh")
	root.add_child(mi)
	return root


## Deterministic 0..1 value for window (floor [param f], column [param k]) of a building.
static func _hash01(seed_value: float, f: int, k: int) -> float:
	return fposmod(sin(float(f) * 12.9898 + float(k) * 78.233 + seed_value * 437.585) * 43758.5453, 1.0)


## Window air conditioners on some upper front windows (not behind the fire escape).
static func _window_units(mb: WorldMeshBuilder, spec: Spec, cols: int, cell_w: float, upper: int) -> void:
	var hw: float = spec.width * 0.5
	var fe0: int = clampi(spec.fire_escape_column, 0, maxi(cols - 2, 0))
	var fe1: int = fe0 + (2 if cols >= 2 else 1)
	var escape: bool = spec.has_fire_escape and upper >= 2
	for f: int in upper:
		for k: int in cols:
			if escape and k >= fe0 and k < fe1:
				continue
			if _hash01(spec.random_value, f, k) >= AC_CHANCE:
				continue
			var cx: float = -hw + (float(k) + 0.5) * cell_w
			var ww: float = cell_w * spec.window_width
			var y_sill: float = spec.ground_floor_height + (float(f) + WINDOW_TOP_OFFSET) * spec.floor_height
			var size: Vector3 = Vector3(minf(AC_SIZE.x, ww * 0.9), AC_SIZE.y, AC_SIZE.z)
			mb.add_box(&"metal_grey", _at(Vector3(cx, y_sill + size.y * 0.5 + 0.02, size.z * 0.5 - 0.12)), size,
					Color.WHITE, false)
			mb.add_box(&"metal_dark", _at(Vector3(cx, y_sill - 0.06, size.z * 0.5 - 0.05)),
					Vector3(size.x * 0.8, 0.04, size.z * 0.8))


## Small balconies (stone slab, solid metal front and sides) under some upper front windows.
static func _balconies(mb: WorldMeshBuilder, spec: Spec, cols: int, cell_w: float, upper: int) -> void:
	var hw: float = spec.width * 0.5
	for f: int in range(1, upper):
		for k: int in cols:
			if _hash01(spec.random_value + 0.37, f, k) >= BALCONY_CHANCE:
				continue
			var cx: float = -hw + (float(k) + 0.5) * cell_w
			var bw: float = minf(cell_w * 0.78, cell_w * spec.window_width + 1.0)
			var y: float = spec.ground_floor_height + float(f) * spec.floor_height + 0.02
			var d: float = BALCONY_DEPTH
			mb.add_box(&"trim_stone", _at(Vector3(cx, y, d * 0.5)), Vector3(bw + 0.1, 0.16, d), Color.WHITE, false)
			var wy: float = y + 0.08 + BALCONY_WALL_HEIGHT * 0.5
			mb.add_box(&"metal_dark", _at(Vector3(cx, wy, d - 0.03)), Vector3(bw, BALCONY_WALL_HEIGHT, 0.04))
			for side: float in [-1.0, 1.0]:
				mb.add_box(&"metal_dark", _at(Vector3(cx + side * (bw * 0.5 - 0.02), wy, d * 0.5)),
						Vector3(0.04, BALCONY_WALL_HEIGHT, d))


## Box transform helper (translation only).
static func _at(p: Vector3) -> Transform3D:
	return Transform3D(Basis.IDENTITY, p)


## A wall quad from [param a] to [param b] (bottom edge) going up [param height], facing [param normal].
static func _wall(mb: WorldMeshBuilder, key: StringName, a: Vector3, b: Vector3, height: float,
		normal: Vector3, cols: float, rows: float, color: Color) -> void:
	var up: Vector3 = Vector3(0.0, height, 0.0)
	var length: float = a.distance_to(b)
	var uvs: PackedVector2Array = PackedVector2Array([Vector2(0.0, 0.0), Vector2(cols, 0.0),
			Vector2(cols, rows), Vector2(0.0, rows)])
	var u0: float = a.x + a.z
	var uv2s: PackedVector2Array = PackedVector2Array([Vector2(u0, a.y), Vector2(u0 + length, a.y),
			Vector2(u0 + length, a.y + height), Vector2(u0, a.y + height)])
	mb.add_quad(key, a, b, b + up, a + up, normal, uvs, uv2s, color)


static func _shop_front(mb: WorldMeshBuilder, spec: Spec, root: Node3D) -> void:
	var w: float = spec.width
	var hw: float = w * 0.5
	var gf: float = spec.ground_floor_height
	var plain: Color = Color(0.5, 0.5, 0.0, spec.random_value)
	var pil: float = 0.55
	# Wall above the shop units (between sign and belt course).
	_wall(mb, spec.facade_key, Vector3(-hw, SIGN_TOP, 0.0), Vector3(hw, SIGN_TOP, 0.0), gf - SIGN_TOP,
			Vector3.BACK, 1.0, 1.0, plain)
	var units: int = 2 if w > 15.0 else 1
	var unit_w: float = (w - pil * float(units + 1)) / float(units)
	for u: int in units + 1:
		var px: float = -hw + pil * 0.5 + float(u) * (unit_w + pil)
		mb.add_box(&"trim_stone", _at(Vector3(px, SIGN_TOP * 0.5, 0.06)), Vector3(pil, SIGN_TOP, 0.12))
	for u: int in units:
		var x0: float = -hw + pil + float(u) * (unit_w + pil)
		var x1: float = x0 + unit_w
		var door_left: bool = (u + int(spec.random_value * 10.0)) % 2 == 0
		var dx0: float = x0 if door_left else x1 - DOOR_WIDTH
		var gx0: float = x0 + DOOR_WIDTH if door_left else x0
		var gx1: float = x1 if door_left else x1 - DOOR_WIDTH
		var glass_key: StringName = &"shop_glass_lit" if spec.shop_open else &"shutter"
		var glass_color: Color = Color.WHITE
		if WorldMeshBuilder.capture:
			# Merged chunks: one shop material draws the window or the shutter, by the hour and the crime.
			glass_key = &"shop_glass_lit"
			glass_color = Color(spec.shop_threshold, fposmod(spec.random_value * 7.3 + float(u) * 0.37, 1.0), 0.0)
		# Bulkhead under the display window, display glass, door.
		mb.add_box(&"bulkhead", _at(Vector3((gx0 + gx1) * 0.5, SHOP_GLASS_BOTTOM * 0.5, 0.0)),
				Vector3(gx1 - gx0, SHOP_GLASS_BOTTOM, 0.12))
		mb.add_quad_auto(glass_key, Vector3(gx0, SHOP_GLASS_BOTTOM, -0.02), Vector3(gx1, SHOP_GLASS_BOTTOM, -0.02),
				Vector3(gx1, SHOP_GLASS_TOP, -0.02), Vector3(gx0, SHOP_GLASS_TOP, -0.02), Vector3.BACK, glass_color)
		mb.add_box(&"metal_dark", _at(Vector3((gx0 + gx1) * 0.5, SHOP_GLASS_TOP + 0.04, 0.0)),
				Vector3(gx1 - gx0, 0.08, 0.1))
		mb.add_quad_auto(&"shop_glass_lit" if spec.shop_open or WorldMeshBuilder.capture else &"door_wood",
				Vector3(dx0 + 0.08, 0.0, -0.03), Vector3(dx0 + DOOR_WIDTH - 0.08, 0.0, -0.03),
				Vector3(dx0 + DOOR_WIDTH - 0.08, DOOR_HEIGHT, -0.03), Vector3(dx0 + 0.08, DOOR_HEIGHT, -0.03), Vector3.BACK, glass_color)
		mb.add_box(&"door_wood", _at(Vector3(dx0 + DOOR_WIDTH * 0.5, DOOR_HEIGHT + 0.06, 0.0)),
				Vector3(DOOR_WIDTH, 0.12, 0.1))
		# Wall between door top and the glass top line, above the door.
		_wall(mb, spec.facade_key, Vector3(dx0, DOOR_HEIGHT + 0.12, 0.0), Vector3(dx0 + DOOR_WIDTH, DOOR_HEIGHT + 0.12, 0.0),
				SIGN_BOTTOM - DOOR_HEIGHT - 0.12, Vector3.BACK, 1.0, 1.0, plain)
		_wall(mb, spec.facade_key, Vector3(gx0, SHOP_GLASS_TOP, 0.0), Vector3(gx1, SHOP_GLASS_TOP, 0.0),
				SIGN_BOTTOM - SHOP_GLASS_TOP, Vector3.BACK, 1.0, 1.0, plain)
		# Sign board with the shop name.
		mb.add_box(&"sign_board", _at(Vector3((x0 + x1) * 0.5, (SIGN_BOTTOM + SIGN_TOP) * 0.5, 0.06)),
				Vector3(unit_w, SIGN_TOP - SIGN_BOTTOM, 0.12))
		if u < spec.shop_sign_keys.size() and spec.shop_sign_keys[u] != "":
			var sign_w: float = minf(unit_w - 0.3, 6.5)
			var sign_h: float = (SIGN_TOP - SIGN_BOTTOM) - 0.12
			var px_size: Vector2i = Vector2i(roundi(sign_w * WorldSignFactory.SIGN_PIXELS_PER_METER),
					roundi(sign_h * WorldSignFactory.SIGN_PIXELS_PER_METER))
			var fg: Color = Color(1.0, 0.86, 0.45) if spec.random_value > 0.5 else Color(0.95, 0.95, 0.92)
			var tex: Texture2D = WorldSignFactory.make_text_texture(root, spec.shop_sign_keys[u], px_size,
					Color(0.06, 0.07, 0.09), fg, roundi(float(px_size.y) * 0.62))
			var quad: MeshInstance3D = WorldSignFactory.make_sign_quad(tex, Vector2(sign_w, sign_h), 1.6, 0.15)
			quad.position = Vector3((x0 + x1) * 0.5, (SIGN_BOTTOM + SIGN_TOP) * 0.5, 0.125)
			quad.name = "ShopSign%d" % u
			root.add_child(quad)
		if spec.has_awning:
			_awning(mb, spec.awning_key, x0 + 0.1, x1 - 0.1, SHOP_GLASS_TOP + 0.1)
	# Back wall of the shop (behind the glass) so the interior is not see-through.
	_wall(mb, spec.facade_key, Vector3(-hw, 0.0, -0.6), Vector3(hw, 0.0, -0.6), SIGN_BOTTOM,
			Vector3.BACK, 1.0, 1.0, plain)


static func _awning(mb: WorldMeshBuilder, key: StringName, x0: float, x1: float, y: float) -> void:
	var out: float = 1.5
	var drop: float = 0.65
	var a: Vector3 = Vector3(x0, y, 0.05)
	var b: Vector3 = Vector3(x1, y, 0.05)
	var c: Vector3 = Vector3(x1, y - drop, out)
	var d: Vector3 = Vector3(x0, y - drop, out)
	var n: Vector3 = (Vector3(0.0, out, drop)).normalized()
	var uvs: PackedVector2Array = PackedVector2Array([Vector2(x0, 0), Vector2(x1, 0), Vector2(x1, 1), Vector2(x0, 1)])
	mb.add_quad(key, a, b, c, d, n, uvs, uvs)
	# Valance (front flap) and side cheeks.
	var v0: Vector3 = Vector3(x0, y - drop - 0.3, out)
	var v1: Vector3 = Vector3(x1, y - drop - 0.3, out)
	mb.add_quad(key, d, c, v1, v0, Vector3.BACK, uvs, uvs)
	var suv: PackedVector2Array = PackedVector2Array([Vector2(0, 0), Vector2(0.4, 0), Vector2(0.4, 1), Vector2(0, 1)])
	mb.add_quad(key, Vector3(x0, y, 0.05), d, v0, Vector3(x0, y - drop - 0.3, 0.05) + Vector3(0, 0.3, 0), Vector3.LEFT, suv, suv)
	mb.add_quad(key, Vector3(x1, y, 0.05), c, v1, Vector3(x1, y - drop - 0.3, 0.05) + Vector3(0, 0.3, 0), Vector3.RIGHT, suv, suv)


static func _residential_ground(mb: WorldMeshBuilder, spec: Spec, cols: int, cell_w: float) -> void:
	var w: float = spec.width
	var hw: float = w * 0.5
	var gf: float = spec.ground_floor_height
	var plain: Color = Color(0.5, 0.5, 0.0, spec.random_value)
	var door_col: int = floori(float(cols) * 0.5)
	var wcol: Color = Color(spec.window_width, spec.window_height * 0.85, 1.0, spec.random_value)
	var dx0: float = -hw + float(door_col) * cell_w
	var dx1: float = dx0 + cell_w
	if door_col > 0:
		_wall(mb, spec.facade_key, Vector3(-hw, 0.0, 0.0), Vector3(dx0, 0.0, 0.0), gf, Vector3.BACK,
				float(door_col), 1.0, wcol)
	if dx1 < hw - 0.01:
		_wall(mb, spec.facade_key, Vector3(dx1, 0.0, 0.0), Vector3(hw, 0.0, 0.0), gf, Vector3.BACK,
				float(cols - door_col - 1), 1.0, wcol)
	# Door bay: stone surround, door, steps.
	var cx: float = (dx0 + dx1) * 0.5
	_wall(mb, spec.facade_key, Vector3(dx0, 0.0, 0.0), Vector3(dx1, 0.0, 0.0), gf, Vector3.BACK, 1.0, 1.0, plain)
	mb.add_box(&"trim_stone", _at(Vector3(cx, 1.55, 0.08)), Vector3(1.9, 3.1, 0.14))
	mb.add_box(&"door_wood", _at(Vector3(cx, 1.45, 0.12)), Vector3(1.3, 2.6, 0.1))
	mb.add_box(&"shop_glass_lit", _at(Vector3(cx, 2.95, 0.16)), Vector3(1.2, 0.3, 0.04))
	for k: int in 3:
		mb.add_box(&"trim_stone", _at(Vector3(cx, 0.09 + 0.18 * float(k), 0.25 + 0.3 * float(2 - k) * 0.5)),
				Vector3(2.2, 0.18, 0.6 + 0.3 * float(2 - k)), Color.WHITE, false)


static func _fire_escape(mb: WorldMeshBuilder, spec: Spec, cols: int, cell_w: float) -> void:
	var hw: float = spec.width * 0.5
	var c0: int = clampi(spec.fire_escape_column, 0, maxi(cols - 2, 0))
	var span: int = 2 if cols >= 2 else 1
	var x0: float = -hw + float(c0) * cell_w + 0.2
	var x1: float = -hw + float(c0 + span) * cell_w - 0.2
	var z: float = FIRE_ESCAPE_DEPTH
	var upper: int = spec.floors - 1
	var key: StringName = &"metal_dark"
	var prev_y: float = -1.0
	for f: int in upper:
		var y: float = spec.ground_floor_height + float(f) * spec.floor_height + 0.05
		var cx: float = (x0 + x1) * 0.5
		var len_x: float = x1 - x0
		mb.add_box(key, _at(Vector3(cx, y, z * 0.5 + 0.05)), Vector3(len_x, 0.06, z), Color.WHITE, false)
		# Railings: top rail, mid rail, posts.
		mb.add_box(key, _at(Vector3(cx, y + RAIL_HEIGHT, z + 0.03)), Vector3(len_x, 0.05, 0.05))
		mb.add_box(key, _at(Vector3(cx, y + RAIL_HEIGHT * 0.5, z + 0.03)), Vector3(len_x, 0.03, 0.03))
		for side: float in [x0, x1]:
			mb.add_box(key, _at(Vector3(side, y + RAIL_HEIGHT, z * 0.5 + 0.05)), Vector3(0.05, 0.05, z))
		var posts: int = maxi(2, int(len_x / 0.55))
		for k: int in posts + 1:
			var px: float = x0 + len_x * float(k) / float(posts)
			mb.add_box(key, _at(Vector3(px, y + RAIL_HEIGHT * 0.5, z + 0.03)), Vector3(0.025, RAIL_HEIGHT, 0.025))
		# Brackets under the platform.
		mb.add_box(key, _at(Vector3(x0 + 0.1, y - 0.35, z * 0.5)), Vector3(0.06, 0.06, z))
		mb.add_box(key, _at(Vector3(x1 - 0.1, y - 0.35, z * 0.5)), Vector3(0.06, 0.06, z))
		# Stair from the platform below to this one (alternating direction).
		if prev_y > 0.0:
			var going_right: bool = f % 2 == 0
			var sx0: float = x0 + 0.4 if going_right else x1 - 0.4
			var sx1: float = x1 - 1.2 if going_right else x0 + 1.2
			_stair(mb, key, Vector3(sx0, prev_y, z * 0.55), Vector3(sx1, y, z * 0.55), 0.55)
		prev_y = y
	# Drop ladder from the first platform.
	var lx: float = x1 - 0.6
	var ly0: float = spec.ground_floor_height - 1.6
	var ly1: float = spec.ground_floor_height + 0.05
	for side: float in [-0.22, 0.22]:
		mb.add_box(key, _at(Vector3(lx + side, (ly0 + ly1) * 0.5, z - 0.1)), Vector3(0.04, ly1 - ly0, 0.04))
	var rungs: int = 6
	for k: int in rungs:
		var ry: float = ly0 + (ly1 - ly0) * (float(k) + 0.5) / float(rungs)
		mb.add_box(key, _at(Vector3(lx, ry, z - 0.1)), Vector3(0.44, 0.03, 0.03))


static func _stair(mb: WorldMeshBuilder, key: StringName, a: Vector3, b: Vector3, width: float) -> void:
	var dir: Vector3 = b - a
	var length: float = dir.length()
	var basis: Basis = Basis.looking_at(dir.normalized(), Vector3.BACK)
	# Stringers on both sides.
	for side: float in [-width * 0.5, width * 0.5]:
		var offset: Vector3 = Vector3(0.0, 0.0, side)
		var xf: Transform3D = Transform3D(basis, (a + b) * 0.5 + offset)
		mb.add_box(key, xf, Vector3(0.05, 0.16, length))
	var steps: int = maxi(4, int(length / 0.3))
	for k: int in steps:
		var p: Vector3 = a.lerp(b, (float(k) + 0.5) / float(steps))
		mb.add_box(key, _at(p), Vector3(0.22, 0.03, width))
	# Hand rail.
	var rail_xf: Transform3D = Transform3D(basis, (a + b) * 0.5 + Vector3(0.0, 0.85, -width * 0.5))
	mb.add_box(key, rail_xf, Vector3(0.04, 0.04, length))


static func _water_tank(mb: WorldMeshBuilder, base: Vector3) -> void:
	var leg_h: float = 2.2
	for lx: float in [-1.1, 1.1]:
		for lz: float in [-1.1, 1.1]:
			mb.add_box(&"metal_dark", _at(base + Vector3(lx, leg_h * 0.5, lz)), Vector3(0.15, leg_h, 0.15))
	mb.add_box(&"wood_tank", _at(base + Vector3(0.0, leg_h + 0.05, 0.0)), Vector3(3.0, 0.1, 3.0))
	mb.add_cylinder(&"wood_tank", base + Vector3(0.0, leg_h + 0.1, 0.0), 1.55, 1.5, 3.0, 12)
	for k: int in 3:
		mb.add_cylinder(&"metal_dark", base + Vector3(0.0, leg_h + 0.6 + float(k) * 0.9, 0.0), 1.57, 1.57, 0.06, 12)
	mb.add_cylinder(&"metal_dark", base + Vector3(0.0, leg_h + 3.1, 0.0), 1.65, 0.0, 1.0, 12, Basis.IDENTITY,
			Color.WHITE, false)
