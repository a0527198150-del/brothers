class_name StationWings
extends Landmark
## Everything of the station beyond its old ground floor (StationBuilding makes that): the stair hall, the basement
## (power room, evidence store, heavy armory, more cells, shooting range), two upper storeys (commander's office,
## detectives, dispatch, interrogation with its mirror, lab, camera room, records; clinic, rest room, gym, changing
## rooms, drones), the roof with the helipad and the yard (kennel, parking, driving course). Same local frame as the
## station. Bought rooms stand boarded up and dusty until [method set_room] (partD, station upgrades); the
## others are dark and covered with sheets until [method set_restored] (mission 0.4).

const F0: float = 0.48
const CEIL0: float = 3.42
const B_Y: float = -3.4
const Y1: float = 4.72
const Y2: float = 8.32
const ROOF_Y: float = 11.82
const YARD_Y: float = 0.12
## Stairwell, the same on every storey; the way in is at its front side (+Z).
const WELL: Rect2 = Rect2(-3.5, -15.9, 3.3, 4.3)
const LANDING: float = 1.2
const STAIRS: Rect2 = Rect2(-5.9, -16.0, 5.8, 5.9)
const BRIEFING: Rect2 = Rect2(-5.9, -21.7, 5.8, 5.7)
const BACK: float = -21.7
const HX: float = 12.7
const HUT: Rect2 = Rect2(-3.6, -16.0, 3.5, 6.4)
const PAD: Rect2 = Rect2(-12.5, -9.3, 11.3, 8.6)
const PAD_H: float = 1.2
## Rooms of the shop (EconomySystem item ids) that this building shows -> [light zones, doors].
const ROOMS: Dictionary = {
	&"armory": [[&"armory"], []], &"armory_2": [[&"armory_2"], [&"armory_2"]], &"cells_1": [[], []], &"cells_2": [[&"cells_2"], [&"cells_2"]],
	&"garage": [[&"garage"], [&"garage_gate"]], &"shooting_range": [[&"range"], [&"range"]],
	&"interrogation_room": [[&"interrogation", &"observe"], [&"interrogation", &"observe"]], &"dispatch_room": [[&"dispatch"], [&"dispatch"]],
	&"gym": [[&"gym", &"changing"], [&"gym", &"changing"]], &"briefing_room": [[&"briefing"], [&"briefing"]], &"parking_1": [[], []], &"parking_2": [[], []],
	&"clinic": [[&"clinic"], [&"clinic"]], &"driving_track": [[], []], &"kennel": [[&"kennel"], [&"kennel"]], &"drone_room": [[&"drone"], [&"drone"]],
	&"forensic_lab_room": [[&"lab"], [&"lab"]], &"camera_room": [[&"camera"], [&"camera"]], &"helipad": [[], []],
}
## Light zones that come back when the power does, storey by storey (index = storey + 1).
const POWER: Array = [[&"b_hall", &"power", &"evidence"], [&"stairs_0"], [&"hall_1", &"office", &"detectives", &"archive"], [&"hall_2", &"rest"]]
## Desks and boards upstairs that open a screen: id -> the shop room they stand in (&"" = there after mission 0.4).
const TERMINALS: Dictionary[StringName, StringName] = {&"office": &"", &"trophies": &"", &"board": &"", &"rest": &"", &"lab": &"forensic_lab_room", &"briefing": &"briefing_room"}
const ROOM_SOUND_S: float = 11.0
const FLOORS: Array[int] = [-1, 0, 1, 2]
const PARKING_BASE: Array[Vector3] = [Vector3(6.5, YARD_Y, -28.0), Vector3(9.6, YARD_Y, -28.0), Vector3(12.7, YARD_Y, -28.0), Vector3(15.8, YARD_Y, -28.0)]

## Local transforms are the station's; y differs per storey.
const SPOTS: Dictionary[StringName, Vector3] = {
	&"stairs": Vector3(-4.6, F0, -11.2),
	&"briefing": Vector3(-3.0, F0, -17.4),
	&"briefing_door": Vector3(-4.7, F0, -14.8),
	&"basement": Vector3(-4.6, B_Y, -9.4),
	&"power_room": Vector3(-9.6, B_Y, -9.6),
	&"power_panel": Vector3(-11.5, B_Y, -9.8),
	&"evidence_store": Vector3(3.0, B_Y, -12.6),
	&"armory_2": Vector3(9.2, B_Y, -12.6),
	&"cells_2": Vector3(-8.0, B_Y, -15.0),
	&"range": Vector3(-5.4, B_Y, -17.4),
	&"range_line": Vector3(-3.1, B_Y, -18.1),
	&"floor_1": Vector3(-4.6, Y1, -9.0),
	&"office": Vector3(-8.8, Y1, -6.4),
	&"office_desk": Vector3(-10.0, Y1, -3.9),
	&"office_photo": Vector3(-6.4, Y1, -3.6),
	&"evidence_board": Vector3(0.6, Y1, -6.4),
	&"detectives": Vector3(-1.0, Y1, -6.2),
	&"dispatch": Vector3(8.0, Y1, -5.6),
	&"interrogation": Vector3(-10.6, Y1, -11.2),
	&"interrogation_chair": Vector3(-10.4, Y1, -14.6),
	&"observe": Vector3(-7.2, Y1, -13.0),
	&"archive": Vector3(-4.4, Y1, -17.6),
	&"lab": Vector3(3.0, Y1, -13.0),
	&"camera_room": Vector3(9.6, Y1, -12.4),
	&"camera_chair": Vector3(9.6, Y1, -17.6),
	&"floor_2": Vector3(-4.6, Y2, -9.0),
	&"clinic": Vector3(-8.0, Y2, -6.2),
	&"clinic_bed": Vector3(-9.8, Y2, -3.4),
	&"rest_room": Vector3(-1.0, Y2, -5.6),
	&"rest_bed": Vector3(-2.2, Y2, -3.2),
	&"changing": Vector3(8.0, Y2, -5.8),
	&"gym": Vector3(6.0, Y2, -12.4),
	&"drone_room": Vector3(-8.6, Y2, -13.0),
	&"roof": Vector3(4.0, ROOF_Y, -10.4),
	&"helipad": Vector3(-6.8, ROOF_Y, -10.4),
	&"yard": Vector3(0.0, YARD_Y, -26.0),
	&"garage_out": Vector3(6.5, YARD_Y, -24.2),
	&"kennel": Vector3(-9.0, YARD_Y, -31.8),
	&"track": Vector3(0.0, YARD_Y, -36.0),
	&"yard_gate": Vector3(0.0, YARD_Y, -58.6),
}

var restored: bool = false
var rooms_built: Dictionary[StringName, bool] = {}
var power_panel: Interactable
var _terminal_handler: Callable = Callable()


static func get_size() -> Vector2:
	return Vector2(44.0, 60.0)


static func get_height() -> float:
	return 13.0


static func get_spots() -> Dictionary[StringName, Vector3]:
	return SPOTS


static func get_spot_yaws() -> Dictionary[StringName, float]:
	return {&"power_room": PI * 0.5, &"power_panel": PI * 0.5, &"office_desk": 0.0, &"office_photo": -PI * 0.5, &"evidence_board": -PI * 0.5, &"range_line": -PI * 0.5, &"camera_chair": 0.0,
			&"interrogation_chair": PI, &"observe": PI * 0.5, &"rest_bed": 0.0}


static func get_ground_holes() -> Array[Rect2]:
	return LandmarksSouthQuarter.STATION_HOLES


## Camera poses for pictures (tools; local).
static func get_views() -> Dictionary[StringName, Array]:
	return {
		&"stairs": [Vector3(-4.9, F0 + 1.6, -10.7), Vector3(-1.6, F0 + 1.3, -15.0)],
		&"power": [Vector3(-6.6, B_Y + 1.65, -8.6), Vector3(-12.0, B_Y + 1.2, -11.0)],
		&"range": [Vector3(-7.4, B_Y + 1.75, -16.6), Vector3(4.0, B_Y + 1.1, -19.6)],
		&"evidence": [Vector3(0.7, B_Y + 1.65, -10.7), Vector3(5.0, B_Y + 1.0, -15.0)],
		&"armory_2": [Vector3(6.7, B_Y + 1.65, -10.7), Vector3(11.4, B_Y + 1.1, -15.2)],
		&"cells_2": [Vector3(-6.7, B_Y + 1.65, -15.4), Vector3(-11.6, B_Y + 1.1, -13.2)],
		&"office": [Vector3(-5.6, Y1 + 1.65, -7.0), Vector3(-11.4, Y1 + 0.9, -2.2)],
		&"honour": [Vector3(-9.8, Y1 + 1.65, -4.6), Vector3(-5.0, Y1 + 1.2, -4.9)],
		&"detectives": [Vector3(4.4, Y1 + 1.7, -1.0), Vector3(-3.2, Y1 + 1.0, -6.6)],
		&"dispatch": [Vector3(5.6, Y1 + 1.7, -7.0), Vector3(11.0, Y1 + 1.0, -1.6)],
		&"interrogation": [Vector3(-12.0, Y1 + 1.7, -10.7), Vector3(-9.4, Y1 + 1.0, -14.8)],
		&"lab": [Vector3(0.5, Y1 + 1.7, -10.7), Vector3(5.0, Y1 + 0.9, -19.6)],
		&"camera": [Vector3(12.0, Y1 + 1.8, -14.6), Vector3(8.8, Y1 + 1.2, -21.0)],
		&"clinic": [Vector3(-4.7, Y2 + 1.7, -7.0), Vector3(-11.6, Y2 + 0.8, -2.0)],
		&"rest": [Vector3(1.4, Y2 + 1.7, -7.0), Vector3(-2.6, Y2 + 0.8, -1.6)],
		&"gym": [Vector3(0.6, Y2 + 1.7, -10.8), Vector3(10.4, Y2 + 0.9, -20.0)],
		&"drone": [Vector3(-6.6, Y2 + 1.7, -10.8), Vector3(-10.6, Y2 + 0.9, -20.4)],
		&"briefing": [Vector3(-5.2, F0 + 1.65, -21.0), Vector3(-1.6, F0 + 1.2, -17.0)],
		&"garage": [Vector3(0.6, F0 + 1.7, -10.8), Vector3(10.0, F0 + 1.0, -20.0)],
		&"roof": [Vector3(11.6, ROOF_Y + 2.6, -20.6), Vector3(-5.0, ROOF_Y + 0.8, -6.0)],
		&"yard": [Vector3(6.0, 4.4, -57.0), Vector3(-5.0, 1.0, -34.0)],
		&"kennel": [Vector3(-5.4, 2.0, -36.6), Vector3(-9.6, 1.0, -28.6)],
	}


func _build_landmark() -> void:
	var k: InteriorKit = make_kit(61)
	k.facade = &"facade_brick_red"
	k.trim = &"trim_stone"
	_basement(k)
	_ground(k)
	_floor_1(k)
	_floor_2(k)
	_roof(k)
	_yard(k)


func _on_landmark_ready() -> void:
	power_panel = get_interactable(&"power_panel")
	for id: StringName in TERMINALS.keys():
		var item: Interactable = get_interactable(StringName("terminal_%s" % id))
		item.interaction_completed.connect(func(_actor: Node) -> void:
			if _terminal_handler.is_valid():
				_terminal_handler.call(id))
	for id: StringName in ROOMS.keys():
		set_room(id, bool(rooms_built.get(id, false)))
	set_restored(restored)
	var timer: Timer = Timer.new()
	timer.name = "RoomSounds"
	timer.wait_time = ROOM_SOUND_S
	timer.autostart = true
	timer.timeout.connect(_room_sounds)
	add_child(timer)


## A bought room is heard in the building: dull shots from the range, barking in the yard.
func _room_sounds() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(global_position) > 60.0:
		return
	if bool(rooms_built.get(&"shooting_range", false)) and randf() < 0.45:
		KitServices.play_at(self, "res://audio/sfx/range_shots.wav", to_global(Vector3(2.0, B_Y + 1.2, -18.8)), 26.0, -5.0)
	elif bool(rooms_built.get(&"kennel", false)) and randf() < 0.45:
		KitServices.play_at(self, "res://audio/sfx/dog_bark.wav", to_global(Vector3(-8.6, YARD_Y + 0.6, -28.0)), 45.0, -2.0)


# --- Switches ------------------------------------------------------------------------------------------------------

## Shows a room of the shop as finished (furniture, light, open door) or boarded up.
func set_room(id: StringName, is_open: bool) -> void:
	if not ROOMS.has(id):
		return
	rooms_built[id] = is_open
	if not is_dressed or kit == null:
		return
	kit.set_shown(StringName("before_%s" % id), not is_open)
	kit.set_shown(StringName("after_%s" % id), is_open)
	_refresh_terminals()
	for zone_id: StringName in ROOMS[id][0]:
		kit.lights.set_state(LandmarkLights.State.ON if is_open else LandmarkLights.State.OFF, zone_id)
	for door_id: StringName in ROOMS[id][1]:
		var d: LandmarkDoor = get_door(door_id)
		if d == null:
			continue
		if door_id == &"garage_gate":
			d.set_locked(not is_open)
		else:
			d.usable = is_open


## Desks that open a screen of the station (StationBuilding.connect_terminals).
func connect_terminals(handler: Callable) -> void:
	_terminal_handler = handler
	_refresh_terminals()


func _refresh_terminals() -> void:
	for id: StringName in TERMINALS.keys():
		var room: StringName = TERMINALS[id]
		var there: bool = restored if room == &"" else bool(rooms_built.get(room, false))
		get_interactable(StringName("terminal_%s" % id)).enabled = there and _terminal_handler.is_valid()


## Before mission 0.4 (false): no light, sheets over the furniture. After it: clean and lit.
func set_restored(value: bool) -> void:
	restored = value
	if not is_dressed or kit == null:
		return
	kit.set_shown(&"before_restore", not value)
	kit.set_shown(&"after_restore", value)
	_refresh_terminals()
	for s: int in POWER.size():
		set_floor_power(FLOORS[s], value)


## Light on one storey (-1 basement, 0 stairs, 1, 2): mission 0.4 switches them on one after the other.
func set_floor_power(storey: int, on: bool) -> void:
	if not is_dressed or kit == null or not FLOORS.has(storey):
		return
	for zone_id: StringName in POWER[FLOORS.find(storey)]:
		# Weak emergency lamps on the way down, so the fuse box can be found.
		var dark: LandmarkLights.State = LandmarkLights.State.DIM if zone_id in [&"power", &"b_hall", &"stairs_0"] else LandmarkLights.State.OFF
		kit.lights.set_state(LandmarkLights.State.ON if on else dark, zone_id)


## Parking places in the yard (4 at first, 10 and 20 after the extensions), local, nose out.
func get_parking_places() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for p: Vector3 in PARKING_BASE:
		out.append(Transform3D(Basis(Vector3.UP, PI), p))
	if bool(rooms_built.get(&"parking_1", false)):
		for q: int in 6:
			out.append(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(18.6, YARD_Y, -35.5 - 3.1 * float(q))))
	if bool(rooms_built.get(&"parking_2", false)):
		for q2: int in 10:
			out.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-18.6, YARD_Y, -25.5 - 3.1 * float(q2))))
	return out


# --- Shared pieces -------------------------------------------------------------------------------------------------

## Planks across a doorway one can look through but not pass, and a "closed" note. [param at]: floor middle.
func _boards(k: InteriorKit, at: Vector3, yaw: float, width: float = 1.2, id: StringName = &"") -> void:
	var before: Transform3D = k.frame
	var g: InteriorKit.Group = k.group
	k.group = InteriorKit.Group.FURNITURE
	k.frame = before * Transform3D(Basis(Vector3.UP, yaw), at)
	for q: int in 4:
		var tilt: float = [0.09, -0.12, 0.05, -0.07][q]
		k.box_xf(&"in_crate", Transform3D(Basis(Vector3.BACK, tilt), Vector3(0.0, 0.35 + 0.52 * float(q), 0.1)), Vector3(width + 0.42, 0.17, 0.035), Color(0.9, 0.86, 0.8))
	k.box(&"in_solid", Vector3(0.0, 1.38, 0.13), Vector3(0.6, 0.24, 0.01), Color(0.82, 0.8, 0.72))
	k.label("LM_ST_CLOSED", Vector3(0.0, 1.38, 0.137), 0.0, {"size": 0.085, "color": Color(0.35, 0.08, 0.06), "id": "closed_%s" % id})
	k.collide(Vector3(0.0, 1.1, 0.1), Vector3(width + 0.3, 2.2, 0.1), true)
	k.frame = before
	k.group = g


## Name plate over a door: [param side] +1 = readable from +Z.
func _plate(k: InteriorKit, key: String, at: Vector3, yaw: float) -> void:
	var b: Basis = Basis(Vector3.UP, yaw)
	k.group = InteriorKit.Group.FURNITURE
	k.box_xf(&"in_solid", Transform3D(b, at), Vector3(1.15, 0.2, 0.02), Color(0.1, 0.16, 0.27))
	k.label(key, at + b * Vector3(0.0, 0.0, 0.014) - Vector3(0.0, k.floor_y, 0.0), yaw, {"size": 0.095, "color": Color(0.92, 0.92, 0.88)})


func _stairs_up(k: InteriorKit, y_top: float, last: bool = false) -> void:
	k.stairs_u(WELL, 0.0, y_top, last, {"landing": LANDING})


## The wall between the stairwell and the passage beside it.
func _well_side(k: InteriorKit, wall: StringName) -> void:
	k.group = InteriorKit.Group.SHELL
	var h: float = k.clear_h
	k.box(wall, Vector3(WELL.position.x - 0.07, k.floor_y + h * 0.5, WELL.get_center().y), Vector3(0.14, h, WELL.size.y), Color.WHITE, true)
	k.group = InteriorKit.Group.FURNITURE


# --- Basement ------------------------------------------------------------------------------------------------------

func _basement(k: InteriorKit) -> void:
	k.begin_storey(-1, B_Y, 2.9, F0 - B_Y - 2.9)
	var plain: Dictionary = {"facade": &"", "day": 0.0}
	var hall: Dictionary = {"floor": &"in_floor_concrete", "wall": &"in_block_painted", "ceiling": &"in_concrete", "level": 0.55, "lamp": InteriorKit.LAMP_COLD}
	k.room(&"b_hall", Rect2(-5.9, -16.0, 18.6, 8.0), hall.merged(plain))
	k.replace_room(&"b_hall", [Rect2(-5.9, -16.0, 5.8, 8.0), Rect2(-0.1, -10.0, 12.8, 2.0)])
	k.room(&"power", Rect2(-HX, -12.0, 6.8, 4.0), {"floor": &"in_floor_concrete", "wall": &"in_block", "ceiling": &"in_concrete", "level": 0.6}.merged(plain))
	k.room(&"cells_2", Rect2(-HX, -16.0, 6.8, 4.0), {"floor": &"in_floor_concrete", "wall": &"in_plaster_grey", "ceiling": &"in_concrete", "level": 0.6}.merged(plain))
	k.room(&"evidence", Rect2(-0.1, -16.0, 6.1, 6.0), {"floor": &"in_floor_lino_green", "wall": &"in_block_painted", "ceiling": &"in_ceiling_old", "level": 0.6}.merged(plain))
	k.room(&"armory_2", Rect2(6.0, -16.0, 6.7, 6.0), {"floor": &"in_floor_concrete", "wall": &"in_block", "ceiling": &"in_concrete", "level": 0.75, "lamp": InteriorKit.LAMP_COLD}.merged(plain))
	k.room(&"range", Rect2(-HX, BACK, HX * 2.0, 5.7), {"floor": &"in_floor_concrete", "wall": &"in_block_painted", "ceiling": &"in_board", "level": 0.65, "lamp": InteriorKit.LAMP_COLD}.merged(plain))
	k.opening(&"door", Vector2(-5.9, -10.0), 1.15, {"id": &"power", "style": &"metal_green"})
	k.opening(&"door", Vector2(-5.9, -14.0), 1.15, {"id": &"cells_2", "style": &"bars", "start_open": true, "swing": -1})
	k.opening(&"door", Vector2(3.0, -10.0), 1.15, {"id": &"evidence", "style": &"mesh"})
	k.opening(&"door", Vector2(9.2, -10.0), 1.2, {"id": &"armory_2", "style": &"metal", "start_open": true, "swing": -1})
	k.opening(&"door", Vector2(-4.7, -16.0), 1.15, {"id": &"range", "style": &"metal", "start_open": true, "swing": -1})
	k.ceiling_hole(WELL)
	k.build_storey(B_Y)
	k.enter(&"b_hall")
	_stairs_up(k, F0)
	k.lamp(&"tube", Vector2(-4.6, -9.2), {"energy": 0.7})
	k.lamp(&"tube", Vector2(5.0, -9.0), {"energy": 0.7})
	k.lamp(&"tube", Vector2(10.6, -9.0), {"energy": 0.6})
	k.put_wall(&"extinguisher", &"front", -2.0)
	k.put(&"pipe", Vector3.ZERO, 0.0, {"r": 0.07, "color": Color(0.42, 0.18, 0.12), "points": PackedVector3Array([Vector3(-5.5, 2.7, -8.5), Vector3(12.2, 2.7, -8.5)])})
	k.put(&"pipe", Vector3.ZERO, 0.0, {"r": 0.05, "color": Color(0.3, 0.33, 0.35), "points": PackedVector3Array([Vector3(-5.5, 2.5, -8.45), Vector3(12.2, 2.5, -8.45)])})
	_plate(k, "LM_ST_POWER", Vector3(-5.8, B_Y + 2.45, -10.0), PI * 0.5)
	_plate(k, "LM_ST_EVIDENCE", Vector3(3.0, B_Y + 2.45, -9.9), 0.0)
	_plate(k, "LM_ST_ARMORY_2", Vector3(9.2, B_Y + 2.45, -9.9), 0.0)
	_plate(k, "LM_ST_RANGE", Vector3(-4.7, B_Y + 2.45, -15.9), 0.0)
	_plate(k, "LM_ST_CELLS", Vector3(-5.8, B_Y + 2.45, -14.0), PI * 0.5)
	# Power room: the fuse board of 0.4, boiler, generator, junk.
	k.enter(&"power")
	k.lamp(&"bulb", Vector2(-9.4, -10.0), {"energy": 0.6})
	k.put_wall(&"breaker_panel", &"left", -9.8, {"w": 1.4, "open": true, "live": true})
	k.put_wall(&"breaker_panel", &"left", -11.0, {"w": 0.7})
	k.put(&"boiler", Vector3(-8.0, 0.0, -11.1), 0.0, {"h": 2.0})
	k.put_wall(&"generator", &"front", -8.6, {"gap": 0.75})
	k.put(&"pipe", Vector3.ZERO, 0.0, {"r": 0.05, "color": Color(0.2, 0.21, 0.22), "points": PackedVector3Array([Vector3(-12.3, 2.0, -9.8), Vector3(-12.3, 2.7, -9.8), Vector3(-6.2, 2.7, -9.0)])})
	k.put_wall(&"shelf", &"back", -10.8, {"w": 2.2, "goods": &"tools", "metal": true, "h": 1.9})
	k.interact(&"power_panel", Vector3(-11.9, 1.3, -9.8), "LM_USE_POWER", {"enabled": false, "range": 1.9})
	# Evidence store.
	k.enter(&"evidence")
	k.lamp(&"tube", Vector2(3.0, -13.0), {"energy": 0.8})
	for z: float in [-12.0, -14.4]:
		k.put_wall(&"shelf", &"left", z, {"w": 2.1, "goods": &"evidence", "metal": true, "h": 2.3, "d": 0.5})
		k.put_wall(&"shelf", &"right", z, {"w": 2.1, "goods": &"evidence", "metal": true, "h": 2.3, "d": 0.5})
	k.put_wall(&"shelf", &"back", 3.0, {"w": 2.6, "goods": &"evidence", "metal": true, "h": 2.3, "d": 0.5})
	k.put(&"table", Vector3(3.0, 0.0, -13.6), PI * 0.5, {"w": 1.5, "d": 0.7, "metal": true})
	_basement_shop_rooms(k)


func _basement_shop_rooms(k: InteriorKit) -> void:
	k.enter(&"armory_2")
	k.lamp(&"tube", Vector2(9.3, -12.0), {"energy": 0.9})
	k.lamp(&"tube", Vector2(9.3, -14.4), {"energy": 0.9})
	k.begin_set(&"before_armory_2")
	_boards(k, Vector3(9.2, B_Y, -10.0), 0.0, 1.2, &"armory_2")
	k.put(&"boxes", Vector3(8.0, 0.0, -14.6), 0.2, {"n": 6})
	k.put(&"dust_sheet", Vector3(11.0, 0.0, -13.4), 0.0, {"w": 1.6, "d": 0.8, "h": 1.7})
	k.end_set()
	k.begin_set(&"after_armory_2", false)
	k.put_wall(&"gun_rack", &"back", 8.0, {"w": 2.2})
	k.put_wall(&"gun_rack", &"back", 10.8, {"w": 2.2})
	k.put_wall(&"gear_rack", &"right", -12.0, {"w": 2.0, "goods": &"vests"})
	k.put_wall(&"gear_rack", &"right", -14.4, {"w": 2.0, "goods": &"radio"})
	k.put_wall(&"lockers", &"left", -13.6, {"n": 5, "color": Color(0.16, 0.2, 0.24)})
	k.put(&"counter", Vector3(9.4, 0.0, -13.2), 0.0, {"w": 2.4, "color": Color(0.3, 0.33, 0.34)})
	k.put(&"crate", Vector3(11.6, 0.0, -10.9), 0.1, {"s": Vector3(0.9, 0.6, 0.6), "police": true, "cover": false})
	k.end_set()
	k.enter(&"cells_2")
	k.lamp(&"tube", Vector2(-7.6, -14.0), {"energy": 0.8, "yaw": PI * 0.5})
	k.begin_set(&"before_cells_2")
	_boards(k, Vector3(-5.9, B_Y, -14.0), PI * 0.5, 1.15, &"cells_2")
	k.put(&"boxes", Vector3(-10.4, 0.0, -14.0), 0.2, {"n": 6})
	k.put(&"dust_sheet", Vector3(-11.4, 0.0, -13.0), 0.3, {"w": 1.4, "d": 0.8, "h": 0.8})
	k.end_set()
	k.begin_set(&"after_cells_2", false)
	_cell_row(k, Vector3(-9.2, 0.0, -12.1), 1.94, 2, 3.1)
	k.end_set()
	k.enter(&"range")
	for x: float in [-9.0, -3.0, 3.0, 9.5]:
		k.lamp(&"tube", Vector2(x, -18.9), {"energy": 0.8, "yaw": PI * 0.5})
	k.begin_set(&"before_shooting_range")
	_boards(k, Vector3(-4.7, B_Y, -16.0), 0.0, 1.15, &"range")
	k.put(&"boxes", Vector3(-6.4, 0.0, -18.4), 0.2, {"n": 8})
	k.put(&"dust_sheet", Vector3(-1.4, 0.0, -19.0), 0.4, {"w": 2.2, "d": 1.0, "h": 0.9})
	k.put(&"tyres", Vector3(2.0, 0.0, -20.6), 0.0, {"n": 5})
	k.end_set()
	k.begin_set(&"after_shooting_range", false)
	k.put(&"range_booths", Vector3(-2.2, 0.0, -18.75), -PI * 0.5, {"n": 4, "w": 5.1})
	for q: int in 4:
		k.put(&"range_target", Vector3([11.3, 7.6, 11.3, 4.4][q], 0.0, -20.66 + 1.275 * float(q)), -PI * 0.5)
	k.group = InteriorKit.Group.SHELL
	k.box(&"in_rust", Vector3(12.2, B_Y + 1.3, -18.75), Vector3(0.3, 2.6, 5.1), Color(0.25, 0.23, 0.22), true)
	for l: int in 5:
		k.box(&"in_solid", Vector3(5.2, B_Y + 0.006, -21.3 + 1.275 * float(l)), Vector3(13.6, 0.008, 0.05), Color(0.75, 0.6, 0.12), false, false)
	k.group = InteriorKit.Group.FURNITURE
	k.put_wall(&"bench", &"back", -6.0, {"w": 1.8, "gap": 0.3})
	k.put_wall(&"lockers", &"left", -18.6, {"n": 5})
	k.put_wall(&"gun_rack", &"back", -9.4, {"w": 1.6})
	k.put_wall(&"notice_board", &"front", -7.6, {"w": 1.4, "h": 0.9})
	k.put(&"table", Vector3(-9.0, 0.0, -18.2), 0.0, {"w": 1.6, "d": 0.7})
	k.end_set()


## [param n] cells side by side along -Z from [param at] on, each [param w] wide and [param depth] deep (toward -X),
## behind bars along the line x = at.x.
func _cell_row(k: InteriorKit, at: Vector3, w: float, n: int, depth: float) -> void:
	# Bars along Z at x = at.x, cells to the west of it.
	var h: float = 2.5
	var len_z: float = w * float(n)
	for q: int in int(len_z / 0.15):
		k.box(&"in_metal", Vector3(at.x, k.floor_y + h * 0.5, at.z - 0.08 - 0.15 * float(q)), Vector3(0.04, h, 0.04), Color(0.2, 0.21, 0.22), false, false)
	for y: float in [0.1, 1.1, h]:
		k.box(&"in_metal", Vector3(at.x, k.floor_y + y, at.z - len_z * 0.5), Vector3(0.06, 0.05, len_z), Color(0.2, 0.21, 0.22), false, false)
	k.collide(Vector3(at.x, k.floor_y + h * 0.5, at.z - len_z * 0.5), Vector3(0.1, h, len_z), true)
	for c: int in n:
		var z: float = at.z - w * (float(c) + 0.5)
		if c > 0:
			k.box(&"in_plaster_grey", Vector3(at.x - depth * 0.5, k.floor_y + h * 0.5, at.z - w * float(c)), Vector3(depth, h, 0.12), Color.WHITE, true)
		k.box(&"in_concrete", Vector3(at.x - depth + 0.45, k.floor_y + 0.22, z), Vector3(0.7, 0.44, w - 0.3), Color.WHITE, true)
		k.box(&"in_metal", Vector3(at.x + 0.05, k.floor_y + 1.05, z - w * 0.25), Vector3(0.07, 0.2, 0.12), Color(0.45, 0.45, 0.46))


# --- Ground floor --------------------------------------------------------------------------------------------------

func _ground(k: InteriorKit) -> void:
	k.begin_storey(0, F0, CEIL0, Y1 - F0 - CEIL0)
	k.room(&"stairs_0", STAIRS, {"floor": &"in_floor_tile", "wall": &"in_wall_dado_green", "ceiling": &"in_ceiling_old", "level": 0.5, "day": 0.04, "facade": &"", "wall_t": 0.04})
	k.room(&"briefing", BRIEFING, {"wall_t": 0.04, "floor": &"in_floor_wood", "wall": &"in_wood_panel", "ceiling": &"in_ceiling_tile", "level": 0.75, "day": 0.0, "facade": &""})
	k.opening(&"gap", Vector2(-3.1, STAIRS.end.y), 1.3, {"h": 2.25})
	k.opening(&"door", Vector2(-4.7, -16.0), 1.15, {"id": &"briefing", "style": &"wood", "start_open": true, "swing": -1})
	k.floor_hole(WELL)
	k.ceiling_hole(WELL)
	k.build_storey(F0)
	k.enter(&"stairs_0")
	_stairs_up(k, Y1)
	_well_side(k, &"in_wall_dado_green")
	k.lamp(&"dome", Vector2(-4.6, -12.6), {"energy": 0.7})
	_plate(k, "LM_ST_BRIEFING", Vector3(-4.7, F0 + 2.5, -15.9), 0.0)
	k.put_wall(&"notice_board", &"left", -13.0, {"w": 1.2, "h": 0.8})
	k.enter(&"briefing")
	k.lamp(&"panel", Vector2(-3.0, -17.8), {"energy": 0.9})
	k.lamp(&"panel", Vector2(-3.0, -20.2), {"energy": 0.9})
	k.begin_set(&"before_briefing_room")
	_boards(k, Vector3(-4.7, F0, -16.0), 0.0, 1.15, &"briefing")
	k.put(&"dust_sheet", Vector3(-3.4, 0.0, -18.8), 0.2, {"w": 2.0, "d": 0.9, "h": 0.9})
	k.put(&"boxes", Vector3(-1.6, 0.0, -20.6), 0.2, {"n": 7})
	k.end_set()
	k.begin_set(&"after_briefing_room", false)
	k.put_wall(&"map_board", &"right", -18.8, {"w": 2.6, "h": 1.6, "lit": true})
	k.put_wall(&"whiteboard", &"back", -3.0, {"w": 2.4, "scribble": true})
	k.put(&"lectern", Vector3(-1.4, 0.0, -17.0), -PI * 0.5)
	k.interact(&"terminal_briefing", Vector3(-1.6, 1.1, -17.0), "LM_ST_USE_BRIEFING", {"enabled": false})
	for row: int in 3:
		for c: int in 3:
			k.put(&"chair", Vector3(-2.6 - 0.95 * float(row), 0.0, -17.7 - 1.0 * float(c)), PI * 0.5, {"metal": true, "color": Color(0.16, 0.24, 0.36)})
	k.put(&"flag", Vector3(-0.8, 0.0, -21.0))
	k.end_set()
	# Garage fittings and the first extension of the cells stand in the rooms of the old building.
	k.zone_only(&"garage", Rect2(0.1, BACK, HX - 0.1, 11.6), {"level": 0.75, "day": 0.15, "lamp": InteriorKit.LAMP_COLD})
	k.zone_only(&"cells", Rect2(-HX, BACK, 6.6, 11.6), {"level": 0.6, "day": 0.05})
	k.zone_only(&"armory", Rect2(9.25, -7.5, 3.45, 1.9), {"level": 0.7, "day": 0.05, "lamp": InteriorKit.LAMP_COLD})
	k.enter(&"armory")
	k.begin_set(&"after_armory", false)
	k.put_wall(&"gun_rack", &"right", -6.25, {"w": 1.1})
	k.put_wall(&"gear_rack", &"back", 10.1, {"w": 1.1, "goods": &"vests"})
	k.end_set()
	_lobby(k)
	k.enter(&"garage")
	k.door(&"garage_gate", Vector3(6.5, F0, -21.85), 0.0, 5.9, {"style": &"roller", "door_kind": LandmarkDoor.Kind.ROLLER, "h": 3.15, "locked": true, "pickable": false, "breachable": false, "opens_for_people": false, "outside": -1.0})
	k.begin_set(&"after_garage", false)
	k.put(&"car_lift", Vector3(6.5, 0.0, -14.8), 0.0, {"y": 0.2})
	k.put(&"engine_hoist", Vector3(2.0, 0.0, -17.6), 0.6)
	k.put_wall(&"shelf", &"left", -13.6, {"w": 3.0, "goods": &"tools", "metal": true, "h": 2.2, "d": 0.45})
	k.put_wall(&"desk", &"front", 11.0, {"w": 1.3, "computer": true, "papers": true, "color": Color(0.35, 0.37, 0.38)})
	k.put_wall(&"tool_board", &"left", -17.0, {"w": 1.8, "h": 1.0})
	k.put_wall(&"shelf", &"right", -17.2, {"w": 2.4, "goods": &"boxes", "metal": true, "h": 2.2, "d": 0.45})
	k.end_set()
	k.enter(&"cells")
	k.begin_set(&"after_cells_1", false)
	_cell_row(k, Vector3(-10.2, 0.0, -13.7), 2.2, 2, 2.45)
	k.end_set()


## What the lobby gets when the station is restored (the rest of it belongs to the old building).
func _lobby(k: InteriorKit) -> void:
	k.zone_only(&"lobby", Rect2(-4.9, -7.5, 9.8, 6.3), {"level": 0.62, "day": 0.3})
	k.enter(&"lobby")
	k.emblem(Vector3(0.0, F0 + 1.95, -7.485), 0.0, 1.0)
	k.begin_set(&"after_restore", false)
	k.put(&"flag", Vector3(1.6, 0.0, -7.1))
	k.put(&"plant", Vector3(4.4, 0.0, -1.7), 0.0, {"h": 1.5})
	k.put(&"plant", Vector3(-4.5, 0.0, -1.7), 0.4, {"h": 1.2})
	for q: int in 3:
		k.put(&"chair", Vector3(4.55, 0.0, -4.2 - 0.62 * float(q)), -PI * 0.5, {"metal": true, "color": Color(0.17, 0.25, 0.4)})
	k.put_wall(&"painting", &"right", -5.2, {"w": 1.0, "h": 0.7, "y": 1.75})
	k.put(&"rug", Vector3(0.0, 0.0, -2.2), 0.0, {"w": 2.6, "d": 1.4, "color": Color(0.12, 0.17, 0.27)})
	k.end_set()


# --- First floor ---------------------------------------------------------------------------------------------------

func _floor_1(k: InteriorKit) -> void:
	k.begin_storey(1, Y1, 3.0, Y2 - Y1 - 3.0)
	k.room(&"hall_1", Rect2(-HX, -16.0, HX * 2.0, 8.4), {"floor": &"in_floor_tile", "wall": &"in_wall_dado_blue", "ceiling": &"in_ceiling_tile", "level": 0.65, "day": 0.12, "facade": &""})
	k.replace_room(&"hall_1", [Rect2(-5.9, -16.0, 5.8, 6.0), Rect2(-HX, -10.0, HX * 2.0, 2.4)])
	k.room(&"office", Rect2(-HX, -7.6, 7.7, 7.3), {"floor": &"in_carpet_blue", "wall": &"in_wood_panel", "ceiling": &"in_ceiling", "level": 0.65, "day": 0.3, "lamp": InteriorKit.LAMP_WARM, "facade": &""})
	k.room(&"detectives", Rect2(-5.0, -7.6, 10.0, 7.3), {"floor": &"in_floor_wood", "wall": &"in_plaster_cream", "ceiling": &"in_ceiling_tile", "level": 0.7, "day": 0.3, "facade": &""})
	k.room(&"dispatch", Rect2(5.0, -7.6, 7.7, 7.3), {"floor": &"in_carpet_grey", "wall": &"in_plaster_blue", "ceiling": &"in_ceiling_tile", "level": 0.5, "day": 0.1, "lamp": InteriorKit.LAMP_COLD, "facade": &""})
	k.room(&"interrogation", Rect2(-HX, -16.0, 4.2, 6.0), {"floor": &"in_floor_lino", "wall": &"in_plaster_grey", "ceiling": &"in_ceiling", "level": 0.5, "day": 0.0, "lamp": InteriorKit.LAMP_COLD, "facade": &""})
	k.room(&"observe", Rect2(-8.5, -16.0, 2.6, 6.0), {"floor": &"in_carpet_grey", "wall": &"in_plaster_grey", "ceiling": &"in_ceiling", "level": 0.2, "day": 0.0, "facade": &""})
	k.room(&"archive", Rect2(-HX, BACK, 12.6, 5.7), {"floor": &"in_floor_lino_green", "wall": &"in_plaster_cream", "ceiling": &"in_ceiling_tile", "level": 0.6, "day": 0.0, "facade": &""})
	k.room(&"lab", Rect2(-0.1, BACK, 6.6, 11.7), {"floor": &"in_floor_tile", "wall": &"in_tile_white", "ceiling": &"in_ceiling_tile", "level": 0.95, "day": 0.0, "lamp": InteriorKit.LAMP_COLD, "facade": &""})
	k.room(&"camera", Rect2(6.5, BACK, 6.2, 11.7), {"floor": &"in_carpet_blue", "wall": &"in_plaster_blue", "ceiling": &"in_ceiling_tile", "level": 0.42, "day": 0.0, "lamp": InteriorKit.LAMP_COLD, "facade": &""})
	k.opening(&"door", Vector2(-8.8, -7.6), 1.15, {"id": &"office", "style": &"wood_dark"})
	k.opening(&"door", Vector2(-1.0, -7.6), 1.4, {"id": &"detectives", "style": &"glass"})
	k.opening(&"window", Vector2(2.2, -7.6), 2.2, {"sill": 1.0, "h": 1.3, "glass": &"in_glass_clear"})
	k.opening(&"door", Vector2(9.0, -7.6), 1.15, {"id": &"dispatch", "style": &"wood", "start_open": true})
	k.opening(&"door", Vector2(-10.6, -10.0), 1.15, {"id": &"interrogation", "style": &"metal", "start_open": true, "swing": -1})
	k.opening(&"door", Vector2(-7.2, -10.0), 1.1, {"id": &"observe", "style": &"wood", "start_open": true, "swing": -1})
	k.opening(&"window", Vector2(-8.5, -13.2), 2.4, {"sill": 0.95, "h": 1.2, "glass": &"in_glass_clear"})
	k.opening(&"door", Vector2(-4.7, -16.0), 1.15, {"id": &"archive", "style": &"wood"})
	k.opening(&"door", Vector2(3.0, -10.0), 1.15, {"id": &"lab", "style": &"wood_white", "start_open": true, "swing": -1})
	k.opening(&"door", Vector2(9.6, -10.0), 1.15, {"id": &"camera", "style": &"metal", "start_open": true, "swing": -1})
	k.floor_hole(WELL)
	k.ceiling_hole(WELL)
	k.build_storey(Y1)
	k.enter(&"hall_1")
	_stairs_up(k, Y2)
	_well_side(k, &"in_wall_dado_blue")
	for x: float in [-9.0, -4.6, 1.8, 8.0]:
		k.lamp(&"panel", Vector2(x, -8.8), {"energy": 0.75})
	for p: Array in [["LM_ST_OFFICE", -8.8, -7.7, PI], ["LM_ST_DETECTIVES", -1.0, -7.7, PI], ["LM_ST_DISPATCH", 9.0, -7.7, PI], ["LM_ST_INTERROGATION", -10.6, -9.9, 0.0],
			["LM_ST_OBSERVE", -7.2, -9.9, 0.0], ["LM_ST_LAB", 3.0, -9.9, 0.0], ["LM_ST_CAMERAS", 9.6, -9.9, 0.0], ["LM_ST_ARCHIVE", -4.7, -15.9, 0.0]]:
		_plate(k, str(p[0]), Vector3(float(p[1]), Y1 + 2.48, float(p[2])), float(p[3]))
	k.put_wall(&"portrait", &"back", 0.8, {"w": 0.5})
	k.put_wall(&"bench", &"back", 6.4, {"w": 1.6, "gap": 0.3})
	k.put(&"plant", Vector3(12.1, 0.0, -8.2), 0.0, {"h": 1.3})
	k.put_wall(&"extinguisher", &"back", 5.0)
	_office(k)
	_detectives(k)
	_floor_1_shop_rooms(k)


func _office(k: InteriorKit) -> void:
	k.enter(&"office")
	k.lamp(&"dome", Vector2(-9.0, -4.0), {"energy": 0.9})
	for x: float in [-10.9, -7.0]:
		k.put_wall(&"fake_window", &"front", x, {"w": 1.7, "h": 1.7, "curtains": Color(0.24, 0.3, 0.4)})
	k.put_wall(&"fake_window", &"left", -3.8, {"w": 1.7, "h": 1.7})
	# The wall of honour: father's photo, the medals, the cups.
	k.put_wall(&"portrait", &"right", -3.6, {"w": 0.62, "y": 1.72, "id": "father"})
	k.put_wall(&"nightstand", &"right", -3.6, {})
	k.begin_set(&"before_restore")
	k.put(&"dust_sheet", Vector3(-10.0, 0.0, -2.6), 0.0, {"w": 1.9, "d": 0.9, "h": 0.85})
	k.put(&"dust_sheet", Vector3(-6.0, 0.0, -5.8), PI * 0.5, {"w": 1.6, "d": 0.6, "h": 1.7})
	k.put(&"boxes", Vector3(-11.8, 0.0, -6.8), 0.3, {"n": 5})
	k.end_set()
	k.begin_set(&"after_restore", false)
	k.put(&"desk", Vector3(-10.0, 0.0, -2.2), PI, {"w": 1.9, "d": 0.85, "computer": true, "papers": true, "lamp": true, "phone": true, "chair": false, "color": Color(0.3, 0.16, 0.09)})
	k.put(&"office_chair", Vector3(-10.0, 0.0, -1.35), PI, {"color": Color(0.09, 0.08, 0.08)})
	k.interact(&"terminal_office", Vector3(-10.0, 1.0, -2.6), "LM_ST_USE_OFFICE", {"enabled": false})
	k.interact(&"terminal_trophies", Vector3(-5.6, 1.2, -5.9), "LM_ST_USE_TROPHIES", {"enabled": false, "range": 1.5})
	for x2: float in [-10.6, -9.4]:
		k.put(&"chair", Vector3(x2, 0.0, -4.7), 0.0, {"color": Color(0.2, 0.26, 0.38)})
	k.put_wall(&"trophy_case", &"right", -5.9, {"w": 1.7, "goods": &"medals"})
	k.put_wall(&"shelf", &"back", -11.2, {"w": 2.2, "goods": &"books", "h": 2.1})
	k.put(&"flag", Vector3(-12.0, 0.0, -1.2))
	k.put(&"rug", Vector3(-9.4, 0.0, -4.0), 0.0, {"w": 3.4, "d": 2.4, "color": Color(0.34, 0.1, 0.09)})
	k.put_wall(&"map_board", &"back", -6.6, {"w": 1.7, "h": 1.2})
	k.end_set()


func _detectives(k: InteriorKit) -> void:
	k.enter(&"detectives")
	k.lamp(&"panel", Vector2(-2.6, -4.0), {"energy": 0.85})
	k.lamp(&"panel", Vector2(2.6, -4.0), {"energy": 0.85})
	for x: float in [-3.4, 3.4]:
		k.put_wall(&"fake_window", &"front", x, {"w": 1.7, "h": 1.7, "blind": 0.35})
	# The evidence board of the big cases has a wall of its own.
	k.put_wall(&"notice_board", &"left", -4.6, {"w": 3.2, "h": 1.5, "y": 1.6, "strings": true, "papers": 14})
	k.interact(&"terminal_board", Vector3(-4.6, 1.4, -4.6), "LM_ST_USE_BOARD", {"enabled": false})
	k.begin_set(&"before_restore")
	k.put(&"dust_sheet", Vector3(1.0, 0.0, -3.4), 0.0, {"w": 1.8, "d": 0.9, "h": 0.85})
	k.put(&"dust_sheet", Vector3(3.6, 0.0, -5.2), PI * 0.5, {"w": 1.8, "d": 0.9, "h": 0.85})
	k.put(&"boxes", Vector3(-1.8, 0.0, -1.2), 0.3, {"n": 6})
	k.end_set()
	k.begin_set(&"after_restore", false)
	for p: Vector3 in [Vector3(0.2, 0.0, -2.2), Vector3(3.2, 0.0, -2.2), Vector3(3.2, 0.0, -5.2)]:
		k.put(&"desk", p, PI, {"w": 1.5, "computer": true, "papers": true, "phone": p.x < 1.0, "lamp": p.z < -3.0})
	k.put_wall(&"filing", &"right", -6.8, {"n": 2})
	k.put_wall(&"whiteboard", &"right", -4.0, {"w": 1.8, "scribble": true})
	k.put_wall(&"sofa", &"front", -1.2, {"w": 1.7, "color": Color(0.24, 0.27, 0.22), "gap": 0.2})
	k.put(&"plant", Vector3(-4.4, 0.0, -1.0), 0.0, {"h": 1.2})
	k.end_set()


func _floor_1_shop_rooms(k: InteriorKit) -> void:
	k.enter(&"dispatch")
	k.lamp(&"panel", Vector2(8.8, -2.6), {"energy": 0.6})
	k.lamp(&"panel", Vector2(8.8, -5.6), {"energy": 0.6})
	for x: float in [7.0, 10.9]:
		k.put_wall(&"fake_window", &"front", x, {"w": 1.6, "h": 1.5, "blind": 0.8})
	k.begin_set(&"before_dispatch_room")
	_boards(k, Vector3(9.0, Y1, -7.6), PI, 1.15, &"dispatch")
	k.put(&"dust_sheet", Vector3(8.0, 0.0, -4.0), 0.3, {"w": 2.4, "d": 1.0, "h": 0.9})
	k.put(&"boxes", Vector3(11.4, 0.0, -2.0), 0.2, {"n": 8})
	k.end_set()
	k.begin_set(&"after_dispatch_room", false)
	k.put_wall(&"screens", &"right", -4.0, {"cols": 3, "rows": 2, "y": 1.75, "on": true, "size": Vector2(1.05, 0.62)})
	k.put_wall(&"map_board", &"left", -4.0, {"w": 3.0, "h": 1.8, "lit": true})
	for z: float in [-2.4, -5.4]:
		k.put(&"desk", Vector3(10.6, 0.0, z), -PI * 0.5, {"w": 1.9, "computer": true, "phone": true, "lamp": true, "papers": true, "color": Color(0.26, 0.29, 0.32)})
	k.put(&"radio_base", Vector3(7.2, 0.0, -1.3), PI, {"w": 1.8})
	k.end_set()
	k.enter(&"interrogation")
	k.lamp(&"pendant", Vector2(-10.6, -13.2), {"energy": 0.9, "drop": 0.8, "color": InteriorKit.LAMP_COLD})
	k.begin_set(&"before_interrogation_room")
	_boards(k, Vector3(-10.6, Y1, -10.0), 0.0, 1.15, &"interrogation")
	_boards(k, Vector3(-7.2, Y1, -10.0), 0.0, 1.1, &"observe")
	k.put(&"dust_sheet", Vector3(-10.6, 0.0, -13.2), 0.0, {"w": 1.6, "d": 0.9, "h": 0.8})
	k.put(&"boxes", Vector3(-11.8, 0.0, -15.0), 0.2, {"n": 4})
	k.end_set()
	k.begin_set(&"after_interrogation_room", false)
	k.put(&"table", Vector3(-10.6, 0.0, -13.2), 0.0, {"w": 1.5, "d": 0.8, "metal": true})
	k.put(&"chair", Vector3(-10.6, 0.0, -12.3), PI, {"metal": true})
	k.put(&"chair", Vector3(-10.6, 0.0, -14.1), 0.0, {"metal": true})
	k.put_wall(&"wall_clock", &"left", -13.2)
	# From this side the window is a mirror (a face that looks only this way).
	k.quad(&"in_mirror", Vector3(-8.575, Y1 + 0.95, -14.4), Vector3(-8.575, Y1 + 0.95, -12.0), Vector3(-8.575, Y1 + 2.15, -12.0), Vector3(-8.575, Y1 + 2.15, -14.4), Vector3.LEFT)
	k.enter(&"observe")
	k.put(&"table", Vector3(-7.9, 0.0, -13.2), PI * 0.5, {"w": 2.0, "d": 0.6})
	k.put(&"stool", Vector3(-7.0, 0.0, -12.6))
	k.put(&"stool", Vector3(-7.0, 0.0, -13.8))
	k.put_wall(&"filing", &"back", -7.2, {"n": 2})
	k.end_set()
	k.enter(&"observe")
	k.lamp(&"dome", Vector2(-7.2, -13.0), {"energy": 0.3})
	_archive_lab_camera(k)


func _archive_lab_camera(k: InteriorKit) -> void:
	k.enter(&"archive")
	k.lamp(&"panel", Vector2(-3.0, -18.8), {"energy": 0.8})
	k.lamp(&"panel", Vector2(-8.6, -18.8), {"energy": 0.8})
	for x: float in [-11.4, -9.2, -7.0]:
		k.put_wall(&"shelf", &"back", x, {"w": 2.0, "goods": &"files", "metal": true, "h": 2.3})
		k.put_wall(&"shelf", &"front", x, {"w": 2.0, "goods": &"files", "metal": true, "h": 2.3})
	k.put(&"table", Vector3(-2.8, 0.0, -19.6), 0.0, {"w": 2.4, "d": 1.1, "chairs": 6})
	k.put_wall(&"whiteboard", &"right", -18.8, {"w": 2.0})
	k.enter(&"lab")
	for z: float in [-13.0, -16.0, -19.4]:
		k.lamp(&"panel", Vector2(3.2, z), {"energy": 0.9})
	k.begin_set(&"before_forensic_lab_room")
	_boards(k, Vector3(3.0, Y1, -10.0), 0.0, 1.15, &"lab")
	k.put(&"dust_sheet", Vector3(3.2, 0.0, -15.0), 0.1, {"w": 2.6, "d": 1.0, "h": 0.95})
	k.put(&"dust_sheet", Vector3(5.4, 0.0, -18.4), PI * 0.5, {"w": 1.6, "d": 0.7, "h": 1.8})
	k.put(&"boxes", Vector3(1.0, 0.0, -19.8), 0.3, {"n": 7})
	k.end_set()
	k.begin_set(&"after_forensic_lab_room", false)
	k.put(&"lab_bench", Vector3(3.2, 0.0, -14.8), 0.0, {"w": 3.0})
	k.put(&"lab_bench", Vector3(3.2, 0.0, -18.0), 0.0, {"w": 3.0})
	k.interact(&"terminal_lab", Vector3(3.2, 1.0, -14.8), "LM_ST_USE_LAB", {"enabled": false})
	k.put_wall(&"medicine_cabinet", &"left", -13.6, {})
	k.put_wall(&"shelf", &"left", -16.4, {"w": 2.4, "goods": &"bottles", "metal": true, "h": 2.0})
	k.put_wall(&"desk", &"right", -13.0, {"w": 1.6, "computer": true, "papers": true, "color": Color(0.7, 0.71, 0.7)})
	k.put_wall(&"fridge", &"right", -15.4, {})
	k.put_wall(&"kitchen", &"back", 3.2, {"w": 3.6, "color": Color(0.72, 0.74, 0.74), "sink": true})
	k.put_wall(&"screens", &"right", -18.4, {"cols": 2, "rows": 1, "y": 1.6, "on": true})
	k.end_set()
	k.enter(&"camera")
	for z2: float in [-13.0, -17.0]:
		k.lamp(&"panel", Vector2(9.6, z2), {"energy": 0.45})
	k.begin_set(&"before_camera_room")
	_boards(k, Vector3(9.6, Y1, -10.0), 0.0, 1.15, &"camera")
	k.put(&"dust_sheet", Vector3(9.6, 0.0, -17.0), 0.0, {"w": 2.8, "d": 1.0, "h": 0.9})
	k.put(&"boxes", Vector3(7.6, 0.0, -20.4), 0.2, {"n": 9})
	k.end_set()
	k.begin_set(&"after_camera_room", false)
	k.put_wall(&"screens", &"back", 9.6, {"cols": 3, "rows": 3, "y": 1.7, "on": true, "size": Vector2(1.45, 0.82)})
	k.put(&"counter", Vector3(9.6, 0.0, -19.3), 0.0, {"w": 4.0, "h": 0.8, "d": 0.8, "color": Color(0.16, 0.18, 0.2)})
	k.put(&"office_chair", Vector3(9.6, 0.0, -18.3), PI, {"color": Color(0.07, 0.07, 0.08)})
	k.interact(&"camera_seat", Vector3(9.6, 0.9, -18.3), "STATION_PROMPT_MONITORS", {"range": 1.6, "group": &"camera_wall_seats"})
	k.put_wall(&"servers", &"left", -13.6, {"n": 4, "on": true})
	k.put_wall(&"desk", &"right", -13.4, {"w": 1.7, "computer": true, "phone": true, "color": Color(0.24, 0.26, 0.28)})
	k.end_set()


# --- Second floor --------------------------------------------------------------------------------------------------

func _floor_2(k: InteriorKit) -> void:
	k.begin_storey(2, Y2, 2.95, ROOF_Y - Y2 - 2.95)
	k.room(&"hall_2", Rect2(-HX, -16.0, HX * 2.0, 8.4), {"floor": &"in_floor_lino_green", "wall": &"in_wall_dado_green", "ceiling": &"in_ceiling_old", "level": 0.6, "day": 0.12, "facade": &""})
	k.replace_room(&"hall_2", [Rect2(-5.9, -16.0, 5.8, 6.0), Rect2(-HX, -10.0, HX * 2.0, 2.4)])
	k.room(&"clinic", Rect2(-HX, -7.6, 8.7, 7.3), {"floor": &"in_floor_tile", "wall": &"in_tile_green", "ceiling": &"in_ceiling_tile", "level": 0.9, "day": 0.3, "facade": &""})
	k.room(&"rest", Rect2(-4.0, -7.6, 6.0, 7.3), {"floor": &"in_floor_wood", "wall": &"in_wallpaper_blue", "ceiling": &"in_ceiling", "level": 0.5, "day": 0.3, "lamp": InteriorKit.LAMP_WARM, "facade": &""})
	k.room(&"changing", Rect2(2.0, -7.6, 10.7, 7.3), {"floor": &"in_floor_red_tile", "wall": &"in_tile_white", "ceiling": &"in_ceiling_tile", "level": 0.8, "day": 0.25, "facade": &""})
	k.room(&"gym", Rect2(-0.1, BACK, 12.8, 11.7), {"floor": &"in_floor_sport", "wall": &"in_block_painted", "ceiling": &"in_ceiling_tile", "level": 0.85, "day": 0.0, "lamp": InteriorKit.LAMP_COLD, "facade": &""})
	k.room(&"drone", Rect2(-HX, BACK, 6.8, 11.7), {"floor": &"in_floor_concrete", "wall": &"in_plaster_grey", "ceiling": &"in_ceiling_tile", "level": 0.75, "day": 0.0, "lamp": InteriorKit.LAMP_COLD, "facade": &""})
	k.replace_room(&"drone", [Rect2(-HX, BACK, 6.8, 11.7), Rect2(-5.9, BACK, 5.8, 5.7)])
	k.opening(&"door", Vector2(-8.0, -7.6), 1.4, {"id": &"clinic", "style": &"wood_white", "start_open": true, "swing": 1})
	k.opening(&"door", Vector2(-1.0, -7.6), 1.1, {"id": &"rest", "style": &"wood"})
	k.opening(&"door", Vector2(8.0, -7.6), 1.15, {"id": &"changing", "style": &"wood", "start_open": true})
	k.opening(&"door", Vector2(6.0, -10.0), 1.8, {"id": &"gym", "style": &"metal_green", "start_open": true, "swing": -1})
	k.opening(&"door", Vector2(-5.9, -13.0), 1.15, {"id": &"drone", "style": &"metal", "start_open": true, "swing": -1})
	k.floor_hole(WELL)
	k.ceiling_hole(WELL)
	k.build_storey(Y2)
	k.enter(&"hall_2")
	_stairs_up(k, ROOF_Y)
	_well_side(k, &"in_wall_dado_green")
	for x: float in [-9.0, -4.6, 1.8, 8.0]:
		k.lamp(&"tube", Vector2(x, -8.8), {"energy": 0.7})
	for p: Array in [["LM_ST_CLINIC", Vector3(-8.0, 0, -7.7), PI], ["LM_ST_REST", Vector3(-1.0, 0, -7.7), PI], ["LM_ST_CHANGING", Vector3(8.0, 0, -7.7), PI], ["LM_ST_GYM", Vector3(6.0, 0, -9.9), 0.0], ["LM_ST_DRONES", Vector3(-5.8, 0, -13.0), PI * 0.5]]:
		_plate(k, str(p[0]), (p[1] as Vector3) + Vector3(0.0, Y2 + 2.48, 0.0), float(p[2]))
	k.put_wall(&"bench", &"back", 1.6, {"w": 1.6, "gap": 0.3})
	k.put_wall(&"lockers", &"back", 10.4, {"n": 4})
	k.enter(&"rest")
	k.lamp(&"dome", Vector2(-1.0, -4.0), {"energy": 0.7})
	k.put_wall(&"fake_window", &"front", -1.0, {"w": 1.7, "h": 1.6, "curtains": Color(0.3, 0.34, 0.42)})
	k.begin_set(&"before_restore")
	k.put(&"dust_sheet", Vector3(-2.8, 0.0, -3.2), PI * 0.5, {"w": 2.0, "d": 1.0, "h": 1.5})
	k.put(&"boxes", Vector3(0.8, 0.0, -2.0), 0.2, {"n": 5})
	k.end_set()
	k.begin_set(&"after_restore", false)
	k.put_wall(&"bunk_bed", &"front", -3.35)
	k.put_wall(&"bunk_bed", &"back", -3.35)
	k.interact(&"terminal_rest", Vector3(-3.0, 0.9, -2.4), "LM_ST_USE_REST", {"enabled": false})
	k.put_wall(&"sofa", &"right", -3.4, {"w": 1.9, "color": Color(0.22, 0.3, 0.26)})
	k.put(&"round_table", Vector3(0.3, 0.0, -3.4), 0.0, {"r": 0.4})
	k.put_wall(&"tv", &"back", 1.2, {"on": true})
	k.put(&"rug", Vector3(-0.6, 0.0, -3.6), 0.0, {"w": 2.0, "d": 1.6, "color": Color(0.28, 0.2, 0.14)})
	k.end_set()
	_floor_2_shop_rooms(k)


func _floor_2_shop_rooms(k: InteriorKit) -> void:
	k.enter(&"clinic")
	for x: float in [-10.6, -6.4]:
		k.lamp(&"panel", Vector2(x, -4.0), {"energy": 0.9})
		k.put_wall(&"fake_window", &"front", x, {"w": 1.7, "h": 1.5, "blind": 0.4})
	k.begin_set(&"before_clinic")
	_boards(k, Vector3(-8.0, Y2, -7.6), PI, 1.4, &"clinic")
	k.put(&"dust_sheet", Vector3(-9.6, 0.0, -3.2), PI * 0.5, {"w": 2.0, "d": 0.9, "h": 0.9})
	k.put(&"boxes", Vector3(-5.6, 0.0, -2.2), 0.2, {"n": 6})
	k.end_set()
	k.begin_set(&"after_clinic", false)
	for q: int in 3:
		k.put_wall(&"clinic_bed", &"front", -11.4 + 2.3 * float(q))
	for q2: int in 2:
		k.put(&"folding_screen", Vector3(-10.25 + 2.3 * float(q2), 0.0, -1.7), PI * 0.5, {"w": 1.7})
	k.put_wall(&"medicine_cabinet", &"left", -5.2, {})
	k.put_wall(&"desk", &"back", -11.2, {"w": 1.4, "computer": true, "papers": true, "color": Color(0.7, 0.72, 0.7)})
	k.put_wall(&"washbasin", &"back", -5.2)
	k.put_wall(&"medicine_cabinet", &"right", -4.4, {})
	k.end_set()
	k.enter(&"changing")
	for x2: float in [4.8, 9.8]:
		k.lamp(&"panel", Vector2(x2, -4.0), {"energy": 0.85})
	k.put_wall(&"fake_window", &"front", 5.0, {"w": 1.7, "h": 1.4, "blind": 0.7})
	k.put_wall(&"fake_window", &"front", 10.4, {"w": 1.7, "h": 1.4})
	k.begin_set(&"before_gym")
	_boards(k, Vector3(8.0, Y2, -7.6), PI, 1.15, &"changing")
	_boards(k, Vector3(6.0, Y2, -10.0), 0.0, 1.8, &"gym")
	k.put(&"boxes", Vector3(6.4, 0.0, -3.4), 0.2, {"n": 8})
	k.put(&"dust_sheet", Vector3(10.6, 0.0, -3.0), 0.2, {"w": 2.0, "d": 0.8, "h": 1.0})
	k.enter(&"gym")
	k.put(&"dust_sheet", Vector3(4.0, 0.0, -14.4), 0.4, {"w": 2.2, "d": 1.2, "h": 1.1})
	k.put(&"dust_sheet", Vector3(8.6, 0.0, -17.6), -0.3, {"w": 1.8, "d": 1.0, "h": 1.4})
	k.put(&"boxes", Vector3(2.0, 0.0, -19.4), 0.2, {"n": 8})
	k.end_set()
	k.begin_set(&"after_gym", false)
	k.enter(&"changing")
	k.put_wall(&"lockers", &"left", -4.0, {"n": 9, "color": Color(0.17, 0.27, 0.4)})
	k.put(&"bench", Vector3(4.2, 0.0, -4.0), PI * 0.5, {"w": 3.4})
	k.put_wall(&"kitchen", &"right", -3.6, {"w": 3.4, "color": Color(0.5, 0.52, 0.46), "sink": true, "stove": true, "fridge": true})
	k.put(&"round_table", Vector3(9.4, 0.0, -3.4), 0.0, {"r": 0.6})
	for a: int in 4:
		var an: float = TAU * float(a) / 4.0 + 0.3
		k.put(&"chair", Vector3(9.4 + cos(an), 0.0, -3.4 + sin(an)), atan2(-cos(an), -sin(an)), {"metal": true})
	k.enter(&"gym")
	k.put(&"gym_mat", Vector3(3.0, 0.0, -18.6))
	k.put(&"gym_mat", Vector3(5.1, 0.0, -18.6))
	k.put(&"weight_bench", Vector3(9.0, 0.0, -13.0))
	k.put(&"weight_bench", Vector3(11.0, 0.0, -13.0))
	k.put_wall(&"dumbbell_rack", &"right", -15.6)
	k.put(&"treadmill", Vector3(11.0, 0.0, -18.2), -PI * 0.5)
	k.put(&"treadmill", Vector3(11.0, 0.0, -19.8), -PI * 0.5)
	k.put(&"punching_bag", Vector3(2.0, 0.0, -13.4))
	k.put(&"punching_bag", Vector3(3.8, 0.0, -13.4))
	k.put_wall(&"wall_bars", &"back", 4.0, {"w": 2.8})
	k.put_wall(&"wall_bars", &"back", 7.0, {"w": 2.8})
	k.end_set()
	for x3: float in [3.2, 9.2]:
		for z: float in [-13.4, -18.4]:
			k.lamp(&"panel", Vector2(x3, z), {"energy": 0.9})
	k.enter(&"drone")
	for p: Vector2 in [Vector2(-9.4, -12.6), Vector2(-9.4, -18.6), Vector2(-3.4, -18.6)]:
		k.lamp(&"tube", p, {"energy": 0.85})
	k.begin_set(&"before_drone_room")
	_boards(k, Vector3(-5.9, Y2, -13.0), PI * 0.5, 1.15, &"drone")
	k.put(&"dust_sheet", Vector3(-9.8, 0.0, -14.6), 0.3, {"w": 2.4, "d": 1.0, "h": 0.9})
	k.put(&"boxes", Vector3(-11.6, 0.0, -19.6), 0.2, {"n": 8})
	k.end_set()
	k.begin_set(&"after_drone_room", false)
	k.put(&"drone_stand", Vector3(-9.4, 0.0, -15.4))
	k.put(&"drone_stand", Vector3(-9.4, 0.0, -18.8))
	k.put_wall(&"workbench", &"left", -13.6, {"w": 2.6, "tools": true})
	k.put_wall(&"shelf", &"left", -18.0, {"w": 2.6, "goods": &"boxes", "metal": true, "h": 2.2})
	k.put_wall(&"desk", &"back", -3.4, {"w": 2.0, "computer": true, "papers": true, "color": Color(0.25, 0.28, 0.3)})
	k.put_wall(&"screens", &"back", -3.4, {"cols": 2, "rows": 1, "y": 1.75, "on": true, "size": Vector2(1.0, 0.58)})
	k.put_wall(&"servers", &"right", -19.4, {"n": 2, "on": true})
	k.end_set()


# --- Roof and yard -------------------------------------------------------------------------------------------------

func _roof(k: InteriorKit) -> void:
	k.begin_storey(3, ROOF_Y, 2.4, 0.25)
	k.room(&"roof_hut", HUT, {"floor": &"in_floor_concrete", "wall": &"in_plaster_old", "ceiling": &"in_ceiling_old", "level": 0.35, "day": 0.15, "facade": &"facade_brick_red", "wall_t": 0.1})
	k.floor_hole(WELL)
	k.opening(&"door", Vector2(HUT.end.x, -10.4), 1.1, {"id": &"roof", "style": &"metal_rust"})
	k.build_storey(ROOF_Y)
	k.enter(&"roof_hut")
	k.lamp(&"bulb", Vector2(-1.8, -10.4), {"energy": 0.5, "drop": 0.3})
	k.rail(Vector3(WELL.get_center().x + 0.06, ROOF_Y, WELL.end.y + 0.03), Vector3(WELL.end.x, ROOF_Y, WELL.end.y + 0.03))
	k.enter_outside(ROOF_Y, 3)
	k.roof(HUT, ROOF_Y + 2.65, {"parapet": 0.0})
	# The roof itself with the parapets of the old building (its own mesh; here only the walking surface and collision).
	var whole: Rect2 = Rect2(-13.0, -22.0, 26.0, 22.0)
	k.roof(whole, ROOF_Y, {"parapet": 0.0, "holes": [HUT]})
	for w: Array in [[Vector3(0.0, 0.5, -0.15), Vector3(26.0, 1.0, 0.3)], [Vector3(0.0, 0.5, -21.85), Vector3(26.0, 1.0, 0.3)], [Vector3(-12.85, 0.5, -11.0), Vector3(0.3, 1.0, 22.0)], [Vector3(12.85, 0.5, -11.0), Vector3(0.3, 1.0, 22.0)]]:
		k.collide((w[0] as Vector3) + Vector3(0.0, ROOF_Y, 0.0), w[1] as Vector3)
	k.put(&"roof_vent", Vector3(6.0, 0.0, -17.6), 0.0, {"kind": &"box"})
	k.put(&"roof_vent", Vector3(10.6, 0.0, -5.0))
	k.put(&"roof_vent", Vector3(-9.0, 0.0, -18.6), 0.0, {"kind": &"box"})
	k.put(&"dish", Vector3(4.6, 0.0, -4.0), 0.4, {"r": 0.6})
	k.cover(Vector3(4.0, 0.0, -1.0), Vector3.BACK)
	k.begin_set(&"after_helipad", false)
	k.deck(PAD, ROOF_Y + PAD_H, {"top": &"in_concrete", "edge": Color(0.7, 0.55, 0.1)})
	k.group = InteriorKit.Group.DETAIL
	var c: Vector3 = Vector3(PAD.get_center().x, ROOF_Y + PAD_H + 0.012, PAD.get_center().y)
	for q: int in 28:
		var a: float = TAU * (float(q) + 0.5) / 28.0
		k.box_xf(&"paint_yellow", Transform3D(Basis(Vector3.UP, -a), c + Vector3(cos(a) * 3.6, 0.0, sin(a) * 3.6)), Vector3(0.22, 0.012, 0.83))
	for sx: float in [-0.9, 0.9]:
		k.box(&"paint_white", c + Vector3(sx, 0.0, 0.0), Vector3(0.4, 0.012, 3.4), Color.WHITE, false, false)
	k.box(&"paint_white", c, Vector3(1.8, 0.012, 0.4), Color.WHITE, false, false)
	for ex: float in [PAD.position.x + 0.3, PAD.end.x - 0.3]:
		for ez: float in [PAD.position.y + 0.3, PAD.end.y - 0.3]:
			k.ball(&"lamp_glow_green", Vector3(ex, c.y + 0.1, ez), Vector3(0.1, 0.1, 0.1), Color.WHITE, 4, 7)
	for px: int in 4:
		for pz: int in 3:
			k.box(&"metal_dark", Vector3(PAD.position.x + 0.6 + 3.36 * float(px), ROOF_Y + PAD_H * 0.5 - 0.1, PAD.position.y + 0.6 + 3.7 * float(pz)), Vector3(0.18, PAD_H - 0.2, 0.18))
	k.group = InteriorKit.Group.FURNITURE
	k.enter_outside(ROOF_Y, 3)
	k.stairs(Vector2(PAD.end.x + 2.0, -4.6), PI * 0.5, 1.4, PAD_H, 2.0, {"style": &"open", "rails": &"both"})
	k.end_set()


func _yard(k: InteriorKit) -> void:
	k.enter_outside(YARD_Y)
	k.ground_slab(Rect2(-21.95, -59.95, 43.9, 37.9), &"asphalt", [] as Array[Rect2], YARD_Y, false)
	# Ramp from the garage floor down to the yard.
	k.group = InteriorKit.Group.OUTER
	var rise: float = F0 - YARD_Y
	var angle: float = atan2(rise, 2.6)
	k.box_xf(&"in_concrete", Transform3D(Basis(Vector3.RIGHT, -angle), Vector3(6.5, YARD_Y + rise * 0.5 - 0.1, -23.3)), Vector3(6.4, 0.2, 2.63), Color.WHITE, true)
	k.group = InteriorKit.Group.FURNITURE
	k.put(&"parking", Vector3(11.15, 0.0, -28.0), PI, {"n": 4, "w": 3.1, "d": 5.4, "stops": false})
	k.put(&"yard_lamp", Vector3(1.6, 0.0, -22.0), PI, {"h": 3.7})
	k.put(&"yard_lamp", Vector3(11.4, 0.0, -22.0), PI, {"h": 3.7})
	k.put(&"dumpster", Vector3(-2.6, 0.0, -22.0), PI)
	k.put(&"meter_box", Vector3(-9.6, 0.0, -22.0), PI)
	# Fence round the yard, an opening to Street 3.
	k.put(&"fence", Vector3(-21.8, 0.0, -59.8), 0.0, {"w": 17.0, "h": 2.4, "barbed": true})
	k.put(&"fence", Vector3(4.8, 0.0, -59.8), 0.0, {"w": 17.0, "h": 2.4, "barbed": true})
	k.put(&"fence", Vector3(-21.8, 0.0, -22.4), PI * 0.5, {"w": 37.4, "h": 2.4, "barbed": true})
	k.put(&"fence", Vector3(21.8, 0.0, -22.4), PI * 0.5, {"w": 37.4, "h": 2.4, "barbed": true})
	for sx: float in [-4.6, 4.6]:
		k.box(&"trim_stone", Vector3(sx, YARD_Y + 1.35, -59.8), Vector3(0.6, 2.7, 0.6), Color.WHITE, true)
		k.ball(&"lamp_glow", Vector3(sx, YARD_Y + 2.95, -59.8), Vector3(0.2, 0.22, 0.2), Color.WHITE, 5, 8)
	k.put(&"tree", Vector3(-19.6, 0.0, -57.0), 0.0, {"h": 6.0})
	k.put(&"tree", Vector3(19.6, 0.0, -57.0), 0.0, {"h": 6.0})
	k.begin_set(&"after_parking_1", false)
	k.put(&"parking", Vector3(18.6, 0.0, -43.25), -PI * 0.5, {"n": 6, "w": 3.1, "d": 5.4})
	k.end_set()
	k.begin_set(&"after_parking_2", false)
	k.put(&"parking", Vector3(-18.6, 0.0, -39.45), PI * 0.5, {"n": 10, "w": 3.1, "d": 5.4})
	k.end_set()
	k.begin_set(&"before_parking_2")
	k.put(&"tyres", Vector3(-19.6, 0.0, -34.0), 0.0, {"n": 4})
	k.put(&"pallet", Vector3(-18.4, 0.0, -44.0), 0.3, {"goods": &"none"})
	k.put(&"crates", Vector3(-19.4, 0.0, -50.0), 0.2, {"nx": 2, "nz": 1, "ny": 1})
	k.end_set()
	k.begin_set(&"after_driving_track", false)
	for q: int in 7:
		k.put(&"cone", Vector3(-10.0 + 3.3 * float(q), 0.0, -46.0 + 1.6 * float(q % 2)))
	for q2: int in 10:
		var a: float = TAU * float(q2) / 10.0
		k.put(&"tyres", Vector3(cos(a) * 12.0, 0.0, -46.0 + sin(a) * 8.6), a, {"n": 2})
	k.end_set()
	_kennel(k)


func _kennel(k: InteriorKit) -> void:
	k.begin_set(&"before_kennel")
	k.put(&"boxes", Vector3(-10.6, 0.0, -26.0), 0.3, {"n": 5})
	k.put(&"tarp", Vector3(-7.4, 0.0, -26.4), 0.2, {"w": 2.6, "d": 1.6, "h": 1.1})
	k.end_set()
	k.zone_only(&"kennel", Rect2(-13.0, -30.0, 9.0, 5.0), {"level": 0.6, "day": 0.5, "lamp": InteriorKit.LAMP_WARM})
	k.begin_set(&"after_kennel", false)
	# A low brick house with four runs in front, a roof over both.
	k.group = InteriorKit.Group.OUTER
	k.box(&"in_brick", Vector3(-8.5, YARD_Y + 1.2, -25.6), Vector3(8.6, 2.4, 0.2), Color.WHITE, true)
	for sx: float in [-12.8, -4.2]:
		k.box(&"in_brick", Vector3(sx, YARD_Y + 1.2, -26.9), Vector3(0.2, 2.4, 2.6), Color.WHITE, true)
	k.box(&"in_brick", Vector3(-8.5, YARD_Y + 1.7, -28.1), Vector3(8.6, 1.4, 0.2), Color.WHITE, true)
	k.box_xf(&"in_corrugated", Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(-8.5, YARD_Y + 2.62, -27.6)), Vector3(9.4, 0.06, 5.0), Color(0.6, 0.35, 0.28), false)
	k.group = InteriorKit.Group.FURNITURE
	for q: int in 5:
		var x: float = -12.8 + 2.15 * float(q)
		k.put(&"fence", Vector3(x, 0.0, -28.1), PI * 0.5, {"w": 2.6, "h": 2.0})
		if q < 4:
			k.box(&"in_wood", Vector3(x + 1.07, YARD_Y + 0.12, -26.6), Vector3(1.3, 0.24, 0.8), Color(0.42, 0.3, 0.19))
			k.box(&"in_fabric", Vector3(x + 1.07, YARD_Y + 0.27, -26.6), Vector3(1.1, 0.08, 0.6), Color(0.35, 0.36, 0.42))
			k.cyl(&"in_metal", Vector3(x + 0.6, YARD_Y, -30.0), 0.13, 0.07, Color(0.6, 0.62, 0.63), 10, 0.16)
	k.put(&"fence", Vector3(-12.8, 0.0, -30.7), 0.0, {"w": 3.2, "h": 2.0})
	k.put(&"fence", Vector3(-8.0, 0.0, -30.7), 0.0, {"w": 3.8, "h": 2.0})
	k.door(&"kennel", Vector3(-8.8, YARD_Y, -30.7), 0.0, 1.5, {"style": &"mesh", "h": 1.95, "outside": -1.0, "door_kind": LandmarkDoor.Kind.HINGED})
	k.sign_board("LM_ST_KENNEL", Vector2(2.4, 0.4), Vector3(-6.0, YARD_Y + 2.25, -30.75), PI, {"bg": Color(0.1, 0.16, 0.27), "night": 0.5})
	k.end_set()
