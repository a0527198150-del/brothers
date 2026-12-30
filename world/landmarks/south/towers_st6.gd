class_name TowersSt6
extends Landmark
## The three housing towers of Street 6 with their courtyard. Tower B (the middle one) is open: lobby, stairs over
## nine storeys, Noam's door on floor 2, Mr Zalman's flat on floor 4 (side mission D4), and the roof the gang's
## lookouts like. In the yard: benches, trees, the washing lines, the bicycles and the spot where the collectors leave
## their motorcycles (mission 1.3). Lot 180 x 58 m on the south side of Street 6; the entrance of B is "door".

const FLOOR: float = 0.16
const GROUND_H: float = 3.6
const STOREY_H: float = 3.2
const STOREYS: int = 9
const ROOF_Y: float = GROUND_H + STOREY_H * 8.0
const BX: float = 3.0
const TOWER_X: Array[float] = [68.0, 3.0, -62.0]
const HALL: Rect2 = Rect2(BX - 2.0, -8.4, 4.0, 6.4)
const LIVING: Rect2 = Rect2(BX - 9.4, -8.4, 7.4, 6.4)
const BEDROOM: Rect2 = Rect2(BX - 9.4, -13.8, 7.4, 5.4)
const ENTRY: Rect2 = Rect2(BX + 2.0, -8.4, 3.2, 3.6)
const ZALMAN_STOREY: int = 4
const NOAM_STOREY: int = 2


static func floor_y(storey: int) -> float:
	return FLOOR if storey == 0 else GROUND_H + STOREY_H * float(storey - 1)


static func get_size() -> Vector2:
	return Vector2(180.0, 58.0)


static func get_height() -> float:
	return ROOF_Y


static func get_spots() -> Dictionary[StringName, Vector3]:
	return {
		&"door": Vector3(BX, FLOOR, -0.6),
		&"lobby": Vector3(BX, FLOOR, -5.0),
		&"noam_door": Vector3(BX + 1.0, floor_y(NOAM_STOREY), -6.6),
		&"noam_father": Vector3(BX + 3.4, floor_y(NOAM_STOREY), -6.4),
		&"zalman_door": Vector3(BX - 1.1, floor_y(ZALMAN_STOREY), -6.2),
		&"zalman": Vector3(BX - 5.4, floor_y(ZALMAN_STOREY), -5.6),
		&"zalman_hide": Vector3(BX - 5.0, floor_y(ZALMAN_STOREY), -10.4),
		&"floor_5": Vector3(BX, floor_y(5), -4.6),
		&"roof": Vector3(BX - 4.0, ROOF_Y, -18.0),
		&"roof_lookout": Vector3(BX - 8.0, ROOF_Y, -4.0),
		&"yard": Vector3(2.0, FLOOR, -40.0),
		&"bikes": Vector3(26.0, FLOOR, -33.0),
		&"bench_1": Vector3(-7.0, FLOOR, -41.5),
		&"bench_2": Vector3(11.0, FLOOR, -41.5),
		&"passage_east": Vector3(-24.0, FLOOR, -14.0),
		&"passage_west": Vector3(30.0, FLOOR, -14.0),
		&"yard_exit": Vector3(0.0, FLOOR, -57.0),
		&"tower_a_door": Vector3(68.0, FLOOR, -0.8),
		&"tower_c_door": Vector3(-62.0, FLOOR, -0.8),
	}


static func get_spot_yaws() -> Dictionary[StringName, float]:
	return {&"noam_father": PI * 0.5, &"zalman": -0.6, &"zalman_door": -PI * 0.5, &"noam_door": PI * 0.5, &"roof_lookout": 0.0}


static func get_far_boxes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for x: float in TOWER_X:
		out.append({"center": Vector3(x, ROOF_Y * 0.5, -14.0), "size": Vector3(24.0, ROOF_Y, 24.0), "facade": &"facade_brick_brown", "cols": 8, "rows": 9})
	return out


static func get_views() -> Dictionary[StringName, Array]:
	return {
		&"front": [Vector3(-34.0, 1.75, 26.0), Vector3(12.0, 13.0, -14.0)],
		&"lobby": [Vector3(BX + 1.3, 1.75, -2.7), Vector3(BX - 0.6, 1.6, -13.0)],
		&"zalman": [Vector3(BX - 2.6, floor_y(4) + 1.7, -7.8), Vector3(BX - 7.6, floor_y(4) + 0.9, -3.4)],
		&"bedroom": [Vector3(BX - 2.6, floor_y(4) + 1.7, -9.0), Vector3(BX - 8.6, floor_y(4) + 0.7, -13.0)],
		&"yard": [Vector3(30.0, 1.75, -54.0), Vector3(-2.0, 3.5, -34.0)],
		&"roof": [Vector3(BX + 9.0, ROOF_Y + 1.8, -24.0), Vector3(BX - 8.0, ROOF_Y + 0.6, -4.0)],
	}


func _build_landmark() -> void:
	var k: InteriorKit = make_kit(31)
	k.facade = &"facade_brick_brown"
	k.trim = &"trim_stone"
	k.ground_slab(Rect2(-90.0, -58.0, 180.0, 58.0), &"in_grass")
	var house: StairHouse = StairHouse.new(k, Rect2(BX - 12.0, -26.0, 24.0, 24.0), HALL, 5.4)
	for s: int in STOREYS:
		house.levels.append(floor_y(s))
	house.top_y = ROOF_Y
	house.inside = STOREYS
	house.roof_door = true
	house.rnd = 0.55
	house.front_door = {"id": &"front", "style": &"glass"}
	house.hall_look["wall"] = &"in_wall_dado_blue"
	house.plan = _plan.bind(k)
	house.furnish = _furnish.bind(k, house)
	house.build()
	for x: float in TOWER_X:
		_tower_outside(k, x, x == BX)
	_yard(k)
	_roof(k)


func _plan(s: int, k: InteriorKit) -> Array:
	match s:
		ZALMAN_STOREY:
			k.room(&"zalman", LIVING, {"floor": &"in_floor_wood", "wall": &"in_wallpaper_warm", "ceiling": &"in_ceiling", "level": 0.7, "day": 0.3, "lamp": InteriorKit.LAMP_WARM})
			k.room(&"zalman_bed", BEDROOM, {"floor": &"in_floor_wood", "wall": &"in_wallpaper_blue", "ceiling": &"in_ceiling", "level": 0.6, "day": 0.12, "lamp": InteriorKit.LAMP_WARM})
			k.opening(&"door", Vector2(BX - 2.0, -6.2), 1.1, {"id": &"zalman", "style": &"wood_dark"})
			k.opening(&"gap", Vector2(BX - 5.0, -8.4), 1.1, {"h": 2.1})
			k.opening(&"window", Vector2(BX - 5.6, -2.0), 1.7, {"sill": 0.9, "h": 1.5})
			return [LIVING, BEDROOM]
		NOAM_STOREY:
			k.room(&"noam", ENTRY, {"floor": &"in_floor_wood", "wall": &"in_plaster_cream", "ceiling": &"in_ceiling", "level": 0.75, "day": 0.0, "lamp": InteriorKit.LAMP_WARM})
			k.opening(&"door", Vector2(BX + 2.0, -6.6), 1.1, {"id": &"noam", "style": &"wood_green"})
			return [ENTRY]
	return []


func _furnish(s: int, k: InteriorKit, house: StairHouse) -> void:
	house.flat_doors(s, [[0, &"left"], [ZALMAN_STOREY, &"left"], [NOAM_STOREY, &"right"]], [Color(0.36, 0.22, 0.13), Color(0.2, 0.3, 0.24), Color(0.3, 0.16, 0.13)][s % 3])
	if s == 0:
		k.put_wall(&"mail_boxes", &"left", -5.6, {"nx": 9, "ny": 4, "y": 0.8})
		k.put_wall(&"closed_door", &"right", -7.4, {"steel": true, "text": "LM_LIFT_BROKEN"})
		k.put_wall(&"notice_board", &"left", -3.6, {"w": 1.0, "h": 0.7})
	elif s % 3 == 1:
		k.put(&"plant", Vector3(BX + 1.4, 0.0, -2.8), 0.0, {"h": 0.9})
	elif s % 3 == 2:
		k.put(&"bicycle", Vector3(BX - 0.2, 0.0, -2.75), 0.0, {"color": Color(0.16, 0.36, 0.2)})
	if s == ZALMAN_STOREY:
		_zalman(k)
	elif s == NOAM_STOREY:
		k.enter(&"noam")
		k.lamp(&"dome", Vector2(BX + 3.6, -6.6), {"energy": 0.7})
		k.put_wall(&"wardrobe", &"right", -7.4, {"w": 1.1, "d": 0.45})
		k.put_wall(&"closed_door", &"front", BX + 3.6, {"color": Color(0.7, 0.68, 0.62)})
		k.put_wall(&"painting", &"back", BX + 3.7, {"w": 0.8, "h": 0.55, "tone": 2})
		k.put(&"rug", Vector3(BX + 3.3, 0.0, -6.6), PI * 0.5, {"w": 1.6, "d": 0.9, "color": Color(0.2, 0.3, 0.42)})
		k.put_wall(&"bench", &"right", -5.9, {"w": 0.9, "gap": 0.22})


func _zalman(k: InteriorKit) -> void:
	k.enter(&"zalman")
	k.lamp(&"dome", Vector2(BX - 5.7, -5.2), {"energy": 0.8})
	k.put_wall(&"sofa", &"left", -5.0, {"w": 1.9, "color": Color(0.36, 0.27, 0.17)})
	k.put_wall(&"sofa", &"front", BX - 7.6, {"w": 1.0, "color": Color(0.24, 0.3, 0.24)})
	k.put(&"round_table", Vector3(BX - 7.0, 0.0, -5.0), 0.0, {"r": 0.42, "cloth": Color(0.75, 0.72, 0.62)})
	k.put(&"rug", Vector3(BX - 6.8, 0.0, -5.0), 0.0, {"w": 2.6, "d": 1.8, "color": Color(0.42, 0.17, 0.12)})
	k.put_wall(&"shelf", &"back", BX - 8.0, {"w": 2.0, "goods": &"books", "h": 2.1})
	k.put_wall(&"kitchen", &"right", -3.9, {"w": 2.4, "color": Color(0.62, 0.6, 0.5)})
	k.put(&"table", Vector3(BX - 4.4, 0.0, -4.0), 0.0, {"w": 0.9, "d": 0.8, "chairs": 2})
	k.put_wall(&"curtains", &"front", BX - 5.6, {"w": 2.1, "color": Color(0.5, 0.42, 0.3)})
	k.put_wall(&"nightstand", &"back", BX - 3.4, {})
	k.put_wall(&"painting", &"left", -5.0, {"w": 1.1, "h": 0.7, "y": 1.75, "tone": 1})
	k.put_wall(&"wall_clock", &"back", BX - 3.4)
	k.put(&"floor_lamp", Vector3(BX - 8.7, 0.0, -3.6))
	k.put(&"plant", Vector3(BX - 3.9, 0.0, -2.75), 0.0, {"h": 0.7})
	k.interact(&"zalman_phone", Vector3(BX - 3.4, 0.9, -7.9), "LM_USE_PHONE", {"enabled": false})
	k.enter(&"zalman_bed")
	k.lamp(&"dome", Vector2(BX - 5.7, -11.0), {"energy": 0.6})
	k.put_wall(&"bed", &"left", -11.0, {"w": 0.95, "color": Color(0.25, 0.33, 0.45)})
	k.put_wall(&"nightstand", &"left", -12.0, {})
	k.put_wall(&"wardrobe", &"right", -11.4, {"w": 1.6, "hide": true})
	k.put_wall(&"fake_window", &"back", BX - 5.7, {"w": 1.3, "h": 1.4, "curtains": Color(0.4, 0.45, 0.5)})
	k.put_wall(&"portrait", &"front", BX - 7.4, {"w": 0.4})
	k.put_wall(&"desk", &"back", BX - 3.3, {"w": 1.0, "papers": true, "lamp": true})
	k.hide_spot(Vector3(BX - 2.9, 0.0, -9.4), Vector3.LEFT)


## Front trims, entrance and roof edge of a tower. [param open]: tower B, whose storeys the stair house made.
func _tower_outside(k: InteriorKit, x: float, open: bool) -> void:
	k.enter_outside(FLOOR)
	var body: Rect2 = Rect2(x - 12.0, -26.0, 24.0, 24.0)
	if not open:
		k.facade_block(body, 0.0, GROUND_H, {"floors": 1, "cols": 7, "side_cols": 7, "rnd": 0.35, "window": Vector2(0.5, 0.42)})
		k.facade_block(body, GROUND_H, ROOF_Y, {"floors": STOREYS - 1, "cols": 8, "side_cols": 7, "rnd": 0.35 + 0.002 * x, "trims": false})
		k.roof(body, ROOF_Y, {})
		k.put(&"closed_door", Vector3(x - 0.5, 0.0, -1.94), 0.0, {"steel": true, "h": 2.3, "color": Color(0.32, 0.38, 0.36)})
		k.put(&"closed_door", Vector3(x + 0.5, 0.0, -1.94), 0.0, {"steel": true, "h": 2.3, "color": Color(0.32, 0.38, 0.36)})
	k.cornice(body, ROOF_Y + 0.05, {"out": 0.25, "h": 0.4, "brackets": false})
	k.cornice(body, GROUND_H + 0.1, {"out": 0.14, "h": 0.26, "brackets": false})
	for px: float in [-11.75, -4.2, 4.2, 11.75]:
		k.put(&"pilaster", Vector3(x + px, 0.0, -2.0), 0.0, {"h": ROOF_Y, "w": 0.45, "d": 0.14})
	k.put(&"canopy", Vector3(x, 0.0, -2.0), 0.0, {"w": 4.4, "d": 1.9, "y": 2.8, "posts": true})
	k.group = InteriorKit.Group.DETAIL
	for s: int in 4:
		k.put(&"ac_unit", Vector3(x - 7.4 + 3.0 * float((s * 3) % 5), GROUND_H + 0.5 + STOREY_H * float((s * 5) % 7), -2.0))
	k.group = InteriorKit.Group.FURNITURE
	k.put(&"hedge", Vector3(x - 7.6, 0.0, -1.2), 0.0, {"w": 6.0, "h": 0.8})
	k.put(&"hedge", Vector3(x + 7.6, 0.0, -1.2), 0.0, {"w": 6.0, "h": 0.8})
	# A path along the front.
	k.group = InteriorKit.Group.OUTER
	k.box(&"sidewalk", Vector3(x, FLOOR - 0.01, -0.4 + 0.2), Vector3(4.4, 0.02, 3.4))
	k.group = InteriorKit.Group.FURNITURE


func _yard(k: InteriorKit) -> void:
	k.enter_outside(FLOOR)
	k.group = InteriorKit.Group.OUTER
	# Paved: two passages, the way across, the round place in the middle.
	for p: Rect2 in [Rect2(28.0, -58.0, 4.4, 58.0), Rect2(-26.4, -58.0, 4.4, 58.0), Rect2(-80.0, -33.0, 160.0, 4.0), Rect2(-8.0, -48.0, 20.0, 15.0), Rect2(-1.6, -58.0, 3.6, 10.0), Rect2(20.0, -37.0, 12.0, 8.0)]:
		k.box(&"sidewalk", Vector3(p.get_center().x, FLOOR - 0.01, p.get_center().y), Vector3(p.size.x, 0.02, p.size.y))
	k.group = InteriorKit.Group.FURNITURE
	k.put(&"tree", Vector3(2.0, 0.0, -43.0), 0.0, {"h": 7.5, "r": 2.4})
	for t: Vector2 in [Vector2(-40.0, -12.0), Vector2(-32.0, -20.0), Vector2(40.0, -10.0), Vector2(48.0, -19.0), Vector2(-14.0, -52.0), Vector2(18.0, -53.0), Vector2(44.0, -46.0), Vector2(62.0, -52.0), Vector2(-44.0, -44.0), Vector2(-66.0, -50.0), Vector2(76.0, -40.0), Vector2(-80.0, -40.0)]:
		k.put(&"tree", Vector3(t.x, 0.0, t.y), 0.0, {"h": 6.2, "bed": false})
	for b: Vector3 in [Vector3(-7.0, 0.0, -43.0), Vector3(11.0, 0.0, -43.0), Vector3(2.0, 0.0, -35.2), Vector3(-36.0, 0.0, -34.4), Vector3(46.0, 0.0, -34.4)]:
		k.put(&"bench", b, PI * 0.5 if absf(b.x - 2.0) == 9.0 else 0.0, {"w": 2.2})
	k.put(&"clothes_line", Vector3(-15.0, 0.0, -38.0), 0.2, {"w": 5.4})
	k.put(&"clothes_line", Vector3(-15.6, 0.0, -41.0), 0.2, {"w": 5.4})
	k.put(&"clothes_line", Vector3(-54.0, 0.0, -37.0), 0.0, {"w": 6.0})
	for q: int in 3:
		k.put(&"bicycle", Vector3(34.2, 0.0, -30.6 - 0.7 * float(q)), 0.1, {"color": [Color(0.5, 0.13, 0.1), Color(0.12, 0.25, 0.42), Color(0.75, 0.6, 0.15)][q]})
	k.put(&"dumpster", Vector3(38.0, 0.0, -26.6), PI)
	k.put(&"dumpster", Vector3(41.0, 0.0, -26.6), PI, {"color": Color(0.2, 0.22, 0.26)})
	k.put(&"graffiti", Vector3(BX + 6.0, 0.0, -26.0), PI, {"w": 5.0, "h": 1.7, "seed": 41})
	k.put(&"graffiti", Vector3(68.0 - 12.0, 0.0, -16.0), -PI * 0.5, {"w": 4.0, "h": 1.6, "seed": 43})
	k.put(&"yard_lamp", Vector3(BX - 6.0, 0.0, -26.0), PI, {"h": 3.6})
	k.put(&"yard_lamp", Vector3(68.0, 0.0, -26.0), PI, {"h": 3.6})
	k.put(&"yard_lamp", Vector3(-62.0, 0.0, -26.0), PI, {"h": 3.6})
	k.put(&"meter_box", Vector3(BX + 12.0, 0.0, -20.0), PI * 0.5)
	k.cover(Vector3(-36.0, 0.0, -35.2), Vector3.BACK)
	k.hide_spot(Vector3(36.4, 0.0, -27.6), Vector3.FORWARD)


func _roof(k: InteriorKit) -> void:
	k.enter_outside(ROOF_Y, STOREYS)
	k.put(&"water_tank", Vector3(BX + 7.0, 0.0, -20.0))
	k.put(&"roof_vent", Vector3(BX - 7.0, 0.0, -20.0), 0.0, {"kind": &"box"})
	k.put(&"roof_vent", Vector3(BX + 6.0, 0.0, -7.0))
	k.put(&"antenna", Vector3(BX - 9.0, 0.0, -23.0), 0.0, {"h": 5.0})
	k.put(&"chair", Vector3(BX - 8.6, 0.0, -4.6), 0.2, {"metal": true})
	k.put(&"crate", Vector3(BX - 7.6, 0.0, -4.2), 0.3, {"s": Vector3(0.6, 0.45, 0.5), "cover": false})
	k.put(&"clothes_line", Vector3(BX - 5.0, 0.0, -13.0), 0.1, {"w": 4.6})
	k.cover(Vector3(BX - 8.0, 0.0, -3.0), Vector3.BACK)
	for x: float in [68.0, -62.0]:
		k.put(&"water_tank", Vector3(x + 4.0, 0.0, -18.0))
		k.put(&"roof_hut", Vector3(x - 4.0, 0.0, -12.0))
