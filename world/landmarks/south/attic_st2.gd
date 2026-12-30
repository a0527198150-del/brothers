class_name AtticSt2
extends Landmark
## Where the roof chase of mission 1.4 begins: house A (right side) with stairs up to the attic flat of the collector,
## whose tall window lets one step out onto the roof of house B; from there a plank leads west over the gap to the Old
## Market's roofs (its far end is spot "plank_end", local x -24 = the district border). Lot 40 x 26 m on the north
## side of Street 2.

const FLOOR: float = 0.16
const LEVELS: Array[float] = [0.16, 4.0, 7.2, 10.4]
const ROOF_A: float = 13.5
const ROOF_B: float = 10.36
const A: Rect2 = Rect2(0.0, -26.0, 20.0, 26.0)
const B: Rect2 = Rect2(-20.0, -26.0, 20.0, 26.0)
const HALL: Rect2 = Rect2(8.4, -6.4, 3.2, 6.4)
const ATTIC: Rect2 = Rect2(0.0, -8.6, 8.4, 8.6)
const PLANK_Z: float = -9.0


static func get_size() -> Vector2:
	return Vector2(40.0, 26.0)


static func get_height() -> float:
	return ROOF_A + 0.8


static func get_spots() -> Dictionary[StringName, Vector3]:
	return {
		&"door": Vector3(10.0, FLOOR, 1.0),
		&"lobby": Vector3(10.0, FLOOR, -3.4),
		&"stairs_top": Vector3(10.0, LEVELS[3], -4.4),
		&"attic": Vector3(5.2, LEVELS[3], -3.6),
		&"bed": Vector3(3.0, LEVELS[3], -5.4),
		&"window": Vector3(1.0, LEVELS[3], -2.6),
		&"roof_start": Vector3(-1.4, ROOF_B, -2.6),
		&"roof_middle": Vector3(-10.0, ROOF_B, -9.0),
		&"roof_west_edge": Vector3(-19.4, ROOF_B, PLANK_Z),
		&"plank_end": Vector3(-23.6, ROOF_B, PLANK_Z),
		&"street_meir": Vector3(-12.0, FLOOR, 2.4),
	}


static func get_spot_yaws() -> Dictionary[StringName, float]:
	return {&"window": PI * 0.5, &"roof_start": PI * 0.5, &"roof_middle": PI * 0.5, &"roof_west_edge": PI * 0.5}


static func get_far_boxes() -> Array[Dictionary]:
	return [{"center": Vector3(10.0, ROOF_A * 0.5, -13.0), "size": Vector3(20.0, ROOF_A, 26.0), "facade": &"facade_brick_orange", "cols": 6, "rows": 4},
			{"center": Vector3(-10.0, ROOF_B * 0.5, -13.0), "size": Vector3(20.0, ROOF_B, 26.0), "facade": &"facade_brick_red", "cols": 6, "rows": 3}]


static func get_views() -> Dictionary[StringName, Array]:
	return {
		&"front": [Vector3(-20.0, 1.75, 22.0), Vector3(2.0, 6.0, -4.0)],
		&"attic": [Vector3(7.6, LEVELS[3] + 1.7, -7.6), Vector3(1.0, LEVELS[3] + 0.9, -1.4)],
		&"roof": [Vector3(-18.6, ROOF_B + 2.2, -21.0), Vector3(-2.0, ROOF_B + 1.0, -2.0)],
		&"plank": [Vector3(-15.0, ROOF_B + 1.75, -7.4), Vector3(-24.0, ROOF_B - 0.4, -9.6)],
	}


func _build_landmark() -> void:
	var k: InteriorKit = make_kit(47)
	k.facade = &"facade_brick_orange"
	k.trim = &"trim_stone"
	k.ground_slab(Rect2(-20.0, -26.0, 40.0, 26.0))
	var house: StairHouse = StairHouse.new(k, A, HALL, 5.4)
	house.levels = LEVELS.duplicate()
	house.top_y = ROOF_A
	house.inside = 4
	house.rnd = 0.33
	house.hall_look["wall"] = &"in_wall_dado_brown"
	house.hall_look["level"] = 0.35
	house.plan = _plan.bind(k)
	house.furnish = _furnish.bind(k, house)
	house.build()
	k.enter_outside(FLOOR)
	k.facade = &"facade_brick_red"
	k.facade_block(B, 0.0, 4.0, {"cols": 0, "side_cols": 0, "sides": "flb", "floors": 1})
	k.facade_block(B, 4.0, ROOF_B, {"cols": 6, "side_cols": 7, "sides": "flb", "floors": 2, "rnd": 0.8})
	k.put(&"shop_front", Vector3(-15.0, 0.0, 0.0), 0.0, {"w": 9.0, "h": 3.9, "sign": "LM_SIGN_BAKERY_CLOSED", "bg": Color(0.35, 0.2, 0.08), "awning": "awning_red"})
	k.put(&"shop_front", Vector3(-5.2, 0.0, 0.0), 0.0, {"w": 9.0, "h": 3.9, "sign": "LM_SIGN_WATCHMAKER", "bg": Color(0.12, 0.13, 0.2)})
	k.put(&"shop_front", Vector3(4.0, 0.0, 0.0), 0.0, {"w": 7.4, "h": 3.9, "sign": "LM_SIGN_BARBER", "bg": Color(0.1, 0.26, 0.28), "open": true})
	k.put(&"shop_front", Vector3(16.0, 0.0, 0.0), 0.0, {"w": 7.4, "h": 3.9, "sign": "LM_SIGN_RADIO_REPAIR", "bg": Color(0.28, 0.14, 0.08)})
	k.put(&"canopy", Vector3(10.0, 0.0, 0.0), 0.0, {"w": 2.4, "d": 1.2, "y": 2.8})
	k.cornice(A, ROOF_A + 0.05, {})
	k.cornice(B, ROOF_B + 0.05, {"out": 0.3})
	k.put(&"downpipe", Vector3(-0.3, 0.0, 0.0), 0.0, {"h": ROOF_B - 0.2})
	k.put(&"ac_unit", Vector3(14.6, LEVELS[2] + 0.5, 0.0))
	k.put(&"ac_unit", Vector3(-8.4, LEVELS[1] + 0.5, 0.0))
	_roof_b(k)
	_roof_a(k)


func _plan(s: int, k: InteriorKit) -> Array:
	if s != 3:
		return []
	k.room(&"attic", ATTIC, {"floor": &"in_floor_wood_old", "wall": &"in_plaster_old", "ceiling": &"in_board", "level": 0.45, "day": 0.35, "lamp": InteriorKit.LAMP_WARM})
	k.opening(&"door", Vector2(8.4, -4.4), 1.1, {"id": &"attic", "style": &"wood"})
	k.opening(&"gap", Vector2(0.0, -2.6), 1.3, {"h": 2.15})
	k.opening(&"window", Vector2(4.4, 0.0), 1.4, {"sill": 0.9, "h": 1.3})
	return [ATTIC]


func _furnish(s: int, k: InteriorKit, house: StairHouse) -> void:
	house.flat_doors(s, [[3, &"left"]], Color(0.32, 0.2, 0.12))
	if s == 0:
		k.put_wall(&"mail_boxes", &"left", -4.6, {"nx": 4, "ny": 2})
	if s != 3:
		return
	k.enter(&"attic")
	k.lamp(&"bulb", Vector2(4.4, -4.6), {"energy": 0.7})
	k.group = InteriorKit.Group.CEILING
	for q: int in 5:
		k.box(&"in_wood", Vector3(4.2, LEVELS[3] + 2.7, -0.9 - 1.7 * float(q)), Vector3(8.0, 0.16, 0.12), Color(0.34, 0.24, 0.15), false, false)
	k.group = InteriorKit.Group.FURNITURE
	k.put_wall(&"bed", &"back", 2.6, {"w": 0.95, "unmade": true, "color": Color(0.4, 0.36, 0.28)})
	k.put(&"crate", Vector3(1.6, 0.0, -7.9), 0.1, {"s": Vector3(0.5, 0.5, 0.5), "cover": false})
	k.put_wall(&"wardrobe", &"back", 5.4, {"w": 1.2, "hide": true})
	k.put(&"table", Vector3(5.8, 0.0, -2.0), 0.0, {"w": 1.0, "d": 0.7, "chairs": 2})
	k.put(&"boxes", Vector3(7.5, 0.0, -0.9), 0.2, {"n": 4})
	k.put_wall(&"sofa", &"right", -6.8, {"w": 1.4, "worn": true, "color": Color(0.26, 0.24, 0.3)})
	k.put(&"rug", Vector3(3.6, 0.0, -4.2), 0.2, {"w": 2.2, "d": 1.4, "color": Color(0.32, 0.2, 0.16)})
	# The wings of the tall window stand open.
	for sz: float in [-1.0, 1.0]:
		k.box_xf(&"in_wood", Transform3D(Basis(Vector3.UP, sz * 0.5), Vector3(-0.26, LEVELS[3] + 1.05, -2.6 + sz * 0.92)), Vector3(0.04, 2.05, 0.62), Color(0.5, 0.52, 0.45))


func _roof_b(k: InteriorKit) -> void:
	k.enter_outside(ROOF_B, 3)
	k.roof(B, ROOF_B, {"parapet": 0.7, "gaps": [[&"left", PLANK_Z - 0.7, PLANK_Z + 0.7], [&"right", -3.4, -1.8]]})
	k.roof_guard(B, ROOF_B, [[&"left", PLANK_Z - 0.7, PLANK_Z + 0.7], [&"right", -26.0, 0.0]])
	for side: float in [-0.78, 0.78]:
		k.guard_line(Vector3(-24.2, ROOF_B, PLANK_Z + side), Vector3(-19.8, ROOF_B, PLANK_Z + side))
	# The plank to the neighbour across the district border.
	k.group = InteriorKit.Group.DETAIL
	for z: float in [-0.24, 0.0, 0.24]:
		k.box(&"in_crate", Vector3(-22.0, ROOF_B - 0.03, PLANK_Z + z), Vector3(4.6, 0.06, 0.22), Color(0.95, 0.9, 0.82), false, false)
	k.collide(Vector3(-22.0, ROOF_B - 0.06, PLANK_Z), Vector3(4.6, 0.12, 1.5))
	k.group = InteriorKit.Group.FURNITURE
	k.put(&"clothes_line", Vector3(-8.6, 0.0, -4.0), PI * 0.5, {"w": 4.6})
	k.put(&"clothes_line", Vector3(-12.6, 0.0, -14.0), 0.0, {"w": 5.4})
	k.put(&"roof_vent", Vector3(-5.0, 0.0, -9.6), 0.0, {"kind": &"box"})
	k.put(&"roof_vent", Vector3(-14.6, 0.0, -4.4))
	k.put(&"roof_vent", Vector3(-17.6, 0.0, -20.0), 0.0, {"kind": &"chimney"})
	k.put(&"roof_vent", Vector3(-3.0, 0.0, -21.0), 0.0, {"kind": &"chimney"})
	k.put(&"roof_hut", Vector3(-8.0, 0.0, -20.0))
	k.put(&"dish", Vector3(-16.4, 0.0, -11.6), 0.5)
	k.put(&"crates", Vector3(-11.0, 0.0, -8.4), 0.2, {"nx": 2, "nz": 1, "ny": 1})
	k.put(&"antenna", Vector3(-2.4, 0.0, -14.0), 0.0, {"h": 3.6})


func _roof_a(k: InteriorKit) -> void:
	k.facade = &"facade_brick_orange"
	k.enter_outside(ROOF_A, 5)
	k.put(&"water_tank", Vector3(14.0, 0.0, -17.0))
	k.put(&"roof_hut", Vector3(6.0, 0.0, -14.0))
	k.put(&"roof_vent", Vector3(17.0, 0.0, -6.0), 0.0, {"kind": &"chimney"})
