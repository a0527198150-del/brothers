class_name RailTrack
extends RefCounted
## A track as a smooth line: corners of a polyline are rounded, the line is sampled every metre and read by the
## distance s along it. Rail heads lie on the line. Trains, structures, crossings and signals all use it.

const STEP_M: float = 1.0
const FILLET_STEPS: int = 14
## Outer rail raised in curves: roll per 1/m of curvature.
const BANK: float = 2.6
const BANK_MAX: float = 0.07

var points: PackedVector3Array = PackedVector3Array()
var length: float = 0.0
var _curvature: PackedFloat32Array = PackedFloat32Array()


## Track through [param corners]; [param radius] = curve radius at the corners (shorter where legs are short).
static func from_polyline(corners: Array[Vector3], radius: float) -> RailTrack:
	var raw: PackedVector3Array = PackedVector3Array()
	raw.append(corners[0])
	for i: int in range(1, corners.size() - 1):
		var p: Vector3 = corners[i]
		var a: Vector3 = corners[i - 1] - p
		var b: Vector3 = corners[i + 1] - p
		var flat_a: Vector3 = Vector3(a.x, 0.0, a.z).normalized()
		var flat_b: Vector3 = Vector3(b.x, 0.0, b.z).normalized()
		var turn: float = PI - flat_a.angle_to(flat_b)
		# Vertical bends get a soft curve too.
		var cut: float = clampf(radius * tan(turn * 0.5), 12.0, minf(a.length(), b.length()) * 0.48)
		var p0: Vector3 = p + a.normalized() * cut
		var p2: Vector3 = p + b.normalized() * cut
		# A cubic with circle handles: the same radius all the way round.
		var handle: float = 4.0 / 3.0 * tan(maxf(turn, 0.02) * 0.25) * cut / tan(maxf(turn, 0.02) * 0.5)
		var h0: Vector3 = p0 - a.normalized() * handle
		var h2: Vector3 = p2 - b.normalized() * handle
		for k: int in FILLET_STEPS + 1:
			raw.append(p0.bezier_interpolate(h0, h2, p2, float(k) / float(FILLET_STEPS)))
	raw.append(corners[corners.size() - 1])
	return from_points(raw)


## Track through closely spaced points (no rounding), resampled every metre.
static func from_points(raw: PackedVector3Array) -> RailTrack:
	var t: RailTrack = RailTrack.new()
	var total: float = 0.0
	for i: int in raw.size() - 1:
		total += raw[i].distance_to(raw[i + 1])
	var count: int = maxi(2, int(ceilf(total / STEP_M)) + 1)
	var step: float = total / float(count - 1)
	var seg: int = 0
	var seg_start: float = 0.0
	var seg_len: float = raw[0].distance_to(raw[1])
	for i: int in count:
		var s: float = step * float(i)
		while seg < raw.size() - 2 and s > seg_start + seg_len:
			seg_start += seg_len
			seg += 1
			seg_len = raw[seg].distance_to(raw[seg + 1])
		t.points.append(raw[seg].lerp(raw[seg + 1], clampf((s - seg_start) / maxf(seg_len, 0.0001), 0.0, 1.0)))
	t.length = total
	t._measure()
	return t


## A parallel track [param side] metres to the left (+) or right (-) of this one (seen along +s).
func offset_track(side: float) -> RailTrack:
	var out: PackedVector3Array = PackedVector3Array()
	for i: int in points.size():
		var tangent: Vector3 = _tangent_at(i)
		var left: Vector3 = Vector3.UP.cross(Vector3(tangent.x, 0.0, tangent.z).normalized())
		out.append(points[i] + left * side)
	return RailTrack.from_points(out)


## The same track in the other direction.
func reversed_track() -> RailTrack:
	var out: PackedVector3Array = points.duplicate()
	out.reverse()
	return RailTrack.from_points(out)


func sample(s: float) -> Vector3:
	var f: float = clampf(s / length, 0.0, 1.0) * float(points.size() - 1)
	var i: int = mini(int(f), points.size() - 2)
	var p: Vector3 = points[i].lerp(points[i + 1], f - float(i))
	# Straight on past the ends (a long train standing at the buffer).
	if s < 0.0:
		p += (points[0] - points[1]).normalized() * -s
	elif s > length:
		p += (points[points.size() - 1] - points[points.size() - 2]).normalized() * (s - length)
	return p


## Direction of +s.
func tangent(s: float) -> Vector3:
	var a: Vector3 = sample(clampf(s - 0.6, 0.0, length - 1.2))
	var b: Vector3 = sample(clampf(s + 0.6, 1.2, length))
	return (b - a).normalized()


## 1/m, + = turns left along +s.
func curvature(s: float) -> float:
	var i: int = clampi(int(s / length * float(points.size() - 1)), 0, points.size() - 1)
	return _curvature[i]


func bank(s: float) -> float:
	return clampf(curvature(s) * BANK, -BANK_MAX, BANK_MAX)


## Transform at s: +Z along the track, Y up (banked).
func get_transform(s: float) -> Transform3D:
	var f: Vector3 = tangent(s)
	var left: Vector3 = Vector3.UP.cross(f).normalized()
	var up: Vector3 = f.cross(left)
	var basis: Basis = Basis(left, up, f)
	return Transform3D(basis.rotated(f, -bank(s)), sample(s))


## Distance s of the point of the track nearest to [param at].
func closest(at: Vector3) -> float:
	var best: int = 0
	var best_d: float = INF
	for i: int in range(0, points.size(), 8):
		var d: float = points[i].distance_squared_to(at)
		if d < best_d:
			best_d = d
			best = i
	for i: int in range(maxi(0, best - 8), mini(points.size(), best + 9)):
		var d2: float = points[i].distance_squared_to(at)
		if d2 < best_d:
			best_d = d2
			best = i
	return float(best) / float(points.size() - 1) * length


func _tangent_at(i: int) -> Vector3:
	return (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()


func _measure() -> void:
	_curvature.resize(points.size())
	var reach: int = 6
	for i: int in points.size():
		var a: Vector3 = _tangent_at(maxi(i - reach, 0))
		var b: Vector3 = _tangent_at(mini(i + reach, points.size() - 1))
		var turn: float = Vector3(a.x, 0.0, a.z).signed_angle_to(Vector3(b.x, 0.0, b.z), Vector3.UP)
		_curvature[i] = turn / (float(mini(i + reach, points.size() - 1) - maxi(i - reach, 0)) * STEP_M)
