class_name PawnShop
extends Landmark
## Franco's pawn shop on the Spice Street (missions 1.5, spy_3): the shop with its glass counter and the open passage
## beside it, the goods room behind with the long shelf of things that have no papers, and the washroom with the sink,
## between the shop, the goods room and the back door to the yard. Two floors of flats above that nobody enters.

const W: float = 16.0
const D: float = 17.0
const FLOOR: float = 0.16
const CLEAR: float = 3.1
const UPPER_Y: float = 4.2
const ROOF_Y: float = 10.8
const SHOP_BACK: float = -8.5
const WASH_X: float = -2.0
const COUNTER_Z: float = -5.0
const DARK_WOOD: Color = Color(0.3, 0.18, 0.1)
const GOLD: Color = Color(0.78, 0.62, 0.24)


static func get_size() -> Vector2:
	return Vector2(W, 20.0)


static func get_height() -> float:
	return ROOF_Y + 0.9


static func get_spots() -> Dictionary[StringName, Vector3]:
	return {
		&"door": Vector3(-4.6, FLOOR, 1.5),
		&"inside": Vector3(-4.6, FLOOR, -1.8),
		&"customer": Vector3(-0.8, FLOOR, -3.7),
		&"seller": Vector3(-0.8, FLOOR, -6.5),
		&"till": Vector3(-3.4, FLOOR, -6.5),
		&"passage": Vector3(6.6, FLOOR, -5.4),
		&"goods_door": Vector3(3.2, FLOOR, -7.4),
		&"goods_in": Vector3(3.2, FLOOR, -9.8),
		&"shelf": Vector3(3.4, FLOOR, -15.2),
		&"goods_host": Vector3(5.6, FLOOR, -14.0),
		&"goods_wash": Vector3(-1.0, FLOOR, -12.6),
		&"wash_door": Vector3(-5.6, FLOOR, -7.6),
		&"wash": Vector3(-4.6, FLOOR, -11.4),
		&"sink": Vector3(-6.7, FLOOR, -13.4),
		&"back_door": Vector3(-4.4, FLOOR, -18.4),
		&"window": Vector3(3.0, FLOOR, 1.4),
	}


static func get_spot_yaws() -> Dictionary[StringName, float]:
	return {&"door": 0.0, &"seller": PI, &"till": PI, &"shelf": 0.0, &"goods_host": PI * 0.6, &"sink": PI * 0.5}


static func get_far_boxes() -> Array[Dictionary]:
	return [{"center": Vector3(0.0, ROOF_Y * 0.5, -D * 0.5), "size": Vector3(W, ROOF_Y, D), "facade": &"facade_brick_dark", "cols": 5, "rows": 3}]


static func get_views() -> Dictionary[StringName, Array]:
	return {
		&"front": [Vector3(-9.0, 1.7, 11.0), Vector3(0.0, 3.0, 0.0)],
		&"shop": [Vector3(-7.4, 1.75, -0.8), Vector3(2.0, 1.1, -7.0)],
		&"counter": [Vector3(-1.6, 1.7, -2.4), Vector3(0.0, 1.2, -8.0)],
		&"goods": [Vector3(-1.4, 1.75, -9.2), Vector3(4.4, 1.0, -16.6)],
		&"wash": [Vector3(-2.6, 1.75, -9.2), Vector3(-7.4, 0.9, -14.6)],
		&"back": [Vector3(4.0, 1.7, -26.0), Vector3(-3.0, 1.8, -17.0)],
	}


func _build_landmark() -> void:
	var k: InteriorKit = make_kit(59)
	k.facade = &"facade_brick_dark"
	k.ground_slab(Rect2(-W * 0.5, -20.0, W, 20.0), &"sidewalk")
	k.begin_storey(0, FLOOR, CLEAR, UPPER_Y - FLOOR - CLEAR)
	k.room(&"shop", Rect2(-8.0, SHOP_BACK, W, -SHOP_BACK), {"floor": &"in_floor_wood_old", "wall": &"in_wallpaper_green", "ceiling": &"in_ceiling_old", "level": 0.6, "day": 0.3, "lamp": InteriorKit.LAMP_WARM})
	k.room(&"goods", Rect2(WASH_X, -D, 8.0 - WASH_X, D + SHOP_BACK), {"floor": &"in_floor_concrete", "wall": &"in_plaster_old", "ceiling": &"in_ceiling_old", "level": 0.75, "day": 0.08, "lamp": InteriorKit.LAMP_WARM})
	k.room(&"wash", Rect2(-8.0, -D, WASH_X + 8.0, D + SHOP_BACK), {"floor": &"in_floor_tile", "wall": &"in_tile_white", "ceiling": &"in_ceiling_old", "level": 0.6, "day": 0.12})
	k.opening(&"door", Vector2(-4.6, 0.0), 1.25, {"id": &"front", "style": &"glass", "h": 2.3})
	k.opening(&"shopfront", Vector2(1.6, 0.0), 6.4)
	k.opening(&"door", Vector2(3.2, SHOP_BACK), 1.2, {"id": &"goods", "style": &"wood_green"})
	k.opening(&"door", Vector2(-5.6, SHOP_BACK), 1.15, {"id": &"wash", "style": &"wood"})
	k.opening(&"door", Vector2(WASH_X, -12.6), 1.15, {"id": &"goods_wash", "style": &"wood"})
	k.opening(&"door", Vector2(-4.4, -D), 1.2, {"id": &"back", "style": &"metal_rust", "locked": true})
	k.opening(&"window", Vector2(-7.0, -D), 0.9, {"sill": 1.7, "h": 0.6, "bars": true})
	k.build_storey(0.0)
	_outside(k)
	_shop(k)
	_goods(k)
	_wash(k)


func _outside(k: InteriorKit) -> void:
	k.enter_outside()
	var body: Rect2 = Rect2(-W * 0.5, -D, W, D)
	k.facade_block(body, UPPER_Y, ROOF_Y, {"floors": 2, "cols": 5, "rnd": 0.62, "window": Vector2(0.42, 0.54)})
	k.roof(body, ROOF_Y, {})
	k.cornice(body, ROOF_Y, {"key": &"trim_dark"})
	k.cornice(body, UPPER_Y + 0.1, {"out": 0.16, "h": 0.24, "brackets": false})
	k.group = InteriorKit.Group.DETAIL
	k.box(&"sign_board", Vector3(0.0, 3.5, 0.08), Vector3(15.2, 0.76, 0.16), Color.WHITE, false, false)
	for x: float in [-7.8, -5.6, -3.4, 7.8]:
		k.box(&"trim_stone", Vector3(x, 1.75, 0.06), Vector3(0.36, 3.4, 0.12))
	k.group = InteriorKit.Group.FURNITURE
	k.sign_board("LM_SIGN_PAWN", Vector2(6.6, 0.64), Vector3(-3.4, 3.5, 0.17), 0.0, {"bg": Color(0.22, 0.06, 0.06), "fg": Color(0.98, 0.86, 0.5)})
	k.neon("LM_NEON_PAWN", Vector3(4.4, 3.46, 0.2), 0.0, {"dead": 1, "size": 0.42, "color": Color(1.0, 0.72, 0.2)})
	k.put(&"dumpster", Vector3(4.6, 0.15, -D), PI)
	k.put(&"boxes", Vector3(0.6, 0.15, -D - 0.7), 0.2, {"n": 3})
	k.put(&"ac_unit", Vector3(2.0, 6.4, 0.0))


func _shop(k: InteriorKit) -> void:
	k.enter(&"shop")
	for x: float in [-5.0, 0.0, 5.0]:
		k.lamp(&"dome", Vector2(x, -3.0), {"energy": 0.8})
	k.lamp(&"bulb", Vector2(-0.8, -6.8), {"energy": 0.7, "drop": 0.5})
	# The glass counter across the shop; the passage is on the right.
	for q: int in 4:
		k.put(&"counter", Vector3(-6.4 + 2.72 * float(q), 0.0, COUNTER_Z), 0.0, {"w": 2.7, "glass": true, "goods": &"cups", "color": DARK_WOOD, "register": q == 1})
	_window_goods(k)
	k.put_wall(&"shelf", &"back", -1.2, {"w": 5.4, "h": 2.3, "levels": 6, "goods": &"boxes", "d": 0.34, "color": DARK_WOOD})
	k.put_wall(&"shelf", &"right", -2.6, {"w": 3.0, "h": 2.0, "levels": 5, "goods": &"cups", "d": 0.4, "color": DARK_WOOD})
	k.put_wall(&"shelf", &"left", -2.4, {"w": 2.6, "h": 2.0, "levels": 5, "goods": &"books", "d": 0.36, "color": DARK_WOOD})
	k.put(&"bicycle", Vector3(5.6, 0.0, -1.3), 0.1, {"color": Color(0.5, 0.12, 0.1)})
	k.put(&"tv", Vector3(-7.2, 0.0, -4.0), PI * 0.5, {})
	k.put_wall(&"wall_clock", &"back", -7.2)
	k.put_wall(&"wall_clock", &"back", 5.6)
	k.put_wall(&"painting", &"back", 6.9, {"w": 0.9, "h": 0.6})
	k.label("LM_PAWN_RULE", Vector3(-0.8, 2.75, SHOP_BACK + 0.4), 0.0, {"size": 0.16, "color": GOLD})
	k.hide_spot(Vector3(6.9, 0.0, -7.6), Vector3.BACK)


## Old things on two steps in the window.
func _window_goods(k: InteriorKit) -> void:
	k.group = InteriorKit.Group.FURNITURE
	k.box(&"in_fabric", Vector3(1.6, FLOOR + 0.25, -0.75), Vector3(6.0, 0.5, 0.7), Color(0.32, 0.08, 0.09), true)
	k.group = InteriorKit.Group.SMALL
	for q: int in 6:
		var x: float = -0.9 + 1.0 * float(q)
		match q % 3:
			0:
				k.cyl(&"in_metal", Vector3(x, FLOOR + 0.5, -0.7), 0.13, 0.26, GOLD, 12, 0.07)
				k.ball(&"in_metal", Vector3(x, FLOOR + 0.82, -0.7), Vector3(0.12, 0.09, 0.12), GOLD, 5, 10)
			1:
				k.soft_box(&"in_wood", Vector3(x, FLOOR + 0.68, -0.7), Vector3(0.5, 0.34, 0.22), 0.03, Color(0.34, 0.2, 0.11))
				k.box(&"in_solid", Vector3(x - 0.08, FLOOR + 0.68, -0.58), Vector3(0.24, 0.22, 0.02), Color(0.12, 0.12, 0.13), false)
			_:
				k.box(&"in_solid", Vector3(x, FLOOR + 0.6, -0.7), Vector3(0.3, 0.2, 0.2), Color(0.14, 0.14, 0.16), false)
				k.cyl(&"in_gloss", Vector3(x, FLOOR + 0.5, -0.52), 0.07, 0.2, Color(0.3, 0.34, 0.4), 12)


func _goods(k: InteriorKit) -> void:
	k.enter(&"goods")
	k.lamp(&"tube", Vector2(3.4, -14.2), {"energy": 1.0})
	k.lamp(&"bulb", Vector2(2.6, -9.9), {"energy": 0.5, "drop": 0.4})
	# The long shelf without papers.
	k.put_wall(&"shelf", &"back", 3.4, {"w": 5.8, "h": 2.2, "levels": 5, "goods": &"evidence", "d": 0.5, "fill": 0.55, "metal": true})
	k.put_wall(&"shelf", &"right", -11.4, {"w": 3.2, "h": 2.2, "levels": 5, "goods": &"boxes", "d": 0.45, "metal": true})
	k.put(&"table", Vector3(0.4, 0.0, -15.6), 0.0, {"w": 1.6, "d": 0.8})
	k.put(&"boxes", Vector3(-1.2, 0.0, -16.2), 0.1, {"n": 4})
	k.put(&"dust_sheet", Vector3(-0.8, 0.0, -9.8), 0.0, {})
	k.put_wall(&"safe", &"right", -14.6, {"h": 1.1})
	k.put(&"bicycle", Vector3(5.4, 0.0, -9.6), 0.2, {"color": Color(0.16, 0.34, 0.5)})
	k.put(&"tv", Vector3(-1.4, 0.0, -14.4), PI * 0.5, {})
	k.put(&"crates", Vector3(7.0, 0.0, -16.2), 0.05, {"nx": 1, "nz": 1, "ny": 1})


func _wash(k: InteriorKit) -> void:
	k.enter(&"wash")
	k.lamp(&"tube", Vector2(-5.0, -12.6), {"energy": 0.9})
	k.put_wall(&"washbasin", &"left", -13.4)
	k.put_wall(&"kitchen", &"left", -10.6, {"w": 1.8})
	k.put(&"boxes", Vector3(-7.2, 0.0, -16.2), 0.1, {"n": 3})
	k.put(&"trash_bin", Vector3(-7.4, 0.0, -14.4))
	k.put(&"chair", Vector3(-2.8, 0.0, -15.8), 0.4, {"metal": true})
