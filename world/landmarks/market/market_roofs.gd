class_name MarketRoofs
extends Landmark
## The roofs of the Old Market above Street 2, where the chase of mission 1.4 runs: over the gate house that spans the
## tailors' street (the attic's plank ends on it), west along the front houses, over the glass roof of the old hall
## (only its iron beams carry; the long way round goes over the west wall), and back east along the river side to the
## last house, from which only a fire escape goes down. Between the two rows lies the market yard with its stalls.
## Jumps are at most 3 m with an awning under each, every other edge has a guard nobody sees, and a ladder leads up
## again from wherever one can fall. Lot 100 x 62 m, front on Street 2, back on the river quay.

const S_FRONT: float = 0.0
const S_BACK: float = -18.0
const N_FRONT: float = -44.0
const N_BACK: float = -62.0
const GATE: Rect2 = Rect2(50.0, -15.0, 22.0, 10.5)
const GATE_Y: float = 10.3
const GATE_CLEAR_M: float = 5.6
const HALL: Rect2 = Rect2(-42.0, -44.0, 28.0, 26.0)
const GLASS_Y: float = 7.6
## Iron beams of the glass roof lie every BEAM_STEP_M from the west edge of the hall, along z; one goes across.
const BEAM_STEP_M: float = 5.6
const BEAM_HALF_M: float = 0.42
const PANE_COLS: int = 5
const PANE_ROWS: int = 2
const ALLEY_1: Rect2 = Rect2(15.2, -18.0, 2.8, 18.0)
const ALLEY_2: Rect2 = Rect2(14.0, -62.0, 3.0, 18.0)
const PLANK: Rect2 = Rect2(34.0, -52.6, 4.0, 1.2)
const AWNING_Y: float = 3.1
const PARAPET_M: float = 0.7
const FULL: float = 999.0

## Houses: rect, roof height, facade, "gaps" = openings of parapet and guard [side, from, to], "walls" = sides where
## a higher neighbour stands, "ladders" = openings of the parapet alone.
const HOUSES: Array[Dictionary] = [
	{"id": &"s1", "rect": Rect2(34.0, -18.0, 16.0, 18.0), "y": 9.2, "facade": &"facade_brick_orange", "walls": [&"left"], "gaps": [[&"right", -15.0, -4.5]]},
	{"id": &"s2", "rect": Rect2(18.0, -18.0, 16.0, 18.0), "y": 10.3, "facade": &"facade_plaster_cream", "gaps": [[&"right", -12.0, -6.0], [&"left", -11.5, -6.5]]},
	{"id": &"s3", "rect": Rect2(-4.0, -18.0, 19.2, 18.0), "y": 10.0, "facade": &"facade_brick_brown", "gaps": [[&"right", -11.5, -6.5], [&"left", -12.0, -6.0]], "ladders": [[&"right", -4.7, -3.3]]},
	{"id": &"s4", "rect": Rect2(-26.0, -18.0, 22.0, 18.0), "y": 7.6, "facade": &"facade_stone_beige", "walls": [&"left", &"right"], "gaps": [[&"back", -25.6, -14.2]]},
	{"id": &"s5", "rect": Rect2(-50.0, -18.0, 24.0, 18.0), "y": 8.6, "facade": &"facade_brick_red", "gaps": [[&"right", -12.0, -6.0], [&"back", -50.0, -42.0]]},
	{"id": &"west", "rect": Rect2(-50.0, -44.0, 8.0, 26.0), "y": 8.6, "facade": &"facade_brick_dark", "walls": [&"front", &"back"]},
	{"id": &"n5", "rect": Rect2(-50.0, -62.0, 24.0, 18.0), "y": 8.6, "facade": &"facade_plaster_white", "gaps": [[&"right", -56.0, -50.0], [&"front", -50.0, -42.0]]},
	{"id": &"n4", "rect": Rect2(-26.0, -62.0, 22.0, 18.0), "y": 7.6, "facade": &"facade_brick_brown", "walls": [&"left", &"right"], "gaps": [[&"front", -25.6, -14.2]]},
	{"id": &"n3", "rect": Rect2(-4.0, -62.0, 18.0, 18.0), "y": 8.7, "facade": &"facade_stone_grey", "gaps": [[&"left", -56.0, -50.0], [&"right", -55.5, -49.5]]},
	{"id": &"n2", "rect": Rect2(17.0, -62.0, 17.0, 18.0), "y": 8.4, "facade": &"facade_brick_orange", "gaps": [[&"left", -55.5, -49.5], [&"right", -52.6, -51.4]], "ladders": [[&"left", -58.7, -57.3]]},
	{"id": &"n1", "rect": Rect2(38.0, -62.0, 12.0, 18.0), "y": 8.4, "facade": &"facade_plaster_cream", "gaps": [[&"left", -52.6, -51.4]], "ladders": [[&"right", -56.7, -55.3]]},
]
const FRONT_SHOPS: Array[Array] = [
	[42.0, 13.0, "LM_SIGN_FABRICS", Color(0.36, 0.12, 0.2), "awning_red", true], [26.0, 13.0, "LM_SIGN_LAMPS", Color(0.1, 0.18, 0.3), "", false],
	[10.2, 8.6, "LM_SIGN_NUTS", Color(0.3, 0.2, 0.06), "awning_green", true], [0.6, 8.0, "LM_SIGN_TAILOR", Color(0.12, 0.13, 0.2), "", false],
	[-9.8, 9.6, "LM_SIGN_PICKLES", Color(0.1, 0.26, 0.14), "awning_green", true], [-20.4, 9.6, "LM_SIGN_SHOEMAKER", Color(0.28, 0.16, 0.08), "", false],
	[-32.4, 11.0, "LM_SIGN_FISH", Color(0.08, 0.22, 0.34), "awning_blue", true], [-44.2, 10.4, "LM_SIGN_KEYS", Color(0.26, 0.24, 0.1), "", false],
]
const BACK_SHOPS: Array[Array] = [
	[44.0, 9.6, "LM_SIGN_LAUNDRY", Color(0.1, 0.26, 0.28), "", true], [25.4, 13.0, "LM_SIGN_HARDWARE", Color(0.28, 0.14, 0.08), "", false],
	[5.0, 13.0, "LM_SIGN_FISH", Color(0.08, 0.22, 0.34), "awning_blue", false], [-15.0, 13.0, "LM_SIGN_FABRICS", Color(0.36, 0.12, 0.2), "", false],
	[-38.0, 13.0, "LM_SIGN_TAILOR", Color(0.12, 0.13, 0.2), "awning_red", true],
]
## Stalls of the yard and the hall: x, z, turn, awning.
const STALLS: Array[Array] = [
	[0.0, -25.0, 0.0, &"awning_red"], [8.0, -25.0, 0.0, &"awning_green"], [24.0, -25.0, 0.0, &"awning_blue"], [32.0, -25.0, 0.0, &"awning_red"],
	[0.0, -36.5, PI, &"awning_blue"], [8.0, -36.5, PI, &"awning_red"], [24.0, -36.5, PI, &"awning_green"], [33.0, -36.5, PI, &"awning_blue"],
	[-37.0, -24.5, 0.0, &"awning_green"], [-28.0, -24.5, 0.0, &"awning_red"], [-19.4, -24.5, 0.0, &"awning_blue"],
	[-37.0, -37.5, PI, &"awning_red"], [-28.0, -37.5, PI, &"awning_green"], [-19.4, -37.5, PI, &"awning_blue"],
]
const FRUIT: Array[Color] = [Color(0.75, 0.2, 0.12), Color(0.85, 0.5, 0.1), Color(0.35, 0.55, 0.15), Color(0.8, 0.7, 0.2), Color(0.45, 0.16, 0.3)]
const IRON: Color = Color(0.16, 0.3, 0.24)

## Where one goes on with a jump or a climb (spots), for the reach checker and AI.
const LEAPS: Array[Array] = [[&"gate_west", &"s1_east"], [&"s1_west", &"s2_east"], [&"s2_west", &"s3_east"], [&"s3_west", &"s4_east"], [&"s4_west", &"s5_east"],
	[&"n5_east", &"n4_west"], [&"n4_east", &"n3_west"], [&"n3_east", &"n2_west"]]

## The breaking glass (in the tree only).
var glass: GlassRoof = null


static func get_size() -> Vector2:
	return Vector2(100.0, 62.0)


static func get_height() -> float:
	return GATE_Y + 0.7


static func get_spots() -> Dictionary[StringName, Vector3]:
	return {
		&"door": Vector3(16.6, 0.16, 1.4),
		&"yard": Vector3(16.6, 0.16, -30.0),
		&"hall": Vector3(-24.0, 0.16, -31.0),
		&"gate_east": Vector3(70.0, GATE_Y, -9.5),
		&"gate_west": Vector3(51.6, GATE_Y, -9.5),
		&"s1_east": Vector3(48.4, 9.2, -9.5),
		&"s1_west": Vector3(35.4, 9.2, -9.0),
		&"s2_east": Vector3(32.4, 10.3, -9.0),
		&"s2_west": Vector3(19.0, 10.3, -9.0),
		&"s3_east": Vector3(13.4, 10.0, -9.0),
		&"s3_west": Vector3(-2.6, 10.0, -9.0),
		&"s4_east": Vector3(-6.0, GLASS_Y, -9.0),
		&"glass_south": Vector3(-19.6, GLASS_Y, -16.6),
		&"glass_north": Vector3(-19.6, GLASS_Y, -45.6),
		&"s4_west": Vector3(-24.8, GLASS_Y, -9.0),
		&"s5_east": Vector3(-27.6, 8.6, -9.0),
		&"west_south": Vector3(-46.0, 8.6, -16.0),
		&"west_north": Vector3(-46.0, 8.6, -47.0),
		&"n5_east": Vector3(-27.6, 8.6, -53.0),
		&"n4_west": Vector3(-24.0, GLASS_Y, -53.0),
		&"n4_east": Vector3(-5.4, GLASS_Y, -53.0),
		&"n3_west": Vector3(-2.6, 8.7, -53.0),
		&"n3_east": Vector3(12.8, 8.7, -52.5),
		&"n2_west": Vector3(18.6, 8.4, -52.5),
		&"n2_east": Vector3(33.0, 8.4, -52.0),
		&"n1_west": Vector3(39.2, 8.4, -52.0),
		&"dead_end": Vector3(47.6, 8.4, -49.0),
		&"escape_top": Vector3(48.8, 8.4, -56.0),
		&"escape_foot": Vector3(51.2, 0.16, -56.0),
		&"quay": Vector3(20.0, 0.16, -63.6),
	}


static func get_far_boxes() -> Array[Dictionary]:
	var boxes: Array[Dictionary] = []
	for h: Dictionary in HOUSES:
		var r: Rect2 = h["rect"]
		boxes.append({"center": Vector3(r.get_center().x, float(h["y"]) * 0.5, r.get_center().y), "size": Vector3(r.size.x, float(h["y"]), r.size.y),
				"facade": h["facade"], "cols": maxi(2, roundi(r.size.x / 3.2)), "rows": 3})
	boxes.append({"center": Vector3(GATE.get_center().x, (GATE_Y + GATE_CLEAR_M) * 0.5, GATE.get_center().y), "size": Vector3(GATE.size.x, GATE_Y - GATE_CLEAR_M, GATE.size.y),
			"facade": &"facade_stone_beige", "cols": 6, "rows": 1})
	return boxes


static func get_views() -> Dictionary[StringName, Array]:
	return {
		&"gate": [Vector3(66.0, 1.75, 16.0), Vector3(58.0, 6.0, -8.0)],
		&"front": [Vector3(34.0, 1.75, 20.0), Vector3(8.0, 5.0, -4.0)],
		&"roofs": [Vector3(48.0, 13.6, -4.5), Vector3(10.0, 8.6, -11.0)],
		&"jump": [Vector3(24.0, 12.0, -10.4), Vector3(12.0, 9.0, -8.6)],
		&"glass": [Vector3(-9.0, 10.6, -14.0), Vector3(-26.0, 7.0, -34.0)],
		&"river_side": [Vector3(-24.0, 10.6, -56.0), Vector3(14.0, 8.0, -51.0)],
		&"end": [Vector3(36.0, 11.0, -57.0), Vector3(50.0, 8.0, -50.0)],
		&"yard": [Vector3(14.0, 1.75, -21.0), Vector3(34.0, 2.0, -34.0)],
		&"hall": [Vector3(-15.0, 1.75, -30.0), Vector3(-38.0, 3.6, -32.0)],
	}


## x of the middle of an iron beam (0 = west edge of the hall).
static func beam_x(index: int) -> float:
	return HALL.position.x + BEAM_STEP_M * float(index)


## z of the beam across.
static func cross_z() -> float:
	return HALL.get_center().y


static func pane_id(col: int, row: int) -> StringName:
	return StringName("pane_%d_%d" % [col, row])


## The pane under a local point (x = column, y = row); (-1, -1) = no glass there.
static func pane_at(local: Vector3) -> Vector2i:
	if not HALL.has_point(Vector2(local.x, local.z)):
		return Vector2i(-1, -1)
	return Vector2i(clampi(int((local.x - HALL.position.x) / BEAM_STEP_M), 0, PANE_COLS - 1), 0 if local.z < cross_z() else 1)


## True when an iron beam carries him there.
static func is_on_beam(local: Vector3) -> bool:
	var from_beam: float = absf(fposmod(local.x - HALL.position.x + BEAM_STEP_M * 0.5, BEAM_STEP_M) - BEAM_STEP_M * 0.5)
	return from_beam <= BEAM_HALF_M or absf(local.z - cross_z()) <= BEAM_HALF_M \
			or local.z > HALL.end.y - BEAM_HALF_M or local.z < HALL.position.y + BEAM_HALF_M


func _on_landmark_ready() -> void:
	glass = GlassRoof.new()
	glass.name = "GlassRoof"
	glass.roof = self
	add_child(glass)


func _get_extra_links() -> Array[Dictionary]:
	var links: Array[Dictionary] = []
	for leap: Array in LEAPS:
		links.append({"from": get_spot_transform(leap[0] as StringName).origin, "to": get_spot_transform(leap[1] as StringName).origin, "kind": &"jump"})
	return links


func _build_landmark() -> void:
	var k: InteriorKit = make_kit(83)
	k.trim = &"trim_stone"
	k.ground_slab(Rect2(-50.0, N_BACK, 100.0, -N_BACK), &"cobble")
	for i: int in HOUSES.size():
		_house(k, HOUSES[i], i + 1)
	_shops(k)
	_gate(k)
	_hall(k)
	_crossings(k)
	_jump_marks(k)
	_ladders(k)
	_roof_things(k)
	_yard(k)


func _house(k: InteriorKit, h: Dictionary, index: int) -> void:
	var r: Rect2 = h["rect"]
	var y: float = h["y"]
	k.facade = h["facade"]
	k.enter_outside(0.16)
	var is_wall: bool = h["id"] == &"west"
	k.facade_block(r, 0.0, 4.0, {"cols": 0, "side_cols": 0, "floors": 1, "rnd": 0.3})
	k.facade_block(r, 4.0, y, {"cols": 0 if is_wall else maxi(2, roundi(r.size.x / 3.2)), "side_cols": 0, "sides": "fblr", "floors": maxi(1, roundi((y - 4.0) / 3.1)), "rnd": 0.2 + 0.07 * float(index),
			"trims": not is_wall})
	var gaps: Array = []
	var fence_gaps: Array = []
	for side: Variant in h.get("walls", []) as Array:
		gaps.append([side, -FULL, FULL])
	gaps.append_array(h.get("gaps", []) as Array)
	fence_gaps = gaps.duplicate()
	gaps.append_array(h.get("ladders", []) as Array)
	k.enter_outside(y, 3)
	k.roof(r, y, {"parapet": PARAPET_M, "gaps": _clipped(r, gaps)})
	k.roof_guard(r, y, _clipped(r, fence_gaps))
	k.cornice(r, y + 0.05, {"out": 0.28})


## Openings cut to the length of their side.
static func _clipped(r: Rect2, gaps: Array) -> Array:
	var out: Array = []
	for gap: Variant in gaps:
		var side: StringName = (gap as Array)[0]
		var along_x: bool = side == &"front" or side == &"back"
		out.append([side, maxf(float((gap as Array)[1]), r.position.x if along_x else r.position.y), minf(float((gap as Array)[2]), r.end.x if along_x else r.end.y)])
	return out


func _shops(k: InteriorKit) -> void:
	k.enter_outside(0.16)
	for s: Array in FRONT_SHOPS:
		k.put(&"shop_front", Vector3(float(s[0]), 0.0, S_FRONT), 0.0, {"w": s[1], "h": 3.9, "sign": s[2], "bg": s[3], "awning": s[4], "open": s[5]})
	for s2: Array in BACK_SHOPS:
		k.put(&"shop_front", Vector3(float(s2[0]), 0.0, N_BACK), PI, {"w": s2[1], "h": 3.9, "sign": s2[2], "bg": s2[3], "awning": s2[4], "open": s2[5]})


## The house over the tailors' street: two piers, a wide arch for the traffic, one storey above it.
func _gate(k: InteriorKit) -> void:
	k.facade = &"facade_stone_beige"
	k.enter_outside(0.16)
	var z: float = GATE.get_center().y
	for x: float in [52.0, 70.0]:
		k.box(&"facade_stone_beige", Vector3(x, GATE_CLEAR_M * 0.5, z), Vector3(4.0, GATE_CLEAR_M, GATE.size.y), Color(0.5, 0.5, 0.0, 0.3), true)
		for sz: float in [GATE.position.y - 0.08, GATE.end.y + 0.08]:
			k.box(k.trim, Vector3(x, 0.5, sz), Vector3(4.2, 1.0, 0.2))
	k.facade_block(GATE, GATE_CLEAR_M, GATE_Y, {"cols": 6, "side_cols": 2, "floors": 1, "window": Vector2(0.4, 0.5), "rnd": 0.5})
	k.box(k.trim, Vector3(61.0, GATE_CLEAR_M - 0.02, z), Vector3(14.0, 0.05, GATE.size.y - 0.1))
	# The arch: steps of stone under the lintel at both ends.
	for sx: float in [-1.0, 1.0]:
		for q: int in 5:
			var w: float = 2.6 - 0.5 * float(q)
			k.box(&"trim_stone", Vector3(61.0 + sx * (7.0 - w * 0.5), GATE_CLEAR_M - 0.18 - 0.3 * float(q), z), Vector3(w, 0.32, GATE.size.y - 0.4 - 0.02 * float(q)))
	k.cornice(GATE, GATE_CLEAR_M + 0.1, {"out": 0.2})
	k.cornice(GATE, GATE_Y + 0.05, {"out": 0.35})
	k.sign_board("LM_SIGN_OLD_MARKET", Vector2(7.0, 1.1), Vector3(61.0, GATE_CLEAR_M + 0.95, GATE.end.y + 0.14), 0.0, {"bg": Color(0.1, 0.22, 0.16), "night": 0.9})
	k.sign_board("LM_SIGN_OLD_MARKET", Vector2(7.0, 1.1), Vector3(61.0, GATE_CLEAR_M + 0.95, GATE.position.y - 0.14), PI, {"bg": Color(0.1, 0.22, 0.16), "night": 0.9})
	k.enter_outside(GATE_Y, 3)
	var gaps: Array = [[&"right", -10.4, -8.6], [&"left", -12.0, -7.0]]
	k.roof(GATE, GATE_Y, {"parapet": PARAPET_M, "gaps": gaps})
	k.roof_guard(GATE, GATE_Y, gaps)
	k.put(&"flag_pole", Vector3(61.0, 0.0, -13.6), 0.0, {"h": 4.0})
	k.put(&"roof_vent", Vector3(66.0, 0.0, -13.0), 0.0, {"kind": &"chimney"})
	k.put(&"roof_vent", Vector3(56.0, 0.0, -5.9))
	k.put(&"crates", Vector3(60.0, 0.0, -6.2), 0.3, {"nx": 2, "nz": 1, "ny": 1})


## The old hall: iron columns, a stone floor, stalls below, and the glass on its beams.
func _hall(k: InteriorKit) -> void:
	k.enter_outside(0.16)
	var c: Vector2 = HALL.get_center()
	for col: int in PANE_COLS + 1:
		var x: float = beam_x(col)
		k.box(&"in_metal", Vector3(x, GLASS_Y - 0.13, c.y), Vector3(BEAM_HALF_M * 1.6, 0.34, HALL.size.y), IRON, false, false)
		k.collide(Vector3(x, GLASS_Y - 0.12, c.y), Vector3(BEAM_HALF_M * 2.0, 0.26, HALL.size.y))
		for z: float in [HALL.position.y + 0.3, c.y, HALL.end.y - 0.3]:
			k.cyl(&"in_metal", Vector3(x, 0.16, z), 0.13, GLASS_Y - 0.4, IRON, 8)
			k.collide(Vector3(x, GLASS_Y * 0.5, z), Vector3(0.28, GLASS_Y - 0.3, 0.28))
			for s: float in [-1.0, 1.0]:
				k.rod(&"in_metal", Vector3(x, GLASS_Y - 1.5, z), Vector3(x + s * 1.3, GLASS_Y - 0.28, z), 0.035, IRON, 5)
	for z2: float in [HALL.position.y + BEAM_HALF_M, c.y, HALL.end.y - BEAM_HALF_M]:
		k.box(&"in_metal", Vector3(c.x, GLASS_Y - 0.14, z2), Vector3(HALL.size.x, 0.33, BEAM_HALF_M * 1.6), IRON, false, false)
		k.collide(Vector3(c.x, GLASS_Y - 0.12, z2), Vector3(HALL.size.x, 0.26, BEAM_HALF_M * 2.0))
	for col2: int in PANE_COLS:
		for row: int in PANE_ROWS:
			_pane(k, col2, row)
	# The open east side over the yard: a guard on the last beam.
	k.guard_line(Vector3(HALL.end.x - 0.05, GLASS_Y, HALL.position.y), Vector3(HALL.end.x - 0.05, GLASS_Y, HALL.end.y))


## One field of glass with thin bars, on its own: it breaks and comes back (state "set:pane_<col>_<row>").
func _pane(k: InteriorKit, col: int, row: int) -> void:
	var x0: float = beam_x(col) + BEAM_HALF_M * 0.8
	var x1: float = beam_x(col + 1) - BEAM_HALF_M * 0.8
	var z0: float = (HALL.position.y + BEAM_HALF_M * 1.8) if row == 0 else (cross_z() + BEAM_HALF_M * 0.8)
	var z1: float = (cross_z() - BEAM_HALF_M * 0.8) if row == 0 else (HALL.end.y - BEAM_HALF_M * 1.8)
	k.begin_set(pane_id(col, row))
	k.group = InteriorKit.Group.OUTER
	k.quad(&"in_glass", Vector3(x0, GLASS_Y - 0.02, z1), Vector3(x1, GLASS_Y - 0.02, z1), Vector3(x1, GLASS_Y - 0.02, z0), Vector3(x0, GLASS_Y - 0.02, z0), Vector3.UP, Color(0.75, 0.86, 0.82))
	for q: int in 3:
		k.box(&"in_metal", Vector3(lerpf(x0, x1, float(q + 1) / 4.0), GLASS_Y - 0.03, (z0 + z1) * 0.5), Vector3(0.05, 0.06, z1 - z0), IRON, false, false)
	for q2: int in 5:
		k.box(&"in_metal", Vector3((x0 + x1) * 0.5, GLASS_Y - 0.03, lerpf(z0, z1, float(q2 + 1) / 6.0)), Vector3(x1 - x0, 0.06, 0.05), IRON, false, false)
	k.collide(Vector3((x0 + x1) * 0.5, GLASS_Y - 0.09, (z0 + z1) * 0.5), Vector3(x1 - x0, 0.16, z1 - z0))
	k.end_set()


## The awnings under the two jumps and the plank of the river side.
func _crossings(k: InteriorKit) -> void:
	k.enter_outside(0.16)
	_soft_awning(k, Rect2(ALLEY_1.position.x, -12.4, ALLEY_1.size.x, 6.8), &"awning_red")
	_soft_awning(k, Rect2(ALLEY_2.position.x, -56.4, ALLEY_2.size.x, 7.8), &"awning_green")
	k.group = InteriorKit.Group.DETAIL
	var c: Vector2 = PLANK.get_center()
	for z: float in [-0.42, -0.14, 0.14, 0.42]:
		k.box(&"in_crate", Vector3(c.x, 8.38, c.y + z), Vector3(PLANK.size.x + 0.8, 0.06, 0.26), Color(0.95, 0.9, 0.82), false, false)
	k.collide(Vector3(c.x, 8.33, c.y), Vector3(PLANK.size.x + 0.4, 0.14, PLANK.size.y))
	for edge: float in [PLANK.position.y, PLANK.end.y]:
		k.guard_line(Vector3(PLANK.position.x - 0.15, 8.4, edge), Vector3(PLANK.end.x + 0.15, 8.4, edge))


## Yellow paint on the edge where one jumps: [x of the edge, z from, z to, height].
const JUMP_MARKS: Array[Array] = [[18.35, -11.4, -6.6, 10.3], [14.85, -11.4, -6.6, 10.0], [13.65, -55.4, -49.6, 8.7], [17.35, -55.4, -49.6, 8.4]]


func _jump_marks(k: InteriorKit) -> void:
	k.group = InteriorKit.Group.DETAIL
	for m: Array in JUMP_MARKS:
		var z: float = float(m[1]) + 0.3
		while z < float(m[2]):
			k.box(&"in_solid", Vector3(float(m[0]), float(m[3]) + 0.012, z), Vector3(0.5, 0.02, 0.45), Color(0.85, 0.66, 0.08), false, false)
			z += 0.9


## Striped cloth over a passage that carries somebody who falls on it.
func _soft_awning(k: InteriorKit, r: Rect2, key: StringName) -> void:
	k.group = InteriorKit.Group.OUTER
	var y: float = AWNING_Y
	k.quad(key, Vector3(r.position.x, y, r.end.y), Vector3(r.end.x, y, r.end.y), Vector3(r.end.x, y, r.position.y), Vector3(r.position.x, y, r.position.y), Vector3.UP)
	k.quad(&"metal_dark", Vector3(r.position.x, y - 0.03, r.position.y), Vector3(r.end.x, y - 0.03, r.position.y), Vector3(r.end.x, y - 0.03, r.end.y), Vector3(r.position.x, y - 0.03, r.end.y), Vector3.DOWN)
	k.collide(Vector3(r.get_center().x, y - 0.08, r.get_center().y), Vector3(r.size.x, 0.16, r.size.y))
	k.group = InteriorKit.Group.DETAIL
	for z: float in [r.position.y + 0.05, r.get_center().y, r.end.y - 0.05]:
		k.rod(&"in_metal", Vector3(r.position.x, y - 0.06, z), Vector3(r.end.x, y - 0.06, z), 0.03, IRON, 5)
	k.put(&"crates", Vector3(r.get_center().x + 0.7, 0.0, r.get_center().y), 0.1, {"nx": 1, "nz": 2, "ny": 2})


func _ladders(k: InteriorKit) -> void:
	k.enter_outside(0.16)
	k.ladder(Vector3(ALLEY_1.position.x + 0.03, 0.16, -4.0), PI * 0.5, 9.84, {"prompt_up": "LM_ROOF_UP"})
	k.ladder(Vector3(ALLEY_2.end.x - 0.03, 0.16, -58.0), -PI * 0.5, 8.24, {"prompt_up": "LM_ROOF_UP"})
	k.ladder(Vector3(-15.6, 0.16, N_FRONT + 0.03), 0.0, GLASS_Y - 0.16, {"prompt_up": "LM_ROOF_UP", "grab": false})
	k.ladder(Vector3(50.03, 0.16, -56.0), PI * 0.5, 8.24, {"prompt_up": "LM_FIRE_ESCAPE_UP", "cage": true})


func _roof_things(k: InteriorKit) -> void:
	k.facade = &"facade_brick_red"
	k.enter_outside(9.2, 3)
	k.put(&"clothes_line", Vector3(42.0, 0.0, -13.6), 0.1, {"w": 5.4})
	k.put(&"roof_vent", Vector3(40.0, 0.0, -4.0), 0.0, {"kind": &"box"})
	k.put(&"roof_vent", Vector3(46.4, 0.0, -2.4), 0.0, {"kind": &"chimney"})
	k.enter_outside(10.3, 3)
	k.put(&"water_tank", Vector3(29.6, 0.0, -14.6))
	k.put(&"roof_hut", Vector3(25.0, 0.0, -3.4))
	k.put(&"dish", Vector3(21.0, 0.0, -14.4), 0.6)
	k.put(&"clothes_line", Vector3(25.4, 0.0, -11.4), PI * 0.5, {"w": 4.2})
	k.enter_outside(10.0, 3)
	k.put(&"roof_vent", Vector3(6.0, 0.0, -5.0), 0.0, {"kind": &"box"})
	k.put(&"roof_vent", Vector3(9.4, 0.0, -14.6), 0.0, {"kind": &"chimney"})
	k.put(&"antenna", Vector3(1.4, 0.0, -14.8), 0.0, {"h": 4.2})
	k.put(&"clothes_line", Vector3(4.0, 0.0, -12.6), 0.0, {"w": 5.0})
	k.enter_outside(GLASS_Y, 3)
	k.put(&"roof_vent", Vector3(-11.0, 0.0, -3.6))
	k.put(&"roof_vent", Vector3(-17.0, 0.0, -4.0), 0.0, {"kind": &"box"})
	k.put(&"crates", Vector3(-9.0, 0.0, -14.6), 0.2, {"nx": 2, "nz": 1, "ny": 1})
	k.put(&"roof_vent", Vector3(-22.6, 0.0, -58.6), 0.0, {"kind": &"chimney"})
	k.put(&"roof_vent", Vector3(-12.0, 0.0, -48.0))
	k.put(&"clothes_line", Vector3(-12.0, 0.0, -57.8), 0.0, {"w": 5.0})
	k.enter_outside(8.6, 3)
	k.put(&"roof_hut", Vector3(-36.0, 0.0, -4.0))
	k.put(&"roof_vent", Vector3(-40.0, 0.0, -13.6), 0.0, {"kind": &"box"})
	k.put(&"clothes_line", Vector3(-32.0, 0.0, -13.8), 0.0, {"w": 4.6})
	k.put(&"water_tank", Vector3(-40.0, 0.0, -58.0))
	k.put(&"roof_vent", Vector3(-34.0, 0.0, -48.0))
	k.put(&"roof_vent", Vector3(-48.4, 0.0, -31.0))
	k.enter_outside(8.7, 3)
	k.put(&"roof_hut", Vector3(5.0, 0.0, -58.4))
	k.put(&"roof_vent", Vector3(3.0, 0.0, -47.4), 0.0, {"kind": &"box"})
	k.put(&"dish", Vector3(10.0, 0.0, -46.6), 2.2)
	k.enter_outside(8.4, 3)
	k.put(&"clothes_line", Vector3(25.0, 0.0, -56.4), 0.0, {"w": 6.0})
	k.put(&"clothes_line", Vector3(26.0, 0.0, -48.0), 0.05, {"w": 5.4})
	k.put(&"roof_vent", Vector3(30.6, 0.0, -59.4), 0.0, {"kind": &"chimney"})
	k.put(&"antenna", Vector3(45.0, 0.0, -60.0), 0.0, {"h": 3.6})
	k.put(&"roof_vent", Vector3(41.0, 0.0, -46.2), 0.0, {"kind": &"box"})
	k.put(&"crates", Vector3(42.4, 0.0, -57.6), 0.4, {"nx": 2, "nz": 1, "ny": 1})


func _yard(k: InteriorKit) -> void:
	k.enter_outside(0.16)
	for i: int in STALLS.size():
		_stall(k, STALLS[i], i)
	k.put(&"tree", Vector3(16.0, 0.0, -31.0), 0.0, {})
	for x: float in [-6.0, 40.0]:
		k.put(&"yard_lamp", Vector3(x, 0.0, -31.0))
	k.put(&"pallet", Vector3(44.0, 0.0, -22.0), 0.2, {"load": &"sacks"})
	k.put(&"dumpster", Vector3(45.0, 0.0, -41.0), PI)
	# The low wall to the tailors' street, open in the middle.
	for z: float in [-23.5, -38.5]:
		k.box(&"facade_stone_beige", Vector3(49.8, 1.1, z), Vector3(0.4, 2.2, 11.0), Color(0.5, 0.5, 0.0, 0.3), true)
		k.box(k.trim, Vector3(49.8, 2.25, z), Vector3(0.56, 0.12, 11.1))


## A market stall: a table with crates of fruit under a cloth that carries a fall.
func _stall(k: InteriorKit, s: Array, index: int) -> void:
	var before: Transform3D = k.frame
	k.frame = before * Transform3D(Basis(Vector3.UP, float(s[2])), Vector3(float(s[0]), 0.16, float(s[1])))
	k.group = InteriorKit.Group.FURNITURE
	k.box(&"in_wood", Vector3(0.0, 0.42, 0.0), Vector3(4.0, 0.84, 1.3), Color(0.42, 0.3, 0.18), true)
	for q: int in 5:
		var c: Color = FRUIT[(index + q) % FRUIT.size()]
		k.box_xf(&"in_solid", Transform3D(Basis(Vector3.RIGHT, 0.24), Vector3(-1.6 + 0.8 * float(q), 0.95, 0.0)), Vector3(0.7, 0.2, 1.1), c)
		k.box_xf(&"in_crate", Transform3D(Basis(Vector3.RIGHT, 0.24), Vector3(-1.6 + 0.8 * float(q), 0.9, 0.0)), Vector3(0.76, 0.2, 1.2), Color(0.9, 0.85, 0.75))
	k.group = InteriorKit.Group.DETAIL
	for sx: float in [-2.1, 2.1]:
		for sz: float in [-0.9, 1.3]:
			k.rod(&"in_metal", Vector3(sx, 0.0, sz), Vector3(sx, 2.65 if sz > 0.0 else 3.0, sz), 0.03, IRON, 5)
	k.group = InteriorKit.Group.OUTER
	k.quad(s[3] as StringName, Vector3(-2.3, 2.62, 1.5), Vector3(2.3, 2.62, 1.5), Vector3(2.3, 3.04, -1.0), Vector3(-2.3, 3.04, -1.0), Vector3(0.0, 1.0, 0.16).normalized())
	k.quad(&"metal_dark", Vector3(-2.3, 3.02, -1.0), Vector3(2.3, 3.02, -1.0), Vector3(2.3, 2.6, 1.5), Vector3(-2.3, 2.6, 1.5), Vector3.DOWN)
	k.collide(Vector3(0.0, 2.8, 0.25), Vector3(4.6, 0.14, 2.5))
	k.frame = before
