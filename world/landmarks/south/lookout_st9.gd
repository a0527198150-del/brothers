class_name LookoutSt9
extends Landmark
## The tenement opposite the gang's warehouse (mission 0.2): five storeys, a fire escape one climbs by hand, a small
## lobby, and the flat roof with its water tank and an old sofa, from which all seven guards can be counted.
## Lot 22 x 26 m on the north side of Street 9, the front to the street (warehouse).

const HALF: float = 11.0
const DEPTH: float = 26.0
const FLOOR: float = 0.16
const UPPER_Y: float = 4.3
const ROOF_Y: float = 17.1
const LOBBY: Rect2 = Rect2(-2.5, -9.0, 5.0, 9.0)
const ESCAPE_X0: float = -10.2
const ESCAPE_X1: float = -3.2


static func get_size() -> Vector2:
	return Vector2(22.0, 26.0)


static func get_height() -> float:
	return ROOF_Y + 0.9


static func get_spots() -> Dictionary[StringName, Vector3]:
	return {
		&"door": Vector3(0.0, FLOOR, 1.0),
		&"lobby": Vector3(0.0, FLOOR, -4.0),
		&"fire_escape": Vector3(-3.8, FLOOR, 3.1),
		&"landing": Vector3(-5.0, 10.85, 0.5),
		&"roof": Vector3(0.0, ROOF_Y, -8.0),
		&"edge": Vector3(3.0, ROOF_Y, -1.0),
		&"edge_rafi": Vector3(5.4, ROOF_Y, -1.0),
		&"edge_meir": Vector3(-6.0, ROOF_Y, -1.2),
		&"shelter": Vector3(-4.6, ROOF_Y, -14.6),
	}


static func get_spot_yaws() -> Dictionary[StringName, float]:
	return {&"edge": PI, &"edge_rafi": PI, &"edge_meir": PI, &"roof": PI, &"fire_escape": 0.0}


static func get_far_boxes() -> Array[Dictionary]:
	return [{"center": Vector3(0.0, ROOF_Y * 0.5, -DEPTH * 0.5), "size": Vector3(HALF * 2.0, ROOF_Y, DEPTH), "facade": &"facade_brick_brown", "cols": 7, "rows": 5}]


static func get_views() -> Dictionary[StringName, Array]:
	return {
		&"front": [Vector3(13.0, 1.8, 20.0), Vector3(-1.0, 7.5, -4.0)],
		&"escape": [Vector3(-0.5, 1.7, 7.0), Vector3(-7.0, 6.0, 0.0)],
		&"lobby": [Vector3(0.0, 1.7, -0.7), Vector3(-0.4, 1.4, -9.0)],
		&"roof": [Vector3(9.5, ROOF_Y + 1.8, -22.0), Vector3(-3.0, ROOF_Y + 0.8, -4.0)],
		&"edge": [Vector3(2.0, ROOF_Y + 1.75, -4.4), Vector3(0.0, 6.0, 26.0)],
	}


func _build_landmark() -> void:
	var k: InteriorKit = make_kit(4)
	k.facade = &"facade_brick_brown"
	k.trim = &"trim_stone"
	k.ground_slab(Rect2(-HALF, -DEPTH, HALF * 2.0, DEPTH))
	k.begin_storey(0, FLOOR, 3.3, UPPER_Y - FLOOR - 3.3)
	k.room(&"lobby", LOBBY, {"floor": &"in_floor_checker", "wall": &"in_wall_dado_green", "ceiling": &"in_ceiling_old", "level": 0.5, "day": 0.2, "lamp": InteriorKit.LAMP_WARM})
	k.opening(&"door", Vector2(0.0, 0.0), 1.3, {"id": &"front", "style": &"wood_green"})
	k.opening(&"window", Vector2(-1.75, 0.0), 0.8, {"sill": 1.2, "h": 1.2})
	k.opening(&"window", Vector2(1.75, 0.0), 0.8, {"sill": 1.2, "h": 1.2})
	k.build_storey(0.0)
	_lobby(k)
	k.enter_outside()
	var whole: Rect2 = Rect2(-HALF, -DEPTH, HALF * 2.0, DEPTH)
	# Ground floor left and right of the lobby and behind it: shops with their shutters down.
	k.facade_block(Rect2(-HALF, -DEPTH, HALF - 2.5, DEPTH), 0.0, UPPER_Y, {"cols": 0, "side_cols": 0, "sides": "flb"})
	k.facade_block(Rect2(2.5, -DEPTH, HALF - 2.5, DEPTH), 0.0, UPPER_Y, {"cols": 0, "side_cols": 0, "sides": "frb"})
	k.facade_block(Rect2(-2.5, -DEPTH, 5.0, DEPTH - 9.0), 0.0, UPPER_Y, {"cols": 0, "side_cols": 0, "sides": "b"})
	k.facade_block(whole, UPPER_Y, ROOF_Y, {"floors": 4, "cols": 7, "side_cols": 6, "rnd": 0.62})
	k.cornice(whole, ROOF_Y + 0.05, {})
	k.cornice(whole, UPPER_Y + 0.12, {"out": 0.14, "h": 0.24, "brackets": false})
	k.put(&"shop_front", Vector3(6.75, 0.0, 0.0), 0.0, {"w": 7.4, "sign": "LM_SIGN_TAILOR", "bg": Color(0.3, 0.1, 0.09)})
	k.put(&"shop_front", Vector3(-6.75, 0.0, 0.0), 0.0, {"w": 7.4, "sign": "LM_SIGN_SHOEMAKER", "bg": Color(0.1, 0.16, 0.13)})
	k.put(&"canopy", Vector3(0.0, 0.0, 0.0), 0.0, {"w": 2.6, "d": 1.3, "y": 3.0})
	k.put(&"graffiti", Vector3(7.0, 0.0, 0.06), 0.0, {"w": 3.6, "h": 1.3, "seed": 11})
	k.put(&"downpipe", Vector3(10.7, 0.0, 0.0), 0.0, {"h": ROOF_Y - 0.4})
	k.put(&"meter_box", Vector3(HALF, 0.0, -6.0), PI * 0.5)
	for f: int in 3:
		k.put(&"ac_unit", Vector3(4.72 - 3.14 * float(f % 2), UPPER_Y + 3.2 * float(f) + 0.55, 0.0))
	# The way up.
	var levels: Array[float] = [4.4, 7.6, 10.8, 14.0, ROOF_Y]
	k.fire_escape(ESCAPE_X0, ESCAPE_X1, 0.0, levels)
	_roof(k, whole)


func _lobby(k: InteriorKit) -> void:
	k.enter(&"lobby")
	k.lamp(&"dome", Vector2(0.0, -2.6), {"energy": 0.7})
	k.lamp(&"dome", Vector2(0.0, -6.8), {"energy": 0.6})
	k.put_wall(&"mail_boxes", &"left", -2.6, {"nx": 5, "ny": 4})
	k.put_wall(&"notice_board", &"right", -2.6, {"w": 1.0, "h": 0.7})
	k.put_wall(&"radiator", &"right", -4.6)
	k.put(&"plant", Vector3(-1.7, 0.0, -0.9), 0.0, {"h": 1.1, "dead": true})
	k.put_wall(&"closed_door", &"back", 1.2, {"text": "LM_LIFT_BROKEN", "steel": true})
	k.put_wall(&"closed_door", &"back", -1.2, {})
	k.put_wall(&"closed_door", &"left", -6.4, {})
	k.put_wall(&"closed_door", &"right", -7.0, {})
	k.put(&"boxes", Vector3(1.6, 0.0, -8.0), 0.2, {"n": 3})


func _roof(k: InteriorKit, whole: Rect2) -> void:
	k.enter_outside(ROOF_Y, 5)
	k.roof(whole, ROOF_Y, {"parapet": 0.9, "gaps": [[&"front", ESCAPE_X0, ESCAPE_X0 + 1.05]]})
	k.put(&"water_tank", Vector3(6.4, 0.0, -16.0))
	k.put(&"roof_hut", Vector3(-4.6, 0.0, -18.0), 0.0, {"w": 3.2, "d": 4.0, "h": 2.6})
	k.put(&"roof_vent", Vector3(2.0, 0.0, -21.5), 0.0, {"kind": &"box"})
	k.put(&"roof_vent", Vector3(-9.0, 0.0, -8.6))
	k.put(&"roof_vent", Vector3(8.6, 0.0, -7.2))
	k.put(&"roof_vent", Vector3(-8.4, 0.0, -22.6), 0.0, {"kind": &"chimney"})
	k.put(&"dish", Vector3(-3.4, 2.7, -17.0), 0.4)
	k.put(&"dish", Vector3(9.8, 0.0, -12.0), -0.7)
	k.put(&"clothes_line", Vector3(0.6, 0.0, -13.6), 0.2, {"w": 4.6})
	k.put(&"sofa", Vector3(-1.2, 0.0, -9.6), 0.0, {"w": 1.8, "color": Color(0.3, 0.33, 0.27)})
	k.put(&"crate", Vector3(-1.2, 0.0, -7.9), 0.1, {"s": Vector3(0.7, 0.42, 0.5), "cover": false})
	k.put(&"chair", Vector3(0.8, 0.0, -8.2), -1.9, {"metal": true})
	for x: float in [-7.0, -2.0, 3.0, 7.0]:
		k.cover(Vector3(x, 0.0, -0.9), Vector3.BACK)
	k.interact(&"look", Vector3(3.0, 1.0, -0.4), "LM_WATCH_STREET", {"enabled": false})
