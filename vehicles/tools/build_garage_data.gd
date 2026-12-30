extends SceneTree
## Writes data/vehicles/garage/garage_upgrades.tres (partD "מוסך באדי" table).
##   godot --headless --path . -s res://vehicles/tools/build_garage_data.gd

const SMALL_H: float = 1.0
const BIG_H: float = 12.0


func _initialize() -> void:
	var list: Array[GarageUpgrade] = [
		_make(&"engine_1", &"engine", 1, 1500, 2, BIG_H, {&"accel": 0.08}),
		_make(&"engine_2", &"engine", 2, 3500, 5, BIG_H, {&"accel": 0.15, &"top_speed": 0.08}),
		_make(&"engine_3", &"engine", 3, 7000, 9, BIG_H, {&"accel": 0.25, &"top_speed": 0.15}),
		_make(&"brakes_1", &"brakes", 1, 1000, 2, SMALL_H, {&"brake": 0.1}),
		_make(&"brakes_2", &"brakes", 2, 2500, 5, SMALL_H, {&"brake": 0.2, &"wet": 0.05}),
		_make(&"brakes_3", &"brakes", 3, 5000, 9, BIG_H, {&"brake": 0.3, &"wet": 0.05, &"no_fade": 1.0}),
		_make(&"tires_street", &"tires", 1, 800, 2, SMALL_H, {&"grip": 0.05}),
		_make(&"tires_pursuit", &"tires", 2, 2000, 6, SMALL_H, {&"grip": 0.12, &"wet": 0.1}),
		_make(&"tires_runflat", &"tires", 3, 4000, 10, SMALL_H, {&"grip": 0.12, &"wet": 0.1, &"run_flat_m": 1000.0}),
		_make(&"armor_1", &"armor", 1, 4000, 6, BIG_H, {&"armor": 0.2, &"mass": 0.05}),
		_make(&"armor_2", &"armor", 2, 9000, 12, BIG_H, {&"armor": 0.4, &"mass": 0.1, &"bullet_proof": 1.0}),
		_make(&"push_bar", &"push_bar", 1, 1200, 5, SMALL_H, {&"pit": 1.0}),
		_make(&"side_spotlight", &"side_spotlight", 1, 600, 3, SMALL_H, {}),
		_make(&"car_computer", &"computer", 1, 1500, 4, SMALL_H, {}),
		_make(&"siren_wail", &"siren", 1, 0, 2, 0.0, {&"siren_tone": 1.0}),
		_make(&"siren_yelp", &"siren", 1, 300, 4, SMALL_H, {&"siren_tone": 2.0}),
		_make(&"siren_hilo", &"siren", 1, 500, 8, SMALL_H, {&"siren_tone": 3.0}),
		_make(&"siren_rumbler", &"siren", 1, 800, 12, SMALL_H, {&"siren_tone": 4.0}),
		_paint(&"paint_classic", 0, 2, Color(0.022, 0.023, 0.027), Color(0.9, 0.91, 0.92)),
		_paint(&"paint_city", 400, 5, Color(0.04, 0.11, 0.42), Color(0.92, 0.93, 0.95)),
		_paint(&"paint_covert", 1000, 11, Color(0.2, 0.21, 0.23), Color(0.2, 0.21, 0.23)),
		_paint(&"paint_seven", 1500, 20, Color(0.03, 0.07, 0.3), Color(0.8, 0.58, 0.14)),
	]
	for u: GarageUpgrade in list:
		u.needs_previous = u.level > 1 and u.slot != &"tires"
	var catalog: GarageCatalog = GarageCatalog.new()
	catalog.upgrades = list
	print("GARAGE_DATA ", ResourceSaver.save(catalog, GarageCatalog.PATH), " ", list.size())
	quit()


func _make(id: StringName, slot: StringName, level: int, price: int, rank: int, hours: float, effects: Dictionary) -> GarageUpgrade:
	var u: GarageUpgrade = GarageUpgrade.new()
	u.id = id
	u.name_key = "GARAGE_" + String(id).to_upper()
	u.effect_key = "GARAGE_" + String(id).to_upper() + "_FX"
	u.slot = slot
	u.level = level
	u.price = price
	u.rank_required = rank
	u.hours = hours
	for key: StringName in effects.keys():
		u.effects[key] = effects[key]
	return u


func _paint(id: StringName, price: int, rank: int, a: Color, b: Color) -> GarageUpgrade:
	var u: GarageUpgrade = _make(id, &"paint", 1, price, rank, SMALL_H, {})
	if id == &"paint_covert":
		u.effects[&"tail"] = 0.5
	u.paint_a = a
	u.paint_b = b
	if id == &"paint_covert":
		u.effects[&"tail"] = 0.5
	return u
