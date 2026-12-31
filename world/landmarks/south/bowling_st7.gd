class_name BowlingSt7
extends Landmark
## The closed bowling hall on Street 7, where the gang celebrates (mission 1.6): six lanes, benches, a counter with
## soft drinks and a party corner, five parking spots in front of the glass front. Closed and dark by default;
## the state [code]party[/code] = true makes the evening (lights, table, paper chains). Lot 36 x 26 m on the south side of the street.

const FLOOR: float = 0.16
const CLEAR: float = 4.3
const ROOF_Y: float = 4.9
const Z0: float = -8.0
const Z1: float = -26.0
const X: float = 18.0
const FOUL_X: float = 3.0
const LANES: int = 6
const LANE_PITCH: float = 1.74


static func get_size() -> Vector2:
	return Vector2(36.0, 26.0)


static func get_height() -> float:
	return ROOF_Y + 0.8


static func get_spots() -> Dictionary[StringName, Vector3]:
	return {
		&"door": Vector3(9.0, FLOOR, -6.4),
		&"street": Vector3(9.0, FLOOR, 1.0),
		&"car_1": Vector3(-14.4, FLOOR, -3.4),
		&"car_2": Vector3(-11.4, FLOOR, -3.4),
		&"car_3": Vector3(-8.4, FLOOR, -3.4),
		&"car_4": Vector3(-5.4, FLOOR, -3.4),
		&"car_5": Vector3(-2.4, FLOOR, -3.4),
		&"inside": Vector3(9.0, FLOOR, -10.0),
		&"lanes": Vector3(4.6, FLOOR, -16.0),
		&"counter": Vector3(14.6, FLOOR, -20.0),
		&"party_1": Vector3(8.2, FLOOR, -21.6),
		&"party_2": Vector3(11.4, FLOOR, -21.4),
		&"party_3": Vector3(7.4, FLOOR, -18.0),
		&"party_4": Vector3(4.6, FLOOR, -12.8),
		&"party_5": Vector3(12.4, FLOOR, -13.0),
		&"machines": Vector3(-17.1, FLOOR, -12.0),
		&"back_door": Vector3(12.0, FLOOR, -24.6),
	}


static func get_spot_yaws() -> Dictionary[StringName, float]:
	return {&"party_1": 0.6, &"party_2": -0.8, &"party_4": PI * 0.5, &"counter": -PI * 0.5}


static func get_far_boxes() -> Array[Dictionary]:
	return [{"center": Vector3(0.0, ROOF_Y * 0.5, (Z0 + Z1) * 0.5), "size": Vector3(X * 2.0, ROOF_Y, Z0 - Z1), "facade": &"facade_stone_grey", "cols": 0, "rows": 1}]


static func get_views() -> Dictionary[StringName, Array]:
	return {
		&"front": [Vector3(15.0, 1.75, 11.0), Vector3(-2.0, 2.4, -8.0)],
		&"night": [Vector3(10.0, 12.0, 21.0), Vector3(-1.0, 1.4, -8.0), {"night": true, "states": {"party": true}}],
		&"lanes": [Vector3(8.0, 1.75, -10.4), Vector3(-12.0, 0.6, -18.0), {"states": {"party": true}}],
		&"bar": [Vector3(5.0, 1.75, -23.6), Vector3(16.0, 1.2, -15.0), {"states": {"party": true}}],
		&"closed": [Vector3(8.0, 1.75, -10.4), Vector3(-6.0, 0.8, -18.0), {"states": {"party": false}}],
	}


func _build_landmark() -> void:
	var k: InteriorKit = make_kit(23)
	k.facade = &"facade_stone_grey"
	k.trim = &"trim_dark"
	k.ground_slab(Rect2(-X, -26.0, X * 2.0, 26.0), &"asphalt")
	k.begin_storey(0, FLOOR, CLEAR, ROOF_Y - FLOOR - CLEAR)
	k.room(&"hall", Rect2(-16.2, Z1, X + 16.2, Z0 - Z1), {"floor": &"in_carpet_blue", "wall": &"in_plaster_blue", "ceiling": &"in_ceiling_tile", "level": 0.6, "day": 0.4, "lamp": InteriorKit.LAMP_WARM})
	k.room(&"machines", Rect2(-X, Z1, X - 16.2, Z0 - Z1), {"floor": &"in_floor_concrete", "wall": &"in_block", "ceiling": &"in_concrete", "level": 0.3, "day": 0.0})
	k.opening(&"door", Vector2(9.0, Z0), 1.9, {"id": &"front", "style": &"glass", "door_kind": LandmarkDoor.Kind.DOUBLE, "h": 2.3, "locked": true})
	for x: float in [4.4, 13.6]:
		k.opening(&"shopfront", Vector2(x, Z0), 4.6, {"sill": 0.5, "h": 2.4, "glass": &"in_glass_clear"})
	k.opening(&"door", Vector2(12.0, Z1), 1.2, {"id": &"back", "style": &"metal_rust", "locked": true})
	k.opening(&"door", Vector2(-16.2, -9.4), 1.1, {"id": &"machines", "style": &"metal"})
	for q: int in LANES:
		k.opening(&"gap", Vector2(-16.2, _lane_z(q)), 1.2, {"h": 1.0, "frame": false})
	k.build_storey(0.0)
	_lanes(k)
	_lounge(k)
	_outside(k)


static func _lane_z(q: int) -> float:
	return -12.9 - LANE_PITCH * float(q)


func _lanes(k: InteriorKit) -> void:
	k.enter(&"hall")
	for q: int in LANES:
		k.put(&"bowling_lane", Vector3(FOUL_X, 0.0, _lane_z(q)), PI * 0.5, {"l": 18.8, "pins": [10, 7, 10, 3, 10, 10][q]})
		if q % 2 == 0:
			k.put(&"ball_return", Vector3(FOUL_X + 1.2, 0.0, _lane_z(q) - LANE_PITCH * 0.5), PI * 0.5)
			k.put(&"score_board", Vector3(FOUL_X - 0.6, 3.1, _lane_z(q) - LANE_PITCH * 0.5), PI * 0.5, {"w": 2.6})
	# The mask over the pins.
	k.group = InteriorKit.Group.SHELL
	var z_mid: float = (_lane_z(0) + _lane_z(LANES - 1)) * 0.5
	k.box(&"in_gloss", Vector3(-15.4, FLOOR + 1.75, z_mid), Vector3(0.12, 1.3, 11.0), Color(0.12, 0.2, 0.36))
	for s: int in 7:
		k.box_xf(&"in_gloss", Transform3D(Basis(Vector3.RIGHT, 0.6), Vector3(-15.33, FLOOR + 1.75, z_mid - 4.6 + 1.55 * float(s))), Vector3(0.012, 1.1, 0.22), [Color(0.75, 0.55, 0.12), Color(0.65, 0.14, 0.1)][s % 2])
	k.label("LM_NEON_BOWLING", Vector3(-15.3, 1.75, z_mid), PI * 0.5, {"size": 0.8, "glow": true, "color": Color(0.95, 0.9, 0.75), "id": "lane_text", "range": 60.0})
	for x: float in [-12.0, -6.0, 0.0]:
		for z: float in [-14.5, -20.5]:
			k.lamp(&"panel", Vector2(x, z), {"energy": 0.7})
	k.group = InteriorKit.Group.FURNITURE
	k.enter(&"machines")
	k.lamp(&"bulb", Vector2(-17.1, -11.0), {"energy": 0.6})
	for q2: int in 3:
		k.put(&"machine", Vector3(-17.4, 0.0, _lane_z(q2 * 2) - LANE_PITCH * 0.5 - 0.6), PI * 0.5, {"s": Vector3(1.4, 1.3, 0.7), "color": Color(0.3, 0.35, 0.3)})


func _lounge(k: InteriorKit) -> void:
	k.enter(&"hall")
	for p: Vector2 in [Vector2(6.0, -10.6), Vector2(13.0, -10.6), Vector2(9.0, -16.0), Vector2(9.0, -22.0), Vector2(15.0, -20.0)]:
		k.lamp(&"panel", p, {"energy": 0.8})
	# Benches behind the lanes, tables, the counter with soft drinks.
	for q: int in 3:
		k.put(&"bench", Vector3(5.8, 0.0, _lane_z(q * 2) - LANE_PITCH * 0.5), PI * 0.5, {"w": 2.6, "color": Color(0.5, 0.16, 0.1)})
	for t: Vector2 in [Vector2(9.6, -13.4), Vector2(9.6, -17.0), Vector2(12.6, -15.6)]:
		k.put(&"round_table", Vector3(t.x, 0.0, t.y), 0.0, {"r": 0.45})
		for a: int in 3:
			var an: float = TAU * float(a) / 3.0 + t.y
			k.put(&"stool", Vector3(t.x + cos(an) * 0.85, 0.0, t.y + sin(an) * 0.85))
	k.put(&"counter", Vector3(15.4, 0.0, -17.6), -PI * 0.5, {"w": 6.0, "color": Color(0.32, 0.18, 0.1), "register": true})
	k.put_wall(&"cooler", &"right", -16.2, {"w": 1.9})
	k.put_wall(&"shelf", &"right", -19.0, {"w": 2.6, "goods": &"cups", "h": 1.9})
	k.put(&"shelf", Vector3(17.2, 0.0, -9.0), PI, {"w": 0.9, "goods": &"none", "h": 1.2})
	k.put_wall(&"shelf", &"front", 17.0, {"w": 1.2, "goods": &"tools", "h": 1.6})
	k.put_wall(&"painting", &"back", 6.0, {"w": 1.4, "h": 0.8, "tone": 2})
	k.put_wall(&"painting", &"back", 9.0, {"w": 1.4, "h": 0.8, "tone": 1})
	k.begin_set(&"party", false)
	k.put(&"table", Vector3(9.4, 0.0, -20.4), 0.0, {"w": 3.0, "d": 0.9, "cloth": Color(0.62, 0.6, 0.55), "chairs": 0})
	k.group = InteriorKit.Group.SMALL
	for c: int in 12:
		k.cyl(&"in_gloss", Vector3(8.2 + 0.21 * float(c), FLOOR + 0.77, -20.4 + 0.2 * sin(float(c) * 2.1)), 0.035, 0.11, [Color(0.75, 0.75, 0.72), Color(0.7, 0.2, 0.1), Color(0.15, 0.3, 0.5)][c % 3], 7)
	k.group = InteriorKit.Group.FURNITURE
	k.put(&"garland", Vector3(9.0, 3.9, -23.4), 0.0, {"w": 7.0})
	k.put(&"garland", Vector3(9.0, 3.9, -18.6), 0.0, {"w": 7.0})
	k.end_set()
	k.begin_set(&"closed", true)
	k.put(&"dust_sheet", Vector3(9.4, 0.0, -20.4), 0.0, {"w": 2.6, "d": 1.0, "h": 0.85})
	k.put(&"boxes", Vector3(12.6, 0.0, -23.4), 0.2, {"n": 5})
	k.end_set()
	k.hide_spot(Vector3(16.6, 0.0, -20.4), Vector3.LEFT)


func _outside(k: InteriorKit) -> void:
	k.enter_outside(FLOOR)
	var body: Rect2 = Rect2(-X, Z1, X * 2.0, Z0 - Z1)
	k.roof(body, ROOF_Y, {"parapet": 1.0, "coping": &"metal_dark"})
	k.put(&"parking", Vector3(-8.4, 0.0, -3.6), 0.0, {"n": 5, "w": 3.0, "d": 5.4})
	k.put(&"canopy", Vector3(9.0, 0.0, Z0), 0.0, {"w": 5.0, "d": 2.2, "y": 3.0, "posts": true})
	k.box(&"sign_board", Vector3(-4.0, 4.7, Z0 + 0.12), Vector3(13.0, 1.5, 0.24), Color.WHITE, false, false)
	k.neon("LM_NEON_BOWLING", Vector3(-4.0, 4.66, Z0 + 0.28), 0.0, {"size": 1.0, "dead": 3, "color": Color(1.0, 0.45, 0.25)})
	# A giant pin and ball on the roof edge.
	k.group = InteriorKit.Group.OUTER
	k.cyl(&"in_gloss", Vector3(6.6, ROOF_Y + 0.9, Z0 - 0.7), 0.34, 1.0, Color(0.85, 0.84, 0.78), 12, 0.52)
	k.cyl(&"in_gloss", Vector3(6.6, ROOF_Y + 1.9, Z0 - 0.7), 0.52, 0.8, Color(0.85, 0.84, 0.78), 12, 0.22)
	k.cyl(&"in_gloss", Vector3(6.6, ROOF_Y + 2.62, Z0 - 0.7), 0.24, 0.14, Color(0.65, 0.12, 0.08), 12, 0.24)
	k.ball(&"in_gloss", Vector3(6.6, ROOF_Y + 3.05, Z0 - 0.7), Vector3(0.3, 0.42, 0.3), Color(0.85, 0.84, 0.78), 6, 12)
	k.ball(&"in_gloss", Vector3(8.0, ROOF_Y + 1.6, Z0 - 0.7), Vector3(0.72, 0.72, 0.72), Color(0.06, 0.1, 0.22), 8, 14)
	k.group = InteriorKit.Group.FURNITURE
	k.put(&"graffiti", Vector3(-10.0, 0.0, Z0), 0.0, {"w": 5.0, "h": 1.6, "seed": 31})
	k.put(&"dumpster", Vector3(16.4, 0.0, Z0), 0.0, {"color": Color(0.2, 0.25, 0.3)})
	k.put(&"hedge", Vector3(1.0, 0.0, -7.4), 0.0, {"w": 2.4, "h": 0.6})
	k.put(&"yard_lamp", Vector3(-14.0, 0.0, Z0), 0.0, {"h": 3.6})
	k.put(&"yard_lamp", Vector3(-4.0, 0.0, Z0), 0.0, {"h": 3.6})
	k.enter_outside(ROOF_Y, 5)
	k.put(&"roof_vent", Vector3(-9.0, 0.0, -18.0), 0.0, {"kind": &"box"})
	k.put(&"roof_vent", Vector3(2.0, 0.0, -14.0), 0.0, {"kind": &"box"})
	k.put(&"roof_vent", Vector3(12.0, 0.0, -21.0))


func _apply_state(key: StringName, value: Variant) -> void:
	# "party" = true: the lights, the table and the paper chains, the front door unlocked for guests.
	if key == &"party":
		for k: InteriorKit in _kits:
			k.set_shown(&"party", bool(value))
			k.set_shown(&"closed", not bool(value))
			k.lights.set_state(LandmarkLights.State.ON if bool(value) else LandmarkLights.State.OFF)


func _on_landmark_ready() -> void:
	if not states.has(&"party") and not states.has(STATE_LIGHTS):
		kit.lights.set_state(LandmarkLights.State.OFF)
