class_name GarageSt11
extends Landmark
## The abandoned garage at the end of Street 11 (mission 1.1): one brick storey, a roll-up door to the street, a lift
## and half stripped cars, the office with the black notebook, a store with number plates, and a side door to the
## alley where the fresh tyre tracks lead. Lot 24 x 22 m on the south side of the street, the front to the street.
## The gate opens from inside (or with [code]door:gate[/code]); the front bay is free for the car that gets away.

const X0: float = -12.0
const X1: float = 8.0
const Z0: float = -2.5
const Z1: float = -21.5
const FLOOR: float = 0.16
const CLEAR: float = 4.3
const ROOF_Y: float = 4.8
const OFFICE: Rect2 = Rect2(3.4, -9.0, 4.6, 6.5)
const STORE: Rect2 = Rect2(3.4, -21.5, 4.6, 12.5)
const GATE_X: float = -5.6


static func get_size() -> Vector2:
	return Vector2(24.0, 22.0)


static func get_height() -> float:
	return ROOF_Y + 0.8


static func get_spots() -> Dictionary[StringName, Vector3]:
	return {
		&"door": Vector3(1.2, FLOOR, -1.4),
		&"gate": Vector3(GATE_X, FLOOR, -0.8),
		&"inside": Vector3(0.6, FLOOR, -11.0),
		&"getaway_car": Vector3(GATE_X, FLOOR, -7.2),
		&"getaway_exit": Vector3(GATE_X, FLOOR, 3.4),
		&"hood": Vector3(-8.4, FLOOR, -11.6),
		&"chassis": Vector3(-3.0, FLOOR, -17.0),
		&"worker_1": Vector3(-10.2, FLOOR, -16.4),
		&"worker_2": Vector3(-0.8, FLOOR, -15.8),
		&"worker_3": Vector3(-8.2, FLOOR, -8.6),
		&"office": Vector3(5.6, FLOOR, -6.6),
		&"notebook": Vector3(5.4, FLOOR, -4.7),
		&"store": Vector3(5.6, FLOOR, -14.5),
		&"side_door": Vector3(9.4, FLOOR, -14.0),
		&"alley": Vector3(10.0, FLOOR, -6.0),
		&"alley_end": Vector3(10.0, FLOOR, -20.8),
		&"kids_wall": Vector3(-10.6, FLOOR, -1.2),
	}


static func get_spot_yaws() -> Dictionary[StringName, float]:
	return {&"getaway_car": PI, &"getaway_exit": PI, &"kids_wall": 0.0, &"worker_1": -PI * 0.5, &"worker_2": PI * 0.5, &"notebook": PI}


static func get_far_boxes() -> Array[Dictionary]:
	return [{"center": Vector3((X0 + X1) * 0.5, ROOF_Y * 0.5, (Z0 + Z1) * 0.5), "size": Vector3(X1 - X0, ROOF_Y, Z0 - Z1), "facade": &"facade_brick_orange", "cols": 0, "rows": 1}]


static func get_views() -> Dictionary[StringName, Array]:
	return {
		&"front": [Vector3(9.0, 1.75, 11.0), Vector3(-3.0, 2.2, -4.0)],
		&"hall": [Vector3(2.6, 1.75, -4.2), Vector3(-7.0, 1.0, -16.0)],
		&"hall2": [Vector3(-11.0, 1.75, -20.4), Vector3(-1.0, 1.2, -8.0)],
		&"office": [Vector3(3.95, 1.7, -8.4), Vector3(6.6, 1.0, -3.6)],
		&"store": [Vector3(4.0, 1.7, -9.8), Vector3(6.4, 1.1, -20.0)],
		&"alley": [Vector3(10.2, 1.7, 1.0), Vector3(9.6, 1.2, -20.0)],
	}


func _build_landmark() -> void:
	var k: InteriorKit = make_kit(6)
	k.facade = &"facade_brick_orange"
	k.trim = &"trim_dark"
	k.ground_slab(Rect2(-12.0, -22.0, 24.0, 22.0), &"asphalt")
	k.begin_storey(0, FLOOR, CLEAR, ROOF_Y - FLOOR - CLEAR)
	k.room(&"hall", Rect2(X0, Z1, 3.4 - X0, Z0 - Z1), {"floor": &"in_floor_concrete", "wall": &"in_block_painted", "ceiling": &"in_corrugated", "level": 0.45, "day": 0.2})
	k.room(&"office", OFFICE, {"floor": &"in_floor_lino_green", "wall": &"in_plaster_old", "ceiling": &"in_ceiling_old", "level": 0.45, "day": 0.2, "height": 2.8, "lamp": InteriorKit.LAMP_WARM})
	k.room(&"store", STORE, {"floor": &"in_floor_concrete", "wall": &"in_block", "ceiling": &"in_ceiling_old", "level": 0.4, "day": 0.06, "height": 3.2})
	k.opening(&"door", Vector2(GATE_X, Z0), 5.0, {"id": &"gate", "style": &"roller", "door_kind": LandmarkDoor.Kind.ROLLER, "h": 3.5, "locked": true, "pickable": false, "breachable": false, "opens_for_people": false})
	k.opening(&"door", Vector2(1.2, Z0), 1.15, {"id": &"front", "style": &"metal_rust", "breachable": true})
	k.opening(&"window", Vector2(5.7, Z0), 2.0, {"sill": 1.0, "h": 1.3, "boarded": true})
	k.opening(&"door", Vector2(3.4, -7.8), 1.1, {"id": &"office", "style": &"wood_white"})
	k.opening(&"window", Vector2(3.4, -5.0), 2.0, {"sill": 1.0, "h": 1.2, "glass": &"in_glass_clear"})
	k.opening(&"door", Vector2(3.4, -14.0), 1.3, {"id": &"store", "style": &"metal"})
	k.opening(&"door", Vector2(X1, -14.0), 1.2, {"id": &"side", "style": &"metal_rust"})
	for z: float in [-7.0, -12.0, -17.0]:
		k.opening(&"window", Vector2(X0, z), 2.6, {"sill": 2.3, "h": 1.3, "boarded": z == -12.0})
	k.opening(&"window", Vector2(-7.5, Z1), 2.6, {"sill": 2.3, "h": 1.3})
	k.build_storey(0.0)
	_hall(k)
	_rooms(k)
	_outside(k)


func _hall(k: InteriorKit) -> void:
	k.enter(&"hall")
	k.group = InteriorKit.Group.CEILING
	for q: int in 4:
		k.box(&"in_rust", Vector3(-4.3, CLEAR - 0.12, -5.5 - 4.6 * float(q)), Vector3(15.0, 0.24, 0.14), Color(0.32, 0.24, 0.2), false, false)
	k.group = InteriorKit.Group.FURNITURE
	for p: Vector2 in [Vector2(-8.2, -7.6), Vector2(-1.6, -9.4), Vector2(-8.4, -16.4), Vector2(-1.8, -17.0)]:
		k.lamp(&"pendant", p, {"drop": 0.9, "energy": 1.0, "range": 8.0, "color": InteriorKit.LAMP_COLD})
	# Two cars being taken apart: one on the lift, one on stands.
	k.put(&"car_lift", Vector3(-8.4, 0.0, -14.6), 0.0, {"y": 1.1})
	k.put(&"car_shell", Vector3(-8.4, 0.0, -14.6), 0.0, {"lift": 1.15, "color": Color(0.12, 0.2, 0.34), "doors": false})
	k.put(&"car_shell", Vector3(-1.6, 0.0, -18.2), PI * 0.5, {"color": Color(0.38, 0.1, 0.08), "wheels": 1})
	k.put(&"engine_hoist", Vector3(1.4, 0.0, -14.8), -0.6)
	k.put(&"tyres", Vector3(-11.2, 0.0, -5.0), 0.0, {"n": 6})
	k.put(&"tyres", Vector3(-10.3, 0.0, -4.0), 0.4, {"n": 3})
	k.put(&"tyres", Vector3(2.5, 0.0, -20.6), 0.0, {"n": 5})
	k.put_wall(&"workbench", &"left", -9.4, {"w": 2.8, "vise": true, "tools": true})
	k.put_wall(&"workbench", &"back", -10.4, {"w": 2.4, "tools": true})
	k.put_wall(&"shelf", &"right", -11.6, {"w": 2.0, "metal": true, "goods": &"tools", "h": 2.0})
	k.put(&"barrels", Vector3(-11.1, 0.0, -20.4), 0.0, {"n": 3, "color": Color(0.22, 0.26, 0.2)})
	k.put_wall(&"generator", &"back", -5.6, {"gap": 0.7})
	k.put(&"cone", Vector3(-2.4, 0.0, -5.0))
	k.put(&"cone", Vector3(-2.9, 0.0, -4.2), 0.3)
	k.put(&"tarp", Vector3(0.6, 0.0, -6.6), 0.0, {"w": 1.8, "d": 1.2, "h": 1.0})
	k.put_wall(&"extinguisher", &"front", -1.8)
	# Doors, bumpers and a hood that came off the cars lean on the wall.
	for q2: int in 3:
		k.box_xf(&"in_gloss", Transform3D(Basis(Vector3.RIGHT, -0.18) * Basis(Vector3.UP, 0.0), Vector3(-1.8 + 1.15 * float(q2), FLOOR + 0.55, Z1 + 0.5)), Vector3(1.05, 1.1, 0.07),
				[Color(0.38, 0.1, 0.08), Color(0.12, 0.2, 0.34), Color(0.5, 0.5, 0.48)][q2])
	# Oil, and fresh tyre marks from the bay to the gate.
	for oil: Vector3 in [Vector3(-8.0, 0.0, -14.0), Vector3(-1.2, 0.0, -17.6), Vector3(-5.2, 0.0, -10.4), Vector3(1.2, 0.0, -14.4)]:
		k.contact(oil + Vector3(0.0, FLOOR, 0.0), Vector2(1.7, 1.3), 1.3)
	k.put(&"tyre_tracks", Vector3.ZERO, 0.0, {"points": PackedVector3Array([Vector3(GATE_X, 0.0, -9.2), Vector3(GATE_X, 0.0, -2.0), Vector3(-4.8, 0.0, -0.2)])})
	k.interact(&"hood", Vector3(-8.4, 1.4, -12.4), "LM_USE_ENGINE", {"enabled": false, "range": 2.2})
	k.interact(&"chassis", Vector3(-3.4, 0.9, -17.6), "LM_USE_CHASSIS", {"enabled": false, "range": 2.0})
	k.hide_spot(Vector3(2.4, 0.0, -18.8), Vector3.BACK)
	k.hide_spot(Vector3(-11.2, 0.0, -18.6), Vector3.BACK)


func _rooms(k: InteriorKit) -> void:
	k.enter(&"office")
	k.lamp(&"bulb", Vector2(5.7, -5.8), {"energy": 0.75})
	k.put_wall(&"desk", &"front", 5.4, {"w": 1.5, "papers": true, "lamp": true, "phone": true, "color": Color(0.33, 0.24, 0.16)})
	k.put_wall(&"filing", &"right", -5.0, {"n": 2})
	k.put_wall(&"sofa", &"back", 6.4, {"w": 1.7, "worn": true, "color": Color(0.3, 0.2, 0.13)})
	k.put_wall(&"notice_board", &"right", -7.2, {"w": 1.0, "h": 0.7})
	k.put_wall(&"wall_clock", &"back", 4.6)
	k.put(&"trash_bin", Vector3(4.3, 0.0, -3.3))
	k.interact(&"notebook", Vector3(5.7, 0.95, -3.3), "LM_USE_NOTEBOOK", {"enabled": false})
	k.enter(&"store")
	k.lamp(&"bulb", Vector2(5.6, -12.4), {"energy": 0.7})
	k.lamp(&"bulb", Vector2(5.6, -18.4), {"energy": 0.6})
	k.put_wall(&"shelf", &"left", -18.0, {"w": 3.0, "metal": true, "goods": &"boxes", "h": 2.3, "d": 0.5})
	k.put_wall(&"shelf", &"right", -18.4, {"w": 3.6, "metal": true, "goods": &"tools", "h": 2.3, "d": 0.5})
	k.put_wall(&"shelf", &"right", -11.2, {"w": 2.2, "metal": true, "goods": &"boxes", "h": 2.3, "d": 0.5})
	k.put(&"tyres", Vector3(5.7, 0.0, -20.6), 0.0, {"n": 5})
	# Number plates hang in a row.
	k.group = InteriorKit.Group.SMALL
	for q: int in 8:
		k.box(&"in_gloss", Vector3(3.53, FLOOR + 1.3 + 0.28 * float(q % 2), -10.2 - 0.46 * float(q / 2)), Vector3(0.012, 0.13, 0.34), [Color(0.85, 0.85, 0.8), Color(0.75, 0.62, 0.2), Color(0.3, 0.42, 0.6)][q % 3])
		k.box(&"in_solid", Vector3(3.538, FLOOR + 1.3 + 0.28 * float(q % 2), -10.2 - 0.46 * float(q / 2)), Vector3(0.008, 0.06, 0.24), Color(0.12, 0.12, 0.14))
	k.group = InteriorKit.Group.FURNITURE


func _outside(k: InteriorKit) -> void:
	k.enter_outside(FLOOR)
	var body: Rect2 = Rect2(X0, Z1, X1 - X0, Z0 - Z1)
	k.roof(body, ROOF_Y, {"parapet": 0.7})
	k.sign_board("LM_SIGN_GARAGE", Vector2(6.4, 0.75), Vector3(-4.8, 4.75, Z0 + 0.06), 0.0, {"bg": Color(0.2, 0.2, 0.19), "fg": Color(0.62, 0.55, 0.42), "border": Color(0, 0, 0, 0), "night": 0.05})
	for x: float in [X0 + 0.4, -2.4, 2.6, X1 - 0.4]:
		k.put(&"pilaster", Vector3(x, 0.0, Z0), 0.0, {"h": ROOF_Y + 0.4, "w": 0.5})
	k.put(&"graffiti", Vector3(-10.2, 0.0, Z0), 0.0, {"w": 2.6, "h": 1.6, "seed": 21})
	k.put(&"graffiti", Vector3(5.6, 0.0, Z0 + 0.05), 0.0, {"w": 3.2, "h": 1.1, "seed": 14})
	k.put(&"graffiti", Vector3(X1, 0.0, -8.4), PI * 0.5, {"w": 3.6, "h": 1.4, "seed": 17})
	k.put(&"yard_lamp", Vector3(X1, 0.0, -14.0), PI * 0.5, {"h": 2.8})
	k.put(&"downpipe", Vector3(X1, 0.0, -4.0), PI * 0.5, {"h": ROOF_Y - 0.3})
	k.put(&"dumpster", Vector3(X1, 0.0, -18.0), PI * 0.5)
	k.put(&"pallet", Vector3(11.0, 0.0, -10.6), 0.2, {"goods": &"none"})
	k.put(&"tyres", Vector3(11.2, 0.0, -16.4), 0.0, {"n": 4})
	k.put(&"fence", Vector3(X1, 0.0, -21.8), 0.0, {"w": 4.0, "h": 2.4})
	k.put(&"boxes", Vector3(8.7, 0.0, -11.2), 0.2, {"n": 4})
	k.put(&"barrels", Vector3(-11.3, 0.0, -1.2), 0.2, {"n": 1, "color": Color(0.36, 0.2, 0.12)})
	k.put(&"tyre_tracks", Vector3.ZERO, 0.0, {"points": PackedVector3Array([Vector3(6.0, 0.0, -0.4), Vector3(9.0, 0.0, -2.2), Vector3(10.0, 0.0, -5.0), Vector3(10.0, 0.0, -12.0)])})
	k.enter_outside(ROOF_Y, 5)
	k.put(&"roof_vent", Vector3(-6.0, 0.0, -9.0))
	k.put(&"roof_vent", Vector3(-1.0, 0.0, -16.0), 0.0, {"kind": &"box"})
	k.put(&"roof_vent", Vector3(5.8, 0.0, -18.0), 0.0, {"kind": &"chimney"})
