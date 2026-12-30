class_name PoliceStationBuilder
extends RefCounted
## The old red-brick police station of the South Quarter (corner of Street 4 and Liberty Avenue):
## 3 floors, stone base, quoins, lintels and cornice, an arched entrance with steps and two green
## lamps, the station name sign (key WORLD_SIGN_POLICE_STATION) over the door, the emblem plaque above it and a radio mast on the
## roof. Local frame like BuildingKit: front facade at z = 0 facing +Z, the corner side at x = -width/2.

const WIDTH: float = 26.0
const DEPTH: float = 22.0
const GROUND_H: float = 4.6
const FLOOR_H: float = 3.6
const UPPER_FLOORS: int = 2
const FACADE: StringName = &"facade_brick_red"
const COLS: int = 7
const ENTRANCE_W: float = 3.4
const ARCH_SPRING: float = 2.5
const SIGN_KEY: String = "WORLD_SIGN_POLICE_STATION"
const STEP_TOP: float = 0.48


## [param open_entrance] (station agent): leave the doorway under the arch open (no door leaves, no door glass), for
## the enterable station (StationBuilding builds the interior behind it). Default false = the closed facade as before.
## [param roof_hole] (x / z): the stairs come out there. [param back_door] (x / y): opening of the garage door.
static func build(node_name: String, open_entrance: bool = false, roof_hole: Rect2 = Rect2(), back_door: Rect2 = Rect2()) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = node_name
	var mb: WorldMeshBuilder = WorldMeshBuilder.new()
	var hw: float = WIDTH * 0.5
	var top: float = GROUND_H + FLOOR_H * float(UPPER_FLOORS)
	var cell: float = WIDTH / float(COLS)
	var wcol: Color = Color(0.46, 0.6, 1.0, 0.37)
	var plain: Color = Color(0.5, 0.5, 0.0, 0.37)
	var center_col: int = floori(float(COLS) * 0.5)
	var cx0: float = -hw + float(center_col) * cell
	var cx1: float = cx0 + cell
	# Front: upper floors windowed except the centre column (emblem plaque there).
	_wall(mb, Vector3(-hw, GROUND_H, 0.0), Vector3(cx0, GROUND_H, 0.0), top - GROUND_H, Vector3.BACK,
			float(center_col), float(UPPER_FLOORS), wcol)
	_wall(mb, Vector3(cx1, GROUND_H, 0.0), Vector3(hw, GROUND_H, 0.0), top - GROUND_H, Vector3.BACK,
			float(COLS - center_col - 1), float(UPPER_FLOORS), wcol)
	_wall(mb, Vector3(cx0, GROUND_H, 0.0), Vector3(cx1, GROUND_H, 0.0), top - GROUND_H, Vector3.BACK, 1.0, 1.0, plain)
	# Front ground floor: windows left and right of the entrance bay.
	var ex0: float = -ENTRANCE_W * 0.5 - 0.9
	var ex1: float = ENTRANCE_W * 0.5 + 0.9
	var gcol: Color = Color(0.5, 0.5, 1.0, 0.61)
	_wall(mb, Vector3(-hw, 0.0, 0.0), Vector3(ex0, 0.0, 0.0), GROUND_H, Vector3.BACK, 3.0, 1.0, gcol)
	_wall(mb, Vector3(ex1, 0.0, 0.0), Vector3(hw, 0.0, 0.0), GROUND_H, Vector3.BACK, 3.0, 1.0, gcol)
	_entrance(mb, ex0, ex1, root, open_entrance)
	# Corner side (avenue) and the other sides.
	var side_cols: float = 6.0
	_wall(mb, Vector3(-hw, GROUND_H, -DEPTH), Vector3(-hw, GROUND_H, 0.0), top - GROUND_H, Vector3.LEFT,
			side_cols, float(UPPER_FLOORS), wcol)
	_wall(mb, Vector3(-hw, 0.0, -DEPTH), Vector3(-hw, 0.0, 0.0), GROUND_H, Vector3.LEFT, side_cols, 1.0, gcol)
	_wall(mb, Vector3(hw, 0.0, 0.0), Vector3(hw, 0.0, -DEPTH), top, Vector3.RIGHT, 1.0, 1.0, plain)
	if back_door.has_area():
		_wall(mb, Vector3(hw, 0.0, -DEPTH), Vector3(back_door.end.x, 0.0, -DEPTH), back_door.end.y, Vector3.FORWARD, 1.0, 1.0, plain)
		_wall(mb, Vector3(back_door.position.x, 0.0, -DEPTH), Vector3(-hw, 0.0, -DEPTH), back_door.end.y, Vector3.FORWARD, 1.0, 1.0, plain)
		_wall(mb, Vector3(hw, back_door.end.y, -DEPTH), Vector3(-hw, back_door.end.y, -DEPTH), GROUND_H - back_door.end.y, Vector3.FORWARD, 1.0, 1.0, plain)
		_wall(mb, Vector3(hw, GROUND_H, -DEPTH), Vector3(-hw, GROUND_H, -DEPTH), top - GROUND_H, Vector3.FORWARD, float(COLS), float(UPPER_FLOORS), wcol)
	else:
		_wall(mb, Vector3(hw, 0.0, -DEPTH), Vector3(-hw, 0.0, -DEPTH), top, Vector3.FORWARD, 1.0, 1.0, plain)
	# Stone base course, belt course, quoins.
	mb.add_box(&"trim_stone", _at(Vector3(0.0, 0.5, 0.08)), Vector3(WIDTH + 0.16, 1.0, 0.16))
	mb.add_box(&"trim_stone", _at(Vector3(-hw - 0.08, 0.5, -DEPTH * 0.5)), Vector3(0.16, 1.0, DEPTH))
	mb.add_box(&"trim_stone", _at(Vector3(0.0, GROUND_H + 0.12, 0.1)), Vector3(WIDTH + 0.2, 0.3, 0.2))
	mb.add_box(&"trim_stone", _at(Vector3(-hw - 0.1, GROUND_H + 0.12, -DEPTH * 0.5)), Vector3(0.2, 0.3, DEPTH))
	var q: int = int(top / 0.6)
	for k: int in q:
		var y: float = 1.0 + float(k) * 0.6 + 0.3
		if y > top - 0.4:
			break
		var long_block: bool = k % 2 == 0
		for sx: float in [-1.0, 1.0]:
			mb.add_box(&"trim_stone", _at(Vector3(sx * (hw - (0.45 if long_block else 0.3)), y, 0.05)),
					Vector3(0.9 if long_block else 0.6, 0.52, 0.1))
		mb.add_box(&"trim_stone", _at(Vector3(-hw - 0.05, y, -(0.45 if long_block else 0.3))),
				Vector3(0.1, 0.52, 0.9 if long_block else 0.6))
	# Window sills and lintels (front and corner side), keystone lintels.
	for f: int in UPPER_FLOORS:
		var y_sill: float = GROUND_H + (float(f) + 0.2) * FLOOR_H
		var y_lintel: float = y_sill + 0.6 * FLOOR_H
		for k: int in COLS:
			if k == center_col:
				continue
			var wx: float = -hw + (float(k) + 0.5) * cell
			mb.add_box(&"trim_stone", _at(Vector3(wx, y_sill - 0.05, 0.08)), Vector3(cell * 0.46 + 0.3, 0.1, 0.18))
			mb.add_box(&"trim_stone", _at(Vector3(wx, y_lintel + 0.16, 0.05)), Vector3(cell * 0.46 + 0.4, 0.3, 0.12))
			mb.add_box(&"trim_stone", _at(Vector3(wx, y_lintel + 0.2, 0.09)), Vector3(0.3, 0.4, 0.1))
		for k: int in int(side_cols):
			var wz: float = -DEPTH + (float(k) + 0.5) * DEPTH / side_cols
			mb.add_box(&"trim_stone", _at(Vector3(-hw - 0.08, y_sill - 0.05, wz)), Vector3(0.18, 0.1, DEPTH / side_cols * 0.46 + 0.3))
			mb.add_box(&"trim_stone", _at(Vector3(-hw - 0.05, y_lintel + 0.16, wz)), Vector3(0.12, 0.3, DEPTH / side_cols * 0.46 + 0.4))
	# Cornice with brackets, parapet with stone coping, roof.
	mb.add_box(&"trim_stone", _at(Vector3(0.0, top - 0.3, 0.3)), Vector3(WIDTH + 0.7, 0.6, 0.6))
	mb.add_box(&"trim_stone", _at(Vector3(-hw - 0.3, top - 0.3, -DEPTH * 0.5)), Vector3(0.6, 0.6, DEPTH))
	for k: int in COLS * 2 + 1:
		var bx: float = -hw + WIDTH * float(k) / float(COLS * 2)
		mb.add_box(&"trim_stone", _at(Vector3(bx, top - 0.85, 0.12)), Vector3(0.2, 0.5, 0.24))
	mb.add_box(FACADE, _at(Vector3(0.0, top + 0.5, -0.15)), Vector3(WIDTH, 1.0, 0.3), plain)
	mb.add_box(FACADE, _at(Vector3(-hw + 0.15, top + 0.5, -DEPTH * 0.5)), Vector3(0.3, 1.0, DEPTH), plain)
	mb.add_box(FACADE, _at(Vector3(hw - 0.15, top + 0.5, -DEPTH * 0.5)), Vector3(0.3, 1.0, DEPTH), plain)
	mb.add_box(FACADE, _at(Vector3(0.0, top + 0.5, -DEPTH + 0.15)), Vector3(WIDTH, 1.0, 0.3), plain)
	mb.add_box(&"trim_stone", _at(Vector3(0.0, top + 1.05, -0.15)), Vector3(WIDTH + 0.12, 0.1, 0.45))
	mb.add_box(&"trim_stone", _at(Vector3(0.0, top + 1.25, -0.15)), Vector3(6.0, 0.5, 0.4))
	var holes: Array[Rect2] = []
	if roof_hole.has_area():
		holes.append(roof_hole)
	for r: Rect2 in InteriorKit.cut_rect(Rect2(-hw, -DEPTH, WIDTH, DEPTH), holes):
		mb.add_quad_auto(&"roof", Vector3(r.position.x, top, r.end.y), Vector3(r.end.x, top, r.end.y), Vector3(r.end.x, top, r.position.y),
				Vector3(r.position.x, top, r.position.y), Vector3.UP)
	_radio_mast(mb, Vector3(hw - 4.0, top, -DEPTH * 0.6))
	root.add_child(mb.commit_instance("Mesh"))
	# Emblem plaque on the centre column, above the entrance sign.
	var emblem_tex: Texture2D = WorldSignFactory.make_emblem_texture(root, 512)
	var emblem: MeshInstance3D = WorldSignFactory.make_sign_quad(emblem_tex, Vector2(2.1, 2.1), 0.5, 0.0)
	emblem.name = "Emblem"
	emblem.position = Vector3((cx0 + cx1) * 0.5, GROUND_H + FLOOR_H * 0.72, 0.09)
	root.add_child(emblem)
	return root


static func _at(p: Vector3) -> Transform3D:
	return Transform3D(Basis.IDENTITY, p)


static func _wall(mb: WorldMeshBuilder, a: Vector3, b: Vector3, height: float, normal: Vector3, cols: float,
		rows: float, color: Color) -> void:
	BuildingKit._wall(mb, FACADE, a, b, height, normal, cols, rows, color)


static func _entrance(mb: WorldMeshBuilder, ex0: float, ex1: float, root: Node3D, open_entrance: bool = false) -> void:
	var plain: Color = Color(0.5, 0.5, 0.0, 0.37)
	var hw_e: float = ENTRANCE_W * 0.5
	var recess: float = 0.9
	# Brick around the arch (above the spring line) and the piers.
	BuildingKit._wall(mb, FACADE, Vector3(ex0, 0.0, 0.0), Vector3(-hw_e, 0.0, 0.0), GROUND_H, Vector3.BACK, 1.0, 1.0, plain)
	BuildingKit._wall(mb, FACADE, Vector3(hw_e, 0.0, 0.0), Vector3(ex1, 0.0, 0.0), GROUND_H, Vector3.BACK, 1.0, 1.0, plain)
	var arch_top: float = ARCH_SPRING + hw_e
	BuildingKit._wall(mb, FACADE, Vector3(-hw_e, arch_top, 0.0), Vector3(hw_e, arch_top, 0.0), GROUND_H - arch_top,
			Vector3.BACK, 1.0, 1.0, plain)
	# Fill between the semicircle and the square opening (spandrels), as thin wedges of brick.
	var segs: int = 9
	for k: int in segs:
		var a0: float = PI * float(k) / float(segs)
		var a1: float = PI * float(k + 1) / float(segs)
		var p0: Vector3 = Vector3(cos(a0) * hw_e, ARCH_SPRING + sin(a0) * hw_e, 0.0)
		var p1: Vector3 = Vector3(cos(a1) * hw_e, ARCH_SPRING + sin(a1) * hw_e, 0.0)
		var t0: Vector3 = Vector3(p0.x, arch_top, 0.0)
		var t1: Vector3 = Vector3(p1.x, arch_top, 0.0)
		var uv: PackedVector2Array = PackedVector2Array([Vector2(p0.x, p0.y), Vector2(p1.x, p1.y), Vector2(t1.x, t1.y), Vector2(t0.x, t0.y)])
		mb.add_quad(FACADE, p0, p1, t1, t0, Vector3.BACK, PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]), uv, plain)
		# Voussoir (stone arch block) and the soffit inside the arch.
		var mid: float = (a0 + a1) * 0.5
		var vp: Vector3 = Vector3(cos(mid) * (hw_e + 0.22), ARCH_SPRING + sin(mid) * (hw_e + 0.22), 0.1)
		var vb: Basis = Basis(Vector3.BACK, mid - PI * 0.5)
		var keystone: bool = k == floori(float(segs) * 0.5)
		mb.add_box(&"trim_stone", Transform3D(vb, vp), Vector3(0.42 if keystone else 0.36, 0.48 if keystone else 0.42, 0.22))
		var s0: Vector3 = p0
		var s1: Vector3 = p1
		mb.add_quad(&"trim_stone", s0, s1, s1 - Vector3(0.0, 0.0, recess), s0 - Vector3(0.0, 0.0, recess),
				-Vector3(cos(mid), sin(mid), 0.0), PackedVector2Array([Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]),
				PackedVector2Array([Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]))
	# Jambs of the recess.
	for sx: float in [-1.0, 1.0]:
		mb.add_quad_auto(&"trim_stone", Vector3(sx * hw_e, 0.0, 0.0), Vector3(sx * hw_e, 0.0, -recess),
				Vector3(sx * hw_e, ARCH_SPRING, -recess), Vector3(sx * hw_e, ARCH_SPRING, 0.0), Vector3(-sx, 0.0, 0.0))
		mb.add_box(&"trim_stone", _at(Vector3(sx * (hw_e + 0.2), ARCH_SPRING * 0.5, 0.06)), Vector3(0.4, ARCH_SPRING, 0.14))
	# Door wall inside the recess: double door, fanlight in the arch.
	if not open_entrance:
		mb.add_quad_auto(&"door_wood", Vector3(-hw_e, STEP_TOP, -recess), Vector3(hw_e, STEP_TOP, -recess),
				Vector3(hw_e, ARCH_SPRING, -recess), Vector3(-hw_e, ARCH_SPRING, -recess), Vector3.BACK)
	for k: int in segs:
		var a0: float = PI * float(k) / float(segs)
		var a1: float = PI * float(k + 1) / float(segs)
		var c: Vector3 = Vector3(0.0, ARCH_SPRING, -recess)
		var p0: Vector3 = c + Vector3(cos(a0), sin(a0), 0.0) * hw_e
		var p1: Vector3 = c + Vector3(cos(a1), sin(a1), 0.0) * hw_e
		var uvz: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		mb.add_quad(&"shop_glass_lit", c, p0, p1, c, Vector3.BACK, uvz, uvz)
	if not open_entrance:
		mb.add_box(&"shop_glass_lit", _at(Vector3(-0.42, 1.55, -recess + 0.03)), Vector3(0.5, 1.6, 0.02))
		mb.add_box(&"shop_glass_lit", _at(Vector3(0.42, 1.55, -recess + 0.03)), Vector3(0.5, 1.6, 0.02))
	mb.add_box(&"metal_dark", _at(Vector3(0.0, ARCH_SPRING + 0.02, -recess + 0.04)), Vector3(ENTRANCE_W, 0.1, 0.06))
	mb.add_quad_auto(&"trim_stone", Vector3(-hw_e, STEP_TOP, 0.0), Vector3(hw_e, STEP_TOP, 0.0), Vector3(hw_e, STEP_TOP, -recess),
			Vector3(-hw_e, STEP_TOP, -recess), Vector3.UP)
	# Steps down to the sidewalk.
	for k: int in 3:
		var depth: float = 0.45 * float(3 - k)
		mb.add_box(&"trim_stone", _at(Vector3(0.0, 0.08 + 0.16 * float(k) - 0.25, depth * 0.5)),
				Vector3(ENTRANCE_W + 2.2 - float(k) * 0.5, 0.16 + 0.5, depth), Color.WHITE, false)
	# Green lamps on posts beside the steps (old precinct style).
	for sx: float in [-1.0, 1.0]:
		var base: Vector3 = Vector3(sx * (hw_e + 1.25), 0.0, 1.0)
		mb.add_cylinder(&"metal_dark", base, 0.09, 0.06, 2.5, 8)
		mb.add_cylinder(&"metal_dark", base + Vector3(0.0, 2.5, 0.0), 0.12, 0.16, 0.1, 8)
	var glow: WorldMeshBuilder = WorldMeshBuilder.new()
	for sx: float in [-1.0, 1.0]:
		glow.add_sphere(&"lamp_glow_green", Vector3(sx * (hw_e + 1.25), 2.85, 1.0), Vector3(0.25, 0.27, 0.25), 6, 10)
	var gm: MeshInstance3D = glow.commit_instance("GreenLamps", false)
	root.add_child(gm)
	# Sign band over the entrance with the station name (and the district line under it).
	var band_y: float = GROUND_H + 0.15
	mb.add_box(&"sign_board", _at(Vector3(0.0, band_y + 0.55, 0.24)), Vector3(9.6, 1.1, 0.12))
	var tex: Texture2D = WorldSignFactory.make_text_texture(root, SIGN_KEY, Vector2i(1500, 150),
			Color(0.05, 0.08, 0.16), Color(0.86, 0.88, 0.92), 104, Color(0.75, 0.77, 0.82), WorldSignFactory.TITLE_FONT_KIND)
	var sign_quad: MeshInstance3D = WorldSignFactory.make_sign_quad(tex, Vector2(9.3, 0.93), 1.3, 0.1)
	sign_quad.name = "StationSign"
	sign_quad.position = Vector3(0.0, band_y + 0.55, 0.305)
	root.add_child(sign_quad)


static func _radio_mast(mb: WorldMeshBuilder, base: Vector3) -> void:
	var h: float = 9.0
	var w: float = 0.6
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			mb.add_box(&"metal_grey", _at(base + Vector3(sx * w * 0.5, h * 0.5, sz * w * 0.5)), Vector3(0.06, h, 0.06))
	var rungs: int = 12
	for k: int in rungs:
		var y: float = h * float(k + 1) / float(rungs + 1)
		mb.add_box(&"metal_grey", _at(base + Vector3(0.0, y, w * 0.5)), Vector3(w, 0.04, 0.04))
		mb.add_box(&"metal_grey", _at(base + Vector3(0.0, y, -w * 0.5)), Vector3(w, 0.04, 0.04))
		mb.add_box(&"metal_grey", _at(base + Vector3(w * 0.5, y, 0.0)), Vector3(0.04, 0.04, w))
		mb.add_box(&"metal_grey", _at(base + Vector3(-w * 0.5, y, 0.0)), Vector3(0.04, 0.04, w))
	mb.add_cylinder(&"metal_grey", base + Vector3(0.0, h, 0.0), 0.04, 0.02, 3.0, 6)
	mb.add_box(&"lightbar_red", _at(base + Vector3(0.0, h + 3.0, 0.0)), Vector3(0.15, 0.15, 0.15))
