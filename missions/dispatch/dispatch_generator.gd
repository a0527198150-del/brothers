class_name DispatchGenerator
extends RefCounted
## Makes dispatch calls from the data in data/dispatch/ (partA §crime, partE §8.2): which type (by
## the district's crime tier, the hour and the rank), where (a lot of a fitting kind at a fair distance
## from the player, with its street and the nearest cross street), and its XP, money, suspects and
## weapon. All random choices come from one seeded RandomNumberGenerator, so the same seed and the
## same inputs give the same calls (tests).

## Lots that never host a call (the station and its yard).
const EXCLUDED_LOT_PREFIX: String = "lot_station"
## Distance (m) from the place to the cross street under which Shalom says "corner of".
const CORNER_DISTANCE_M: float = 45.0
## How far (m) in front of a lot the place is (on the sidewalk).
const FRONT_OFFSET_M: float = 1.5
const PLACE_KEY_STREET: String = "DISPATCH_AT_%s"
const PLACE_KEY_CORNER: String = "DISPATCH_CORNER_%s_%s"

var settings: DispatchSettings = null
var layout: DistrictLayout = null
## Call types in the order of settings.call_type_paths (the order the weights are rolled in).
var types: Array[DispatchCallType] = []
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _next_id: int = 1


func _init(dispatch_settings: DispatchSettings = null, district_layout: DistrictLayout = null, seed_value: int = 0) -> void:
	settings = dispatch_settings if dispatch_settings != null else DispatchSettings.new()
	layout = district_layout
	load_types()
	set_seed(seed_value)


## Loads every call type listed in the settings (missing files are skipped with a warning).
func load_types() -> void:
	types.clear()
	for path: String in settings.call_type_paths:
		var call_type: DispatchCallType = load(path) as DispatchCallType
		if call_type == null:
			push_warning("DispatchGenerator: no call type at %s" % path)
			continue
		types.append(call_type)


## Seeds the random generator (0 = random).
func set_seed(seed_value: int) -> void:
	if seed_value == 0:
		rng.randomize()
	else:
		rng.seed = seed_value


## The call type with [param type_id], or null.
func get_type(type_id: StringName) -> DispatchCallType:
	for call_type: DispatchCallType in types:
		if call_type.id == type_id:
			return call_type
	return null


## Weight of every type id for a district in crime [param tier] at [param hour] and [param rank].
## The tutorial type never comes at random.
func get_weights(tier: int, hour: float, rank: int) -> Dictionary:
	var weights: Dictionary = {}
	for call_type: DispatchCallType in types:
		if call_type.id == settings.tutorial_type_id:
			continue
		weights[call_type.id] = call_type.get_weight(tier, hour, rank)
	return weights


## Picks a call type by the weights (null when every weight is 0).
func pick_type(tier: int, hour: float, rank: int) -> DispatchCallType:
	var weights: Dictionary = get_weights(tier, hour, rank)
	var total: float = 0.0
	for type_id: Variant in weights.keys():
		total += float(weights[type_id])
	if total <= 0.0:
		return null
	var roll: float = rng.randf() * total
	var last: DispatchCallType = null
	for call_type: DispatchCallType in types:
		var weight: float = float(weights.get(call_type.id, 0.0))
		if weight <= 0.0:
			continue
		last = call_type
		if roll < weight:
			return call_type
		roll -= weight
	return last


## Calls per base interval in a district with [param crime_value] (0..100): the lower the crime, the
## rarer the calls; x1.5 at night (partA).
func compute_rate_factor(crime_value: float, is_night: bool) -> float:
	var factor: float = lerpf(settings.crime_rate_min_factor, 1.0, clampf(crime_value / 100.0, 0.0, 1.0))
	if is_night:
		factor *= settings.night_rate_factor
	return factor


## Seconds until the next generated call (with the random jitter).
func next_interval(crime_value: float, is_night: bool) -> float:
	var base_s: float = settings.base_interval_s / maxf(compute_rate_factor(crime_value, is_night), 0.01)
	var jitter: float = (rng.randf() * 2.0 - 1.0) * settings.interval_jitter
	return base_s * (1.0 + jitter)


## Front of a lot: the point on the sidewalk in front of it and the yaw that faces the street.
func lot_front(lot: Dictionary) -> Dictionary:
	var rect: Rect2 = lot.get("rect", Rect2()) as Rect2
	var facing: float = float(lot.get("facing", 0.0))
	var direction: Vector3 = Vector3(sin(facing), 0.0, cos(facing))
	var half_depth: float = absf(direction.x) * rect.size.x * 0.5 + absf(direction.z) * rect.size.y * 0.5
	var center: Vector3 = Vector3(rect.get_center().x, 0.0, rect.get_center().y)
	return {"position": center + direction * (half_depth + FRONT_OFFSET_M), "yaw": facing}


## Distance (m) on the ground from [param point] to the centre line of [param street].
static func distance_to_street(point: Vector3, street: Dictionary) -> float:
	var from_value: float = float(street.get("from", 0.0))
	var to_value: float = float(street.get("to", 0.0))
	var coord: float = float(street.get("coord", 0.0))
	if int(street.get("axis", DistrictLayout.AXIS_X)) == DistrictLayout.AXIS_X:
		return Vector2(point.x - clampf(point.x, from_value, to_value), point.z - coord).length()
	return Vector2(point.x - coord, point.z - clampf(point.z, from_value, to_value)).length()


## Nearest street to [param point] of [param axis] (-1 = any axis). Returns {} without a layout.
func nearest_street(point: Vector3, axis: int = -1) -> Dictionary:
	if layout == null:
		return {}
	var best: Dictionary = {}
	var best_distance: float = INF
	for street: Dictionary in layout.streets:
		if axis >= 0 and int(street.get("axis", DistrictLayout.AXIS_X)) != axis:
			continue
		var distance: float = distance_to_street(point, street)
		if distance < best_distance:
			best_distance = distance
			best = street
	return best


## Street and cross street of a place: {street_id, cross_street_id (&"" when no cross street is close)}.
func describe_place(point: Vector3) -> Dictionary:
	var street: Dictionary = nearest_street(point)
	if street.is_empty():
		return {"street_id": &"", "cross_street_id": &""}
	var other_axis: int = DistrictLayout.AXIS_Z if int(street.get("axis", 0)) == DistrictLayout.AXIS_X else DistrictLayout.AXIS_X
	var cross: Dictionary = nearest_street(point, other_axis)
	var cross_id: StringName = &""
	if not cross.is_empty() and distance_to_street(point, cross) <= CORNER_DISTANCE_M:
		cross_id = cross.get("id", &"") as StringName
	return {"street_id": street.get("id", &"") as StringName, "cross_street_id": cross_id}


## Text key Shalom says for a place: "DISPATCH_CORNER_<STREET>_<AVENUE>" at a corner, else
## "DISPATCH_AT_<STREET>". The east-west street always comes first.
func get_place_key(street_id: StringName, cross_street_id: StringName) -> String:
	if street_id == &"":
		return ""
	if cross_street_id == &"":
		return PLACE_KEY_STREET % String(street_id).to_upper()
	var street: Dictionary = layout.get_street(street_id) if layout != null else {}
	var first: StringName = street_id
	var second: StringName = cross_street_id
	if not street.is_empty() and int(street.get("axis", 0)) == DistrictLayout.AXIS_Z:
		first = cross_street_id
		second = street_id
	return PLACE_KEY_CORNER % [String(first).to_upper(), String(second).to_upper()]


## Lots of [param kinds] (not the station) whose front is between [param min_m] and [param max_m]
## from [param origin], in layout order.
func find_lots(kinds: Array[StringName], origin: Vector3, min_m: float, max_m: float) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if layout == null:
		return found
	for lot: Dictionary in layout.lots:
		if String(lot.get("id", &"")).begins_with(EXCLUDED_LOT_PREFIX):
			continue
		if not kinds.is_empty() and not kinds.has(lot.get("kind", &"") as StringName):
			continue
		var distance: float = (lot_front(lot)["position"] as Vector3).distance_to(Vector3(origin.x, 0.0, origin.z))
		if distance >= min_m and distance <= max_m:
			found.append(lot)
	return found


## Picks the place of a call of [param call_type] near [param origin]: a lot of one of its kinds in the
## distance band of the settings, then any of its kinds, then any building. Returns {place_id,
## position, yaw, street_id, cross_street_id}.
func pick_place(call_type: DispatchCallType, origin: Vector3) -> Dictionary:
	var kinds: Array[StringName] = []
	if call_type != null:
		kinds = call_type.place_kinds
	var candidates: Array[Dictionary] = find_lots(kinds, origin, settings.min_distance_m, settings.max_distance_m)
	if candidates.is_empty():
		candidates = find_lots(kinds, origin, 0.0, INF)
	if candidates.is_empty():
		var fallback: Array[StringName] = [&"building"]
		candidates = find_lots(fallback, origin, settings.min_distance_m, settings.max_distance_m)
	var place: Dictionary = {}
	if candidates.is_empty():
		var angle: float = rng.randf() * TAU
		var offset: Vector3 = Vector3(cos(angle), 0.0, sin(angle)) * settings.min_distance_m
		place = {"place_id": &"", "position": Vector3(origin.x, 0.0, origin.z) + offset, "yaw": 0.0}
	else:
		var lot: Dictionary = candidates[rng.randi_range(0, candidates.size() - 1)]
		var front: Dictionary = lot_front(lot)
		place = {"place_id": lot.get("id", &"") as StringName, "position": front["position"], "yaw": front["yaw"]}
	place.merge(describe_place(place["position"] as Vector3))
	return place


## A value between [param low] and [param high], rounded to [param step] and kept in the range.
func roll_rounded(low: int, high: int, step: int) -> int:
	var value: int = rng.randi_range(mini(low, high), maxi(low, high))
	if step > 1:
		value = roundi(float(value) / float(step)) * step
	return clampi(value, mini(low, high), maxi(low, high))


## Makes a call of [param call_type] at [param place] for a player of [param rank].
func make_call(call_type: DispatchCallType, place: Dictionary, rank: int, district: int, source: StringName = DispatchCall.SOURCE_DISPATCH) -> DispatchCall:
	var dispatch_call: DispatchCall = DispatchCall.new()
	dispatch_call.id = _next_id
	_next_id += 1
	dispatch_call.type = call_type
	dispatch_call.source = source
	dispatch_call.district = district
	dispatch_call.place_id = place.get("place_id", &"") as StringName
	dispatch_call.position = place.get("position", Vector3.ZERO) as Vector3
	dispatch_call.yaw = float(place.get("yaw", 0.0))
	dispatch_call.street_id = place.get("street_id", &"") as StringName
	dispatch_call.cross_street_id = place.get("cross_street_id", &"") as StringName
	dispatch_call.suspects_count = rng.randi_range(call_type.suspects_min, maxi(call_type.suspects_min, call_type.suspects_max))
	dispatch_call.armed = call_type.can_be_armed(rank) and dispatch_call.suspects_count > 0 and rng.randf() < call_type.armed_chance
	dispatch_call.xp = roll_rounded(call_type.xp_min, call_type.xp_max, settings.xp_round)
	dispatch_call.money = roll_rounded(call_type.money_min, call_type.money_max, settings.money_round)
	dispatch_call.time_limit_s = call_type.time_limit_s
	dispatch_call.time_left_s = call_type.time_limit_s
	dispatch_call.what_key = call_type.camera_what_key
	return dispatch_call


## A whole random call near [param origin] in a district of crime [param tier] (null when no type fits).
func generate(origin: Vector3, tier: int, hour: float, rank: int, district: int) -> DispatchCall:
	var call_type: DispatchCallType = pick_type(tier, hour, rank)
	if call_type == null:
		return null
	return make_call(call_type, pick_place(call_type, origin), rank, district)


## The first call of mission 0.4 (a car blocking a driveway on Street 6; no suspects to chase).
func make_tutorial_call(district: int, origin: Vector3) -> DispatchCall:
	var call_type: DispatchCallType = get_type(settings.tutorial_type_id)
	if call_type == null:
		return null
	var place: Dictionary = {}
	var street: Dictionary = layout.get_street(settings.tutorial_street_id) if layout != null else {}
	if street.is_empty():
		place = pick_place(call_type, origin)
	else:
		var along: float = clampf(origin.x if int(street.get("axis", 0)) == DistrictLayout.AXIS_X else origin.z, float(street.get("from", 0.0)), float(street.get("to", 0.0)))
		var coord: float = float(street.get("coord", 0.0))
		var side: float = float(street.get("half_road", 6.0)) + FRONT_OFFSET_M
		var point: Vector3 = Vector3(along, 0.0, coord + side) if int(street.get("axis", 0)) == DistrictLayout.AXIS_X else Vector3(coord + side, 0.0, along)
		place = {"place_id": &"", "position": point, "yaw": 0.0}
		place.merge(describe_place(point))
		place["street_id"] = settings.tutorial_street_id
	var dispatch_call: DispatchCall = make_call(call_type, place, 1, district, DispatchCall.SOURCE_TUTORIAL)
	dispatch_call.suspects_count = 0
	dispatch_call.armed = false
	return dispatch_call
