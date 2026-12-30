class_name UnitRoute
extends RefCounted
## A driving route: a polyline on the road (right-hand lanes) with its length, the stop lines it crosses
## (traffic light index and axis) and the turns. Made by RouteProvider, followed by UnitSim (data) and UnitVehicle.

var points: PackedVector3Array = PackedVector3Array()
## Distance along the route of every point.
var distances: PackedFloat32Array = PackedFloat32Array()
var length: float = 0.0
## Stop lines: {offset: float, light: int, axis: int}.
var stops: Array[Dictionary] = []
## Turns: {offset: float, radius: float}.
var turns: Array[Dictionary] = []


static func from_points(new_points: PackedVector3Array) -> UnitRoute:
	var route: UnitRoute = UnitRoute.new()
	for p: Vector3 in new_points:
		route.add_point(p)
	route.find_turns()
	return route


func add_point(p: Vector3) -> void:
	if not points.is_empty():
		var step: float = points[points.size() - 1].distance_to(p)
		if step < 0.05:
			return
		length += step
	points.append(p)
	distances.append(length)


## Marks every place where the road bends (for speed and for mistakes of weak drivers).
func find_turns() -> void:
	turns.clear()
	var i: int = 1
	while i < points.size() - 1:
		var a: Vector3 = (points[i] - points[i - 1]).normalized()
		var total: float = 0.0
		var start: int = i
		var span: float = 0.0
		while i < points.size() - 1:
			var b: Vector3 = (points[i + 1] - points[i]).normalized()
			var angle: float = absf(a.signed_angle_to(b, Vector3.UP))
			if angle < 0.02:
				break
			total += angle
			span += points[i].distance_to(points[i + 1])
			a = b
			i += 1
		if total > 0.35:
			turns.append({"offset": distances[start], "radius": maxf(span / total, 3.0), "angle": total})
		i += 1


func is_empty() -> bool:
	return points.size() < 2


func get_end() -> Vector3:
	return points[points.size() - 1] if not points.is_empty() else Vector3.ZERO


## Point at [param offset] metres along the route.
func sample(offset: float) -> Vector3:
	if points.is_empty():
		return Vector3.ZERO
	if offset <= 0.0 or points.size() == 1:
		return points[0]
	if offset >= length:
		return points[points.size() - 1]
	var i: int = clampi(distances.bsearch(offset), 1, points.size() - 1)
	var step: float = maxf(distances[i] - distances[i - 1], 0.001)
	return points[i - 1].lerp(points[i], (offset - distances[i - 1]) / step)


## Offset of the point of the route nearest to [param p], not before [param from_offset].
func nearest_offset(p: Vector3, from_offset: float = 0.0) -> float:
	var best: float = from_offset
	var best_d: float = INF
	for i: int in range(1, points.size()):
		if distances[i] < from_offset:
			continue
		var on: Vector3 = Geometry3D.get_closest_point_to_segment(p, points[i - 1], points[i])
		var d: float = on.distance_squared_to(p)
		if d < best_d:
			best_d = d
			best = maxf(distances[i - 1] + points[i - 1].distance_to(on), from_offset)
	return best


## Direction of travel at [param offset] (flat, normalised), smoothed over [param ahead_m].
func direction(offset: float, ahead_m: float = 2.0) -> Vector3:
	var a: Vector3 = sample(clampf(offset - ahead_m * 0.4, 0.0, length))
	var b: Vector3 = sample(clampf(offset + ahead_m, 0.0, length))
	var d: Vector3 = b - a
	d.y = 0.0
	if d.length_squared() < 0.0001 and points.size() >= 2:
		d = points[points.size() - 1] - points[points.size() - 2]
		d.y = 0.0
	return d.normalized() if d.length_squared() > 0.0001 else Vector3.BACK
