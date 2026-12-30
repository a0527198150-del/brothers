class_name MainHeadquarters
extends Landmark
## The main police headquarters in the city centre (partD, the move to the main headquarters): a stone building with a columned
## front, ceremony stairs, a lobby with the wall of commanders, offices, 40 places in the cells, a garage, the war room on the
## top floor (map table in relief, wall of screens) and a helipad on the roof.
##
## State "phase": &"abandoned" (after 4.10: empty, dusty, sheets on the furniture, no power, the war room locked),
## &"half" (5.8 - 5.9: power on the stairs and in the war room, a paper map and radios) and &"restored" (after 5.10).
## The front door needs the keys: GameState flag [constant KEY_FLAG] (given in 4.10, taken away in 5.7, back in 5.8).
## State "wing:academy" / "wing:achievements" = true: the two wings that are bought after the end.
## The map table is alive near the player: bars show the crime (tier colour) and trust (blue) of each district,
## dots the police cars and officers in the world ([method update_map]).

const KEY_FLAG: StringName = &"main_hq_keys"
const PHASE: StringName = &"phase"
## Daylight in the rooms counts this much more while no lamp burns.
const UNLIT_DAY_GAIN: float = 2.2
const PHASES: Array[StringName] = [&"abandoned", &"half", &"restored"]
const WINGS: Array[StringName] = [&"academy", &"achievements"]
const LOT: Vector2 = Vector2(56.0, 56.0)
const GY: float = 0.15
## Floor heights of the storeys and the roof.
const L0: float = 1.35
const L1: float = 6.15
const L2: float = 9.95
const L3: float = 13.75
const TOP: float = 18.35
const X: float = 22.0
const ZF: float = -9.0
const ZB: float = -41.0
const FLOORS: Array[float] = [L0, L1, L2, L3]
const CLEAR: Array[float] = [4.2, 3.3, 3.3, 4.1]
const STAIRS: Rect2 = Rect2(-7.0, -35.5, 4.2, 7.5)
const WELL: Rect2 = Rect2(-6.9, -35.4, 4.0, 5.2)
const LANDING: float = 1.5
const LIFT: Vector2 = Vector2(-1.6, -29.1)
const HUT: Rect2 = Rect2(-7.0, -35.5, 4.2, 8.0)
const PAD: Rect2 = Rect2(5.5, -26.5, 13.0, 13.0)
const PAD_H: float = 1.0
const TABLE: Vector3 = Vector3(0.0, L3, -16.4)
const MAX_DOTS: int = 40
const MAP_TICK_S: float = 0.5
const BAR_MAX_M: float = 0.34
const SPOTS: Dictionary[StringName, Vector3] = {
	&"door": Vector3(0.0, GY, 1.5),
	&"stairs_top": Vector3(0.0, L0, -5.7),
	&"stairs_mayor": Vector3(1.6, L0, -5.7),
	&"podium": Vector3(-1.6, L0, -5.7),
	&"crowd": Vector3(0.0, GY, 0.4),
	&"crowd_left": Vector3(-6.0, GY, 0.6),
	&"crowd_right": Vector3(6.0, GY, 0.6),
	&"lobby": Vector3(0.0, L0, -13.0),
	&"desk": Vector3(0.0, L0, -21.4),
	&"commanders": Vector3(-6.8, L0, -17.0),
	&"public": Vector3(-14.0, L0, -20.0),
	&"press": Vector3(15.0, L0, -20.4),
	&"cells": Vector3(-12.5, L0, -34.4),
	&"garage": Vector3(14.6, L0, -31.0),
	&"garage_out": Vector3(14.5, GY, -52.0),
	&"back_door": Vector3(1.0, GY, -42.6),
	&"bullpen": Vector3(-12.0, L1, -23.8),
	&"dispatch": Vector3(12.0, L1, -23.6),
	&"lockers": Vector3(-14.5, L1, -33.0),
	&"lab": Vector3(14.5, L1, -29.4),
	&"academy": Vector3(-14.0, L2, -23.8),
	&"canteen": Vector3(-3.6, L2, -23.8),
	&"achievements": Vector3(11.0, L2, -23.8),
	&"gym": Vector3(-14.5, L2, -29.4),
	&"clinic": Vector3(14.5, L2, -29.4),
	&"top_hall": Vector3(0.0, L3, -26.5),
	&"war_room": Vector3(0.0, L3, -23.6),
	&"war_table": Vector3(0.0, L3, -19.4),
	&"war_side": Vector3(-3.6, L3, -16.4),
	&"war_screens": Vector3(4.6, L3, -14.0),
	&"war_dispatch": Vector3(-6.4, L3, -12.6),
	&"commander_desk": Vector3(16.5, L3, -13.2),
	&"commander_office": Vector3(16.5, L3, -20.0),
	&"conference": Vector3(-12.4, L3, -17.0),
	&"radio_room": Vector3(-14.5, L3, -29.6),
	&"roof": Vector3(2.0, TOP, -24.0),
	&"helipad": Vector3(12.0, TOP + PAD_H, -20.0),
}
## Light zones by storey (the lift and stairs belong to the halls).
const HALLS: Array[StringName] = [&"hall_0", &"hall_1", &"hall_2", &"hall_3"]

var phase: StringName = &"abandoned"
var wings_open: Dictionary[StringName, bool] = {}
var elevator: LandmarkElevator

var _bars: Array[MeshInstance3D] = []
var _dots: MultiMeshInstance3D
var _map_left_s: float = 0.0


static func get_size() -> Vector2:
	return LOT


static func get_height() -> float:
	return TOP + 1.0


static func get_spots() -> Dictionary[StringName, Vector3]:
	return SPOTS


static func get_spot_yaws() -> Dictionary[StringName, float]:
	return {&"stairs_top": PI, &"stairs_mayor": PI, &"podium": PI, &"desk": PI, &"commanders": PI * 0.5, &"crowd": 0.0, &"war_table": 0.0, &"war_side": -PI * 0.5,
			&"commander_desk": PI, &"war_dispatch": PI, &"garage_out": PI}


static func get_open_states() -> Dictionary[StringName, Variant]:
	return {&"phase": "restored", &"wing:academy": true, &"wing:achievements": true}


static func get_far_boxes() -> Array[Dictionary]:
	return [{"center": Vector3(0.0, TOP * 0.5, (ZF + ZB) * 0.5), "size": Vector3(X * 2.0, TOP, ZF - ZB), "facade": &"facade_stone_beige", "cols": 11, "rows": 4},
			{"center": Vector3(0.0, 6.0, -7.0), "size": Vector3(22.0, 11.6, 3.6), "facade": &"facade_stone_beige", "cols": 0, "rows": 1}]


static func get_views() -> Dictionary[StringName, Array]:
	return {
		&"front": [Vector3(-16.0, 1.8, 21.0), Vector3(1.0, 7.5, -8.0)],
		&"steps": [Vector3(5.0, 1.7, 5.0), Vector3(-1.5, 3.6, -8.0)],
		&"back": [Vector3(27.0, 4.0, -66.0), Vector3(2.0, 6.0, -41.0)],
		&"lobby": [Vector3(6.4, L0 + 1.8, -10.4), Vector3(-3.4, L0 + 1.5, -24.0)],
		&"commanders": [Vector3(1.6, L0 + 1.7, -17.0), Vector3(-8.0, L0 + 1.9, -17.4)],
		&"public": [Vector3(-9.9, L0 + 1.8, -24.2), Vector3(-19.0, L0 + 1.0, -12.0)],
		&"press": [Vector3(10.0, L0 + 1.8, -24.2), Vector3(18.0, L0 + 1.2, -11.0)],
		&"cells": [Vector3(-8.6, L0 + 1.8, -33.2), Vector3(-19.0, L0 + 1.0, -36.4)],
		&"garage": [Vector3(20.8, L0 + 1.9, -29.2), Vector3(10.0, L0 + 0.8, -40.0)],
		&"bullpen": [Vector3(-1.0, L1 + 1.8, -24.0), Vector3(-15.0, L1 + 0.8, -12.0)],
		&"dispatch": [Vector3(1.0, L1 + 1.8, -24.0), Vector3(14.0, L1 + 1.0, -10.0)],
		&"academy": [Vector3(-8.0, L2 + 1.8, -24.2), Vector3(-19.0, L2 + 1.0, -11.0)],
		&"achievements": [Vector3(1.0, L2 + 1.8, -24.2), Vector3(14.0, L2 + 0.9, -12.0)],
		&"war": [Vector3(8.8, L3 + 2.2, -23.8), Vector3(-2.4, L3 + 0.9, -13.4)],
		&"war_map": [Vector3(0.6, L3 + 2.5, -19.8), Vector3(-0.1, L3 + 0.8, -16.0)],
		&"commander": [Vector3(12.0, L3 + 1.8, -24.2), Vector3(18.6, L3 + 1.0, -11.0)],
		&"roof": [Vector3(-19.0, TOP + 4.0, -39.0), Vector3(8.0, TOP, -20.0)],
	}


func _build_landmark() -> void:
	var k: InteriorKit = make_kit(90)
	k.facade = &"facade_stone_beige"
	k.trim = &"trim_stone"
	_grounds(k)
	_front(k)
	for s: int in FLOORS.size():
		_storey(k, s)
	_roof_top(k)
	elevator = k.elevator(LIFT, 0.0, FLOORS, 0)
	# Stone faces of the upper storeys, with the city's window shader.
	k.enter_outside()
	k.facade_block(Rect2(-X, ZB, X * 2.0, ZF - ZB), 5.55, TOP - 0.3, {"floors": 3, "cols": 11, "side_cols": 8, "window": Vector2(0.4, 0.56), "rnd": 0.31, "solid": false})
	k.cornice(Rect2(-X, ZB, X * 2.0, ZF - ZB), 5.75, {"out": 0.3, "h": 0.4, "brackets": false})
	k.cornice(Rect2(-X, ZB, X * 2.0, ZF - ZB), TOP + 0.05, {"out": 0.6, "h": 0.6})
	_map_parts(k)


func _on_landmark_ready() -> void:
	set_process(true)
	_show_phase()
	for w: StringName in WINGS:
		_show_wing(w)


# --- Switches -------------------------------------------------------------------------------------------------------

func _apply_state(key: StringName, value: Variant) -> void:
	if key == PHASE:
		var word: StringName = StringName(str(value))
		if PHASES.has(word):
			phase = word
			_show_phase()
		return
	var text: String = String(key)
	if text.begins_with("wing:"):
		wings_open[StringName(text.trim_prefix("wing:"))] = bool(value)
		_show_wing(StringName(text.trim_prefix("wing:")))


func _show_phase() -> void:
	if not is_dressed or kit == null:
		return
	var restored: bool = phase == &"restored"
	var powered: bool = phase != &"abandoned"
	kit.set_shown(&"dust", not restored)
	kit.set_shown(&"clean", restored)
	kit.set_shown(&"war_dust", phase == &"abandoned")
	kit.set_shown(&"war_half", phase == &"half")
	kit.set_shown(&"war_on", restored)
	kit.lights.day_gain = 1.0 if restored else UNLIT_DAY_GAIN
	kit.lights.set_state(LandmarkLights.State.ON if restored else LandmarkLights.State.OFF)
	if phase == &"half":
		for id: StringName in HALLS:
			kit.lights.set_state(LandmarkLights.State.DIM, id)
		kit.lights.set_state(LandmarkLights.State.ON, &"war")
		kit.lights.set_state(LandmarkLights.State.DIM, &"lobby")
	elevator.enabled = powered
	elevator.top_allowed = -1 if powered else 0
	for key: StringName in [&"in_glass", &"in_glass_clear"]:
		kit.materials.set_parameter(key, &"dirt", 0.12 if restored else 0.65)
	for floor_key: StringName in [&"in_floor_marble", &"in_marble_wall", &"in_floor_wood", &"in_carpet_blue"]:
		kit.materials.set_parameter(floor_key, &"wear", 0.1 if restored else 1.0)
	var war: LandmarkDoor = get_door(&"war")
	if powered:
		war.unlock()
	elif not war.locked:
		war.set_open_immediate(false)
		war.set_locked(true)
	for w: StringName in WINGS:
		_show_wing(w)
	_show_map(restored)


## A wing that is bought after the end: boarded and dusty until then.
func _show_wing(id: StringName) -> void:
	if not is_dressed or kit == null or not WINGS.has(id):
		return
	var open: bool = bool(wings_open.get(id, false)) and phase == &"restored"
	kit.set_shown(StringName("before_%s" % id), not open)
	kit.set_shown(StringName("after_%s" % id), open)
	kit.lights.set_state(LandmarkLights.State.ON if open else LandmarkLights.State.OFF, id)


# --- Outside --------------------------------------------------------------------------------------------------------

func _grounds(k: InteriorKit) -> void:
	k.enter_outside(GY)
	k.ground_slab(Rect2(-LOT.x * 0.5, -LOT.y, LOT.x, LOT.y), &"sidewalk", [] as Array[Rect2])
	k.group = InteriorKit.Group.OUTER
	# Yard for cars behind the building, lawns in front.
	k.quad(&"asphalt", Vector3(-27.0, GY + 0.012, -55.5), Vector3(27.0, GY + 0.012, -55.5), Vector3(27.0, GY + 0.012, ZB - 0.1), Vector3(-27.0, GY + 0.012, ZB - 0.1), Vector3.UP)
	for sx: float in [-1.0, 1.0]:
		k.box(&"in_grass", Vector3(sx * 18.0, GY + 0.06, -4.6), Vector3(13.0, 0.12, 6.4))
		k.box(&"trim_stone", Vector3(sx * 18.0, GY + 0.1, -1.3), Vector3(13.4, 0.2, 0.25), Color.WHITE, true)
		k.box(&"trim_stone", Vector3(sx * 11.4, GY + 0.1, -4.6), Vector3(0.25, 0.2, 6.8), Color.WHITE, true)
		k.box(&"trim_stone", Vector3(sx * 24.6, GY + 0.1, -4.6), Vector3(0.25, 0.2, 6.8), Color.WHITE, true)
	k.group = InteriorKit.Group.FURNITURE
	for sx2: float in [-1.0, 1.0]:
		k.put(&"tree", Vector3(sx2 * 21.6, 0.0, -4.4), 0.0, {"h": 6.4})
		k.put(&"hedge", Vector3(sx2 * 17.0, 0.12, -7.4), 0.0, {"w": 8.0})
		k.put(&"yard_lamp", Vector3(sx2 * 10.2, 0.0, -1.0), 0.0, {"h": 4.2})
		k.put(&"parking", Vector3(sx2 * 20.0, 0.0, -51.6), PI, {"n": 4, "w": 3.2, "d": 5.6})
	k.put(&"fence", Vector3(-27.6, 0.0, -55.6), 0.0, {"w": 38.0, "h": 2.4})
	k.put(&"fence", Vector3(18.6, 0.0, -55.6), 0.0, {"w": 9.0, "h": 2.4})
	for x: float in [-27.6, 27.6]:
		k.put(&"fence", Vector3(x, 0.0, -41.6), PI * 0.5, {"w": 14.0, "h": 2.4})
	k.put(&"dumpster", Vector3(-12.0, 0.0, -42.4), PI)
	k.put(&"meter_box", Vector3(-9.0, 0.0, ZB - 0.02), PI)
	# Ramp up to the garage gates.
	k.group = InteriorKit.Group.OUTER
	var rise: float = L0 - GY
	var run: float = 9.0
	var a: float = atan2(rise, run)
	k.box_xf(&"in_concrete", Transform3D(Basis(Vector3.RIGHT, -a), Vector3(14.5, GY + rise * 0.5 - 0.15 * cos(a), ZB - run * 0.5 - 0.15 * sin(a))), Vector3(14.0, 0.3, sqrt(rise * rise + run * run)), Color.WHITE, true)
	for sx3: float in [7.3, 21.7]:
		k.box(&"trim_stone", Vector3(sx3, GY + 0.75, ZB - run * 0.5), Vector3(0.4, 1.5, run), Color.WHITE, true)
	k.group = InteriorKit.Group.FURNITURE
	# Back door with a few steps.
	k.stairs(Vector2(1.0, ZB - 2.2), PI, 2.0, rise, 2.2, {"rails": &"both", "group": InteriorKit.Group.OUTER})
	k.begin_set(&"clean", false)
	for q: int in 2:
		k.put(&"flag_pole", Vector3(-9.0 + 18.0 * float(q), 0.0, -4.2), 0.0, {"h": 9.0})
	k.end_set()


## Ceremony stairs, columns, gable with the emblem, name of the building.
func _front(k: InteriorKit) -> void:
	k.enter_outside(GY)
	k.group = InteriorKit.Group.OUTER
	var rise: float = L0 - GY
	k.stairs(Vector2(0.0, -1.4), 0.0, 14.0, rise, 3.6, {"tread": &"trim_stone", "nosing": Color(0.55, 0.53, 0.48), "rails": &"none", "group": InteriorKit.Group.OUTER})
	k.box(&"trim_stone", Vector3(0.0, L0 - 0.75, -7.0), Vector3(22.0, 1.5, 4.0), Color.WHITE, true)
	for sx: float in [-1.0, 1.0]:
		k.box(&"trim_stone", Vector3(sx * 9.0, L0 - 0.55, -3.2), Vector3(4.0, 1.5, 3.7), Color.WHITE, true)
		k.box(&"trim_stone", Vector3(sx * 7.6, L0 + 0.5, -2.2), Vector3(1.0, 0.6, 1.0), Color.WHITE, true)
		k.cyl(&"metal_dark", Vector3(sx * 7.6, L0 + 0.8, -2.2), 0.09, 2.0, Color.WHITE, 8, 0.06)
		k.ball(&"lamp_glow_green", Vector3(sx * 7.6, L0 + 3.05, -2.2), Vector3(0.3, 0.32, 0.3), Color.WHITE, 6, 10)
	for c: int in 6:
		var x: float = -9.5 + 3.8 * float(c)
		k.box(&"trim_stone", Vector3(x, L0 + 0.15, -6.9), Vector3(1.25, 0.3, 1.25), Color.WHITE, true)
		k.cyl(&"trim_stone", Vector3(x, L0 + 0.3, -6.9), 0.5, 7.4, Color.WHITE, 16, 0.42, Basis.IDENTITY, true)
		k.box(&"trim_stone", Vector3(x, L0 + 7.85, -6.9), Vector3(1.2, 0.35, 1.2), Color.WHITE)
	var beam_y: float = L0 + 8.03
	k.box(&"trim_stone", Vector3(0.0, beam_y + 0.6, -7.6), Vector3(21.4, 1.2, 3.0), Color.WHITE, true, false)
	k.box(&"trim_stone", Vector3(0.0, beam_y + 1.3, -7.5), Vector3(22.2, 0.22, 3.5), Color.WHITE, false, false)
	# Gable: a triangle in front, two sloping roofs.
	var y0: float = beam_y + 1.41
	var peak: float = y0 + 2.6
	for z: float in [-6.12, -8.95]:
		var n: Vector3 = Vector3.BACK if z > -7.0 else Vector3.FORWARD
		k.quad(&"trim_stone", Vector3(-10.4, y0, z), Vector3(10.4, y0, z), Vector3(0.0, peak, z), Vector3(0.0, peak, z), n)
	for sx2: float in [-1.0, 1.0]:
		var len_s: float = Vector2(11.2, 2.75).length()
		k.box_xf(&"trim_stone", Transform3D(Basis(Vector3.BACK, -sx2 * atan2(2.75, 11.2)), Vector3(sx2 * 5.5, (y0 + peak) * 0.5 + 0.1, -7.4)), Vector3(len_s, 0.24, 3.7))
	k.emblem(Vector3(0.0, y0 + 1.05, -6.08), 0.0, 1.7, 0.9)
	k.sign_board("LM_HQ_SIGN", Vector2(15.0, 0.85), Vector3(0.0, beam_y + 0.6, -6.07), 0.0, {"bg": Color(0.1, 0.15, 0.27), "fg": Color(0.93, 0.93, 0.9), "border": Color(0.75, 0.77, 0.82), "night": 1.2})
	# Corner blocks and a stone base.
	for sx3: float in [-1.0, 1.0]:
		k.box(&"trim_stone", Vector3(sx3 * (X - 0.5), (TOP + GY) * 0.5, ZF + 0.08), Vector3(1.0, TOP - GY, 0.2))
	k.box(&"trim_stone", Vector3(0.0, 0.7, ZF + 0.1), Vector3(X * 2.0 + 0.2, 1.4, 0.3))
	k.box(&"trim_stone", Vector3(-X - 0.1, 0.7, (ZF + ZB) * 0.5), Vector3(0.3, 1.4, ZF - ZB))
	k.box(&"trim_stone", Vector3(X + 0.1, 0.7, (ZF + ZB) * 0.5), Vector3(0.3, 1.4, ZF - ZB))
	k.group = InteriorKit.Group.FURNITURE


# --- Storeys --------------------------------------------------------------------------------------------------------

func _storey(k: InteriorKit, s: int) -> void:
	var y: float = FLOORS[s]
	var next: float = FLOORS[s + 1] if s < 3 else TOP
	var hall: StringName = HALLS[s]
	var outer: Dictionary = {} if s == 0 else {"facade": &""}
	k.begin_storey(s, y, CLEAR[s], next - y - CLEAR[s])
	k.room(hall, Rect2(-X, -28.0, X * 2.0, 3.0), {"floor": &"in_floor_marble", "wall": &"in_wall_dado_blue", "ceiling": &"in_ceiling_tile", "level": 0.7, "day": 0.1}.merged(outer))
	k.room(StringName("stairs_%d" % s), STAIRS, {"floor": &"in_floor_marble", "wall": &"in_wall_dado_blue", "ceiling": &"in_ceiling", "zone": hall}.merged(outer))
	k.room(StringName("shaft_%d" % s), Rect2(-2.8, -30.4, 2.4, 2.4), {"floor": &"", "wall": &"in_concrete", "ceiling": &"", "zone": hall}.merged(outer))
	k.room(StringName("wash_%d" % s), Rect2(-0.4, -35.5, 7.4, 7.5), {"floor": &"in_floor_tile", "wall": &"in_tile_white", "ceiling": &"in_ceiling_tile", "level": 0.8, "day": 0.02, "zone": &"wash"}.merged(outer))
	k.opening(&"gap", Vector2(-4.9, -28.0), 2.8, {"h": 2.6})
	k.opening(&"gap", Vector2(LIFT.x, -28.0), 1.1, {"h": 2.12, "frame": false})
	k.opening(&"door", Vector2(5.4, -28.0), 1.1, {"id": StringName("wash_%d" % s), "style": &"wood_white"})
	if s > 0:
		k.floor_hole(WELL)
	k.ceiling_hole(WELL)
	match s:
		0:
			_plan_ground(k)
		1:
			_plan_first(k)
		2:
			_plan_second(k)
		3:
			_plan_third(k)
	k.build_storey(GY if s == 0 else y)
	k.enter(StringName("stairs_%d" % s))
	k.stairs_u(WELL, 0.0, next, s == 3, {"tread": &"trim_stone", "landing": LANDING})
	k.lamp(&"dome", Vector2(-4.9, -29.0), {"energy": 0.6})
	k.label("LM_HQ_FLOOR_%d" % s, Vector3(-2.62, 1.9, -29.2), -PI * 0.5, {"size": 0.2, "color": Color(0.16, 0.22, 0.36)})
	k.enter(hall)
	for x: float in [-17.0, -9.0, 0.8, 9.0, 17.0]:
		k.lamp(&"panel", Vector2(x, -26.5), {"energy": 0.75})
	for x2: float in [-20.6, 20.6]:
		k.put(&"plant", Vector3(x2, 0.0, -27.4), 0.0, {"h": 1.4})
	k.put_wall(&"painting", &"front", -6.4 if s != 0 else 10.6, {"w": 1.3, "h": 0.85})
	k.put_wall(&"bench", &"back", 9.4 if s == 0 else 19.4, {"w": 1.8, "gap": 0.3})
	k.enter(StringName("wash_%d" % s))
	k.lamp(&"panel", Vector2(3.4, -31.6), {"energy": 0.8})
	for q: int in 3:
		k.put_wall(&"washbasin", &"right", -30.0 - 1.1 * float(q))
	for q2: int in 3:
		var x3: float = 1.0 + 1.5 * float(q2)
		k.put_wall(&"toilet", &"back", x3)
		k.box(&"in_board", Vector3(x3 + 0.75, y + 1.05, -34.6), Vector3(0.05, 2.0, 1.6), Color(0.6, 0.68, 0.72), true)
	k.begin_set(&"dust")
	k.enter(hall)
	k.put(&"boxes", Vector3(-19.2, 0.0, -25.8), 0.3, {"n": 5})
	k.put(&"dust_sheet", Vector3(18.0, 0.0, -25.7), 0.0, {"w": 1.8, "d": 0.7, "h": 0.8})
	k.end_set()
	match s:
		0:
			_furnish_ground(k)
		1:
			_furnish_first(k)
		2:
			_furnish_second(k)
		3:
			_furnish_third(k)


func _plan_ground(k: InteriorKit) -> void:
	k.room(&"lobby", Rect2(-9.0, -25.0, 18.0, 16.0), {"floor": &"in_floor_marble", "wall": &"in_marble_wall", "ceiling": &"in_ceiling", "level": 0.75, "day": 0.4, "lamp": InteriorKit.LAMP_WARM})
	k.room(&"public", Rect2(-X, -25.0, 13.0, 16.0), {"floor": &"in_floor_lino", "wall": &"in_plaster_cream", "ceiling": &"in_ceiling_tile", "level": 0.75, "day": 0.35})
	k.room(&"press", Rect2(9.0, -25.0, 13.0, 16.0), {"floor": &"in_carpet_blue", "wall": &"in_wood_panel", "ceiling": &"in_ceiling_tile", "level": 0.75, "day": 0.3})
	k.room(&"cells", Rect2(-X, ZB, 15.0, 13.0), {"floor": &"in_floor_concrete", "wall": &"in_block_painted", "ceiling": &"in_concrete", "level": 0.7, "day": 0.05, "lamp": InteriorKit.LAMP_COLD})
	k.room(&"garage", Rect2(7.0, ZB, 15.0, 13.0), {"floor": &"in_floor_concrete", "wall": &"in_block", "ceiling": &"in_concrete", "level": 0.7, "day": 0.12, "lamp": InteriorKit.LAMP_COLD})
	k.room(&"back_hall", Rect2(-7.0, ZB, 14.0, 5.5), {"floor": &"in_floor_concrete", "wall": &"in_wall_dado_blue", "ceiling": &"in_ceiling_old", "zone": &"hall_0"})
	k.opening(&"door", Vector2(0.0, ZF), 2.6, {"id": &"front", "style": &"wood_dark", "h": 2.9, "locked": true, "pickable": false, "breachable": false, "key_flag": KEY_FLAG, "locked_prompt": "LM_HQ_LOCKED"})
	for x: float in [-6.2, -3.4, 3.4, 6.2]:
		k.opening(&"window", Vector2(x, ZF), 1.4, {"sill": 0.7, "h": 2.8, "glass": &"in_glass"})
	for x2: float in [-19.4, -15.4, -11.6, 11.6, 15.4, 19.4]:
		k.opening(&"window", Vector2(x2, ZF), 1.7, {"sill": 0.9, "h": 2.4})
	for z: float in [-12.4, -17.0, -21.6]:
		for sx: float in [-X, X]:
			k.opening(&"window", Vector2(sx, z), 1.7, {"sill": 0.9, "h": 2.4})
	k.opening(&"gap", Vector2(0.0, -25.0), 3.4, {"h": 3.0})
	k.opening(&"door", Vector2(-9.0, -21.0), 1.8, {"id": &"public", "style": &"glass"})
	k.opening(&"door", Vector2(9.0, -21.0), 1.8, {"id": &"press", "style": &"wood_dark"})
	k.opening(&"door", Vector2(-8.2, -28.0), 1.3, {"id": &"cells", "style": &"bars", "locked": true, "key_flag": KEY_FLAG})
	k.opening(&"door", Vector2(14.6, -28.0), 1.3, {"id": &"garage", "style": &"metal"})
	k.opening(&"door", Vector2(7.0, -38.0), 1.2, {"id": &"garage_side", "style": &"metal"})
	k.opening(&"door", Vector2(-7.0, -38.0), 1.2, {"id": &"cells_back", "style": &"bars", "locked": true, "key_flag": KEY_FLAG})
	k.opening(&"door", Vector2(1.0, ZB), 1.3, {"id": &"back", "style": &"metal_green", "locked": true, "key_flag": KEY_FLAG, "pickable": false})
	for x3: float in [10.8, 18.2]:
		k.opening(&"door", Vector2(x3, ZB), 5.0, {"id": StringName("gate_%d" % roundi(x3)), "style": &"roller", "door_kind": LandmarkDoor.Kind.ROLLER, "h": 3.4, "locked": true, "key_flag": KEY_FLAG,
				"pickable": false, "breachable": false, "opens_for_people": false})


func _furnish_ground(k: InteriorKit) -> void:
	# Lobby: six pillars, the counter under the emblem, the wall of commanders.
	k.enter(&"lobby")
	for x: float in [-5.0, 0.0, 5.0]:
		for z: float in [-13.4, -20.0]:
			k.lamp(&"pendant", Vector2(x, z), {"energy": 0.8, "drop": 0.9, "shade": Color(0.7, 0.6, 0.34)})
	k.group = InteriorKit.Group.SHELL
	for sx: float in [-1.0, 1.0]:
		for z2: float in [-13.0, -17.6, -22.2]:
			k.box(&"in_marble_wall", Vector3(sx * 5.6, L0 + 0.2, z2), Vector3(0.95, 0.4, 0.95), Color(0.8, 0.8, 0.8))
			k.cyl(&"in_marble_wall", Vector3(sx * 5.6, L0 + 0.4, z2), 0.36, CLEAR[0] - 0.4, Color.WHITE, 16, -1.0, Basis.IDENTITY, true)
	k.group = InteriorKit.Group.FURNITURE
	k.put(&"counter", Vector3(0.0, 0.0, -20.4), 0.0, {"w": 5.4, "d": 0.8, "h": 1.1, "color": Color(0.26, 0.15, 0.08), "top": Color(0.62, 0.58, 0.5)})
	k.emblem(Vector3(0.0, L0 + 3.55, -24.9), 0.0, 1.1)
	k.put_wall(&"photo_wall", &"left", -16.8, {"n": 6, "rows": 2, "w": 6.4, "y": 2.15, "skip": 9})
	k.label("LM_HQ_COMMANDERS", Vector3(-8.88, 3.42, -16.8), PI * 0.5, {"size": 0.26, "color": Color(0.3, 0.2, 0.08)})
	k.put_wall(&"map_board", &"right", -15.4, {"w": 3.2, "h": 1.9})
	k.begin_set(&"dust")
	k.put(&"dust_sheet", Vector3(-3.0, 0.0, -11.6), 0.2, {"w": 2.2, "d": 0.9, "h": 0.8})
	k.put(&"dust_sheet", Vector3(3.6, 0.0, -14.8), 1.3, {"w": 2.0, "d": 0.9, "h": 0.8})
	k.put(&"boxes", Vector3(6.8, 0.0, -23.6), 0.3, {"n": 9})
	k.put(&"boxes", Vector3(-1.2, 0.0, -21.9), 0.1, {"n": 4})
	k.end_set()
	k.begin_set(&"clean", false)
	# The photo of Shimon Sagi is back on the wall, a little larger and lit.
	k.put_wall(&"portrait", &"left", -17.33, {"w": 0.6, "y": 1.67, "id": "father", "frame": Color(0.62, 0.5, 0.24)})
	for sx2: float in [-1.0, 1.0]:
		k.put(&"flag", Vector3(sx2 * 3.6, 0.0, -24.2))
		k.put(&"plant", Vector3(sx2 * 8.3, 0.0, -9.9), 0.0, {"h": 1.7})
		k.put(&"sofa", Vector3(sx2 * 3.6, 0.0, -12.4), PI, {"w": 2.0, "color": Color(0.16, 0.2, 0.3)})
	k.put(&"rug", Vector3(0.0, 0.0, -15.2), 0.0, {"w": 4.4, "d": 5.6, "color": Color(0.12, 0.17, 0.3)})
	k.put(&"desk", Vector3(-1.5, 0.0, -21.5), PI, {"w": 1.6, "computer": true, "phone": true, "color": Color(0.3, 0.18, 0.1)})
	k.put(&"desk", Vector3(1.6, 0.0, -21.5), PI, {"w": 1.6, "computer": true, "papers": true, "color": Color(0.3, 0.18, 0.1)})
	k.end_set()
	k.cover(Vector3(-4.6, 0.0, -14.4), Vector3.BACK, false)
	k.cover(Vector3(4.6, 0.0, -14.4), Vector3.BACK, false)
	# Hall for the public.
	k.enter(&"public")
	for z3: float in [-12.6, -17.0, -21.6]:
		k.lamp(&"panel", Vector2(-18.4, z3), {"energy": 0.8})
		k.lamp(&"panel", Vector2(-12.4, z3), {"energy": 0.8})
	k.put(&"counter", Vector3(-15.6, 0.0, -14.2), 0.0, {"w": 9.0, "d": 0.7, "h": 1.05, "color": Color(0.42, 0.3, 0.18)})
	k.put_wall(&"notice_board", &"back", -19.0, {"w": 2.4, "h": 1.1})
	k.begin_set(&"dust")
	k.put(&"dust_sheet", Vector3(-17.0, 0.0, -20.6), 0.0, {"w": 3.0, "d": 1.2, "h": 0.8})
	k.put(&"boxes", Vector3(-20.6, 0.0, -11.4), 0.2, {"n": 8})
	k.end_set()
	k.begin_set(&"clean", false)
	for q: int in 3:
		k.put(&"desk", Vector3(-19.0 + 3.4 * float(q), 0.0, -12.0), PI, {"w": 1.5, "computer": true, "papers": true, "phone": q == 1})
		k.put(&"bench", Vector3(-18.6 + 2.6 * float(q), 0.0, -20.4), 0.0, {"w": 2.0})
		k.put(&"bench", Vector3(-18.6 + 2.6 * float(q), 0.0, -22.4), 0.0, {"w": 2.0})
	k.put(&"plant", Vector3(-21.2, 0.0, -24.2), 0.0, {"h": 1.5})
	k.put_wall(&"wall_clock", &"front", -13.5)
	k.end_set()
	# Press hall.
	k.enter(&"press")
	for z4: float in [-12.6, -17.0, -21.6]:
		k.lamp(&"panel", Vector2(12.4, z4), {"energy": 0.8})
		k.lamp(&"panel", Vector2(18.4, z4), {"energy": 0.8})
	k.deck(Rect2(10.6, -12.4, 9.8, 3.0), L0 + 0.24, {"top": &"in_floor_wood", "edge": Color(0.24, 0.14, 0.08), "t": 0.24})
	# Curtain behind the speaker, with the emblem.
	for q0: int in 22:
		k.box(&"in_fabric", Vector3(12.95 + 0.24 * float(q0), L0 + 1.95, ZF - 0.44 - 0.03 * float(q0 % 2)), Vector3(0.24, 3.4, 0.08), Color(0.1, 0.15, 0.33) if q0 % 2 == 0 else Color(0.08, 0.12, 0.27))
	k.emblem(Vector3(15.5, L0 + 2.7, ZF - 0.54), PI, 1.3)
	k.begin_set(&"dust")
	k.put(&"dust_sheet", Vector3(15.0, 0.0, -17.4), 0.1, {"w": 4.0, "d": 1.8, "h": 0.9})
	k.put(&"boxes", Vector3(20.8, 0.0, -23.8), 0.2, {"n": 8})
	k.end_set()
	k.begin_set(&"clean", false)
	k.put(&"lectern", Vector3(15.5, 0.24, -11.9), PI)
	for sx3: float in [13.0, 18.0]:
		k.put(&"flag", Vector3(sx3, 0.24, -10.0))
	for row: int in 4:
		for c: int in 7:
			if c == 3:
				continue
			k.put(&"chair", Vector3(11.8 + 1.1 * float(c), 0.0, -15.4 - 1.25 * float(row)), 0.0, {"metal": true, "color": Color(0.16, 0.2, 0.32)})
	k.end_set()
	# 40 places: ten cells with four bunks each.
	k.enter(&"cells")
	for x4: float in [-19.0, -14.5, -10.0]:
		k.lamp(&"tube", Vector2(x4, -34.5), {"energy": 0.8, "yaw": 0.0})
	k.put(&"cell_row", Vector3(-15.5, 0.0, -31.9), PI, {"n": 4, "w": 3.05, "d": 3.5, "beds": 4})
	k.put(&"cell_row", Vector3(-14.4, 0.0, -36.9), 0.0, {"n": 6, "w": 2.4, "d": 3.7, "beds": 4})
	# Garage.
	k.enter(&"garage")
	for x5: float in [10.6, 18.0]:
		for z5: float in [-31.0, -37.4]:
			k.lamp(&"tube", Vector2(x5, z5), {"energy": 0.8, "yaw": PI * 0.5})
	k.group = InteriorKit.Group.SHELL
	for l: int in 3:
		k.box(&"in_solid", Vector3(10.8 + 3.7 * float(l) - 0.05, L0 + 0.006, -36.6), Vector3(0.1, 0.008, 7.0), Color(0.78, 0.66, 0.16), false, false)
	k.group = InteriorKit.Group.FURNITURE
	k.put_wall(&"shelf", &"right", -31.0, {"w": 3.0, "goods": &"tools", "metal": true, "h": 2.2, "d": 0.5})
	k.put_wall(&"tool_board", &"left", -32.4, {"w": 1.8, "h": 1.0})
	k.put_wall(&"workbench", &"left", -32.4, {"w": 2.4, "tools": true})
	k.put(&"tyres", Vector3(20.8, 0.0, -34.0), 0.0, {"n": 4})
	k.begin_set(&"dust")
	k.put(&"tarp", Vector3(12.6, 0.0, -36.8), 0.0, {"w": 2.0, "d": 4.6, "h": 1.4})
	k.put(&"boxes", Vector3(18.6, 0.0, -37.6), 0.4, {"n": 9})
	k.end_set()
	k.begin_set(&"clean", false)
	k.put(&"car_lift", Vector3(18.8, 0.0, -36.4), 0.0, {"y": 0.2})
	k.end_set()
	k.enter(&"back_hall")
	k.lamp(&"tube", Vector2(0.0, -38.0), {"energy": 0.6})
	k.put_wall(&"shelf", &"front", 4.0, {"w": 3.0, "goods": &"boxes", "metal": true, "h": 2.2})
	k.put_wall(&"breaker_panel", &"front", -1.6, {"w": 1.2, "live": true})


# --- First floor: patrol officers and detectives, dispatch, lockers, laboratory -----------------------------------

func _plan_first(k: InteriorKit) -> void:
	k.room(&"bullpen", Rect2(-X, -25.0, X, 16.0), {"floor": &"in_carpet_grey", "wall": &"in_plaster_cream", "ceiling": &"in_ceiling_tile", "level": 0.8, "day": 0.35, "facade": &""})
	k.room(&"dispatch", Rect2(0.0, -25.0, X, 16.0), {"floor": &"in_carpet_blue", "wall": &"in_plaster_blue", "ceiling": &"in_ceiling_tile", "level": 0.45, "day": 0.12, "lamp": InteriorKit.LAMP_COLD, "facade": &""})
	k.room(&"lockers", Rect2(-X, ZB, 15.0, 13.0), {"floor": &"in_floor_red_tile", "wall": &"in_tile_white", "ceiling": &"in_ceiling_tile", "level": 0.8, "day": 0.15, "facade": &""})
	k.room(&"lab", Rect2(7.0, ZB, 15.0, 13.0), {"floor": &"in_floor_tile", "wall": &"in_tile_white", "ceiling": &"in_ceiling_tile", "level": 0.95, "day": 0.15, "lamp": InteriorKit.LAMP_COLD, "facade": &""})
	k.room(&"evidence", Rect2(-7.0, ZB, 14.0, 5.5), {"floor": &"in_floor_lino_green", "wall": &"in_block_painted", "ceiling": &"in_ceiling_old", "level": 0.6, "day": 0.0, "facade": &""})
	k.opening(&"door", Vector2(-12.0, -25.0), 1.8, {"id": &"bullpen", "style": &"glass"})
	k.opening(&"window", Vector2(-6.0, -25.0), 3.0, {"sill": 1.0, "h": 1.4, "glass": &"in_glass_clear"})
	k.opening(&"window", Vector2(-18.0, -25.0), 3.0, {"sill": 1.0, "h": 1.4, "glass": &"in_glass_clear"})
	k.opening(&"door", Vector2(12.0, -25.0), 1.8, {"id": &"dispatch", "style": &"wood_dark"})
	k.opening(&"door", Vector2(-14.5, -28.0), 1.2, {"id": &"lockers", "style": &"wood"})
	k.opening(&"door", Vector2(14.5, -28.0), 1.2, {"id": &"lab", "style": &"wood_white"})
	k.opening(&"door", Vector2(7.0, -38.0), 1.1, {"id": &"evidence", "style": &"mesh"})


func _windows(k: InteriorKit, side: StringName, from: float, to: float, blind: float = 0.0) -> void:
	var n: int = maxi(1, roundi((to - from) / 4.0))
	for q: int in n:
		k.put_wall(&"fake_window", side, from + (to - from) * (float(q) + 0.5) / float(n), {"w": 1.7, "h": 1.75, "blind": blind if q % 2 == 0 else blind * 0.4})


func _lamps(k: InteriorKit, r: Rect2, nx: int, nz: int, energy: float = 0.8) -> void:
	for q: int in nx:
		for j: int in nz:
			k.lamp(&"panel", Vector2(r.position.x + r.size.x * (float(q) + 0.5) / float(nx), r.position.y + r.size.y * (float(j) + 0.5) / float(nz)), {"energy": energy})


func _sheets(k: InteriorKit, points: Array[Vector3], w: float = 1.8, h: float = 0.9) -> void:
	for q: int in points.size():
		k.put(&"dust_sheet", points[q], float(q) * 0.37, {"w": w, "d": 0.9, "h": h})


func _furnish_first(k: InteriorKit) -> void:
	k.enter(&"bullpen")
	_lamps(k, Rect2(-X, -25.0, X, 16.0), 4, 3)
	_windows(k, &"front", -21.0, -1.0, 0.3)
	_windows(k, &"left", -24.0, -10.0, 0.5)
	k.begin_set(&"dust")
	_sheets(k, [Vector3(-18.0, 0.0, -13.0), Vector3(-13.0, 0.0, -13.4), Vector3(-7.6, 0.0, -13.0), Vector3(-16.0, 0.0, -19.0), Vector3(-9.0, 0.0, -18.6)])
	k.put(&"boxes", Vector3(-20.6, 0.0, -23.6), 0.3, {"n": 9})
	k.put(&"boxes", Vector3(-2.0, 0.0, -11.0), 0.3, {"n": 9})
	k.end_set()
	k.begin_set(&"clean", false)
	for row: int in 2:
		for c: int in 4:
			var at: Vector3 = Vector3(-19.0 + 4.6 * float(c), 0.0, -12.6 - 5.4 * float(row))
			k.put(&"desk", at, 0.0, {"w": 1.7, "computer": true, "papers": true, "phone": c % 2 == 0, "lamp": row == 1})
			k.put(&"desk", at + Vector3(0.0, 0.0, 0.86), PI, {"w": 1.7, "computer": true, "papers": c % 2 == 1})
			k.box(&"in_fabric", Vector3(at.x + 1.15, L1 + 0.65, at.z + 0.43), Vector3(0.06, 1.3, 1.9), Color(0.34, 0.4, 0.46), true)
	k.put(&"rug", Vector3(-4.0, 0.0, -21.4), 0.0, {"w": 4.6, "d": 3.4, "color": Color(0.2, 0.26, 0.36)})
	k.put(&"sofa", Vector3(-5.4, 0.0, -21.4), PI * 0.5, {"w": 2.0, "color": Color(0.24, 0.3, 0.26)})
	k.put(&"round_table", Vector3(-3.6, 0.0, -21.4), 0.0, {"r": 0.5})
	k.put(&"chair", Vector3(-2.5, 0.0, -20.8), -PI * 0.5, {"metal": true})
	k.put(&"chair", Vector3(-2.5, 0.0, -22.0), -PI * 0.5, {"metal": true})
	k.put_wall(&"whiteboard", &"right", -14.0, {"w": 3.0, "scribble": true})
	k.put_wall(&"notice_board", &"right", -19.6, {"w": 3.0, "h": 1.4, "strings": true, "papers": 12})
	k.put_wall(&"filing", &"back", -3.0, {"n": 4})
	k.put(&"plant", Vector3(-21.2, 0.0, -9.9), 0.0, {"h": 1.6})
	k.end_set()
	k.enter(&"dispatch")
	_lamps(k, Rect2(0.0, -25.0, X, 16.0), 4, 2, 0.5)
	k.begin_set(&"dust")
	_sheets(k, [Vector3(5.0, 0.0, -14.6), Vector3(10.0, 0.0, -14.4), Vector3(15.4, 0.0, -14.6), Vector3(10.0, 0.0, -19.4)], 2.4)
	k.put(&"boxes", Vector3(20.4, 0.0, -23.4), 0.3, {"n": 9})
	k.end_set()
	k.begin_set(&"clean", false)
	k.put_wall(&"screens", &"front", 11.0, {"cols": 6, "rows": 2, "y": 2.0, "on": true, "size": Vector2(1.7, 0.96)})
	for row2: int in 2:
		for c2: int in 4:
			k.put(&"desk", Vector3(5.0 + 4.0 * float(c2), 0.0, -14.4 - 3.6 * float(row2)), PI, {"w": 2.0, "computer": true, "phone": true, "lamp": true, "color": Color(0.24, 0.27, 0.32)})
	k.put_wall(&"map_board", &"right", -16.6, {"w": 4.2, "h": 2.0, "lit": true})
	k.put_wall(&"servers", &"left", -13.0, {"n": 4, "on": true})
	k.put(&"radio_base", Vector3(3.0, 0.0, -22.6), PI * 0.5, {"w": 1.8})
	k.end_set()
	k.enter(&"lockers")
	_lamps(k, Rect2(-X, ZB, 15.0, 13.0), 2, 2)
	_windows(k, &"left", -39.0, -30.0, 0.9)
	for x: float in [-18.6, -14.4, -10.2]:
		k.put(&"lockers", Vector3(x, 0.0, -36.4), PI * 0.5, {"n": 10, "color": Color(0.17, 0.27, 0.42)})
		k.put(&"bench", Vector3(x + 1.5, 0.0, -36.4), PI * 0.5, {"w": 4.0})
	k.enter(&"lab")
	_lamps(k, Rect2(7.0, ZB, 15.0, 13.0), 3, 2, 0.9)
	_windows(k, &"right", -39.0, -30.0, 0.7)
	k.begin_set(&"dust")
	_sheets(k, [Vector3(11.4, 0.0, -33.0), Vector3(17.0, 0.0, -33.4), Vector3(14.2, 0.0, -37.4)], 2.8, 0.95)
	k.end_set()
	k.begin_set(&"clean", false)
	for q: int in 2:
		k.put(&"lab_bench", Vector3(12.0 + 5.2 * float(q), 0.0, -32.6), 0.0, {"w": 3.4})
		k.put(&"lab_bench", Vector3(12.0 + 5.2 * float(q), 0.0, -36.2), 0.0, {"w": 3.4})
	k.put_wall(&"kitchen", &"back", 14.4, {"w": 7.0, "color": Color(0.72, 0.74, 0.74), "sink": true})
	k.put_wall(&"medicine_cabinet", &"left", -30.4, {})
	k.put_wall(&"fridge", &"left", -32.2, {})
	k.end_set()
	k.enter(&"evidence")
	k.lamp(&"tube", Vector2(-3.4, -38.2), {"energy": 0.7})
	k.lamp(&"tube", Vector2(3.4, -38.2), {"energy": 0.7})
	for x2: float in [-5.4, -2.6, 0.2, 3.0]:
		k.put_wall(&"shelf", &"back", x2, {"w": 2.6, "goods": &"evidence", "metal": true, "h": 2.4, "d": 0.5})
		k.put_wall(&"shelf", &"front", x2, {"w": 2.6, "goods": &"evidence", "metal": true, "h": 2.4, "d": 0.5})


# --- Second floor: academy, canteen, hall of achievements, gym, clinic --------------------------------------------

func _plan_second(k: InteriorKit) -> void:
	k.room(&"academy", Rect2(-X, -25.0, 15.0, 16.0), {"floor": &"in_floor_wood", "wall": &"in_plaster_cream", "ceiling": &"in_ceiling_tile", "level": 0.8, "day": 0.35, "facade": &""})
	k.room(&"canteen", Rect2(-7.0, -25.0, 7.0, 16.0), {"floor": &"in_floor_checker", "wall": &"in_wall_dado_brown", "ceiling": &"in_ceiling_tile", "level": 0.75, "day": 0.3, "lamp": InteriorKit.LAMP_WARM, "facade": &""})
	k.room(&"achievements", Rect2(0.0, -25.0, X, 16.0), {"floor": &"in_floor_marble", "wall": &"in_wood_panel_dark", "ceiling": &"in_ceiling", "level": 0.9, "day": 0.12, "lamp": InteriorKit.LAMP_WARM, "facade": &""})
	k.room(&"gym", Rect2(-X, ZB, 15.0, 13.0), {"floor": &"in_floor_sport", "wall": &"in_block_painted", "ceiling": &"in_ceiling_tile", "level": 0.85, "day": 0.2, "lamp": InteriorKit.LAMP_COLD, "facade": &""})
	k.room(&"clinic", Rect2(7.0, ZB, 15.0, 13.0), {"floor": &"in_floor_tile", "wall": &"in_tile_green", "ceiling": &"in_ceiling_tile", "level": 0.9, "day": 0.2, "facade": &""})
	k.room(&"archive", Rect2(-7.0, ZB, 14.0, 5.5), {"floor": &"in_floor_lino_green", "wall": &"in_plaster_grey", "ceiling": &"in_ceiling_old", "level": 0.5, "day": 0.0, "facade": &""})
	k.opening(&"door", Vector2(-14.0, -25.0), 1.8, {"id": &"academy", "style": &"wood_dark", "start_open": true})
	k.opening(&"door", Vector2(-3.6, -25.0), 1.8, {"id": &"canteen", "style": &"glass"})
	k.opening(&"door", Vector2(11.0, -25.0), 1.8, {"id": &"achievements", "style": &"wood_dark", "start_open": true})
	k.opening(&"door", Vector2(-14.5, -28.0), 1.8, {"id": &"gym", "style": &"metal_green"})
	k.opening(&"door", Vector2(14.5, -28.0), 1.4, {"id": &"clinic", "style": &"wood_white"})
	k.opening(&"door", Vector2(-7.0, -38.0), 1.1, {"id": &"archive", "style": &"wood"})


func _furnish_second(k: InteriorKit) -> void:
	k.enter(&"academy")
	_lamps(k, Rect2(-X, -25.0, 15.0, 16.0), 3, 3)
	_windows(k, &"front", -21.6, -17.6, 0.4)
	_windows(k, &"front", -11.6, -7.6, 0.4)
	_windows(k, &"left", -24.0, -10.0, 0.4)
	k.begin_set(&"before_academy")
	_boards_at(k, Vector3(-14.0, L2, -25.0), PI, 1.8)
	_sheets(k, [Vector3(-18.0, 0.0, -13.4), Vector3(-11.0, 0.0, -14.0), Vector3(-15.0, 0.0, -18.6)], 2.4)
	k.put(&"boxes", Vector3(-20.4, 0.0, -23.4), 0.3, {"n": 9})
	k.end_set()
	k.begin_set(&"after_academy", false)
	k.put_wall(&"whiteboard", &"front", -14.6, {"w": 4.0, "scribble": true})
	k.put(&"lectern", Vector3(-11.2, 0.0, -11.0), PI)
	for row: int in 4:
		for c: int in 4:
			var at: Vector3 = Vector3(-19.6 + 3.2 * float(c), 0.0, -14.2 - 2.1 * float(row))
			k.put(&"table", at, 0.0, {"w": 1.6, "d": 0.6})
			k.put(&"chair", at + Vector3(-0.35, 0.0, -0.75), 0.0, {"metal": true, "color": Color(0.16, 0.24, 0.38)})
			k.put(&"chair", at + Vector3(0.45, 0.0, -0.75), 0.0, {"metal": true, "color": Color(0.16, 0.24, 0.38)})
	k.put_wall(&"map_board", &"right", -14.0, {"w": 3.4, "h": 1.9})
	k.end_set()
	k.enter(&"canteen")
	_lamps(k, Rect2(-7.0, -25.0, 7.0, 16.0), 1, 3)
	_windows(k, &"front", -6.0, -1.0)
	k.put_wall(&"kitchen", &"left", -14.0, {"w": 5.0, "color": Color(0.5, 0.52, 0.46), "sink": true, "stove": true, "fridge": true, "upper": true})
	k.begin_set(&"dust")
	_sheets(k, [Vector3(-2.4, 0.0, -13.0), Vector3(-2.6, 0.0, -18.0)], 1.8, 0.8)
	k.end_set()
	k.begin_set(&"clean", false)
	for z: float in [-12.0, -15.6, -19.2]:
		k.put(&"table", Vector3(-2.4, 0.0, z), 0.0, {"w": 1.8, "d": 0.9, "chairs": 4, "chair_metal": true})
	k.put_wall(&"cooler", &"left", -19.6, {"w": 1.2, "on": true})
	k.end_set()
	k.enter(&"achievements")
	for q: int in 5:
		k.lamp(&"pendant", Vector2(3.6 + 3.7 * float(q), -16.6), {"energy": 0.8, "drop": 0.7, "shade": Color(0.66, 0.54, 0.28)})
	k.begin_set(&"before_achievements")
	_boards_at(k, Vector3(11.0, L2, -25.0), PI, 1.8)
	_sheets(k, [Vector3(4.0, 0.0, -15.0), Vector3(9.0, 0.0, -17.0), Vector3(15.0, 0.0, -15.6), Vector3(18.6, 0.0, -20.0)], 1.4, 1.6)
	k.end_set()
	k.begin_set(&"after_achievements", false)
	var items: Array[StringName] = [&"mask", &"money", &"key", &"files", &"chess"]
	for q2: int in 5:
		var x: float = 3.6 + 3.7 * float(q2)
		k.put(&"glass_case", Vector3(x, 0.0, -16.6), 0.0, {"w": 1.3, "d": 1.3, "item": items[q2]})
		k.box(&"in_metal", Vector3(x, L2 + 0.62, -17.262), Vector3(0.8, 0.2, 0.02), Color(0.72, 0.6, 0.3))
		k.label("LM_HQ_CASE_%d" % (q2 + 1), Vector3(x, 0.62, -17.275), PI, {"size": 0.1, "color": Color(0.12, 0.08, 0.04)})
	k.put_wall(&"trophy_case", &"right", -13.0, {"w": 2.4, "goods": &"medals"})
	k.put_wall(&"trophy_case", &"right", -20.0, {"w": 2.4, "goods": &"cups"})
	k.put_wall(&"photo_wall", &"front", 11.0, {"n": 9, "w": 13.0, "y": 1.75})
	k.put(&"rug", Vector3(11.0, 0.0, -21.0), 0.0, {"w": 12.0, "d": 2.4, "color": Color(0.32, 0.08, 0.08)})
	k.end_set()
	k.enter(&"gym")
	_lamps(k, Rect2(-X, ZB, 15.0, 13.0), 2, 2, 0.9)
	_windows(k, &"left", -39.0, -30.0, 0.0)
	k.begin_set(&"dust")
	_sheets(k, [Vector3(-18.0, 0.0, -33.0), Vector3(-12.0, 0.0, -35.4)], 2.2, 1.2)
	k.end_set()
	k.begin_set(&"clean", false)
	for q3: int in 3:
		k.put(&"gym_mat", Vector3(-19.4 + 2.1 * float(q3), 0.0, -38.0))
		k.put(&"treadmill", Vector3(-9.0, 0.0, -33.0 - 1.7 * float(q3)), PI * 0.5)
		k.put(&"punching_bag", Vector3(-20.0 + 1.8 * float(q3), 0.0, -31.0))
	k.put(&"weight_bench", Vector3(-13.4, 0.0, -35.4))
	k.put_wall(&"dumbbell_rack", &"back", -11.4)
	k.put_wall(&"wall_bars", &"back", -17.4, {"w": 4.0})
	k.end_set()
	k.enter(&"clinic")
	_lamps(k, Rect2(7.0, ZB, 15.0, 13.0), 3, 2, 0.9)
	_windows(k, &"right", -39.0, -30.0, 0.5)
	k.begin_set(&"dust")
	_sheets(k, [Vector3(11.0, 0.0, -34.0), Vector3(17.0, 0.0, -36.0)], 2.0, 0.9)
	k.end_set()
	k.begin_set(&"clean", false)
	for q4: int in 5:
		k.put_wall(&"clinic_bed", &"back", 8.8 + 2.8 * float(q4))
		if q4 < 4:
			k.put(&"folding_screen", Vector3(10.2 + 2.8 * float(q4), 0.0, -39.6), PI * 0.5, {"w": 1.8})
	k.put_wall(&"medicine_cabinet", &"left", -31.0, {})
	k.put_wall(&"desk", &"left", -34.0, {"w": 1.6, "computer": true, "papers": true, "color": Color(0.7, 0.72, 0.7)})
	k.end_set()
	k.enter(&"archive")
	k.lamp(&"tube", Vector2(0.0, -38.2), {"energy": 0.7})
	for x2: float in [-3.6, -0.8, 2.0, 4.8]:
		k.put_wall(&"shelf", &"back", x2, {"w": 2.6, "goods": &"files", "metal": true, "h": 2.4})
		k.put_wall(&"shelf", &"front", x2, {"w": 2.6, "goods": &"files", "metal": true, "h": 2.4})


## Planks across a doorway (an unopened wing). [param at]: floor middle; the planks face +Z turned by yaw.
func _boards_at(k: InteriorKit, at: Vector3, yaw: float, width: float) -> void:
	var before: Transform3D = k.frame
	k.frame = before * Transform3D(Basis(Vector3.UP, yaw), at)
	for q: int in 4:
		k.box_xf(&"in_crate", Transform3D(Basis(Vector3.BACK, [0.09, -0.12, 0.05, -0.07][q] as float), Vector3(0.0, 0.35 + 0.52 * float(q), 0.12)), Vector3(width + 0.42, 0.17, 0.035), Color(0.9, 0.86, 0.8))
	k.collide(Vector3(0.0, 1.1, 0.1), Vector3(width + 0.3, 2.2, 0.1), true)
	k.frame = before


# --- Top floor: war room, commander, conference, radio ------------------------------------------------------------

func _plan_third(k: InteriorKit) -> void:
	k.room(&"conference", Rect2(-X, -25.0, 11.0, 16.0), {"floor": &"in_carpet_blue", "wall": &"in_wood_panel", "ceiling": &"in_ceiling_tile", "level": 0.7, "day": 0.35, "facade": &""})
	k.room(&"war", Rect2(-11.0, -25.0, X, 16.0), {"floor": &"in_carpet_grey", "wall": &"in_plaster_blue", "ceiling": &"in_ceiling_tile", "level": 0.5, "day": 0.04, "lamp": InteriorKit.LAMP_COLD, "facade": &""})
	k.room(&"commander", Rect2(11.0, -25.0, 11.0, 16.0), {"floor": &"in_floor_wood", "wall": &"in_wood_panel_dark", "ceiling": &"in_ceiling", "level": 0.95, "day": 0.4, "lamp": InteriorKit.LAMP_WARM, "facade": &""})
	k.room(&"radio", Rect2(-X, ZB, 15.0, 13.0), {"floor": &"in_carpet_grey", "wall": &"in_plaster_grey", "ceiling": &"in_ceiling_tile", "level": 0.6, "day": 0.1, "lamp": InteriorKit.LAMP_COLD, "facade": &""})
	k.room(&"store", Rect2(7.0, ZB, 15.0, 13.0), {"floor": &"in_floor_concrete", "wall": &"in_plaster_grey", "ceiling": &"in_ceiling_tile", "level": 0.6, "day": 0.1, "facade": &"", "zone": &"radio"})
	k.opening(&"door", Vector2(0.0, -25.0), 2.0, {"id": &"war", "style": &"metal", "locked": true, "pickable": false, "breachable": false, "locked_prompt": "LM_HQ_WAR_LOCKED"})
	k.opening(&"door", Vector2(-16.4, -25.0), 1.8, {"id": &"conference", "style": &"wood_dark"})
	k.opening(&"door", Vector2(16.5, -25.0), 1.8, {"id": &"commander", "style": &"wood_dark"})
	k.opening(&"door", Vector2(-11.0, -17.0), 1.2, {"id": &"war_conference", "style": &"wood_dark", "locked": true, "pickable": false, "breachable": false, "locked_prompt": "LM_HQ_WAR_LOCKED"})
	k.opening(&"door", Vector2(-14.5, -28.0), 1.2, {"id": &"radio", "style": &"metal"})
	k.opening(&"door", Vector2(14.5, -28.0), 1.2, {"id": &"store", "style": &"metal"})


func _furnish_third(k: InteriorKit) -> void:
	k.enter(&"war")
	k.group = InteriorKit.Group.FURNITURE
	k.label("LM_HQ_WAR_ROOM", Vector3(0.0, 2.52, -25.09), PI, {"size": 0.24, "color": Color(0.16, 0.22, 0.36)})
	for x: float in [-7.4, 7.4]:
		for z: float in [-12.6, -20.6]:
			k.lamp(&"panel", Vector2(x, z), {"energy": 0.7})
	k.lamp(&"pendant", Vector2(-1.4, -16.4), {"energy": 1.0, "drop": 1.2, "color": InteriorKit.LAMP_NEUTRAL, "shade": Color(0.12, 0.13, 0.14)})
	k.lamp(&"pendant", Vector2(1.4, -16.4), {"energy": 1.0, "drop": 1.2, "color": InteriorKit.LAMP_NEUTRAL, "shade": Color(0.12, 0.13, 0.14)})
	k.begin_set(&"war_dust")
	k.put(&"dust_sheet", Vector3(0.0, 0.0, -16.4), 0.0, {"w": 4.9, "d": 4.1, "h": 1.0})
	_sheets(k, [Vector3(-8.4, 0.0, -11.6), Vector3(8.0, 0.0, -12.0), Vector3(8.6, 0.0, -21.6)], 2.4)
	k.put(&"boxes", Vector3(-9.4, 0.0, -23.0), 0.3, {"n": 9})
	k.end_set()
	k.begin_set(&"war_half", false)
	k.put(&"city_table", Vector3(0.0, 0.0, -16.4), 0.0, {"blank": true})
	k.put(&"radio_base", Vector3(-8.6, 0.0, -11.0), PI, {"w": 2.0})
	k.put(&"desk", Vector3(-5.6, 0.0, -11.0), PI, {"w": 1.8, "phone": true, "papers": true, "lamp": true})
	k.put_wall(&"whiteboard", &"right", -16.4, {"w": 3.4, "scribble": true})
	_sheets(k, [Vector3(8.6, 0.0, -21.6)], 2.4)
	k.put(&"boxes", Vector3(-9.4, 0.0, -23.0), 0.3, {"n": 9})
	for q: int in 4:
		k.put(&"chair", Vector3(3.8 + 0.8 * float(q % 2), 0.0, -14.6 - 1.2 * float(q)), -PI * 0.5 + 0.2 * float(q), {"metal": true})
	k.end_set()
	k.begin_set(&"war_on", false)
	k.put(&"city_table", Vector3(0.0, 0.0, -16.4))
	k.put_wall(&"screens", &"front", 0.0, {"cols": 3, "rows": 3, "y": 2.15, "on": true, "size": Vector2(2.3, 1.18)})
	for sx: float in [-1.0, 1.0]:
		k.put_wall(&"screens", &"front", sx * 6.4, {"cols": 1, "rows": 2, "y": 2.15, "on": true, "size": Vector2(2.3, 1.18)})
	k.put(&"desk", Vector3(-8.4, 0.0, -13.2), PI * 0.5, {"w": 2.2, "computer": true, "phone": true, "lamp": true, "color": Color(0.22, 0.25, 0.3)})
	k.put(&"radio_base", Vector3(-8.6, 0.0, -10.6), PI, {"w": 2.0})
	for z2: float in [-14.0, -17.2, -20.4]:
		k.put(&"desk", Vector3(8.6, 0.0, z2), -PI * 0.5, {"w": 2.0, "computer": true, "phone": true, "color": Color(0.22, 0.25, 0.3)})
	k.interact(&"camera_seat", Vector3(8.0, 0.9, -14.0), "STATION_PROMPT_MONITORS", {"range": 1.6, "group": &"camera_wall_seats"})
	k.put_wall(&"servers", &"left", -22.0, {"n": 3, "on": true})
	for sx2: float in [-1.0, 1.0]:
		for q2: int in 2:
			k.put(&"office_chair", Vector3(sx2 * 3.3, 0.0, -15.6 - 1.7 * float(q2)), -sx2 * PI * 0.5, {"color": Color(0.08, 0.09, 0.12)})
		k.put(&"flag", Vector3(sx2 * 9.8, 0.0, -24.2 if sx2 > 0.0 else -19.0))
		k.put_wall(&"bench", &"back", sx2 * 4.6, {"w": 2.4, "gap": 0.35})
	k.put_wall(&"map_board", &"right", -21.6, {"w": 2.6, "h": 1.5, "lit": true})
	k.end_set()
	k.cover(Vector3(0.0, 0.0, -19.2), Vector3.FORWARD)
	_commander_and_rest(k)


func _commander_and_rest(k: InteriorKit) -> void:
	k.enter(&"commander")
	_lamps_dome(k, [Vector2(14.0, -13.0), Vector2(19.0, -13.0), Vector2(16.5, -20.0)])
	_windows(k, &"front", 12.4, 20.8)
	_windows(k, &"right", -24.0, -10.0)
	k.begin_set(&"dust")
	_sheets(k, [Vector3(16.5, 0.0, -11.6), Vector3(13.0, 0.0, -20.0)], 2.2, 0.9)
	k.put(&"dust_sheet", Vector3(11.8, 0.0, -14.0), PI * 0.5, {"w": 2.4, "d": 0.7, "h": 2.0})
	k.end_set()
	k.begin_set(&"clean", false)
	k.put(&"rug", Vector3(16.5, 0.0, -14.4), 0.0, {"w": 6.4, "d": 4.6, "color": Color(0.32, 0.08, 0.08)})
	k.put(&"desk", Vector3(16.5, 0.0, -11.8), PI, {"w": 2.4, "d": 1.0, "computer": true, "papers": true, "lamp": true, "phone": true, "chair": false, "color": Color(0.24, 0.12, 0.06)})
	k.put(&"office_chair", Vector3(16.5, 0.0, -10.8), PI, {"color": Color(0.08, 0.07, 0.07)})
	for x: float in [15.6, 17.4]:
		k.put(&"chair", Vector3(x, 0.0, -14.4), 0.0, {"color": Color(0.36, 0.1, 0.1)})
	k.put_wall(&"shelf", &"left", -13.6, {"w": 3.2, "goods": &"books", "h": 2.4})
	k.put_wall(&"trophy_case", &"left", -18.4, {"w": 2.4, "goods": &"medals"})
	k.put(&"sofa", Vector3(19.6, 0.0, -21.6), -PI * 0.5, {"w": 2.2, "color": Color(0.26, 0.11, 0.08)})
	k.put(&"round_table", Vector3(18.2, 0.0, -21.6), 0.0, {"r": 0.45})
	k.put(&"table", Vector3(14.6, 0.0, -21.6), 0.0, {"w": 2.6, "d": 1.1, "chairs": 6, "color": Color(0.28, 0.15, 0.08)})
	k.put(&"globe", Vector3(12.1, 0.0, -10.4))
	k.put_wall(&"painting", &"back", 20.0, {"w": 1.6, "h": 1.0})
	k.put(&"flag", Vector3(13.4, 0.0, -10.2))
	k.put(&"flag", Vector3(19.8, 0.0, -10.2))
	k.put_wall(&"portrait", &"back", 13.0, {"w": 0.6, "y": 1.75})
	k.put(&"plant", Vector3(21.2, 0.0, -24.2), 0.0, {"h": 1.7})
	k.end_set()
	k.enter(&"conference")
	_lamps(k, Rect2(-X, -25.0, 11.0, 16.0), 2, 2)
	_windows(k, &"front", -21.4, -12.0, 0.4)
	_windows(k, &"left", -24.0, -10.0, 0.4)
	k.begin_set(&"dust")
	k.put(&"dust_sheet", Vector3(-16.6, 0.0, -16.4), PI * 0.5, {"w": 6.0, "d": 2.0, "h": 0.95})
	k.end_set()
	k.begin_set(&"clean", false)
	k.put(&"table", Vector3(-16.6, 0.0, -16.4), PI * 0.5, {"w": 6.0, "d": 1.7, "color": Color(0.26, 0.14, 0.07)})
	for q: int in 5:
		k.put(&"office_chair", Vector3(-18.0, 0.0, -14.0 - 1.2 * float(q)), PI * 0.5)
		k.put(&"office_chair", Vector3(-15.2, 0.0, -14.0 - 1.2 * float(q)), -PI * 0.5)
	k.put_wall(&"whiteboard", &"right", -12.6, {"w": 2.6, "scribble": true})
	k.put_wall(&"tv", &"back", -20.0, {"on": true})
	k.end_set()
	k.enter(&"radio")
	_lamps(k, Rect2(-X, ZB, 15.0, 13.0), 2, 2, 0.7)
	for q2: int in 3:
		k.put(&"servers", Vector3(-17.0, 0.0, -32.0 - 2.6 * float(q2)), 0.0, {"n": 6, "on": true})
	k.put_wall(&"workbench", &"right", -32.0, {"w": 2.6, "tools": true})
	k.enter(&"store")
	_lamps(k, Rect2(7.0, ZB, 15.0, 13.0), 2, 2, 0.7)
	k.put(&"drone_stand", Vector3(12.0, 0.0, -33.4))
	k.put(&"drone_stand", Vector3(16.4, 0.0, -33.4))
	for x2: float in [9.4, 12.4, 15.4, 18.4]:
		k.put_wall(&"gear_rack", &"back", x2, {"w": 2.4, "goods": &"vests" if x2 < 14.0 else &"radio"})


func _lamps_dome(k: InteriorKit, at: Array[Vector2]) -> void:
	for p: Vector2 in at:
		k.lamp(&"dome", p, {"energy": 0.9})


# --- Roof -----------------------------------------------------------------------------------------------------------

func _roof_top(k: InteriorKit) -> void:
	k.begin_storey(4, TOP, 2.4, 0.25)
	k.room(&"roof_hut", HUT, {"floor": &"in_floor_concrete", "wall": &"in_plaster_old", "ceiling": &"in_ceiling_old", "wall_t": 0.1, "zone": &"hall_3"})
	k.floor_hole(WELL)
	k.opening(&"door", Vector2(HUT.end.x, -28.8), 1.2, {"id": &"roof", "style": &"metal_green"})
	k.build_storey(TOP)
	k.enter(&"roof_hut")
	k.rail(Vector3(WELL.get_center().x + 0.06, TOP, WELL.end.y + 0.03), Vector3(WELL.end.x, TOP, WELL.end.y + 0.03))
	k.enter_outside(TOP, 4)
	k.roof(HUT, TOP + 2.65, {"parapet": 0.0})
	k.roof(Rect2(-X, ZB, X * 2.0, ZF - ZB), TOP, {"parapet": 1.0, "holes": [HUT]})
	k.put(&"roof_vent", Vector3(-14.0, 0.0, -16.0), 0.0, {"kind": &"box"})
	k.put(&"roof_vent", Vector3(-17.0, 0.0, -31.0), 0.0, {"kind": &"box"})
	k.put(&"roof_vent", Vector3(16.0, 0.0, -36.0))
	k.put(&"antenna", Vector3(-12.0, 0.0, -36.0), 0.0, {"h": 9.0})
	k.put(&"dish", Vector3(-16.4, 0.0, -24.0), 0.3, {"r": 0.9})
	k.deck(PAD, TOP + PAD_H, {"top": &"in_concrete", "edge": Color(0.72, 0.57, 0.12)})
	k.group = InteriorKit.Group.DETAIL
	var c: Vector3 = Vector3(PAD.get_center().x, TOP + PAD_H + 0.012, PAD.get_center().y)
	for q: int in 32:
		var a: float = TAU * (float(q) + 0.5) / 32.0
		k.box_xf(&"paint_yellow", Transform3D(Basis(Vector3.UP, -a), c + Vector3(cos(a) * 5.2, 0.0, sin(a) * 5.2)), Vector3(0.28, 0.012, 1.05))
	for sx: float in [-1.2, 1.2]:
		k.box(&"paint_white", c + Vector3(sx, 0.0, 0.0), Vector3(0.5, 0.012, 4.4), Color.WHITE, false, false)
	k.box(&"paint_white", c, Vector3(2.4, 0.012, 0.5), Color.WHITE, false, false)
	for ex: float in [PAD.position.x + 0.3, PAD.end.x - 0.3]:
		for ez: float in [PAD.position.y + 0.3, PAD.end.y - 0.3]:
			k.ball(&"lamp_glow_green", Vector3(ex, c.y + 0.1, ez), Vector3(0.12, 0.12, 0.12), Color.WHITE, 4, 7)
	for px: int in 4:
		for pz: int in 4:
			k.box(&"metal_dark", Vector3(PAD.position.x + 0.8 + 3.8 * float(px), TOP + PAD_H * 0.5 - 0.1, PAD.position.y + 0.8 + 3.8 * float(pz)), Vector3(0.2, PAD_H - 0.2, 0.2))
	k.group = InteriorKit.Group.FURNITURE
	k.stairs(Vector2(PAD.position.x - 1.8, -20.0), -PI * 0.5, 1.6, PAD_H, 1.8, {"style": &"open", "rails": &"both"})
	k.begin_set(&"clean", false)
	k.put(&"flag_pole", Vector3(-3.0, 0.0, -10.6), 0.0, {"h": 7.0})
	k.end_set()


# --- The living map -------------------------------------------------------------------------------------------------

## Two bars per district (crime, trust) and the dots of the units on the table.
func _map_parts(k: InteriorKit) -> void:
	k.deferred(func() -> void:
		var holder: Node3D = Node3D.new()
		holder.name = "LiveMap"
		holder.position = TABLE
		add_child(holder)
		for d: int in CityPlan.DISTRICT_COUNT:
			var at: Vector3 = Vector3(2750.0, 0.0, 2760.0)
			if CityPlan.DISTRICT_RECTS.has(d):
				var c: Vector2 = CityPlan.DISTRICT_RECTS[d].get_center()
				at = Vector3(c.x, 0.0, c.y)
			for part: int in 2:
				var bar: MeshInstance3D = MeshInstance3D.new()
				var box: BoxMesh = BoxMesh.new()
				box.size = Vector3(0.05, 1.0, 0.05)
				bar.mesh = box
				var mat: StandardMaterial3D = StandardMaterial3D.new()
				mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				mat.albedo_color = Color(0.25, 0.5, 0.95)
				bar.material_override = mat
				bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				bar.position = KitPolice.table_point(at) + Vector3(-0.04 + 0.08 * float(part), 0.0, 0.0)
				bar.visibility_range_end = 25.0
				holder.add_child(bar)
				_bars.append(bar)
		_dots = MultiMeshInstance3D.new()
		_dots.name = "Units"
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var dot: SphereMesh = SphereMesh.new()
		dot.radius = 0.022
		dot.height = 0.044
		dot.radial_segments = 8
		dot.rings = 4
		mm.mesh = dot
		mm.instance_count = MAX_DOTS
		mm.visible_instance_count = 0
		_dots.multimesh = mm
		var dm: StandardMaterial3D = StandardMaterial3D.new()
		dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dm.albedo_color = Color(0.45, 0.8, 1.0)
		_dots.material_override = dm
		_dots.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_dots.visibility_range_end = 25.0
		holder.add_child(_dots))


func _show_map(on: bool) -> void:
	var holder: Node3D = get_node_or_null(^"LiveMap") as Node3D
	if holder != null:
		holder.visible = on


func _process(delta: float) -> void:
	_map_left_s -= delta
	if _map_left_s > 0.0 or phase != &"restored" or not is_dressed:
		return
	_map_left_s = MAP_TICK_S
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(to_global(TABLE)) > 24.0:
		return
	var units: PackedVector3Array = PackedVector3Array()
	for group_name: StringName in [&"police_vehicle", &"police_officers"]:
		for node: Node in get_tree().get_nodes_in_group(group_name):
			if node is Node3D:
				units.append((node as Node3D).global_position)
	var crime: Node = KitServices.node(&"CrimeSystem")
	var values: Array[Vector2] = []
	if crime != null:
		for d: int in CityPlan.DISTRICT_COUNT:
			values.append(Vector2(crime.call(&"get_crime", d), crime.call(&"get_trust", d)))
	update_map(values, units)


## Shows crime / trust (0..100) of each district and the units (world positions) on the map table.
func update_map(values: Array[Vector2], units: PackedVector3Array) -> void:
	for d: int in mini(values.size(), _bars.size() / 2):
		for part: int in 2:
			var v: float = clampf(values[d].x if part == 0 else values[d].y, 0.0, 100.0) / 100.0
			var bar: MeshInstance3D = _bars[d * 2 + part]
			var h: float = maxf(v * BAR_MAX_M, 0.012)
			bar.scale.y = h
			bar.position.y = KitPolice.TABLE_H + h * 0.5 + 0.02
			if part == 0:
				(bar.material_override as StandardMaterial3D).albedo_color = Color(0.25, 0.8, 0.3).lerp(Color(0.95, 0.22, 0.12), v)
	if _dots == null:
		return
	var n: int = 0
	for p: Vector3 in units:
		if n >= MAX_DOTS:
			break
		if KitPolice.MAP_WORLD.has_point(Vector2(p.x, p.z)):
			_dots.multimesh.set_instance_transform(n, Transform3D(Basis.IDENTITY, KitPolice.table_point(p) + Vector3(0.0, 0.05, 0.0)))
			n += 1
	_dots.multimesh.visible_instance_count = n
