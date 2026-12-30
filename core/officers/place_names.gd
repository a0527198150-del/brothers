class_name PlaceNames
extends RefCounted
## Words for a point in the city, for radio lines and cards: "Street 6 corner of Liberty Avenue", or the street, or the
## district when no street is near.

const STREET_RANGE_M: float = 60.0
const CORNER_RANGE_M: float = 45.0


## Text of [param at] with the streets of [param layout] (null: the district's name).
static func describe(layout: DistrictLayout, at: Vector3) -> String:
	if layout != null:
		var rows: Array[Dictionary] = []
		for street: Dictionary in layout.streets:
			var d: float = distance_to_street(at, street)
			if d <= STREET_RANGE_M:
				rows.append({"d": d, "street": street})
		rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["d"]) < float(b["d"]))
		if not rows.is_empty():
			var first: Dictionary = rows[0]["street"] as Dictionary
			for i: int in range(1, rows.size()):
				var other: Dictionary = rows[i]["street"] as Dictionary
				if int(other.get("axis", 0)) != int(first.get("axis", 0)) and float(rows[i]["d"]) <= CORNER_RANGE_M:
					return _tr("DISPATCH_CARD_CORNER").format({"street": _name(first), "cross": _name(other)})
			return _tr("DISPATCH_CARD_STREET").format({"street": _name(first)})
	return _tr(CrimeSystem.get_district_name_key(district_at(at)))


static func _name(street: Dictionary) -> String:
	return _tr(str(street.get("name_key", street.get("id", ""))))


static func _tr(key: String) -> String:
	return String(TranslationServer.translate(key))


## District (CityPlan index) of a world point; 0 outside the known rectangles.
static func district_at(at: Vector3) -> int:
	for district: int in CityPlan.DISTRICT_RECTS.keys():
		if (CityPlan.DISTRICT_RECTS[district] as Rect2).has_point(Vector2(at.x, at.z)):
			return district
	return 0


## Metres from [param at] to the centre line of [param street].
static func distance_to_street(at: Vector3, street: Dictionary) -> float:
	var along_x: bool = int(street.get("axis", DistrictLayout.AXIS_X)) == DistrictLayout.AXIS_X
	var along: float = at.x if along_x else at.z
	var off: float = at.z if along_x else at.x
	var over: float = maxf(maxf(float(street["from"]) - along, along - float(street["to"])), 0.0)
	return Vector2(off - float(street["coord"]), over).length()
