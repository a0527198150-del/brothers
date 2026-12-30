class_name PetrolStation
extends Landmark
## The Liberty ("ha-Herut") petrol station, corner of Street 10 and Liberty Avenue: a lit canopy over two islands with four pumps, a
## small shop with a store room and an office, a toilet round the corner and a workshop with a pit. Lot 38 x 26 m on
## the south side of Street 10, front to the street; Liberty Avenue is on its left side (local -X).

const FLOOR: float = 0.16
const CANOPY_Y: float = 4.7
const SHOP: Rect2 = Rect2(-15.0, -24.0, 12.0, 6.4)
const STORE: Rect2 = Rect2(-3.0, -24.0, 4.4, 6.4)
const WORKSHOP: Rect2 = Rect2(4.0, -25.0, 12.0, 9.4)


static func get_size() -> Vector2:
	return Vector2(38.0, 26.0)


static func get_height() -> float:
	return 5.2


static func get_spots() -> Dictionary[StringName, Vector3]:
	return {
		&"door": Vector3(-7.0, FLOOR, -16.6),
		&"pump_1": Vector3(-8.0, FLOOR, -5.6),
		&"pump_2": Vector3(-1.0, FLOOR, -5.6),
		&"pump_3": Vector3(-8.0, FLOOR, -13.4),
		&"pump_4": Vector3(-1.0, FLOOR, -13.4),
		&"car_pump": Vector3(-4.5, FLOOR, -4.6),
		&"shop": Vector3(-9.0, FLOOR, -20.8),
		&"till": Vector3(-13.6, FLOOR, -21.4),
		&"store": Vector3(-0.8, FLOOR, -20.8),
		&"toilet": Vector3(-16.2, FLOOR, -22.6),
		&"workshop": Vector3(8.0, FLOOR, -14.6),
		&"workshop_in": Vector3(6.0, FLOOR, -18.4),
		&"tow_truck": Vector3(13.0, FLOOR, -9.0),
		&"exit_street": Vector3(10.0, FLOOR, 1.2),
	}


static func get_spot_yaws() -> Dictionary[StringName, float]:
	return {&"till": PI * 0.5, &"car_pump": PI * 0.5, &"tow_truck": 0.0}


static func get_far_boxes() -> Array[Dictionary]:
	return [{"center": Vector3(-7.0, 2.0, -20.8), "size": Vector3(16.4, 4.0, 6.4), "facade": &"facade_stone_beige", "cols": 0, "rows": 1},
			{"center": Vector3(10.0, 2.4, -20.3), "size": Vector3(12.0, 4.8, 9.4), "facade": &"facade_stone_beige", "cols": 0, "rows": 1},
			{"center": Vector3(-4.5, CANOPY_Y + 0.4, -9.5), "size": Vector3(17.0, 0.8, 12.6), "facade": &"facade_stone_grey", "cols": 0, "rows": 1}]


static func get_views() -> Dictionary[StringName, Array]:
	return {
		&"front": [Vector3(-17.0, 1.75, 11.0), Vector3(0.0, 2.6, -13.0)],
		&"night": [Vector3(10.0, 2.4, 8.0), Vector3(-6.0, 2.4, -13.0), {"night": true}],
		&"shop": [Vector3(-3.8, 1.75, -18.4), Vector3(-13.0, 1.1, -22.4)],
		&"workshop": [Vector3(4.8, 1.75, -16.4), Vector3(13.0, 0.9, -23.4)],
		&"pumps": [Vector3(-13.0, 1.7, -8.0), Vector3(0.0, 1.4, -10.4)],
	}


func _build_landmark() -> void:
	var k: InteriorKit = make_kit(37)
	k.facade = &"facade_stone_beige"
	k.trim = &"trim_dark"
	k.ground_slab(Rect2(-19.0, -26.0, 38.0, 26.0), &"asphalt")
	k.begin_storey(0, FLOOR, 3.3, 0.55)
	k.room(&"shop", SHOP, {"floor": &"in_floor_tile", "wall": &"in_plaster_white", "ceiling": &"in_ceiling_tile", "level": 0.95, "day": 0.4, "lamp": InteriorKit.LAMP_COLD})
	k.room(&"store", STORE, {"floor": &"in_floor_concrete", "wall": &"in_block_painted", "ceiling": &"in_ceiling", "level": 0.55, "day": 0.0})
	k.opening(&"door", Vector2(-7.0, -17.6), 1.8, {"id": &"front", "style": &"glass", "door_kind": LandmarkDoor.Kind.SLIDING, "h": 2.3})
	for x: float in [-12.0, -4.6]:
		k.opening(&"shopfront", Vector2(x, -17.6), 3.4 if x < -8.0 else 1.9, {"sill": 0.5, "h": 2.3})
	k.opening(&"door", Vector2(-3.0, -20.4), 1.1, {"id": &"store", "style": &"wood_white"})
	k.opening(&"door", Vector2(-0.8, -24.0), 1.1, {"id": &"back", "style": &"metal"})
	k.build_storey(0.0)
	k.begin_storey(0, FLOOR, 4.1, 0.5)
	k.room(&"workshop", WORKSHOP, {"floor": &"in_floor_concrete", "wall": &"in_block_painted", "ceiling": &"in_corrugated", "level": 0.65, "day": 0.25, "lamp": InteriorKit.LAMP_COLD})
	k.opening(&"door", Vector2(8.0, -15.6), 4.4, {"id": &"workshop", "style": &"roller", "door_kind": LandmarkDoor.Kind.ROLLER, "h": 3.4, "start_open": true, "opens_for_people": false})
	k.opening(&"door", Vector2(13.6, -15.6), 1.1, {"id": &"workshop_side", "style": &"metal_green"})
	k.opening(&"window", Vector2(16.0, -20.4), 2.6, {"sill": 1.6, "h": 1.4})
	k.build_storey(0.0)
	_shop(k)
	_workshop(k)
	_forecourt(k)


func _shop(k: InteriorKit) -> void:
	k.enter(&"shop")
	for x: float in [-12.6, -9.0, -5.4]:
		k.lamp(&"panel", Vector2(x, -20.8), {"energy": 0.9})
	k.put(&"counter", Vector3(-12.6, 0.0, -21.4), PI * 0.5, {"w": 2.6, "register": true, "color": Color(0.62, 0.14, 0.1)})
	k.put_wall(&"shelf", &"left", -21.4, {"w": 2.4, "goods": &"boxes", "h": 2.0, "d": 0.3})
	k.put_wall(&"cooler", &"back", -9.4, {"w": 1.9})
	k.put_wall(&"cooler", &"back", -7.2, {"w": 1.9})
	k.put(&"gondola", Vector3(-8.4, 0.0, -20.2), 0.0, {"w": 3.0})
	k.put_wall(&"shelf", &"right", -22.6, {"w": 1.8, "goods": &"bottles", "h": 1.9})
	k.put_wall(&"map_board", &"back", -5.0, {"w": 1.4, "h": 1.0})
	k.put(&"trash_bin", Vector3(-5.8, 0.0, -18.3))
	k.cover(Vector3(-13.6, 0.0, -21.4), Vector3.RIGHT)
	k.enter(&"store")
	k.lamp(&"tube", Vector2(-0.8, -20.8), {"energy": 0.7})
	k.put_wall(&"shelf", &"right", -20.6, {"w": 3.0, "goods": &"boxes", "metal": true, "h": 2.4, "d": 0.5})
	k.put_wall(&"desk", &"front", -1.0, {"w": 1.3, "papers": true, "phone": true})
	k.put(&"boxes", Vector3(-2.2, 0.0, -23.0), 0.2, {"n": 4})


func _workshop(k: InteriorKit) -> void:
	k.enter(&"workshop")
	for x: float in [6.8, 12.6]:
		k.lamp(&"tube", Vector2(x, -20.0), {"energy": 0.9})
	k.put(&"car_lift", Vector3(8.0, 0.0, -20.4), 0.0, {"y": 0.2})
	k.put_wall(&"workbench", &"back", 13.0, {"w": 3.0, "vise": true, "tools": true})
	k.put_wall(&"shelf", &"back", 9.0, {"w": 2.4, "goods": &"tools", "metal": true, "h": 2.0})
	k.put_wall(&"shelf", &"right", -17.8, {"w": 1.8, "goods": &"bottles", "metal": true, "h": 1.8})
	k.put(&"tyres", Vector3(14.9, 0.0, -23.0), 0.0, {"n": 5})
	k.put(&"tyres", Vector3(14.9, 0.0, -22.0), 0.2, {"n": 3})
	k.put(&"engine_hoist", Vector3(12.6, 0.0, -19.6), 0.8)
	k.put_wall(&"extinguisher", &"left", -17.0)
	k.put(&"barrels", Vector3(5.1, 0.0, -23.8), 0.0, {"n": 2, "color": Color(0.16, 0.24, 0.4)})


func _forecourt(k: InteriorKit) -> void:
	k.enter_outside(FLOOR)
	k.roof(Rect2(SHOP.position, Vector2(16.4, 6.4)), 4.0, {"parapet": 0.5, "coping": &"metal_dark"})
	k.roof(WORKSHOP, 4.75, {"parapet": 0.4, "coping": &"metal_dark"})
	# Canopy: a white slab with a red band that glows at night, four columns, lamps underneath.
	k.group = InteriorKit.Group.OUTER
	var c: Vector3 = Vector3(-4.5, CANOPY_Y, -9.5)
	k.box(&"in_gloss", c + Vector3(0.0, 0.4, 0.0), Vector3(17.0, 0.7, 12.6), Color(0.82, 0.82, 0.79), false, false)
	k.collide(c + Vector3(0.0, 0.4, 0.0), Vector3(17.0, 0.7, 12.6))
	k.group = InteriorKit.Group.DETAIL
	k.box(&"in_glow", c + Vector3(0.0, 0.42, 6.32), Vector3(17.06, 0.34, 0.05), Color(0.62, 0.07, 0.05), false, false)
	k.box(&"in_glow", c + Vector3(-8.52, 0.42, 0.0), Vector3(0.05, 0.34, 12.6), Color(0.62, 0.07, 0.05), false, false)
	k.box(&"in_glow", c + Vector3(8.52, 0.42, 0.0), Vector3(0.05, 0.34, 12.6), Color(0.62, 0.07, 0.05), false, false)
	for lx: float in [-5.5, 0.0, 5.5]:
		for lz: float in [-3.8, 3.8]:
			k.box(&"lamp_glow", c + Vector3(lx, 0.03, lz), Vector3(1.4, 0.04, 0.5), Color.WHITE, false, false)
	for sx: float in [-3.5, 3.5]:
		for sz: float in [-1.0, 1.0]:
			k.box(&"in_gloss", Vector3(c.x + sx, FLOOR + (CANOPY_Y - FLOOR) * 0.5, c.z + sz * 0.0 + sz * 2.6), Vector3(0.36, CANOPY_Y - FLOOR, 0.36), Color(0.8, 0.8, 0.77), true)
	k.sign_board("LM_SIGN_PETROL", Vector2(5.0, 0.62), c + Vector3(-4.6, 0.42, 6.36), 0.0, {"bg": Color(0.62, 0.07, 0.05), "fg": Color(1.0, 0.97, 0.9), "border": Color(0, 0, 0, 0), "night": 1.6})
	k.group = InteriorKit.Group.FURNITURE
	# Islands with pumps.
	for q: int in 2:
		var z: float = -7.2 - 4.6 * float(q)
		k.box(&"in_concrete", Vector3(-4.5, FLOOR + 0.07, z), Vector3(11.0, 0.14, 1.1), Color(1.1, 1.1, 1.08), true)
		for px: float in [-8.0, -1.0]:
			k.put(&"fuel_pump", Vector3(px, 0.05, z), 0.0)
		k.put(&"trash_bin", Vector3(-4.5, 0.14, z))
	# Sign mast at the corner: price board without a brand.
	k.group = InteriorKit.Group.OUTER
	k.box(&"in_gloss", Vector3(-17.4, 3.2, -1.2), Vector3(0.4, 6.4, 0.5), Color(0.8, 0.8, 0.77), true)
	k.box(&"in_gloss", Vector3(-15.9, 5.4, -1.2), Vector3(3.4, 2.4, 0.4), Color(0.62, 0.08, 0.06), false, false)
	k.group = InteriorKit.Group.FURNITURE
	k.sign_board("LM_SIGN_PETROL", Vector2(3.1, 0.8), Vector3(-15.9, 6.1, -0.98), 0.0, {"bg": Color(0.62, 0.08, 0.06), "border": Color(0, 0, 0, 0), "night": 1.5})
	k.sign_board("LM_SIGN_PETROL_PRICE", Vector2(3.1, 1.0), Vector3(-15.9, 5.05, -0.98), 0.0, {"bg": Color(0.05, 0.06, 0.07), "fg": Color(1.0, 0.75, 0.3), "border": Color(0.3, 0.3, 0.3), "night": 1.5})
	k.sign_board("LM_SIGN_PETROL_SHOP", Vector2(6.0, 0.55), Vector3(-8.0, 3.62, -17.54), 0.0, {"bg": Color(0.62, 0.08, 0.06), "night": 1.2, "border": Color(0, 0, 0, 0)})
	k.sign_board("LM_SIGN_WORKSHOP", Vector2(4.6, 0.6), Vector3(8.0, 4.32, -15.54), 0.0, {"bg": Color(0.12, 0.14, 0.16), "night": 0.5})
	k.put(&"closed_door", Vector3(-15.0, 0.0, -22.6), -PI * 0.5, {"steel": true, "text": "LM_SIGN_TOILET", "color": Color(0.35, 0.4, 0.42)})
	k.put(&"dumpster", Vector3(2.7, 0.0, -24.4), 0.0)
	k.put(&"meter_box", Vector3(-3.6, 0.0, -17.6))
	k.put(&"tyres", Vector3(16.6, 0.0, -17.0), 0.0, {"n": 4})
	k.put(&"hedge", Vector3(-11.6, 0.0, -0.8), 0.0, {"w": 5.6, "h": 0.6})
	k.put(&"hedge", Vector3(16.6, 0.0, -0.8), 0.0, {"w": 4.0, "h": 0.6})
	k.put(&"parking", Vector3(13.4, 0.0, -9.0), 0.0, {"n": 2, "w": 3.2, "d": 5.6})
	k.put(&"ac_unit", Vector3(1.4, 1.6, -21.0), PI * 0.5)
	for x: float in [-13.4, -10.4]:
		k.put(&"boxes", Vector3(x, 0.0, -17.2), 0.0, {"n": 1})
	k.cover(Vector3(-4.5, 0.0, -6.2), Vector3.FORWARD, false)
	k.enter_outside(4.0, 5)
	k.put(&"roof_vent", Vector3(-9.0, 0.0, -21.6), 0.0, {"kind": &"box"})
