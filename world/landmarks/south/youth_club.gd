class_name YouthClub
extends Landmark
## The youth club next to the station (coach Gabriel): gym hall with a painted court, homework room with the old
## computer, the coach's office, a small kitchen and toilets. The scouts' radio base stands in the office from mission
## 1.3 on ([code]set:radio_base[/code]), the renovation bought for the club swaps the old boards and buckets for new
## things ([code]set:old[/code] / [code]set:renovated[/code]). Lot 26 x 26 m on the north side of Street 4.

const FLOOR: float = 0.16
const CLEAR: float = 6.2
const LOW: float = 3.1
const ROOF_Y: float = 6.8
const X: float = 12.0
const Z0: float = -1.5
const ZM: float = -9.5
const Z1: float = -25.5


static func get_size() -> Vector2:
	return Vector2(26.0, 26.0)


static func get_height() -> float:
	return ROOF_Y + 0.8


static func get_spots() -> Dictionary[StringName, Vector3]:
	return {
		&"door": Vector3(0.0, FLOOR, 0.8),
		&"lobby": Vector3(0.0, FLOOR, -5.2),
		&"hall": Vector3(0.0, FLOOR, -17.0),
		&"court": Vector3(-4.0, FLOOR, -19.0),
		&"table_tennis": Vector3(8.6, FLOOR, -11.6),
		&"homework": Vector3(-7.6, FLOOR, -5.6),
		&"computer": Vector3(-10.0, FLOOR, -3.6),
		&"office": Vector3(9.6, FLOOR, -4.2),
		&"radio_base": Vector3(10.2, FLOOR, -7.2),
		&"coach": Vector3(6.2, FLOOR, -5.0),
		&"kid_1": Vector3(-6.4, FLOOR, -15.4),
		&"kid_2": Vector3(-1.6, FLOOR, -20.4),
		&"kid_3": Vector3(3.0, FLOOR, -14.6),
		&"kid_4": Vector3(-8.8, FLOOR, -7.4),
		&"back_door": Vector3(-9.0, FLOOR, -24.2),
		&"steps": Vector3(-5.0, FLOOR, 0.6),
	}


static func get_spot_yaws() -> Dictionary[StringName, float]:
	return {&"coach": PI, &"computer": PI, &"radio_base": 0.0, &"steps": 0.0, &"lobby": PI}


static func get_far_boxes() -> Array[Dictionary]:
	return [{"center": Vector3(0.0, ROOF_Y * 0.5, (Z0 + Z1) * 0.5), "size": Vector3(X * 2.0, ROOF_Y, Z0 - Z1), "facade": &"facade_brick_red", "cols": 0, "rows": 1}]


static func get_views() -> Dictionary[StringName, Array]:
	return {
		&"front": [Vector3(-13.0, 1.75, 13.0), Vector3(1.0, 3.0, -3.0)],
		&"lobby": [Vector3(0.0, 1.7, -2.2), Vector3(0.6, 1.4, -12.0)],
		&"hall": [Vector3(-11.0, 1.75, -10.4), Vector3(4.0, 1.4, -21.0)],
		&"hall2": [Vector3(11.0, 2.4, -24.6), Vector3(-3.0, 1.6, -12.0)],
		&"homework": [Vector3(-3.0, 1.7, -8.9), Vector3(-10.0, 1.0, -3.4)],
		&"office": [Vector3(5.4, 1.7, -2.4), Vector3(10.4, 1.0, -8.0), {"states": {"set:radio_base": true}}],
	}


func _build_landmark() -> void:
	var k: InteriorKit = make_kit(12)
	k.facade = &"facade_brick_red"
	k.trim = &"trim_stone"
	k.ground_slab(Rect2(-13.0, -26.0, 26.0, 26.0))
	k.begin_storey(0, FLOOR, CLEAR, ROOF_Y - FLOOR - CLEAR)
	k.room(&"hall", Rect2(-X, Z1, X * 2.0, ZM - Z1), {"floor": &"in_floor_sport", "wall": &"in_block_painted", "ceiling": &"in_corrugated", "level": 0.75, "day": 0.3})
	k.room(&"lobby", Rect2(-2.6, ZM, 5.2, Z0 - ZM), {"floor": &"in_floor_tile", "wall": &"in_wall_dado_blue", "ceiling": &"in_ceiling_tile", "level": 0.7, "day": 0.3, "height": LOW})
	k.room(&"homework", Rect2(-X, ZM, X - 2.6, Z0 - ZM), {"floor": &"in_floor_wood", "wall": &"in_plaster_cream", "ceiling": &"in_ceiling_tile", "level": 0.8, "day": 0.3, "height": LOW, "lamp": InteriorKit.LAMP_WARM})
	k.room(&"office", Rect2(5.0, ZM, X - 5.0, Z0 - ZM), {"floor": &"in_floor_wood", "wall": &"in_plaster_blue", "ceiling": &"in_ceiling_tile", "level": 0.7, "day": 0.25, "height": LOW, "lamp": InteriorKit.LAMP_WARM})
	k.room(&"wc", Rect2(2.6, ZM, 2.4, 4.0), {"floor": &"in_floor_tile", "wall": &"in_tile_white", "ceiling": &"in_ceiling", "level": 0.7, "day": 0.0, "height": LOW})
	k.replace_room(&"office", [Rect2(5.0, ZM, X - 5.0, Z0 - ZM), Rect2(2.6, ZM + 4.0, 2.4, Z0 - ZM - 4.0)])
	k.opening(&"door", Vector2(0.0, Z0), 1.9, {"id": &"front", "style": &"glass", "door_kind": LandmarkDoor.Kind.DOUBLE, "h": 2.3})
	k.opening(&"gap", Vector2(0.0, ZM), 2.4, {"h": 2.4})
	k.opening(&"door", Vector2(-2.6, -4.6), 1.15, {"id": &"homework", "style": &"wood"})
	k.opening(&"door", Vector2(2.6, -7.6), 1.1, {"id": &"wc", "style": &"wood_white"})
	k.opening(&"door", Vector2(2.6, -3.8), 1.1, {"id": &"office", "style": &"wood"})
	k.opening(&"window", Vector2(8.6, ZM), 2.4, {"sill": 1.0, "h": 1.3, "glass": &"in_glass_clear"})
	for x: float in [-9.6, -5.6, 7.0, 10.2]:
		k.opening(&"window", Vector2(x, Z0), 1.9, {"sill": 1.0, "h": 1.5})
	k.opening(&"window", Vector2(-X, -5.5), 2.2, {"sill": 1.0, "h": 1.5})
	for z: float in [-13.0, -17.5, -22.0]:
		for sx: float in [-X, X]:
			k.opening(&"window", Vector2(sx, z), 2.8, {"sill": 3.9, "h": 1.5})
	k.opening(&"door", Vector2(-9.0, Z1), 1.2, {"id": &"back", "style": &"metal_green"})
	k.build_storey(0.0)
	_hall(k)
	_front_rooms(k)
	_outside(k)


func _hall(k: InteriorKit) -> void:
	k.enter(&"hall")
	k.group = InteriorKit.Group.CEILING
	for q: int in 4:
		k.box(&"in_metal", Vector3(0.0, CLEAR - 0.14, -11.5 - 4.2 * float(q)), Vector3(X * 2.0 - 0.6, 0.28, 0.16), Color(0.62, 0.64, 0.62), false, false)
	k.group = InteriorKit.Group.FURNITURE
	for x: float in [-7.0, 0.0, 7.0]:
		for z: float in [-13.4, -21.4]:
			k.lamp(&"pendant", Vector2(x, z), {"drop": 0.8, "energy": 1.2, "range": 10.0, "color": InteriorKit.LAMP_COLD, "shade": Color(0.75, 0.76, 0.74)})
	k.put(&"court_lines", Vector3(-1.6, 0.0, -18.6), 0.0, {"w": 18.0, "d": 10.6})
	k.put_wall(&"wall_hoop", &"left", -18.6)
	k.put(&"wall_hoop", Vector3(X - 1.9, 0.0, -18.6), -PI * 0.5)
	k.box(&"in_metal", Vector3(X - 1.1, 3.4, -18.6), Vector3(1.6, 0.12, 0.5), Color(0.3, 0.34, 0.4))
	k.put_wall(&"wall_bars", &"back", 2.0, {"w": 2.8})
	k.put_wall(&"wall_bars", &"back", 5.0, {"w": 2.8})
	k.put(&"table_tennis", Vector3(7.4, 0.0, -11.4), 0.0)
	k.put(&"punching_bag", Vector3(10.8, 0.0, -14.4))
	k.put(&"gym_mat", Vector3(9.4, 0.0, -22.8), 0.0)
	k.put(&"gym_mat", Vector3(9.4, 0.12, -22.8), 0.05)
	for q2: int in 3:
		k.put(&"bench", Vector3(-9.2 + 3.2 * float(q2), 0.0, -10.3), 0.0, {"w": 2.6})
	k.put_wall(&"lockers", &"left", -12.0, {"n": 5, "color": Color(0.16, 0.3, 0.42)})
	k.put_wall(&"trophy_case", &"front", -7.4, {"w": 1.8})
	k.put_wall(&"wall_clock", &"back", 0.0)
	k.put_wall(&"extinguisher", &"back", -7.6)
	k.group = InteriorKit.Group.SMALL
	for b: Vector3 in [Vector3(-3.0, 0.12, -16.0), Vector3(-10.6, 0.12, -22.6), Vector3(-10.2, 0.12, -22.2)]:
		k.ball(&"in_fabric", b + Vector3(0.0, FLOOR, 0.0), Vector3(0.12, 0.12, 0.12), Color(0.72, 0.34, 0.12), 6, 10)
	k.group = InteriorKit.Group.FURNITURE
	k.label("LM_CLUB_HALL_MOTTO", Vector3(0.0, 4.7, Z1 + 0.33), 0.0, {"size": 0.5, "color": Color(0.16, 0.3, 0.42), "range": 40.0})
	k.begin_set(&"old", true)
	# Buckets under the leaks, a patched net.
	for p: Vector2 in [Vector2(4.6, -15.6), Vector2(-6.2, -21.6)]:
		k.cyl(&"in_metal", Vector3(p.x, FLOOR, p.y), 0.13, 0.28, Color(0.4, 0.42, 0.44), 9, 0.17)
		k.contact(Vector3(p.x, FLOOR, p.y), Vector2(0.8, 0.7), 0.7)
	k.end_set()
	k.begin_set(&"renovated", false)
	k.put(&"weight_bench", Vector3(9.8, 0.0, -20.0), PI * 0.5)
	k.put_wall(&"dumbbell_rack", &"right", -17.4)
	k.put(&"garland", Vector3(-7.4, 3.4, -9.9), 0.0, {"w": 5.0})
	k.end_set()


func _front_rooms(k: InteriorKit) -> void:
	k.enter(&"lobby")
	k.lamp(&"panel", Vector2(0.0, -3.6), {"energy": 0.8})
	k.lamp(&"panel", Vector2(0.0, -7.6), {"energy": 0.7})
	k.put_wall(&"notice_board", &"left", -7.2, {"w": 1.8, "h": 1.0, "papers": 9})
	k.put_wall(&"bench", &"left", -7.2, {"w": 1.8, "gap": 0.3})
	k.put(&"plant", Vector3(-2.1, 0.0, -2.2), 0.0, {"h": 1.2})
	k.put_wall(&"painting", &"right", -5.6, {"w": 0.9, "h": 0.6, "tone": 2})
	k.enter(&"homework")
	k.lamp(&"panel", Vector2(-5.2, -5.4), {"energy": 0.8})
	k.lamp(&"panel", Vector2(-9.4, -5.4), {"energy": 0.8})
	for x: float in [-5.0, -8.0]:
		k.put(&"table", Vector3(x, 0.0, -7.2), 0.0, {"w": 1.6, "d": 0.8, "chairs": 4, "color": Color(0.5, 0.36, 0.22)})
	k.put_wall(&"whiteboard", &"back", -6.4, {"w": 2.6, "scribble": true})
	k.put_wall(&"shelf", &"back", -10.4, {"w": 2.2, "goods": &"books", "h": 2.0})
	k.put_wall(&"map_board", &"right", -7.6, {"w": 1.4, "h": 1.0})
	k.put_wall(&"radiator", &"front", -7.6)
	k.put(&"rug", Vector3(-5.6, 0.0, -3.4), 0.0, {"w": 2.4, "d": 1.6, "color": Color(0.45, 0.16, 0.12)})
	k.put_wall(&"sofa", &"front", -5.4, {"w": 1.9, "color": Color(0.2, 0.3, 0.36), "gap": 0.2})
	k.begin_set(&"old", true)
	k.put_wall(&"desk", &"left", -3.4, {"w": 1.4, "old_computer": true, "color": Color(0.42, 0.3, 0.19)})
	k.end_set()
	k.begin_set(&"renovated", false)
	k.put_wall(&"desk", &"left", -3.4, {"w": 1.4, "computer": true, "color": Color(0.5, 0.36, 0.22)})
	k.put_wall(&"desk", &"left", -7.4, {"w": 1.4, "computer": true, "color": Color(0.5, 0.36, 0.22)})
	k.end_set()
	k.interact(&"computer", Vector3(-10.9, 0.95, -3.4), "LM_USE_COMPUTER", {"enabled": false})
	k.enter(&"office")
	k.lamp(&"panel", Vector2(8.4, -5.4), {"energy": 0.8})
	k.put_wall(&"desk", &"right", -4.0, {"w": 1.6, "papers": true, "phone": true, "lamp": true})
	k.put_wall(&"filing", &"right", -5.7, {"n": 1})
	k.put_wall(&"shelf", &"left", -8.0, {"w": 1.8, "goods": &"cups", "h": 1.9})
	k.put_wall(&"painting", &"back", 3.8, {"w": 0.9, "h": 0.6, "tone": 1})
	k.put_wall(&"sofa", &"front", 8.6, {"w": 1.8, "color": Color(0.33, 0.2, 0.13), "gap": 0.2})
	k.put_wall(&"notice_board", &"right", -7.4, {"w": 1.2, "h": 0.8, "y": 1.75})
	k.put(&"trash_bin", Vector3(11.3, 0.0, -2.3))
	k.begin_set(&"radio_base", false)
	k.put_wall(&"radio_base", &"back", 10.4, {"w": 1.7})
	k.put_wall(&"map_board", &"back", 6.4, {"w": 1.3, "h": 1.0})
	k.interact(&"radio_base", Vector3(10.4, 1.0, -9.0), "LM_USE_RADIO", {})
	k.end_set()
	k.enter(&"wc")
	k.lamp(&"dome", Vector2(3.8, -7.6), {"energy": 0.6})
	k.put_wall(&"toilet", &"right", -8.7)
	k.put_wall(&"washbasin", &"right", -6.6)


func _outside(k: InteriorKit) -> void:
	k.enter_outside(FLOOR)
	var body: Rect2 = Rect2(-X, Z1, X * 2.0, Z0 - Z1)
	k.roof(body, ROOF_Y, {"parapet": 0.7})
	k.cornice(body, ROOF_Y - 0.2, {"out": 0.2, "h": 0.3, "brackets": false})
	k.cornice(body, 3.75, {"out": 0.12, "h": 0.22, "brackets": false})
	k.put(&"canopy", Vector3(0.0, 0.0, Z0), 0.0, {"w": 3.6, "d": 1.4, "y": 2.85})
	k.sign_board("LM_SIGN_CLUB", Vector2(8.6, 1.1), Vector3(0.0, 5.0, Z0 + 0.06), 0.0, {"bg": Color(0.1, 0.24, 0.4), "fg": Color(0.98, 0.95, 0.85), "border": Color(0.9, 0.75, 0.3)})
	for x: float in [-11.7, -3.4, 3.4, 11.7]:
		k.put(&"pilaster", Vector3(x, 0.0, Z0), 0.0, {"h": ROOF_Y + 0.3})
	for x2: float in [-8.0, 8.4]:
		k.put(&"bench", Vector3(x2, 0.0, -0.7), 0.0, {"w": 1.8})
	k.put(&"bicycle", Vector3(-4.6, 0.0, -1.0), 0.1)
	k.put(&"bicycle", Vector3(4.6, 0.0, -1.0), -0.15, {"color": Color(0.12, 0.28, 0.45)})
	k.put(&"hedge", Vector3(-10.6, 0.0, -0.75), 0.0, {"w": 2.2, "h": 0.7})
	k.put(&"meter_box", Vector3(X, 0.0, -4.0), PI * 0.5)
	k.put(&"downpipe", Vector3(X, 0.0, -2.2), PI * 0.5, {"h": ROOF_Y - 0.3})
	k.put(&"yard_lamp", Vector3(-9.0, 0.0, Z1), PI)
	k.enter_outside(ROOF_Y, 5)
	k.put(&"roof_vent", Vector3(-5.0, 0.0, -15.0), 0.0, {"kind": &"box"})
	k.put(&"roof_vent", Vector3(6.0, 0.0, -20.0))
	k.put(&"antenna", Vector3(8.4, 0.0, -6.0), 0.0, {"h": 3.4})
