class_name PlatformSt4
extends Landmark
## The elevated train's stop Street 4 over Cypress Avenue, just north of Street 4: a platform on each side of the
## tracks with benches, a wooden roof, lamps and signs, and a covered stair from each sidewalk. It stands on the
## line's own viaduct (ElevatedTrainBuilder), so it has no lot of its own ("lot": false in the layout entry).
## Local frame: origin on the avenue's axis, +Z = south (toward Street 4), the line runs along Z.

const FLOOR: float = 0.15
const TOP: float = 9.66
const X_IN: float = 3.3
const X_OUT: float = 7.4
const Z0: float = -4.0
const Z1: float = -46.0
const STAIR_X: float = 9.3
const STAIR_W: float = 1.9
const FLIGHT_RUN: float = 7.6
const LANDING: float = 1.7


static func get_size() -> Vector2:
	return Vector2(22.0, 48.0)


static func get_height() -> float:
	return 0.0


static func get_spots() -> Dictionary[StringName, Vector3]:
	return {
		&"door": Vector3(STAIR_X, FLOOR, -4.4),
		&"stairs_west": Vector3(-STAIR_X, FLOOR, -4.4),
		&"platform_east": Vector3(5.6, TOP, -26.0),
		&"platform_west": Vector3(-5.6, TOP, -26.0),
		&"platform_east_end": Vector3(5.4, TOP, -44.0),
		&"platform_west_end": Vector3(-5.4, TOP, -44.0),
		&"train_east": Vector3(4.2, TOP, -18.0),
		&"train_west": Vector3(-4.2, TOP, -18.0),
		&"kiosk": Vector3(6.0, TOP, -9.0),
	}


static func get_spot_yaws() -> Dictionary[StringName, float]:
	return {&"platform_east": -PI * 0.5, &"platform_west": PI * 0.5, &"door": PI, &"stairs_west": PI, &"train_east": -PI * 0.5, &"train_west": PI * 0.5}


static func get_views() -> Dictionary[StringName, Array]:
	return {
		&"front": [Vector3(20.0, 1.75, 14.0), Vector3(0.0, 6.5, -20.0)],
		&"stairs": [Vector3(11.6, 1.75, 2.0), Vector3(8.6, 4.2, -14.0)],
		&"platform": [Vector3(6.6, TOP + 1.75, -5.0), Vector3(4.4, TOP + 1.3, -36.0)],
		&"across": [Vector3(-6.8, TOP + 1.75, -36.0), Vector3(5.6, TOP + 1.2, -18.0)],
	}


func _build_landmark() -> void:
	var k: InteriorKit = make_kit(41)
	k.trim = &"steel_green"
	k.enter_outside(TOP)
	for side: float in [1.0, -1.0]:
		k.frame = Transform3D(Basis.IDENTITY, Vector3.ZERO) if side > 0.0 else Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.0, Z0 + Z1))
		_platform(k, side)
	k.frame = Transform3D.IDENTITY
	for side2: float in [1.0, -1.0]:
		_stairs(k, side2)


## East platform in its own frame; the west one is the same turned half round (its stairs come from _stairs()).
func _platform(k: InteriorKit, side: float) -> void:
	var z_mid: float = (Z0 + Z1) * 0.5
	var length: float = Z0 - Z1
	var w: float = X_OUT - X_IN
	var x_mid: float = (X_OUT + X_IN) * 0.5
	# put() adds the floor's height only in the landmark's own frame.
	var y0: float = 0.0 if side > 0.0 else TOP
	k.group = InteriorKit.Group.OUTER
	k.box(&"in_concrete", Vector3(x_mid, TOP - 0.11, z_mid), Vector3(w, 0.22, length), Color(1.05, 1.05, 1.02), false, false)
	k.collide(Vector3(x_mid, TOP - 0.15, z_mid), Vector3(w, 0.3, length))
	k.box(&"steel_green", Vector3(X_OUT - 0.1, TOP - 0.5, z_mid), Vector3(0.2, 0.6, length))
	k.box(&"steel_green", Vector3(X_IN + 0.6, TOP - 0.5, z_mid), Vector3(0.2, 0.6, length))
	k.group = InteriorKit.Group.DETAIL
	k.box(&"paint_yellow", Vector3(X_IN + 0.32, TOP + 0.006, z_mid), Vector3(0.24, 0.012, length), Color.WHITE, false, false)
	# Brackets to the viaduct, one at every column.
	var n: int = 6
	for q: int in n:
		var z: float = Z0 - 1.6 - (length - 3.2) * float(q) / float(n - 1)
		k.rod(&"steel_green", Vector3(X_OUT - 0.3, TOP - 0.7, z), Vector3(4.2, TOP - 2.4, z), 0.09, Color.WHITE, 6)
		k.box(&"steel_green", Vector3(x_mid, TOP - 0.62, z), Vector3(w, 0.3, 0.16))
	# Roof on posts over the middle part.
	var r0: float = Z0 - 10.0
	var r1: float = Z1 + 5.0
	for q2: int in 5:
		var z2: float = lerpf(r0, r1, float(q2) / 4.0)
		k.box(&"steel_green", Vector3(X_OUT - 0.5, TOP + 1.45, z2), Vector3(0.16, 2.9, 0.16), Color.WHITE, true)
		k.rod(&"steel_green", Vector3(X_OUT - 0.5, TOP + 2.2, z2), Vector3(X_OUT - 1.7, TOP + 2.95, z2), 0.045, Color.WHITE, 6)
		k.box(&"lamp_glow", Vector3(X_OUT - 1.6, TOP + 2.82, z2 - 2.0), Vector3(0.22, 0.05, 1.1), Color.WHITE, false, false)
	k.group = InteriorKit.Group.OUTER
	k.box(&"in_corrugated", Vector3(x_mid + 0.2, TOP + 3.0, (r0 + r1) * 0.5), Vector3(w + 0.4, 0.08, r0 - r1 + 2.0), Color(0.62, 0.72, 0.64), false, false)
	k.box(&"steel_green", Vector3(X_IN + 0.1, TOP + 2.95, (r0 + r1) * 0.5), Vector3(0.1, 0.28, r0 - r1 + 2.0))
	k.group = InteriorKit.Group.FURNITURE
	# Wind screens at the back between the posts, benches in front of them.
	for q3: int in 2:
		var z3: float = lerpf(r0, r1, 0.125 + 0.5 * float(q3)) - 1.0
		k.box(&"in_wood_panel", Vector3(X_OUT - 0.28, TOP + 1.2, z3), Vector3(0.08, 1.9, 5.4), Color(0.75, 0.85, 0.75), true)
		k.put(&"bench", Vector3(X_OUT - 0.75, y0, z3), PI * 0.5, {"w": 2.6})
		k.sign_board("LM_SIGN_STREET_4", Vector2(2.6, 0.5), Vector3(X_OUT - 0.34, TOP + 1.85, z3), -PI * 0.5, {"bg": Color(0.07, 0.24, 0.15), "night": 1.0})
	k.put(&"trash_bin", Vector3(X_OUT - 0.6, y0, Z0 - 7.6))
	k.put(&"map_board", Vector3(X_OUT - 0.24, y0, Z0 - 8.6 if side > 0.0 else Z1 + 6.4), -PI * 0.5, {"w": 1.3, "h": 1.0})
	# Railings: the back (open where the stairs arrive) and the two ends.
	var gap_z: float = _arrival_z()
	if side < 0.0:
		gap_z = Z0 + Z1 - gap_z
	var x_rail: float = X_OUT - 0.06
	k.rail(Vector3(x_rail, TOP, Z0), Vector3(x_rail, TOP, gap_z + 1.0))
	k.rail(Vector3(x_rail, TOP, gap_z - 1.0), Vector3(x_rail, TOP, Z1))
	k.rail(Vector3(X_IN, TOP, Z0), Vector3(X_OUT, TOP, Z0))
	k.rail(Vector3(X_IN, TOP, Z1), Vector3(X_OUT, TOP, Z1))


## Where the stairs' top landing meets the platform (z).
static func _arrival_z() -> float:
	return -5.6 - FLIGHT_RUN * 2.0 - LANDING - 0.9


func _stairs(k: InteriorKit, side: float) -> void:
	k.enter_outside(FLOOR)
	var x: float = STAIR_X * side
	var rise: float = (TOP - FLOOR) * 0.5
	var opts: Dictionary = {"style": &"open", "rails": &"both", "tread": &"in_concrete", "rail_color": Color(0.1, 0.24, 0.17)}
	k.stairs(Vector2(x, -5.6), 0.0, STAIR_W, rise, FLIGHT_RUN, opts)
	var z1: float = -5.6 - FLIGHT_RUN
	k.deck(Rect2(x - STAIR_W * 0.5, z1 - LANDING, STAIR_W, LANDING), FLOOR + rise, {"top": &"in_concrete"})
	k.enter_outside(FLOOR + rise)
	k.stairs(Vector2(x, z1 - LANDING), 0.0, STAIR_W, rise, FLIGHT_RUN, opts)
	var z2: float = z1 - LANDING - FLIGHT_RUN
	k.enter_outside(TOP)
	# Top landing across to the platform.
	var x_far: float = x + side * STAIR_W * 0.5
	var x_near: float = side * (X_OUT - 0.05)
	k.deck(Rect2(minf(x_far, x_near), z2 - 1.8, absf(x_far - x_near), 1.8), TOP, {"top": &"in_concrete"})
	k.rail(Vector3(x_far, TOP, z2), Vector3(x_far, TOP, z2 - 1.8))
	k.rail(Vector3(x_near, TOP, z2 - 1.8), Vector3(x_far, TOP, z2 - 1.8))
	for sx: float in [-1.0, 1.0]:
		k.rail(Vector3(x + sx * STAIR_W * 0.5, FLOOR + rise, z1), Vector3(x + sx * STAIR_W * 0.5, FLOOR + rise, z1 - LANDING))
	k.group = InteriorKit.Group.DETAIL
	# Legs under the landings, portal with the station's name at the foot.
	for z: float in [z1 - 0.2, z1 - LANDING + 0.2, z2 - 0.2, z2 - 1.6]:
		var top: float = FLOOR + rise - 0.2 if z > z1 - LANDING - 0.1 else TOP - 0.2
		for sx2: float in [-0.8, 0.8]:
			k.box(&"steel_green", Vector3(x + sx2, (FLOOR + top) * 0.5, z), Vector3(0.16, top - FLOOR, 0.16), Color.WHITE, true)
	for sx3: float in [-1.12, 1.12]:
		k.box(&"steel_green", Vector3(x + sx3, FLOOR + 1.45, -5.5), Vector3(0.14, 2.9, 0.14), Color.WHITE, true)
	k.box(&"steel_green", Vector3(x, FLOOR + 3.1, -5.5), Vector3(2.7, 0.66, 0.2))
	k.ball(&"lamp_glow_green", Vector3(x - 1.12, FLOOR + 3.6, -5.5), Vector3(0.17, 0.17, 0.17), Color.WHITE, 5, 9)
	k.ball(&"lamp_glow_green", Vector3(x + 1.12, FLOOR + 3.6, -5.5), Vector3(0.17, 0.17, 0.17), Color.WHITE, 5, 9)
	k.sign_board("LM_SIGN_STREET_4", Vector2(2.4, 0.5), Vector3(x, FLOOR + 3.1, -5.38), 0.0, {"bg": Color(0.07, 0.24, 0.15), "night": 1.2})
	k.group = InteriorKit.Group.FURNITURE
