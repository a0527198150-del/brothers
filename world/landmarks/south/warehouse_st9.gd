class_name WarehouseSt9
extends Landmark
## The gang's warehouse on Street 9 (missions 0.2 and 0.3): a brick hall full of racks and crates between which one
## can sneak, the truck gate and the guarded door on the street, the foremen's cabin with the delivery list and a
## gallery on top of it, the guard room, the back door with its old lock to the yard, a caged ladder to the flat
## roof with two guard posts. The station's stolen gear stands in crates with depot stickers near the cabin.
## Guard spots: 2 at the front, 2 on the roof, 1 in the shade by the rubbish container in the alley, 2 in the hall.

const X0: float = -19.0
const X1: float = 25.0
const Z0: float = -2.0
const Z1: float = -32.0
const FLOOR: float = 0.16
const CLEAR: float = 6.4
const ROOF_Y: float = 7.0
const CABIN: Rect2 = Rect2(12.0, -32.0, 13.0, 9.0)
const GUARDS: Rect2 = Rect2(16.0, -9.0, 9.0, 7.0)
const CABIN_H: float = 2.9
const DECK_Y: float = 3.35


static func get_size() -> Vector2:
	return Vector2(50.0, 56.0)


static func get_height() -> float:
	return ROOF_Y + 0.9


static func get_spots() -> Dictionary[StringName, Vector3]:
	return {
		&"door": Vector3(8.0, FLOOR, 0.6),
		&"gate": Vector3(-9.0, FLOOR, 0.6),
		&"back": Vector3(3.0, FLOOR, -34.2),
		&"alley": Vector3(-22.0, FLOOR, -14.0),
		&"yard": Vector3(-6.0, FLOOR, -44.0),
		&"van": Vector3(10.0, FLOOR, -41.0),
		&"yard_gate": Vector3(-14.0, FLOOR, -54.5),
		&"inside": Vector3(3.0, FLOOR, -30.2),
		&"hall": Vector3(-4.0, FLOOR, -17.4),
		&"gear": Vector3(9.6, FLOOR, -26.4),
		&"office": Vector3(18.0, FLOOR, -26.0),
		&"list": Vector3(20.8, FLOOR, -29.4),
		&"gallery": Vector3(16.0, FLOOR + DECK_Y, -27.0),
		&"guard_room": Vector3(20.0, FLOOR, -5.6),
		&"roof": Vector3(3.0, ROOF_Y, -17.0),
		&"roof_ladder": Vector3(-20.2, FLOOR, -27.0),
		&"guard_front_1": Vector3(5.6, FLOOR, -0.6),
		&"guard_front_2": Vector3(-13.6, FLOOR, -0.6),
		&"guard_roof_1": Vector3(-14.0, ROOF_Y, -5.0),
		&"guard_roof_2": Vector3(21.0, ROOF_Y, -28.0),
		&"guard_bin": Vector3(-23.6, FLOOR, -6.4),
		&"guard_hall_1": Vector3(-12.0, FLOOR, -11.2),
		&"guard_hall_2": Vector3(6.4, FLOOR, -11.4),
		&"hidden_guard": Vector3(-17.4, FLOOR, -30.4),
	}


static func get_spot_yaws() -> Dictionary[StringName, float]:
	return {&"guard_front_1": PI, &"guard_front_2": PI, &"guard_roof_1": PI, &"guard_roof_2": 0.0, &"guard_bin": PI, &"back": 0.0, &"list": 0.0}


static func get_patrols() -> Dictionary[StringName, PackedVector3Array]:
	return {
		&"hall_west": PackedVector3Array([Vector3(-12.0, FLOOR, -11.2), Vector3(-17.4, FLOOR, -11.2), Vector3(-17.4, FLOOR, -23.4), Vector3(-4.0, FLOOR, -23.4), Vector3(-4.0, FLOOR, -11.2)]),
		&"hall_east": PackedVector3Array([Vector3(6.4, FLOOR, -11.4), Vector3(14.0, FLOOR, -11.4), Vector3(14.0, FLOOR, -21.4), Vector3(6.4, FLOOR, -21.4)]),
		&"roof": PackedVector3Array([Vector3(-14.0, ROOF_Y, -5.0), Vector3(20.0, ROOF_Y, -5.0), Vector3(21.0, ROOF_Y, -28.0), Vector3(-14.0, ROOF_Y, -28.0)]),
	}


static func get_far_boxes() -> Array[Dictionary]:
	return [{"center": Vector3((X0 + X1) * 0.5, ROOF_Y * 0.5, (Z0 + Z1) * 0.5), "size": Vector3(X1 - X0, ROOF_Y, Z0 - Z1), "facade": &"facade_brick_dark", "cols": 0, "rows": 1}]


static func get_views() -> Dictionary[StringName, Array]:
	return {
		&"front": [Vector3(-24.0, 1.7, 15.0), Vector3(2.0, 2.8, -4.0)],
		&"hall": [Vector3(-17.8, 1.75, -3.2), Vector3(4.0, 1.6, -20.0)],
		&"hall2": [Vector3(10.5, 1.75, -21.6), Vector3(-10.0, 1.4, -14.0)],
		&"gear": [Vector3(5.8, 1.7, -23.0), Vector3(13.0, 1.4, -29.0)],
		&"office": [Vector3(13.0, 1.7, -23.8), Vector3(22.0, 1.0, -30.5)],
		&"guards": [Vector3(16.9, 1.7, -8.2), Vector3(24.0, 0.9, -3.4)],
		&"yard": [Vector3(12.0, 2.2, -52.0), Vector3(1.0, 2.4, -32.0)],
		&"roof": [Vector3(-17.5, ROOF_Y + 2.0, -30.5), Vector3(4.0, ROOF_Y + 0.5, -8.0)],
	}


func _build_landmark() -> void:
	var k: InteriorKit = make_kit(9)
	k.facade = &"facade_brick_dark"
	k.trim = &"trim_dark"
	k.ground_slab(Rect2(-25.0, -56.0, 50.0, 56.0), &"asphalt")
	k.begin_storey(0, FLOOR, CLEAR, ROOF_Y - FLOOR - CLEAR)
	k.room(&"hall", Rect2(X0, Z1, X1 - X0, Z0 - Z1), {"floor": &"in_floor_concrete", "wall": &"in_brick_white", "ceiling": &"in_corrugated", "level": 0.5, "day": 0.16})
	_build_hall_walls(k)
	_hall(k)
	_cabin(k)
	_guard_room(k)
	_outside(k)
	_roof(k)


## The hall is one room; the cabin and the guard room stand in it as partitions, so the plan is given as pieces.
func _build_hall_walls(k: InteriorKit) -> void:
	k.room(&"cabin", CABIN, {"floor": &"in_floor_wood_old", "wall": &"in_wood_panel", "ceiling": &"in_ceiling_old", "level": 0.6, "day": 0.05, "height": CABIN_H, "partition": &"hall", "lamp": InteriorKit.LAMP_WARM})
	k.room(&"guards", GUARDS, {"floor": &"in_floor_lino", "wall": &"in_wall_dado_brown", "ceiling": &"in_ceiling_old", "level": 0.6, "day": 0.12, "height": CABIN_H, "partition": &"hall"})
	k.replace_room(&"hall", [Rect2(X0, Z1, 12.0 - X0, Z0 - Z1), Rect2(12.0, -23.0, 4.0, 21.0), Rect2(16.0, -23.0, 9.0, 14.0)])
	k.opening(&"door", Vector2(-9.0, Z0), 5.2, {"id": &"gate", "style": &"roller", "door_kind": LandmarkDoor.Kind.ROLLER, "h": 4.2, "locked": true, "pickable": false, "breachable": false, "opens_for_people": false})
	k.opening(&"door", Vector2(8.0, Z0), 1.3, {"id": &"front", "style": &"metal_red", "locked": true})
	k.opening(&"door", Vector2(3.0, Z1), 1.2, {"id": &"back", "style": &"metal_rust", "locked": true, "locked_prompt": "LM_DOOR_OLD_LOCK"})
	k.opening(&"door", Vector2(12.0, -26.6), 1.15, {"id": &"cabin", "style": &"wood"})
	k.opening(&"window", Vector2(15.0, -23.0), 2.2, {"sill": 1.0, "h": 1.2, "glass": &"in_glass_clear"})
	k.opening(&"window", Vector2(20.0, -23.0), 2.2, {"sill": 1.0, "h": 1.2, "glass": &"in_glass_clear"})
	k.opening(&"door", Vector2(17.4, -9.0), 1.15, {"id": &"guards", "style": &"wood"})
	k.opening(&"window", Vector2(16.0, -5.4), 1.8, {"sill": 1.0, "h": 1.1, "glass": &"in_glass_clear"})
	k.opening(&"window", Vector2(21.0, Z0), 1.6, {"sill": 1.1, "h": 1.2, "bars": true})
	for q: int in 5:
		k.opening(&"window", Vector2(X0, -5.4 - 5.6 * float(q)), 2.6, {"sill": 4.1, "h": 1.5})
	for x: float in [-16.0, -2.0, 4.0, 14.0]:
		k.opening(&"window", Vector2(x, Z0), 2.4, {"sill": 4.3, "h": 1.3})
	for x2: float in [-14.0, -8.0, -2.0]:
		k.opening(&"window", Vector2(x2, Z1), 2.4, {"sill": 4.3, "h": 1.3, "boarded": x2 == -8.0})
	k.build_storey(0.0)


func _hall(k: InteriorKit) -> void:
	k.enter(&"hall")
	# Roof trusses.
	k.group = InteriorKit.Group.CEILING
	for q: int in 5:
		var z: float = -5.0 - 6.0 * float(q)
		k.box(&"in_metal", Vector3(3.0, CLEAR - 0.1, z), Vector3(43.4, 0.12, 0.16), Color(0.3, 0.32, 0.33), false, false)
		k.box(&"in_metal", Vector3(3.0, CLEAR - 0.85, z), Vector3(43.4, 0.1, 0.12), Color(0.3, 0.32, 0.33), false, false)
		for p: int in 22:
			var x: float = -18.7 + 1.97 * float(p)
			k.rod(&"in_metal", Vector3(x, CLEAR - 0.85, z), Vector3(x + 0.985, CLEAR - 0.1, z), 0.025, Color(0.3, 0.32, 0.33), 4)
			k.rod(&"in_metal", Vector3(x + 0.985, CLEAR - 0.1, z), Vector3(x + 1.97, CLEAR - 0.85, z), 0.025, Color(0.3, 0.32, 0.33), 4)
	k.group = InteriorKit.Group.FURNITURE
	for x2: float in [-13.0, -4.0, 6.0]:
		for z2: float in [-8.0, -17.0, -26.0]:
			k.lamp(&"pendant", Vector2(x2, z2), {"drop": 1.3, "energy": 1.1, "range": 10.0, "color": InteriorKit.LAMP_COLD})
	k.lamp(&"pendant", Vector2(20.0, -16.0), {"drop": 1.3, "energy": 1.1, "range": 10.0, "color": InteriorKit.LAMP_COLD})
	# Racks: three long rows with a cross aisle, then a maze of crates on the west and south.
	k.put(&"rack", Vector3(-12.4, 0.0, -14.0), 0.0, {"w": 8.1, "h": 4.2})
	k.put(&"rack", Vector3(1.4, 0.0, -14.0), 0.0, {"w": 8.1, "h": 4.2})
	k.put(&"rack", Vector3(-12.4, 0.0, -20.4), 0.0, {"w": 8.1, "h": 4.2})
	k.put(&"rack", Vector3(1.4, 0.0, -20.4), 0.0, {"w": 8.1, "h": 4.2})
	k.put(&"rack", Vector3(20.4, 0.0, -16.2), 0.0, {"w": 5.4, "h": 4.2})
	k.put(&"crates", Vector3(-15.8, 0.0, -26.4), 0.0, {"nx": 3, "nz": 2, "ny": 2})
	k.put(&"crates", Vector3(-9.6, 0.0, -26.6), 0.0, {"nx": 2, "nz": 2, "ny": 2})
	k.put(&"crates", Vector3(-9.8, 0.0, -30.6), 0.0, {"nx": 4, "nz": 1, "ny": 1})
	k.put(&"crates", Vector3(-3.4, 0.0, -28.4), PI * 0.5, {"nx": 4, "nz": 1, "ny": 2})
	k.put(&"crates", Vector3(6.4, 0.0, -28.8), PI * 0.5, {"nx": 3, "nz": 1, "ny": 1})
	k.put(&"pallet", Vector3(0.6, 0.0, -25.4), 0.0, {"goods": &"boxes", "h": 1.0})
	k.put(&"pallet", Vector3(-0.8, 0.0, -9.6), 0.1, {"goods": &"sacks", "h": 0.9})
	k.put(&"pallet", Vector3(3.2, 0.0, -9.2), -0.1, {"goods": &"drums"})
	k.put(&"pallet", Vector3(10.2, 0.0, -13.4), 0.2, {"goods": &"boxes", "h": 1.3})
	k.put(&"pallet", Vector3(12.6, 0.0, -17.4), 0.0, {"goods": &"bricks", "h": 0.8})
	k.put(&"forklift", Vector3(-6.6, 0.0, -8.4), 2.5)
	k.put(&"pallet_truck", Vector3(13.8, 0.0, -6.0), 0.6)
	k.put(&"barrels", Vector3(-17.8, 0.0, -17.0), 0.0, {"n": 4})
	k.put(&"tarp", Vector3(8.6, 0.0, -18.6), 0.0, {"w": 2.2, "d": 1.4, "h": 1.2})
	k.put_wall(&"workbench", &"left", -9.4, {"w": 2.6})
	k.put_wall(&"extinguisher", &"front", 6.6)
	k.put(&"tyres", Vector3(-17.9, 0.0, -4.2), 0.0, {"n": 4})
	# The stolen gear of the station: crates with depot stickers.
	for q2: int in 3:
		k.put(&"crate", Vector3(10.6, 0.0, -25.0 - 1.15 * float(q2)), -PI * 0.5, {"s": Vector3(1.0, 0.75, 0.75), "police": true, "open": q2 == 1})
	k.put(&"crate", Vector3(10.6, 0.77, -25.0), -PI * 0.5, {"s": Vector3(0.9, 0.6, 0.65), "police": true, "cover": false})
	k.interact(&"gear", Vector3(10.2, 0.9, -26.2), "LM_USE_GEAR", {"enabled": false, "range": 2.0})
	# The gallery over the cabin with its steel stairs.
	k.enter(&"hall")
	k.deck(CABIN.grow_individual(0.0, 0.0, 0.0, 0.1), FLOOR + DECK_Y, {"top": &"in_board"})
	k.stairs(Vector2(11.2, -23.2), 0.0, 1.0, DECK_Y, 5.4, {"style": &"open", "rails": &"left"})
	k.deck(Rect2(10.6, -29.9, 1.45, 1.35), FLOOR + DECK_Y)
	k.rail(Vector3(12.05, FLOOR + DECK_Y, -28.5), Vector3(12.05, FLOOR + DECK_Y, -22.9))
	k.rail(Vector3(12.05, FLOOR + DECK_Y, -22.9), Vector3(24.7, FLOOR + DECK_Y, -22.9))
	k.rail(Vector3(10.65, FLOOR + DECK_Y, -28.6), Vector3(10.65, FLOOR + DECK_Y, -29.9))
	k.rail(Vector3(10.65, FLOOR + DECK_Y, -29.88), Vector3(12.0, FLOOR + DECK_Y, -29.88))
	k.put(&"boxes", Vector3(21.0, DECK_Y, -30.8), 0.0, {"n": 5})
	k.put(&"crate", Vector3(23.6, DECK_Y, -27.0), 0.2, {})
	k.put(&"rug", Vector3(17.6, DECK_Y, -26.0), 0.0, {"w": 2.0, "d": 1.2, "color": Color(0.24, 0.23, 0.2)})
	k.hide_spot(Vector3(-17.6, 0.0, -30.6), Vector3.BACK)
	k.hide_spot(Vector3(-13.0, 0.0, -30.8), Vector3.BACK)
	k.hide_spot(Vector3(23.6, 0.0, -20.0), Vector3.LEFT)


func _cabin(k: InteriorKit) -> void:
	k.enter(&"cabin")
	k.lamp(&"bulb", Vector2(16.0, -27.6), {"energy": 0.8})
	k.lamp(&"bulb", Vector2(21.4, -28.2), {"energy": 0.8})
	k.put_wall(&"desk", &"back", 20.8, {"w": 1.7, "lamp": true, "phone": true, "color": Color(0.36, 0.24, 0.14)})
	k.put_wall(&"filing", &"back", 23.4, {"n": 2})
	k.put_wall(&"shelf", &"right", -26.6, {"w": 2.6, "goods": &"files", "metal": true})
	k.put_wall(&"sofa", &"left", -30.0, {"w": 1.9, "color": Color(0.3, 0.17, 0.12)})
	k.put_wall(&"map_board", &"back", 17.0, {"w": 1.7, "h": 1.2})
	k.put_wall(&"notice_board", &"right", -24.4, {"w": 1.0, "h": 0.8})
	k.put(&"table", Vector3(15.6, 0.0, -26.0), 0.0, {"w": 1.3, "chairs": 4})
	k.put_wall(&"safe", &"front", 24.0, {})
	k.interact(&"list", Vector3(20.6, 0.9, -31.0), "LM_USE_LIST", {"enabled": false})


func _guard_room(k: InteriorKit) -> void:
	k.enter(&"guards")
	k.lamp(&"tube", Vector2(20.6, -5.6), {"energy": 0.8})
	k.put(&"table", Vector3(21.0, 0.0, -5.4), 0.0, {"w": 1.4, "metal": true, "chairs": 4})
	k.put_wall(&"lockers", &"back", 22.0, {"n": 5})
	k.put_wall(&"tv", &"right", -4.2, {"on": true})
	k.put_wall(&"sofa", &"right", -7.2, {"w": 1.4})
	k.put_wall(&"radiator", &"front", 23.4)


func _outside(k: InteriorKit) -> void:
	k.enter_outside(0.15)
	# Alley and yard: fences, gates, container, rubbish, a lamp over the back door.
	k.put(&"fence", Vector3(-25.0, 0.0, -2.4), 0.0, {"w": 2.6, "h": 2.4, "barbed": true})
	k.put(&"fence", Vector3(-20.4, 0.0, -2.4), 0.0, {"w": 1.4, "h": 2.4, "barbed": true})
	k.door(&"alley", Vector3(-21.4, 0.15, -2.4), 0.0, 1.9, {"style": &"mesh", "h": 2.3, "start_open": true})
	k.put(&"fence", Vector3(-25.0, 0.0, -55.8), 0.0, {"w": 8.0, "h": 2.4, "barbed": true})
	k.put(&"fence", Vector3(-11.0, 0.0, -55.8), 0.0, {"w": 36.0, "h": 2.4, "barbed": true})
	k.door(&"yard_gate", Vector3(-14.0, 0.15, -55.8), 0.0, 5.9, {"style": &"mesh", "h": 2.3, "start_open": true, "opens_for_people": false})
	k.put(&"dumpster", Vector3(-24.9, 0.0, -9.0), PI * 0.5, {})
	k.put(&"dumpster", Vector3(18.9, 0.0, Z1), PI, {"color": Color(0.2, 0.2, 0.21)})
	k.put(&"container", Vector3(-9.0, 0.0, -49.0), 0.0, {"l": 6.06})
	k.put(&"container", Vector3(19.0, 0.0, -49.6), 0.04, {"l": 6.06, "color": Color(0.4, 0.16, 0.1)})
	k.put(&"pallet", Vector3(-1.4, 0.0, -35.4), 0.1, {"goods": &"none"})
	k.put(&"crates", Vector3(-6.6, 0.0, -34.0), 0.0, {"nx": 3, "nz": 1, "ny": 1})
	k.put(&"tyres", Vector3(22.8, 0.0, -37.0), 0.0, {"n": 5})
	k.put(&"barrels", Vector3(22.4, 0.0, -39.6), 0.3, {"n": 3, "color": Color(0.35, 0.16, 0.1)})
	k.put(&"yard_lamp", Vector3(3.0, 0.0, Z1), PI)
	k.put(&"yard_lamp", Vector3(8.0, 0.0, Z0))
	k.put(&"yard_lamp", Vector3(-9.0, 0.0, Z0), 0.0, {"h": 5.6})
	for q: int in 6:
		k.put(&"pilaster", Vector3([-18.7, -13.2, -4.8, 1.2, 11.2, 24.7][q], 0.0, Z0), 0.0, {"h": ROOF_Y + 0.2})
		k.put(&"pilaster", Vector3([-18.7, -11.0, -5.0, 6.0, 12.0, 24.7][q], 0.0, Z1), PI, {"h": ROOF_Y + 0.2})
		k.put(&"pilaster", Vector3(X0, 0.0, -2.3 - 5.6 * float(q)), -PI * 0.5, {"h": ROOF_Y + 0.2})
	k.put(&"downpipe", Vector3(-4.0, 0.0, Z0), 0.0, {"h": ROOF_Y - 0.3})
	k.put(&"downpipe", Vector3(12.0, 0.0, Z0), 0.0, {"h": ROOF_Y - 0.3})
	k.put(&"meter_box", Vector3(10.0, 0.0, Z0))
	k.put(&"ac_unit", Vector3(23.6, 2.9, Z0))
	k.put(&"graffiti", Vector3(16.0, 0.0, Z0), 0.0, {"w": 4.2, "h": 1.5, "seed": 3})
	k.put(&"graffiti", Vector3(-16.0, 0.0, Z0), 0.0, {"w": 3.0, "h": 1.3, "seed": 9})
	k.put(&"graffiti", Vector3(X0, 0.0, -10.6), -PI * 0.5, {"w": 3.8, "h": 1.4, "seed": 5})
	k.sign_board("LM_SIGN_WAREHOUSE", Vector2(6.0, 0.8), Vector3(-9.0, 5.1, Z0 + 0.05), 0.0, {"bg": Color(0.3, 0.27, 0.22), "fg": Color(0.78, 0.73, 0.62), "border": Color(0, 0, 0, 0), "night": 0.1})
	k.ladder(Vector3(X0 - 0.06, 0.15, -27.0), -PI * 0.5, ROOF_Y - 0.15, {"cage": true, "top_exit": Vector3(0.0, ROOF_Y - 0.15, -1.0)})


func _roof(k: InteriorKit) -> void:
	k.enter_outside(ROOF_Y, 5)
	var r: Rect2 = Rect2(X0, Z1, X1 - X0, Z0 - Z1)
	k.roof(r, ROOF_Y, {"parapet": 0.9, "gaps": [[&"left", -27.5, -26.5]]})
	# Skylights, ducts, two posts with sand sacks and a shelter.
	k.group = InteriorKit.Group.OUTER
	for x: float in [-10.0, 0.0, 10.0]:
		k.box(&"metal_grey", Vector3(x, ROOF_Y + 0.25, -17.0), Vector3(5.0, 0.5, 2.2), Color.WHITE, true)
		k.box(&"car_glass", Vector3(x, ROOF_Y + 0.52, -17.0), Vector3(4.6, 0.06, 1.8))
	k.box(&"metal_grey", Vector3(16.0, ROOF_Y + 0.6, -12.0), Vector3(2.4, 1.2, 1.6), Color.WHITE, true)
	k.group = InteriorKit.Group.FURNITURE
	for p: Vector3 in [Vector3(-14.0, 0.0, -3.4), Vector3(22.2, 0.0, -29.6)]:
		k.put(&"pallet", p, 0.0, {"goods": &"sacks", "h": 0.65})
		k.put(&"stool", p + Vector3(1.4, 0.0, -0.6 if p.z > -10.0 else 0.6))
	k.group = InteriorKit.Group.DETAIL
	for q: int in 4:
		k.box(&"metal_dark", Vector3(-15.6 + 3.2 * float(q % 2), ROOF_Y + 1.2, -4.6 - 2.4 * float(q / 2)), Vector3(0.08, 2.4, 0.08))
	k.box(&"in_corrugated", Vector3(-14.0, ROOF_Y + 2.42, -5.8), Vector3(3.8, 0.05, 3.0), Color.WHITE, true, false)
	k.group = InteriorKit.Group.FURNITURE
