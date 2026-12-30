class_name ShaulGrocery
extends Landmark
## Shaul's grocery on Street 3 (missions 0.1, 1.2, side mission s_south_1): the shop with its counter and old till,
## shelves, coolers; behind it the store room with the back door to the alley, and Shaul's small office. The three
## floors above are flats nobody enters. The neon over the window has one dead letter ("light" state "neon").

const W: float = 20.0
const D: float = 18.0
const SHOP_X1: float = 3.0
const SHOP_BACK: float = -11.5
const FLOOR: float = 0.16
const CLEAR: float = 3.2
const UPPER_Y: float = 4.3
const ROOF_Y: float = 14.2


static func get_size() -> Vector2:
	return Vector2(20.0, 22.0)


static func get_height() -> float:
	return ROOF_Y + 0.9


static func get_spots() -> Dictionary[StringName, Vector3]:
	return {
		&"door": Vector3(-3.6, FLOOR, 1.5),
		&"inside": Vector3(-3.6, FLOOR, -3.0),
		&"counter": Vector3(1.4, FLOOR, -3.4),
		&"customer": Vector3(-0.6, FLOOR, -3.4),
		&"aisle": Vector3(-6.0, FLOOR, -7.8),
		&"ambush": Vector3(-8.6, FLOOR, -9.6),
		&"window": Vector3(-7.4, FLOOR, -1.3),
		&"storeroom": Vector3(-5.6, FLOOR, -14.4),
		&"office": Vector3(0.8, FLOOR, -13.6),
		&"back_door": Vector3(-8.4, FLOOR, -19.6),
		&"alley": Vector3(2.0, FLOOR, -20.2),
	}


static func get_spot_yaws() -> Dictionary[StringName, float]:
	return {&"door": 0.0, &"counter": PI * 0.5, &"customer": -PI * 0.5, &"back_door": PI, &"storeroom": 0.0, &"ambush": -PI * 0.75}


static func get_far_boxes() -> Array[Dictionary]:
	return [{"center": Vector3(0.0, ROOF_Y * 0.5, -D * 0.5), "size": Vector3(W, ROOF_Y, D), "facade": &"facade_brick_brown", "cols": 6, "rows": 4}]


static func get_views() -> Dictionary[StringName, Array]:
	return {
		&"front": [Vector3(-13.0, 1.7, 12.0), Vector3(-1.5, 3.4, 0.0)],
		&"front_night": [Vector3(-13.0, 1.7, 12.0), Vector3(-1.5, 3.4, 0.0), {"night": true}],
		&"shop": [Vector3(-8.9, 1.75, -10.6), Vector3(0.0, 1.1, -3.6)],
		&"counter": [Vector3(-5.2, 1.7, -1.4), Vector3(1.6, 1.1, -4.6)],
		&"store": [Vector3(-2.7, 1.75, -12.2), Vector3(-8.6, 0.9, -16.8)],
		&"back": [Vector3(6.0, 1.7, -27.0), Vector3(-5.0, 1.8, -18.0)],
	}


func _build_landmark() -> void:
	var k: InteriorKit = make_kit(31)
	k.facade = &"facade_brick_brown"
	k.ground_slab(Rect2(-W * 0.5, -22.0, W, 22.0), &"sidewalk")
	k.begin_storey(0, FLOOR, CLEAR, UPPER_Y - FLOOR - CLEAR)
	k.room(&"shop", Rect2(-10.0, SHOP_BACK, 13.0, -SHOP_BACK), {"floor": &"in_floor_checker", "wall": &"in_plaster_cream", "ceiling": &"in_ceiling_tile", "level": 0.85, "day": 0.35})
	k.room(&"store", Rect2(-10.0, -D, 8.0, D + SHOP_BACK), {"floor": &"in_floor_concrete", "wall": &"in_block_painted", "ceiling": &"in_ceiling_old", "level": 0.45, "day": 0.08, "lamp": InteriorKit.LAMP_WARM})
	k.room(&"office", Rect2(-2.0, -D, 5.0, D + SHOP_BACK), {"floor": &"in_floor_lino", "wall": &"in_wallpaper_warm", "level": 0.55, "day": 0.1, "lamp": InteriorKit.LAMP_WARM})
	k.opening(&"door", Vector2(-3.6, 0.0), 1.25, {"id": &"front", "style": &"glass", "h": 2.3})
	k.opening(&"shopfront", Vector2(-7.2, 0.0), 4.6)
	k.opening(&"shopfront", Vector2(0.0, 0.0), 4.6)
	k.opening(&"door", Vector2(-4.4, SHOP_BACK), 1.15, {"id": &"store", "style": &"wood_green"})
	k.opening(&"door", Vector2(0.6, SHOP_BACK), 1.1, {"id": &"office", "style": &"wood"})
	k.opening(&"door", Vector2(-8.4, -D), 1.2, {"id": &"back", "style": &"metal_rust", "locked": true})
	k.opening(&"window", Vector2(-5.4, -D), 1.1, {"sill": 1.7, "h": 0.6, "bars": true})
	k.opening(&"window", Vector2(1.6, -D), 1.2, {"sill": 1.1, "h": 1.1, "bars": true})
	k.build_storey(0.0)
	_neighbour(k)
	_upper(k)
	_shop(k)
	_store(k)
	_office(k)


## The other half of the ground floor: a shut shop and the door to the flats.
func _neighbour(k: InteriorKit) -> void:
	k.facade_block(Rect2(SHOP_X1, -D, W * 0.5 - SHOP_X1, D), 0.0, UPPER_Y, {"cols": 0, "side_cols": 0, "floors": 1, "sides": "fbr", "trims": false})
	k.group = InteriorKit.Group.DETAIL
	k.enter_outside()
	k.box(&"shutter", Vector3(7.6, 1.55, 0.02), Vector3(3.6, 2.8, 0.08))
	k.box(&"trim_stone", Vector3(7.6, 3.1, 0.06), Vector3(4.0, 0.3, 0.16), Color.WHITE, false, false)
	k.box(&"trim_stone", Vector3(4.4, 1.35, 0.03), Vector3(1.6, 2.7, 0.08))
	k.box(&"door_wood", Vector3(4.4, 1.2, 0.08), Vector3(1.1, 2.15, 0.06))
	k.box(&"trim_stone", Vector3(4.4, 0.13, 0.35), Vector3(1.9, 0.12, 0.7))
	k.group = InteriorKit.Group.FURNITURE


func _upper(k: InteriorKit) -> void:
	k.enter_outside()
	var body: Rect2 = Rect2(-W * 0.5, -D, W, D)
	k.facade_block(body, UPPER_Y, ROOF_Y, {"floors": 3, "cols": 6, "rnd": 0.37, "window": Vector2(0.44, 0.54)})
	k.roof(body, ROOF_Y, {})
	k.cornice(body, ROOF_Y, {"key": &"trim_dark"})
	k.cornice(body, UPPER_Y + 0.12, {"out": 0.14, "h": 0.24, "brackets": false})
	var im: InteriorMesh = k.outer_mesh()
	BuildingKit._water_tank(im, Vector3(4.0, ROOF_Y, -11.0))
	k.group = InteriorKit.Group.OUTER
	k.box(&"facade_brick_brown", Vector3(-5.0, ROOF_Y + 1.2, -9.0), Vector3(3.0, 2.4, 3.4), Color(0.5, 0.5, 0.0, 0.3), true)
	k.box(&"roof", Vector3(-5.0, ROOF_Y + 2.45, -9.0), Vector3(3.3, 0.1, 3.7), Color.WHITE)
	k.group = InteriorKit.Group.DETAIL
	k.box(&"sign_board", Vector3(-3.5, 3.55, 0.08), Vector3(12.4, 0.72, 0.16), Color.WHITE, false, false)
	BuildingKit._awning(im, &"awning_green", -9.7, 2.6, 3.12)
	for x: float in [-9.75, 2.75]:
		k.box(&"trim_stone", Vector3(x, 1.95, 0.07), Vector3(0.5, 3.9, 0.14))
	k.group = InteriorKit.Group.FURNITURE
	k.sign_board("DISTRICT_SIGN_GROCERY", Vector2(6.4, 0.6), Vector3(-5.6, 3.55, 0.17), 0.0, {"bg": Color(0.07, 0.2, 0.11), "fg": Color(0.98, 0.94, 0.8)})
	k.neon("LM_NEON_GROCERY", Vector3(0.2, 3.52, 0.2), 0.0, {"dead": 2, "size": 0.44, "color": Color(1.0, 0.36, 0.2)})
	# Crates of vegetables on the pavement.
	for q: int in 3:
		k.put(&"crate", Vector3(-8.6 + 1.0 * float(q), 0.15, 0.75), 0.0, {"s": Vector3(0.8, 0.5, 0.55), "open": true, "cover": false})
	k.put(&"dumpster", Vector3(4.2, 0.15, -D), PI)
	k.put(&"boxes", Vector3(-3.6, 0.15, -D - 0.6), 0.3, {"n": 3})


func _shop(k: InteriorKit) -> void:
	k.enter(&"shop")
	for x: float in [-7.6, -3.6, 0.4]:
		for z: float in [-3.0, -8.4]:
			k.lamp(&"tube", Vector2(x, z), {"energy": 0.9})
	# Counter on the east side with the till; Shaul's side is at +x.
	k.put(&"counter", Vector3(0.4, 0.0, -3.4), -PI * 0.5, {"w": 3.0, "register": true, "bell": true, "color": Color(0.42, 0.27, 0.15)})
	k.put(&"counter", Vector3(0.4, 0.0, -5.75), -PI * 0.5, {"w": 1.6, "glass": true, "color": Color(0.42, 0.27, 0.15)})
	k.put(&"stool", Vector3(1.5, 0.0, -5.2))
	k.put_wall(&"shelf", &"right", -3.0, {"w": 2.6, "h": 2.1, "levels": 6, "goods": &"grocery", "d": 0.32})
	k.put_wall(&"shelf", &"right", -5.8, {"w": 2.6, "h": 2.1, "levels": 6, "goods": &"bottles", "d": 0.32})
	# Aisles.
	k.put(&"gondola", Vector3(-5.8, 0.0, -5.2), 0.0, {"w": 4.2})
	k.put(&"gondola", Vector3(-5.8, 0.0, -7.6 - 0.9), 0.0, {"w": 4.2})
	k.put_wall(&"shelf", &"left", -4.4, {"w": 3.6, "h": 2.0, "levels": 5, "goods": &"grocery", "d": 0.42})
	k.put_wall(&"shelf", &"left", -8.2, {"w": 3.2, "h": 2.0, "levels": 5, "goods": &"grocery", "d": 0.42})
	k.put_wall(&"cooler", &"back", -1.6, {"w": 1.95})
	k.put_wall(&"cooler", &"back", 1.95, {"w": 1.3})
	k.put_wall(&"shelf", &"back", -7.6, {"w": 3.6, "h": 1.9, "levels": 5, "goods": &"boxes", "d": 0.4})
	# Fruit stand at the window.
	for q: int in 4:
		k.put(&"crate", Vector3(-9.0 + 0.95 * float(q), 0.0, -1.0), 0.0, {"s": Vector3(0.85, 0.72, 0.6), "open": false, "cover": false, "tone": 0.95})
		k.enter(&"shop")
		k.group = InteriorKit.Group.FURNITURE
		var fruit: Color = [Color(0.7, 0.12, 0.08), Color(0.85, 0.5, 0.08), Color(0.35, 0.55, 0.12), Color(0.85, 0.75, 0.2)][q]
		for f: int in 14:
			k.ball(&"in_gloss", Vector3(-9.0 + 0.95 * float(q) - 0.3 + 0.12 * float(f % 6), FLOOR + 0.78 + 0.05 * float(f / 6), -1.2 + 0.13 * float((f * 5) % 4)), Vector3(0.055, 0.055, 0.055), fruit.lightened(0.06 * float(f % 3)), 4, 6)
	k.put_wall(&"wall_clock", &"back", -3.0)
	k.put_wall(&"notice_board", &"left", -1.6, {"w": 0.9, "h": 0.6})
	k.label("LM_GROCERY_OPEN", Vector3(-3.05, 1.5, -0.32), PI, {"size": 0.08})
	k.interact(&"till", Vector3(0.9, 1.1, -2.7), "LM_USE_TILL", {"enabled": false})
	k.interact(&"window_seat", Vector3(-7.4, 1.0, -1.7), "LM_WATCH_STREET", {"enabled": false})
	k.cover(Vector3(1.3, 0.0, -4.2), Vector3.LEFT)
	k.hide_spot(Vector3(-8.6, 0.0, -9.8), Vector3(0.4, 0.0, 1.0))


func _store(k: InteriorKit) -> void:
	k.enter(&"store")
	k.lamp(&"bulb", Vector2(-6.0, -14.6), {"energy": 0.8, "drop": 0.6})
	k.put_wall(&"shelf", &"left", -14.6, {"w": 3.0, "h": 2.4, "levels": 5, "goods": &"boxes", "metal": true, "d": 0.5})
	k.put_wall(&"shelf", &"right", -14.4, {"w": 3.4, "h": 2.4, "levels": 5, "goods": &"boxes", "metal": true, "d": 0.5})
	k.put(&"pallet", Vector3(-6.4, 0.0, -16.7), 0.0, {"goods": &"sacks", "h": 0.8})
	k.put(&"boxes", Vector3(-4.6, 0.0, -17.1), 0.1, {"n": 4})
	k.put(&"table", Vector3(-7.4, 0.0, -12.3), 0.0, {"w": 1.2, "d": 0.6})
	k.put(&"chair", Vector3(-5.9, 0.0, -12.6), 0.5, {"metal": true})
	k.put_wall(&"extinguisher", &"front", -3.3)
	k.hide_spot(Vector3(-3.0, 0.0, -17.0), Vector3.BACK)


func _office(k: InteriorKit) -> void:
	k.enter(&"office")
	k.lamp(&"dome", Vector2(0.5, -14.6), {"energy": 0.7})
	k.put_wall(&"desk", &"back", -0.2, {"w": 1.4, "papers": true, "lamp": true, "phone": true})
	k.put_wall(&"safe", &"back", 2.3, {"h": 0.9})
	k.put_wall(&"filing", &"right", -14.6, {"n": 2})
	k.put_wall(&"painting", &"left", -14.0, {"w": 0.8, "h": 0.55})
	k.put(&"plant", Vector3(-1.5, 0.0, -12.1), 0.0, {"h": 0.9})
	k.put(&"trash_bin", Vector3(1.0, 0.0, -17.2))
	k.interact(&"ledger", Vector3(-0.4, 0.9, -17.2), "LM_USE_LEDGER", {"enabled": false})
