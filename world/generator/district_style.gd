class_name DistrictStyle
extends RefCounted
## The look of each district's ordinary lots and streets. A layout names a style (`layout.style`), a lot may name
## another one (`lot.style`), and a lot may override any single value (same key in the lot dictionary).
## Keys:
##   type       building function of CityBuildings: walkup, office, tower, industrial, villa, house, barn, shed
##   facades    facade keys to pick from (MaterialPalette.FACADES)
##   floors     [min, max] when the lot gives none
##   floor_h    [min, max] m; ground_h: [min, max] m of the ground floor
##   shop       share of fronts with shop windows; awning: share of shops with an awning
##   fire_escape, water_tank, cornice, balcony shares
##   graffiti   paintings per blank wall at full crime (0..1)
##   street     furniture density per side: lamp (0 cobra, 1 lantern), lamp_step, trees (m between, 0 = none), tree,
##              meters, benches, mail, news, trash, hydrants (m between, 0 = none), parked (share of the parking
##              lane in use), steam (share of junctions), power (true = wooden poles on one side)

const DEFAULT_STREET: Dictionary = {"lamp": 0, "lamp_step": 30.0, "trees": 0.0, "tree": &"tree_street",
		"meters": 0.0, "benches": 90.0, "mail": 150.0, "news": 120.0, "trash": 42.0, "hydrants": 70.0, "parked": 0.45,
		"steam": 0.0, "power": false}

const STYLES: Dictionary[StringName, Dictionary] = {
	&"south_brick": {"type": &"walkup", "facades": [&"facade_brick_red", &"facade_brick_brown", &"facade_brick_dark", &"facade_brick_orange"],
			"floors": [3, 6], "floor_h": [3.0, 3.4], "ground_h": [4.1, 4.6], "shop": 0.75, "awning": 0.6, "fire_escape": 0.45,
			"water_tank": 0.45, "cornice": 0.85, "graffiti": 0.8,
			"street": {"meters": 0.0, "parked": 0.4, "trash": 32.0}},
	&"market_old": {"type": &"walkup", "facades": [&"facade_brick_brown", &"facade_plaster_cream", &"facade_stone_beige", &"facade_brick_orange", &"facade_plaster_blue"],
			"floors": [2, 4], "floor_h": [2.9, 3.2], "ground_h": [3.9, 4.3], "shop": 0.9, "awning": 0.85, "fire_escape": 0.15,
			"water_tank": 0.4, "cornice": 0.7, "graffiti": 0.55,
			"street": {"lamp": 1, "lamp_step": 26.0, "parked": 0.25, "trash": 30.0, "benches": 60.0, "news": 70.0}},
	&"industrial_metal": {"type": &"industrial", "facades": [&"facade_metal_grey", &"facade_metal_blue", &"facade_metal_rust", &"facade_brick_dark", &"facade_metal_green"],
			"floors": [2, 3], "floor_h": [3.4, 4.2], "ground_h": [5.0, 6.5], "shop": 0.0, "graffiti": 0.6,
			"street": {"parked": 0.2, "trash": 80.0, "benches": 0.0, "mail": 0.0, "news": 0.0, "hydrants": 90.0, "power": true}},
	&"harbor_sheds": {"type": &"industrial", "facades": [&"facade_metal_blue", &"facade_metal_grey", &"facade_metal_rust", &"facade_brick_brown"],
			"floors": [1, 3], "floor_h": [3.2, 3.8], "ground_h": [4.6, 6.0], "shop": 0.0, "graffiti": 0.5,
			"street": {"lamp_step": 34.0, "parked": 0.2, "trash": 70.0, "benches": 0.0, "mail": 0.0, "news": 0.0, "power": true}},
	&"harbor_town": {"type": &"walkup", "facades": [&"facade_brick_brown", &"facade_wood_white", &"facade_plaster_blue", &"facade_stone_grey"],
			"floors": [2, 4], "floor_h": [2.9, 3.2], "ground_h": [3.8, 4.2], "shop": 0.6, "awning": 0.4, "fire_escape": 0.2,
			"water_tank": 0.2, "cornice": 0.5, "graffiti": 0.45, "street": {"lamp": 1, "parked": 0.3}},
	&"downtown_tower": {"type": &"tower", "facades": [&"facade_glass_blue", &"facade_glass_green", &"facade_glass_dark", &"facade_stone_light", &"facade_concrete"],
			"floors": [12, 34], "floor_h": [3.5, 3.9], "ground_h": [5.4, 6.4], "shop": 0.7, "graffiti": 0.1,
			"street": {"trees": 14.0, "meters": 7.0, "parked": 0.5, "benches": 40.0, "trash": 36.0, "news": 80.0, "mail": 110.0, "steam": 0.7}},
	&"downtown_office": {"type": &"office", "facades": [&"facade_stone_light", &"facade_concrete", &"facade_stone_grey", &"facade_glass_blue"],
			"floors": [5, 12], "floor_h": [3.3, 3.7], "ground_h": [4.6, 5.4], "shop": 0.8, "awning": 0.25, "graffiti": 0.1,
			"street": {"trees": 14.0, "meters": 7.0, "parked": 0.5, "benches": 40.0, "trash": 36.0, "news": 80.0, "mail": 110.0, "steam": 0.7}},
	&"hill_villa": {"type": &"villa", "facades": [&"facade_plaster_white", &"facade_plaster_white", &"facade_plaster_cream"],
			"floors": [2, 2], "floor_h": [3.1, 3.4], "ground_h": [3.2, 3.5], "shop": 0.0, "graffiti": 0.0,
			"street": {"lamp": 1, "lamp_step": 44.0, "trees": 16.0, "tree": &"cypress", "parked": 0.08, "trash": 0.0, "benches": 0.0, "news": 0.0, "mail": 160.0}},
	&"farm": {"type": &"barn", "facades": [&"facade_wood_red", &"facade_wood_white", &"facade_wood_brown"], "floors": [2, 2],
			"floor_h": [3.0, 3.3], "ground_h": [3.2, 3.6], "shop": 0.0, "graffiti": 0.0,
			"street": {"parked": 0.0, "trash": 0.0, "benches": 0.0, "news": 0.0, "mail": 0.0, "hydrants": 0.0, "power": true}},
}


## The style dictionary [param id] with its street table completed.
static func get_style(id: StringName) -> Dictionary:
	var s: Dictionary = (STYLES.get(id, STYLES[&"south_brick"]) as Dictionary).duplicate()
	var street: Dictionary = DEFAULT_STREET.duplicate()
	street.merge(s.get("street", {}), true)
	s["street"] = street
	return s


## Value of [param key] for a lot: the lot's own, else its style's, else [param fallback].
static func value(lot: Dictionary, style: Dictionary, key: String, fallback: Variant) -> Variant:
	if lot.has(key):
		return lot[key]
	return style.get(key, fallback)
