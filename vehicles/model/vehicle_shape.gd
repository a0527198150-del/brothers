class_name VehicleShape
extends RefCounted
## The outline of one car body for VehicleLoft: curves along the length (z, +Z = front) and the glasshouse.
## Curves are lists of (z, value) from the front to the back; VehicleLoft draws a smooth line through them.

## Height of the hood / belt line / trunk along the car.
var deck: PackedVector2Array = PackedVector2Array()
## Half width along the car (plan view: rounded corners at the nose and tail).
var half: PackedVector2Array = PackedVector2Array()
## Lower edge of the body along the car.
var bottom: PackedVector2Array = PackedVector2Array()
## How much the hood and trunk bulge up in the middle.
var crown: float = 0.045
## How far the shoulder sits under the deck height, and how much the lower sides tuck in.
var shoulder: float = 0.085
var tuck: float = 0.06
var axles: PackedFloat32Array = PackedFloat32Array()
var arch_radius: float = 0.4
var wheel_radius: float = 0.34
var wheel_width: float = 0.23
## Wheel centre x per axle.
var track: float = 0.79
## Paint of the lower body: ranges of z (from, to) painted with the second colour (doors of a patrol car).
var second_paint: Array[Vector2] = []
## Second paint reaches down only to this section column (8 = the rocker).
var second_paint_rows: Vector2i = Vector2i(5, 10)
## Lower band painted dark (rocker cladding of off-roaders), as a share of the body height.
var cladding: float = 0.0

## Glasshouse: z of the windshield base, windshield top, rear-glass top, rear-glass base.
var glass_z: Vector4 = Vector4(1.0, 0.25, -0.95, -1.6)
var roof_y: float = 1.42
var roof_crown: float = 0.035
var glass_half_base: float = 0.86
var glass_half_top: float = 0.62
## Painted / dark parts of the side glass: x = start, y = end (0 at the A post .. 1 at the C post), z = 0 body
## paint, 1 second paint, 2 dark trim.
var posts: Array[Vector3] = [Vector3(0.0, 0.05, 0), Vector3(0.46, 0.5, 2), Vector3(0.9, 1.0, 0)]
var roof_part: int = VehicleKit.Part.PAINT_A
## No glass in the rear (a closed panel) / in the front.
var closed_rear: bool = false
var windshield_bulge: float = 0.09
var has_glasshouse: bool = true
var interior_color: Color = VehicleKit.INTERIOR


## Value of the curve [param points] at [param z] (monotone smooth interpolation between the points).
static func at(points: PackedVector2Array, z: float) -> float:
	var count: int = points.size()
	if count == 0:
		return 0.0
	if z >= points[0].x:
		return points[0].y
	if z <= points[count - 1].x:
		return points[count - 1].y
	for k: int in range(1, count):
		if z >= points[k].x:
			var a: Vector2 = points[k - 1]
			var b: Vector2 = points[k]
			var dx: float = b.x - a.x
			var t: float = (z - a.x) / dx
			var slope: float = (b.y - a.y) / dx
			var m0: float = slope if k < 2 else _limited(slope, (a.y - points[k - 2].y) / (a.x - points[k - 2].x))
			var m1: float = slope if k > count - 2 else _limited(slope, (points[k + 1].y - b.y) / (points[k + 1].x - b.x))
			var t2: float = t * t
			var t3: float = t2 * t
			return (2.0 * t3 - 3.0 * t2 + 1.0) * a.y + (t3 - 2.0 * t2 + t) * dx * m0 + (-2.0 * t3 + 3.0 * t2) * b.y \
					+ (t3 - t2) * dx * m1
	return points[count - 1].y


static func _limited(a: float, b: float) -> float:
	if a * b <= 0.0:
		return 0.0
	return 2.0 * a * b / (a + b)


func deck_at(z: float) -> float:
	return at(deck, z)


func half_at(z: float) -> float:
	return at(half, z)


func bottom_at(z: float) -> float:
	return at(bottom, z)


func nose() -> float:
	return deck[0].x


func tail() -> float:
	return deck[deck.size() - 1].x


## Lower edge of the body at [param z], raised over the wheels (the wheel arch).
func arch_at(z: float) -> float:
	var y: float = bottom_at(z)
	for a: float in axles:
		var d: float = absf(z - a)
		if d < arch_radius:
			y = maxf(y, wheel_radius + sqrt(arch_radius * arch_radius - d * d))
	return y


func in_arch(z: float) -> bool:
	for a: float in axles:
		if absf(z - a) < arch_radius - 0.001:
			return true
	return false
