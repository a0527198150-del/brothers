class_name HouseSt11
extends Landmark
## The brick house on Street 11 where the Snake hides (mission 1.10): two storeys and a cellar, a walled yard, an
## inner garage, and a small tunnel from the cellar to the neighbour's house. Three ways in for the raid: the front
## door, the kitchen door from the yard, and the roof (ladder at the back, then down through the hut). Six posts for
## his men, room by room; the Snake's escape runs boss_room > cellar > tunnel_door > tunnel > neighbour_cellar >
## neighbour_exit. Lot 44 x 30 m on the south side of the street, the front to the street.

const FLOOR: float = 0.16
const CELLAR_Y: float = -2.95
const UP_Y: float = 3.5
const ROOF_Y: float = 6.7
const HALL: Rect2 = Rect2(-2.2, -10.2, 3.6, 6.2)
const WELL: Rect2 = Rect2(-2.2, -16.0, 3.6, 5.8)
const LEFT_F: Rect2 = Rect2(-8.6, -10.2, 6.4, 6.2)
const LEFT_B: Rect2 = Rect2(-8.6, -16.0, 6.4, 5.8)
const RIGHT_F: Rect2 = Rect2(1.4, -10.2, 5.0, 6.2)
const RIGHT_B: Rect2 = Rect2(1.4, -16.0, 5.0, 5.8)
const GARAGE: Rect2 = Rect2(6.4, -12.4, 6.6, 8.4)
const NEIGHBOUR: Rect2 = Rect2(-21.0, -15.0, 8.0, 10.0)
const N_WELL: Rect2 = Rect2(-20.0, -14.2, 3.2, 5.4)
const TUNNEL: Rect2 = Rect2(-13.0, -9.2, 4.4, 1.9)


static func get_size() -> Vector2:
	return Vector2(44.0, 30.0)


static func get_height() -> float:
	return ROOF_Y + 0.8


static func get_ground_holes() -> Array[Rect2]:
	return [Rect2(-21.3, -16.3, 23.0, 12.6)]


static func get_spots() -> Dictionary[StringName, Vector3]:
	return {
		&"door": Vector3(-0.4, FLOOR, -2.2),
		&"entry_front": Vector3(-0.4, FLOOR, -1.0),
		&"entry_yard": Vector3(-5.4, FLOOR, -18.4),
		&"entry_roof": Vector3(-0.4, ROOF_Y, -7.6),
		&"yard_gate": Vector3(18.0, FLOOR, -1.0),
		&"yard": Vector3(8.0, FLOOR, -22.0),
		&"ladder": Vector3(3.6, FLOOR, -17.0),
		&"hall": Vector3(-0.4, FLOOR, -7.0),
		&"man_living": Vector3(-6.2, FLOOR, -7.4),
		&"man_kitchen": Vector3(-5.4, FLOOR, -13.4),
		&"man_guard_room": Vector3(4.6, FLOOR, -8.4),
		&"man_garage": Vector3(11.4, FLOOR, -10.8),
		&"man_upstairs": Vector3(4.0, UP_Y, -7.4),
		&"man_bedroom": Vector3(4.0, UP_Y, -13.0),
		&"boss_room": Vector3(-5.6, UP_Y, -7.0),
		&"study": Vector3(3.6, FLOOR, -12.4),
		&"car": Vector3(9.4, FLOOR, -8.2),
		&"cellar": Vector3(-5.0, CELLAR_Y, -7.6),
		&"tunnel_door": Vector3(-7.5, CELLAR_Y, -8.3),
		&"tunnel": Vector3(-10.8, CELLAR_Y, -8.3),
		&"neighbour_cellar": Vector3(-15.0, CELLAR_Y, -8.0),
		&"neighbour_exit": Vector3(-15.0, FLOOR, -9.6),
		&"neighbour_door": Vector3(-17.0, FLOOR, -3.6),
		&"stakeout": Vector3(6.0, FLOOR, 1.4),
	}


static func get_spot_yaws() -> Dictionary[StringName, float]:
	return {&"entry_front": 0.0, &"entry_yard": PI, &"entry_roof": 0.0, &"man_living": -PI * 0.5, &"man_garage": 0.8, &"boss_room": -PI * 0.5,
			&"tunnel_door": PI * 0.5, &"neighbour_door": PI, &"car": PI}


static func get_patrols() -> Dictionary[StringName, PackedVector3Array]:
	return {
		&"escape": PackedVector3Array([Vector3(-5.6, UP_Y, -7.0), Vector3(-0.4, UP_Y, -8.0), Vector3(-0.4, FLOOR, -8.0), Vector3(-0.4, CELLAR_Y, -8.6), Vector3(-7.5, CELLAR_Y, -8.3), Vector3(-15.0, CELLAR_Y, -8.0), Vector3(-15.0, FLOOR, -9.6)]),
		&"yard": PackedVector3Array([Vector3(-6.0, FLOOR, -19.0), Vector3(8.0, FLOOR, -22.0), Vector3(16.0, FLOOR, -16.0)]),
	}


static func get_far_boxes() -> Array[Dictionary]:
	return [{"center": Vector3(-1.1, ROOF_Y * 0.5, -10.0), "size": Vector3(15.0, ROOF_Y, 12.0), "facade": &"facade_brick_dark", "cols": 5, "rows": 2},
			{"center": Vector3(9.7, 1.9, -8.2), "size": Vector3(6.6, 3.8, 8.4), "facade": &"facade_brick_dark", "cols": 0, "rows": 1},
			{"center": Vector3(-17.0, 2.0, -10.0), "size": Vector3(8.0, 4.0, 10.0), "facade": &"facade_stone_beige", "cols": 0, "rows": 1}]


static func get_views() -> Dictionary[StringName, Array]:
	return {
		&"front": [Vector3(12.0, 1.75, 15.0), Vector3(-1.0, 3.0, -5.0)],
		&"living": [Vector3(-2.9, 1.75, -9.6), Vector3(-7.6, 1.0, -5.2)],
		&"kitchen": [Vector3(-2.9, 1.75, -10.9), Vector3(-7.6, 1.0, -15.0)],
		&"guard": [Vector3(1.9, 1.75, -9.6), Vector3(5.6, 1.0, -5.0)],
		&"boss": [Vector3(-2.9, UP_Y + 1.7, -4.8), Vector3(-7.6, UP_Y + 0.9, -9.4)],
		&"garage": [Vector3(7.0, 1.75, -4.8), Vector3(12.0, 0.9, -11.6)],
		&"cellar": [Vector3(0.6, CELLAR_Y + 1.7, -4.9), Vector3(-8.0, CELLAR_Y + 0.9, -8.6), {"states": {"door:secret": "open"}}],
		&"tunnel": [Vector3(-9.0, CELLAR_Y + 1.6, -8.0), Vector3(-16.0, CELLAR_Y + 1.2, -8.6)],
		&"yard": [Vector3(17.0, 2.6, -28.0), Vector3(0.0, 2.6, -14.0)],
	}


func _build_landmark() -> void:
	var k: InteriorKit = make_kit(53)
	k.facade = &"facade_brick_dark"
	k.trim = &"trim_stone"
	k.ground_slab(Rect2(-22.0, -30.0, 44.0, 30.0), &"in_grass", [LEFT_F, HALL.merge(WELL), LEFT_B, RIGHT_F, RIGHT_B, NEIGHBOUR])
	_cellar(k)
	_ground_floor(k)
	_upper_floor(k)
	_garage(k)
	_neighbour(k)
	_roofs(k)
	_yard(k)


func _cellar(k: InteriorKit) -> void:
	k.begin_storey(-1, CELLAR_Y, 2.55, FLOOR - CELLAR_Y - 2.55)
	k.room(&"cellar", LEFT_F.merge(WELL), {"floor": &"in_floor_concrete", "wall": &"in_brick", "ceiling": &"in_board", "level": 0.4, "day": 0.0, "lamp": InteriorKit.LAMP_WARM})
	k.replace_room(&"cellar", [LEFT_F, HALL, WELL])
	k.room(&"tunnel", TUNNEL, {"floor": &"in_earth", "wall": &"in_brick", "ceiling": &"in_board", "level": 0.25, "day": 0.0, "height": 2.15, "lamp": InteriorKit.LAMP_WARM})
	k.room(&"n_cellar", NEIGHBOUR, {"floor": &"in_floor_concrete", "wall": &"in_plaster_old", "ceiling": &"in_concrete", "level": 0.4, "day": 0.0})
	k.opening(&"door", Vector2(-8.6, -8.3), 1.1, {"id": &"secret", "style": &"wood_dark", "h": 2.05, "locked": true, "pickable": false, "locked_prompt": "LM_DOOR_SECRET", "opens_for_people": true})
	k.opening(&"gap", Vector2(-13.0, -8.3), 1.2, {"h": 2.05})
	k.ceiling_hole(WELL)
	k.ceiling_hole(N_WELL)
	k.build_storey(CELLAR_Y)
	k.enter(&"cellar")
	k.stairs_u(WELL, 0.0, FLOOR, false)
	k.lamp(&"bulb", Vector2(-5.2, -7.0), {"energy": 0.7})
	k.lamp(&"bulb", Vector2(-0.4, -6.4), {"energy": 0.6})
	k.put_wall(&"shelf", &"left", -5.6, {"w": 2.4, "goods": &"boxes", "metal": true, "h": 2.0, "d": 0.45})
	k.put_wall(&"boiler", &"right", -5.6, {"gap": 0.6})
	k.put_wall(&"workbench", &"front", -4.6, {"w": 2.2, "tools": true})
	k.put(&"crates", Vector3(-5.0, 0.0, -9.3), 0.0, {"nx": 2, "nz": 1, "ny": 2})
	k.put(&"barrels", Vector3(-3.0, 0.0, -9.5), 0.0, {"n": 2})
	k.put_wall(&"safe", &"front", -7.4, {"h": 1.1})
	k.put_wall(&"breaker_panel", &"right", -7.8, {"w": 0.7})
	k.hide_spot(Vector3(-3.4, 0.0, -9.0), Vector3.BACK)
	k.enter(&"tunnel")
	k.lamp(&"bulb", Vector2(-10.8, -8.25), {"energy": 0.4, "drop": 0.2})
	for x: float in [-12.2, -11.0, -9.8]:
		for z: float in [-9.02, -7.48]:
			k.box(&"in_wood", Vector3(x, CELLAR_Y + 1.07, z), Vector3(0.14, 2.14, 0.12), Color(0.34, 0.25, 0.16), false)
		k.box(&"in_wood", Vector3(x, CELLAR_Y + 2.08, -8.25), Vector3(0.14, 0.13, 1.7), Color(0.34, 0.25, 0.16), false, false)
	k.enter(&"n_cellar")
	k.stairs_u(N_WELL, 0.0, FLOOR, true)
	k.lamp(&"bulb", Vector2(-15.0, -7.4), {"energy": 0.6})
	k.put_wall(&"shelf", &"front", -16.6, {"w": 3.0, "goods": &"bottles", "h": 1.9})
	k.put(&"boxes", Vector3(-14.0, 0.0, -13.8), 0.2, {"n": 5})
	k.put(&"bicycle", Vector3(-15.0, 0.0, -11.8), PI * 0.5, {"color": Color(0.2, 0.3, 0.25)})


func _ground_floor(k: InteriorKit) -> void:
	k.begin_storey(0, FLOOR, 3.0, UP_Y - FLOOR - 3.0)
	k.room(&"hall", HALL.merge(WELL), {"floor": &"in_floor_tile", "wall": &"in_wood_panel_dark", "ceiling": &"in_ceiling", "level": 0.5, "day": 0.1, "lamp": InteriorKit.LAMP_WARM})
	k.replace_room(&"hall", [HALL, WELL])
	k.room(&"living", LEFT_F, {"floor": &"in_floor_wood", "wall": &"in_wallpaper_green", "ceiling": &"in_ceiling", "level": 0.6, "day": 0.2, "lamp": InteriorKit.LAMP_WARM})
	k.room(&"kitchen", LEFT_B, {"floor": &"in_floor_checker", "wall": &"in_plaster_cream", "ceiling": &"in_ceiling", "level": 0.7, "day": 0.2, "lamp": InteriorKit.LAMP_NEUTRAL})
	k.room(&"guard", RIGHT_F, {"floor": &"in_floor_wood", "wall": &"in_wall_dado_brown", "ceiling": &"in_ceiling_old", "level": 0.55, "day": 0.2, "lamp": InteriorKit.LAMP_WARM})
	k.room(&"study", RIGHT_B, {"floor": &"in_carpet_red", "wall": &"in_wood_panel", "ceiling": &"in_ceiling", "level": 0.5, "day": 0.15, "lamp": InteriorKit.LAMP_WARM})
	k.opening(&"door", Vector2(-0.4, -4.0), 1.25, {"id": &"front", "style": &"wood_dark", "locked": true})
	k.opening(&"gap", Vector2(-2.2, -7.2), 1.5, {"h": 2.3})
	k.opening(&"door", Vector2(-5.4, -10.2), 1.1, {"id": &"kitchen", "style": &"wood_white"})
	k.opening(&"door", Vector2(-5.4, -16.0), 1.15, {"id": &"yard", "style": &"wood_green", "locked": true})
	k.opening(&"door", Vector2(1.4, -7.2), 1.1, {"id": &"guard", "style": &"wood_dark"})
	k.opening(&"door", Vector2(3.8, -10.2), 1.1, {"id": &"study", "style": &"wood_dark"})
	k.opening(&"door", Vector2(6.4, -9.2), 1.1, {"id": &"garage", "style": &"metal"})
	for x: float in [-6.6, -4.0, 4.0]:
		k.opening(&"window", Vector2(x, -4.0), 1.4, {"sill": 0.9, "h": 1.5})
	k.opening(&"window", Vector2(-8.6, -13.2), 1.4, {"sill": 1.0, "h": 1.3})
	k.opening(&"window", Vector2(3.9, -16.0), 1.5, {"sill": 1.0, "h": 1.3, "bars": true})
	k.floor_hole(WELL)
	k.ceiling_hole(WELL)
	k.build_storey(0.0)
	k.enter(&"hall")
	k.stairs_u(WELL, 0.0, UP_Y, false)
	k.lamp(&"dome", Vector2(-0.4, -7.0), {"energy": 0.7})
	k.put(&"rug", Vector3(-0.4, 0.0, -6.8), PI * 0.5, {"w": 3.6, "d": 1.2, "color": Color(0.35, 0.1, 0.09)})
	k.put_wall(&"wardrobe", &"right", -5.2, {"w": 1.2, "d": 0.45})
	k.put_wall(&"painting", &"right", -9.0, {"w": 0.9, "h": 0.6, "tone": 1})
	k.enter(&"living")
	k.lamp(&"dome", Vector2(-5.4, -7.0), {"energy": 0.8})
	k.put_wall(&"sofa", &"left", -7.4, {"w": 2.0, "color": Color(0.28, 0.13, 0.1)})
	k.put_wall(&"sofa", &"front", -5.3, {"w": 1.0, "color": Color(0.28, 0.13, 0.1), "gap": 0.2})
	k.put(&"round_table", Vector3(-6.4, 0.0, -6.0), 0.0, {"r": 0.45})
	k.put(&"rug", Vector3(-6.0, 0.0, -7.0), 0.0, {"w": 2.8, "d": 2.0, "color": Color(0.18, 0.24, 0.2)})
	k.put_wall(&"tv", &"back", -7.6, {"on": true})
	k.put_wall(&"shelf", &"back", -3.4, {"w": 1.4, "goods": &"books", "h": 2.0})
	k.put(&"plant", Vector3(-3.0, 0.0, -4.8), 0.0, {"h": 1.0})
	k.enter(&"kitchen")
	k.lamp(&"dome", Vector2(-5.4, -13.0), {"energy": 0.8})
	k.put_wall(&"kitchen", &"right", -13.2, {"w": 3.4, "color": Color(0.36, 0.45, 0.42), "stove": true, "sink": true})
	k.put_wall(&"fridge", &"back", -7.6, {})
	k.put(&"table", Vector3(-6.4, 0.0, -13.2), 0.0, {"w": 1.3, "d": 0.85, "chairs": 4})
	k.enter(&"guard")
	k.lamp(&"pendant", Vector2(3.9, -7.0), {"energy": 0.8, "drop": 0.7})
	k.put(&"round_table", Vector3(3.9, 0.0, -6.8), 0.0, {"r": 0.6, "cloth": Color(0.16, 0.28, 0.2)})
	for a: int in 4:
		var an: float = TAU * float(a) / 4.0 + 0.4
		k.put(&"chair", Vector3(3.9 + cos(an) * 1.0, 0.0, -6.8 + sin(an) * 1.0), atan2(-cos(an), -sin(an)))
	k.put_wall(&"gear_rack", &"back", 2.4, {"w": 1.2, "goods": &"radio"})
	k.put_wall(&"sofa", &"right", -5.6, {"w": 1.5, "worn": true})
	k.enter(&"study")
	k.lamp(&"dome", Vector2(3.9, -13.0), {"energy": 0.6})
	k.put_wall(&"desk", &"back", 3.4, {"w": 1.7, "papers": true, "lamp": true, "phone": true, "color": Color(0.28, 0.15, 0.08)})
	k.put_wall(&"shelf", &"right", -12.4, {"w": 2.4, "goods": &"files", "h": 2.1})
	k.put_wall(&"map_board", &"left", -13.0, {"w": 1.6, "h": 1.1})
	k.put_wall(&"safe", &"back", 5.6, {"h": 0.8})
	k.interact(&"bill", Vector3(3.4, 0.9, -15.2), "LM_USE_BILL", {"enabled": false})


func _upper_floor(k: InteriorKit) -> void:
	k.begin_storey(1, UP_Y, 2.9, ROOF_Y - UP_Y - 2.9)
	k.room(&"landing", HALL.merge(WELL), {"floor": &"in_floor_wood", "wall": &"in_wallpaper_warm", "ceiling": &"in_ceiling", "level": 0.5, "day": 0.12, "lamp": InteriorKit.LAMP_WARM})
	k.replace_room(&"landing", [HALL, WELL])
	k.room(&"boss", LEFT_F, {"floor": &"in_carpet_blue", "wall": &"in_wood_panel_dark", "ceiling": &"in_ceiling", "level": 0.55, "day": 0.2, "lamp": InteriorKit.LAMP_WARM})
	k.room(&"bath", LEFT_B, {"floor": &"in_floor_tile", "wall": &"in_tile_green", "ceiling": &"in_ceiling", "level": 0.7, "day": 0.15})
	k.room(&"up_front", RIGHT_F, {"floor": &"in_floor_wood", "wall": &"in_wallpaper_blue", "ceiling": &"in_ceiling", "level": 0.55, "day": 0.2, "lamp": InteriorKit.LAMP_WARM})
	k.room(&"up_back", RIGHT_B, {"floor": &"in_floor_wood", "wall": &"in_plaster_cream", "ceiling": &"in_ceiling_old", "level": 0.55, "day": 0.2, "lamp": InteriorKit.LAMP_WARM})
	k.opening(&"door", Vector2(-2.2, -7.2), 1.1, {"id": &"boss", "style": &"wood_dark"})
	k.opening(&"door", Vector2(-5.4, -10.2), 1.1, {"id": &"bath", "style": &"wood_white"})
	k.opening(&"door", Vector2(1.4, -7.2), 1.1, {"id": &"up_front", "style": &"wood_dark"})
	k.opening(&"door", Vector2(3.8, -10.2), 1.1, {"id": &"up_back", "style": &"wood_dark"})
	for x: float in [-6.6, -4.0, -0.4, 4.0]:
		k.opening(&"window", Vector2(x, -4.0), 1.4, {"sill": 0.9, "h": 1.4})
	k.opening(&"window", Vector2(-5.4, -16.0), 1.0, {"sill": 1.4, "h": 0.9})
	k.opening(&"window", Vector2(6.4, -13.0), 1.4, {"sill": 0.9, "h": 1.4})
	k.floor_hole(WELL)
	k.ceiling_hole(WELL)
	k.build_storey(UP_Y)
	k.enter(&"landing")
	k.stairs_u(WELL, 0.0, ROOF_Y, false)
	k.lamp(&"dome", Vector2(-0.4, -7.0), {"energy": 0.7})
	k.put_wall(&"painting", &"left", -5.3, {"w": 0.8, "h": 0.55, "tone": 2})
	k.enter(&"boss")
	k.lamp(&"dome", Vector2(-5.4, -7.0), {"energy": 0.7})
	k.put_wall(&"desk", &"left", -5.6, {"w": 1.6, "papers": true, "lamp": true, "phone": true, "color": Color(0.24, 0.12, 0.07)})
	k.put_wall(&"bed", &"back", -7.4, {"w": 1.5, "color": Color(0.3, 0.08, 0.08), "frame": Color(0.2, 0.1, 0.06)})
	k.put_wall(&"wardrobe", &"back", -3.2, {"w": 1.4, "hide": true})
	k.put_wall(&"curtains", &"front", -6.6, {"w": 1.9, "color": Color(0.34, 0.12, 0.1)})
	k.put_wall(&"curtains", &"front", -4.0, {"w": 1.9, "color": Color(0.34, 0.12, 0.1)})
	k.put(&"rug", Vector3(-5.0, 0.0, -6.6), 0.0, {"w": 2.6, "d": 1.8, "color": Color(0.4, 0.3, 0.12)})
	k.enter(&"bath")
	k.lamp(&"dome", Vector2(-5.4, -13.0), {"energy": 0.7})
	k.put_wall(&"toilet", &"back", -7.4)
	k.put_wall(&"washbasin", &"left", -13.0)
	k.put_wall(&"shelf", &"right", -13.0, {"w": 1.4, "goods": &"boxes", "h": 1.7})
	k.enter(&"up_front")
	k.lamp(&"dome", Vector2(3.9, -7.0), {"energy": 0.7})
	k.put_wall(&"bunk_bed", &"right", -8.2)
	k.put_wall(&"bunk_bed", &"right", -5.6)
	k.put_wall(&"lockers", &"back", 2.3, {"n": 3})
	k.enter(&"up_back")
	k.lamp(&"dome", Vector2(3.9, -13.0), {"energy": 0.7})
	k.put_wall(&"bed", &"back", 4.6, {"w": 0.95, "unmade": true})
	k.put_wall(&"nightstand", &"back", 3.6, {})
	k.put_wall(&"wardrobe", &"left", -14.0, {"w": 1.3, "hide": true})


func _garage(k: InteriorKit) -> void:
	k.begin_storey(0, FLOOR, 3.2, 0.4)
	k.room(&"garage", GARAGE, {"floor": &"in_floor_concrete", "wall": &"in_block", "ceiling": &"in_board", "level": 0.45, "day": 0.05, "lamp": InteriorKit.LAMP_COLD})
	k.opening(&"door", Vector2(9.7, -4.0), 3.4, {"id": &"garage_gate", "style": &"roller", "door_kind": LandmarkDoor.Kind.ROLLER, "h": 2.7, "locked": true, "opens_for_people": false})
	k.opening(&"door", Vector2(10.6, -12.4), 1.1, {"id": &"garage_yard", "style": &"metal_rust"})
	# The wall to the house is already there (the house made it with its door).
	k.opening(&"open", Vector2(6.4, -8.2), 8.4, {})
	k.build_storey(0.0)
	k.enter(&"garage")
	k.lamp(&"tube", Vector2(9.7, -8.2), {"energy": 0.8})
	k.put_wall(&"workbench", &"right", -10.0, {"w": 2.2, "tools": true, "vise": true})
	k.put(&"tyres", Vector3(12.2, 0.0, -5.0), 0.0, {"n": 4})
	k.put(&"boxes", Vector3(7.3, 0.0, -11.7), 0.2, {"n": 4})
	k.hide_spot(Vector3(12.2, 0.0, -7.6), Vector3.LEFT)


func _neighbour(k: InteriorKit) -> void:
	k.begin_storey(0, FLOOR, 3.0, 0.4)
	k.facade = &"facade_stone_beige"
	k.room(&"n_house", NEIGHBOUR, {"floor": &"in_floor_wood", "wall": &"in_wallpaper_warm", "ceiling": &"in_ceiling", "level": 0.4, "day": 0.25, "lamp": InteriorKit.LAMP_WARM, "facade": &"facade_stone_beige"})
	k.opening(&"door", Vector2(-17.0, -5.0), 1.2, {"id": &"neighbour", "style": &"wood_green", "locked": true})
	k.opening(&"window", Vector2(-19.4, -5.0), 1.3, {"sill": 0.9, "h": 1.4})
	k.opening(&"window", Vector2(-14.6, -5.0), 1.3, {"sill": 0.9, "h": 1.4})
	k.opening(&"door", Vector2(-14.8, -15.0), 1.1, {"id": &"neighbour_back", "style": &"wood", "locked": true})
	k.floor_hole(N_WELL)
	k.build_storey(0.0)
	k.enter(&"n_house")
	k.lamp(&"dome", Vector2(-15.4, -7.6), {"energy": 0.6})
	k.rail(Vector3(N_WELL.end.x + 0.03, FLOOR, N_WELL.position.y), Vector3(N_WELL.end.x + 0.03, FLOOR, N_WELL.end.y))
	k.put_wall(&"sofa", &"right", -8.0, {"w": 1.8, "color": Color(0.25, 0.32, 0.38)})
	k.put_wall(&"shelf", &"right", -12.4, {"w": 2.0, "goods": &"books", "h": 1.9})
	k.put(&"rug", Vector3(-15.2, 0.0, -7.6), 0.0, {"w": 2.2, "d": 1.6, "color": Color(0.3, 0.26, 0.16)})
	k.put(&"plant", Vector3(-20.2, 0.0, -5.8), 0.0, {"h": 1.0})
	k.facade = &"facade_brick_dark"


func _roofs(k: InteriorKit) -> void:
	var main: Rect2 = LEFT_F.merge(RIGHT_B)
	var hut: Rect2 = Rect2(WELL.position.x, WELL.position.y, WELL.size.x, WELL.size.y + 1.7)
	k.begin_storey(2, ROOF_Y, 2.3, 0.25)
	k.room(&"roof_hut", hut, {"floor": &"in_floor_concrete", "wall": &"in_plaster_old", "ceiling": &"in_board", "level": 0.3, "day": 0.15, "facade": &"bulkhead"})
	k.floor_hole(WELL)
	k.opening(&"door", Vector2(-0.4, hut.end.y), 1.2, {"id": &"roof", "style": &"metal_rust"})
	k.build_storey(ROOF_Y)
	k.enter(&"roof_hut")
	k.rail(Vector3(WELL.get_center().x + 0.06, ROOF_Y, WELL.end.y + 0.03), Vector3(WELL.end.x - 0.3, ROOF_Y, WELL.end.y + 0.03))
	k.enter_outside(ROOF_Y, 2)
	k.roof(hut, ROOF_Y + 2.55, {"parapet": 0.0})
	k.roof(main, ROOF_Y, {"parapet": 0.75, "holes": [hut], "gaps": [[&"back", 3.1, 4.1]]})
	k.cornice(main, ROOF_Y + 0.05, {"out": 0.3, "h": 0.35})
	k.roof(GARAGE, FLOOR + 3.6, {"parapet": 0.4})
	k.put(&"roof_vent", Vector3(4.4, 0.0, -8.0), 0.0, {"kind": &"chimney"})
	k.put(&"dish", Vector3(-6.6, 0.0, -6.4), 0.3)
	k.put(&"roof_vent", Vector3(-6.0, 0.0, -13.4))
	k.facade = &"facade_stone_beige"
	k.enter_outside(FLOOR + 3.4, 2)
	k.roof(NEIGHBOUR, FLOOR + 3.4, {"parapet": 0.5})
	k.facade = &"facade_brick_dark"


func _yard(k: InteriorKit) -> void:
	k.enter_outside(FLOOR)
	k.group = InteriorKit.Group.OUTER
	for p: Rect2 in [Rect2(-1.6, -4.0, 2.4, 4.0), Rect2(7.6, -4.0, 4.2, 4.0), Rect2(-18.0, -5.0, 2.0, 5.0), Rect2(-8.6, -19.4, 26.6, 3.4), Rect2(16.0, -19.4, 4.0, 19.4)]:
		k.box(&"sidewalk", Vector3(p.get_center().x, FLOOR - 0.01, p.get_center().y), Vector3(p.size.x, 0.02, p.size.y))
	k.group = InteriorKit.Group.FURNITURE
	k.ladder(Vector3(3.6, FLOOR, -16.02), PI, ROOF_Y - FLOOR, {"top_exit": Vector3(0.0, ROOF_Y - FLOOR, -1.0)})
	# Walls round the yard, a gate at the east side.
	k.put(&"yard_wall", Vector3(13.0, 0.0, -4.4), 0.0, {"w": 3.0, "h": 2.2})
	k.put(&"yard_wall", Vector3(20.0, 0.0, -4.4), 0.0, {"w": 2.0, "h": 2.2})
	k.door(&"yard_gate", Vector3(18.0, FLOOR, -4.4), 0.0, 3.8, {"style": &"mesh", "h": 2.2, "locked": true})
	k.put(&"yard_wall", Vector3(21.8, 0.0, -4.4), PI * 0.5, {"w": 25.4, "h": 2.2})
	k.put(&"yard_wall", Vector3(-11.0, 0.0, -29.8), 0.0, {"w": 33.0, "h": 2.2})
	k.put(&"yard_wall", Vector3(-11.0, 0.0, -12.0), PI * 0.5, {"w": 17.8, "h": 2.2})
	k.put(&"yard_wall", Vector3(-11.0, 0.0, -12.0), 0.0, {"w": 2.4, "h": 2.2})
	k.put(&"tree", Vector3(12.0, 0.0, -25.0), 0.0, {"h": 6.4, "bed": false})
	k.put(&"tree", Vector3(-7.6, 0.0, -26.0), 0.0, {"h": 5.6, "bed": false})
	k.put(&"hedge", Vector3(-6.0, 0.0, -2.6), 0.0, {"w": 5.0, "h": 0.8})
	k.put(&"hedge", Vector3(4.0, 0.0, -2.6), 0.0, {"w": 4.0, "h": 0.8})
	k.put(&"clothes_line", Vector3(1.0, 0.0, -24.0), 0.1, {"w": 5.0})
	k.put(&"dumpster", Vector3(21.4, 0.0, -12.0), -PI * 0.5)
	k.put(&"crates", Vector3(7.4, 0.0, -15.0), 0.0, {"nx": 2, "nz": 1, "ny": 1})
	k.put(&"tyres", Vector3(14.6, 0.0, -12.4), 0.0, {"n": 4})
	k.put(&"yard_lamp", Vector3(-5.4, 0.0, -16.0), PI)
	k.put(&"yard_lamp", Vector3(-0.4, 0.0, -4.0), 0.0, {"h": 2.75})
	k.put(&"downpipe", Vector3(6.2, 0.0, -4.0), 0.0, {"h": ROOF_Y - 0.3})
	k.put(&"meter_box", Vector3(13.0, 0.0, -9.0), PI * 0.5)
	k.cover(Vector3(14.6, 0.0, -5.2), Vector3.BACK, false)
	k.cover(Vector3(20.8, 0.0, -5.2), Vector3.BACK, false)
