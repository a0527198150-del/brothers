class_name StationBuilding
extends Node3D
## The enterable police station of the South Quarter (corner of Street 4 and Liberty Avenue). Outside: the
## red-brick building of PoliceStationBuilder (arched entrance, sign, emblem) with the doorway left open.
## Inside, the ground floor (local frame of PoliceStationBuilder: front at z = 0 facing +Z, x across):
##   front:  staff room (west) | lobby with the front counter, Shalom's dispatch desk with the radio set and
##           the monitor corner (3 × 3 screens + chair) | locker room with the barred armory (weapons locker)
##   middle: corridor across the building
##   back:   holding cells (two cells) | stair hall and briefing room | garage with the roller door to the yard
##           (stuck shut until Buddy's garage is bought)
## The stair hall leads to everything else, which is [member wings] (StationWings: basement, two upper storeys, roof,
## yard); it is made on a worker thread right after the station, its door stays shut until then.
## Chapter 0 is run-down ([member run_down]): dim lights, dead tubes, peeling paint, boxes. [method set_run_down]
## brightens it later. Everything is built in code from the world kit; collision is simple boxes on the world
## layer. The monitor corner opens the UI wall through StationMonitorSeat (the scene decides how).

signal monitor_seat_used(unlocked: bool)
## Basement, upper storeys, roof and yard are there (stair hall door opens).
signal wings_ready()
## A room of the shop was opened or closed (also before the wings are ready).
signal room_changed(room_id: StringName, built: bool)

const WIDTH: float = PoliceStationBuilder.WIDTH
const DEPTH: float = PoliceStationBuilder.DEPTH
const FLOOR_Y: float = StationMaterials.FLOOR_Y
const CEIL_Y: float = 3.9
const WALL_T: float = 0.2
const OUTER_T: float = 0.3
## Inner face of the front wall (the entrance recess is 0.9 m deep, the wall 0.3 m).
const FRONT_IN: float = -1.2
const DOOR_TOP: float = FLOOR_Y + 2.25
const ENTRANCE_HALF_W: float = PoliceStationBuilder.ENTRANCE_W * 0.5
## z of the walls between the front rooms / corridor / back rooms.
const FRONT_ROOMS_BACK_Z: float = -7.6
const BACK_ROOMS_FRONT_Z: float = -10.0
const LOBBY_HALF_W: float = 5.0
const CELLS_EAST_X: float = -6.0
const GARAGE_WEST_X: float = 0.0
const ARMORY_FRONT_Z: float = -5.6
const ARMORY_WEST_X: float = 9.2
const CELL_BARS_Z: float = -18.2
const CELL_SPLIT_X: float = -9.4
const GARAGE_DOOR_X0: float = 3.5
const GARAGE_DOOR_X1: float = 9.5
const GARAGE_DOOR_H: float = 3.2
## Monitor corner: 3 × 3 screens on the lobby's west wall, the chair in front of them.
const SCREEN_SIZE: Vector2 = Vector2(0.68, 0.42)
const SCREEN_GAP: float = 0.06
const SCREENS_CENTER: Vector3 = Vector3(-LOBBY_HALF_W + 0.17, FLOOR_Y + 1.78, -6.0)
const MONITOR_CHAIR_POS: Vector3 = Vector3(-3.65, FLOOR_Y, -6.0)
const MONITOR_SEAT_RANGE_M: float = 1.7
const LOCKER_RANGE_M: float = 1.9
## Interior lights (run-down / restored energy) and their range.
const LIGHT_COLOR: Color = Color(0.92, 0.96, 0.86)
const LIGHT_ENERGY_RUN_DOWN: float = 0.55
const LIGHT_ENERGY_RESTORED: float = 1.25
const LIGHT_RANGE_M: float = 7.5
## Share of the rooms' normal light while the station is run-down.
const RUN_DOWN_LEVEL: float = 0.5
const LABEL_FONT_SIZE: int = 44
## Mission after which the station is clean and lit.
const RESTORED_AFTER: StringName = &"m_0_4"
const SIGN_NIGHT_ENERGY: float = 1.3
const SIGN_DAY_ENERGY: float = 0.1
## Time per frame for the wings' meshes.
const DRESS_BUDGET_US: int = 2500
const LABEL_PIXEL_SIZE: float = 0.006

## Room and spot ids (local positions below). The mission director maps its location ids onto these.
const ROOM_LOBBY: StringName = &"lobby"
const ROOM_STAFF: StringName = &"staff_room"
const ROOM_LOCKERS: StringName = &"locker_room"
const ROOM_ARMORY: StringName = &"armory"
const ROOM_CORRIDOR: StringName = &"corridor"
const ROOM_CELLS: StringName = &"cells"
const ROOM_BRIEFING: StringName = &"briefing_room"
const ROOM_GARAGE: StringName = &"garage"
## The fuse box room of mission 0.4, in the basement (a spot of StationWings; more of them in StationWings.SPOTS).
const ROOM_POWER: StringName = &"power_room"
const ROOM_POINTS: Dictionary[StringName, Vector3] = {
	&"lobby": Vector3(1.2, FLOOR_Y, -2.6),
	&"staff_room": Vector3(-8.6, FLOOR_Y, -2.6),
	&"locker_room": Vector3(7.6, FLOOR_Y, -3.2),
	&"armory": Vector3(10.6, FLOOR_Y, -6.5),
	&"corridor": Vector3(0.0, FLOOR_Y, -8.8),
	&"cells": Vector3(-9.4, FLOOR_Y, -15.6),
	&"briefing_room": Vector3(-3.0, FLOOR_Y, -9.0),
	&"garage": Vector3(4.6, FLOOR_Y, -14.0),
}
const SPOT_PLAYER_START: StringName = &"player_start"
const SPOT_RAFI: StringName = &"rafi"
const SPOT_MEIR: StringName = &"meir"
const SPOT_BUDDY: StringName = &"buddy"
const SPOT_SHALOM: StringName = &"shalom"
const SPOTS: Dictionary[StringName, Vector3] = {
	&"player_start": Vector3(1.6, FLOOR_Y, -1.9),
	&"rafi": Vector3(1.6, FLOOR_Y, -3.5),
	&"meir": Vector3(-10.4, FLOOR_Y, -3.0),
	&"buddy": Vector3(8.2, FLOOR_Y, -15.6),
	&"shalom": Vector3(-1.5, FLOOR_Y, -7.0),
}

## Chapter 0 look (dim, dead tubes, boxes, peeling paint). Use set_run_down() after _ready.
@export var run_down: bool = true
## The monitor corner is connected (mission 0.4 hands it out). Use set_monitors_unlocked() after _ready.
@export var monitors_unlocked: bool = false
## Make the wings on a worker thread (off: with the station, in one go).
@export var threaded_wings: bool = true

var collision: StaticBody3D
var exterior: Node3D
var monitor_seat: Interactable
var weapons_locker: Interactable
var wings: StationWings
## Rooms of the shop that are built (EconomySystem item ids of the kind "room").
var rooms_built: Dictionary[StringName, bool] = {}
var lights: Array[OmniLight3D] = []
## Light zones and materials of the ground floor (ids: StationMesh.ZONES).
var room_lights: LandmarkLights
var _clutter: MeshInstance3D
var _tubes_dead: MeshInstance3D
var _tubes_extra_lit: MeshInstance3D
var _screens_off: MeshInstance3D
var _screens_on: MeshInstance3D
var _offline_label: Label3D
## Planks on the windows while the station is run-down.
var _window_boards: MeshInstance3D
## Stair hall door and roller door of the old building, there until the wings bring the working ones.
var _shut: Node3D
var _terminal_handler: Callable = Callable()
var _wings_task: int = -1
var _wings_up: bool = false
var _built: bool = false


func _ready() -> void:
	build()
	_connect_progress()


func _process(_delta: float) -> void:
	if wings == null or _wings_up:
		set_process(false)
		return
	if _wings_task >= 0:
		if not WorkerThreadPool.is_task_completed(_wings_task):
			return
		WorkerThreadPool.wait_for_task_completion(_wings_task)
		_wings_task = -1
		add_child(wings)
	if wings.dress_step(DRESS_BUDGET_US):
		_on_wings_built()


func _exit_tree() -> void:
	if _wings_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_wings_task)
		_wings_task = -1
		wings.free()
		wings = null


## Builds the station once (exterior, interior, collision, lights, interaction points).
func build() -> void:
	if _built:
		return
	_built = true
	collision = StaticBody3D.new()
	collision.name = "Collision"
	collision.collision_layer = Constants.PHYSICS_LAYER_WORLD
	collision.collision_mask = 0
	add_child(collision)
	room_lights = StationMesh.make_lights()
	exterior = PoliceStationBuilder.build("Exterior", true, StationWings.WELL,
			Rect2(GARAGE_DOOR_X0, 0.0, GARAGE_DOOR_X1 - GARAGE_DOOR_X0, FLOOR_Y + GARAGE_DOOR_H))
	add_child(exterior)
	var shell: StationMesh = StationMesh.new()
	var props: StationMesh = StationMesh.new()
	var clutter: StationMesh = StationMesh.new()
	_build_shell(shell)
	_build_walls(shell)
	_build_lobby(props)
	_build_staff_room(props)
	_build_locker_room(props)
	_build_cells(props)
	_build_garage(props)
	_build_clutter(clutter)
	add_child(shell.to_instance("Interior", room_lights))
	add_child(props.to_instance("Furniture", room_lights))
	_clutter = clutter.to_instance("Clutter", room_lights, false)
	add_child(_clutter)
	(get_node(^"Interior") as MeshInstance3D).visibility_range_end = 75.0
	(get_node(^"Furniture") as MeshInstance3D).visibility_range_end = 45.0
	_clutter.visibility_range_end = 45.0
	_build_lights()
	_build_screens()
	_build_interaction_points()
	_build_labels()
	_build_window_boards()
	_build_shut_doors()
	wings = StationWings.new()
	wings.name = "Wings"
	wings.dress_later = true
	set_run_down(run_down)
	set_monitors_unlocked(monitors_unlocked)
	if threaded_wings:
		_wings_task = WorkerThreadPool.add_task(wings.build, false, "station wings")
	else:
		finish_wings()


## Run-down chapter-0 look (true) or restored (false): light energy, dead tubes, clutter, paint wear.
func set_run_down(enabled: bool) -> void:
	run_down = enabled
	if not _built:
		return
	var wear: float = StationMaterials.WEAR_RUN_DOWN if enabled else 0.2
	for key: StringName in [&"in_wall_dado_green", &"in_ceiling_old", &"in_floor_checker"]:
		room_lights.materials.set_parameter(key, &"wear", wear)
	_light_ground_floor(not enabled)
	_clutter.visible = enabled
	_window_boards.visible = enabled
	set_sign_lit(not enabled)
	if wings != null:
		wings.set_restored(not enabled)


## The name over the entrance is lit at night (it comes back in mission 0.4).
func set_sign_lit(lit: bool) -> void:
	var quad: MeshInstance3D = get_node_or_null(^"Exterior/StationSign") as MeshInstance3D
	if quad == null:
		return
	var mat: ShaderMaterial = quad.material_override as ShaderMaterial
	mat.set_shader_parameter(&"night_energy", SIGN_NIGHT_ENERGY if lit else 0.0)
	mat.set_shader_parameter(&"day_energy", SIGN_DAY_ENERGY if lit else 0.0)


## Light on one storey for the steps of mission 0.4: -1 basement, 0 ground floor (and the stairs), 1, 2.
func set_floor_power(storey: int, on: bool) -> void:
	if storey == 0:
		_light_ground_floor(on)
	if wings != null:
		wings.set_floor_power(storey, on)


func _light_ground_floor(full: bool) -> void:
	for light: OmniLight3D in lights:
		light.light_energy = LIGHT_ENERGY_RESTORED if full else LIGHT_ENERGY_RUN_DOWN
	for id: StringName in StationMesh.ZONES.keys():
		room_lights.set_levels(id, float(StationMesh.ZONES[id][1]) * (1.0 if full else RUN_DOWN_LEVEL))
	_tubes_dead.visible = not full
	_tubes_extra_lit.visible = full


## A room of the shop (EconomySystem ids: armory, shooting_range, clinic, helipad...) is finished: furniture, light,
## open door; false = boarded up and dusty again. Ids of other places (sub-stations) are only remembered; "youth_club"
## renovates the club when that landmark is there.
func set_room_built(room_id: StringName, built: bool) -> void:
	var known: bool = rooms_built.has(room_id)
	if known and rooms_built[room_id] == built:
		return
	if not known and not built:
		rooms_built[room_id] = false
		return
	rooms_built[room_id] = built
	if wings != null:
		wings.set_room(room_id, built)
	if room_id == &"youth_club" and is_inside_tree():
		var manager: LandmarkManager = LandmarkManager.find(get_tree())
		if manager != null and manager.has_landmark(&"youth_club"):
			manager.set_state(&"youth_club", &"set:renovated", built)
			manager.set_state(&"youth_club", &"set:old", not built)
	room_changed.emit(room_id, built)


func is_room_built(room_id: StringName) -> bool:
	return bool(rooms_built.get(room_id, false))


## Places for police cars in the yard, world, nose toward the way out: 4, with the bigger car park 10 and 20.
func get_parking_places() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	if wings == null:
		return out
	for xf: Transform3D in wings.get_parking_places():
		out.append(global_transform * xf)
	return out


## The fuse box in the basement (switched off until a mission enables it); null while the wings are not ready.
func get_power_panel() -> Interactable:
	return wings.power_panel if wings != null and _wings_up else null


## The big chair in the camera room (rank 12): sits down at the same wall of screens.
func is_camera_seat(item: Interactable) -> bool:
	return _wings_up and item != null and item == wings.get_interactable(&"camera_seat")


func are_wings_ready() -> bool:
	return _wings_up


## Finishes the wings now (missions that start in the basement, tests).
func finish_wings() -> void:
	if wings == null or _wings_up:
		return
	if _wings_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_wings_task)
		_wings_task = -1
	if wings.get_parent() == null:
		add_child(wings)
	wings.dress_step(0)
	_on_wings_built()


## Chairs and desks upstairs that open the same screens as the counters downstairs (office, lab, briefing, rest,
## board, trophies, cameras): [param handler] gets the id when he presses E there. Without a handler they are off.
func connect_terminals(handler: Callable) -> void:
	_terminal_handler = handler
	if _wings_up:
		wings.connect_terminals(handler)


## The monitor corner is connected (screens glow, chair prompt "sit") or not (dark screens, "not connected").
func set_monitors_unlocked(unlocked: bool) -> void:
	monitors_unlocked = unlocked
	if not _built:
		return
	_screens_on.visible = unlocked
	_screens_off.visible = not unlocked
	_offline_label.visible = not unlocked
	monitor_seat.prompt_key = "STATION_PROMPT_MONITORS" if unlocked else "STATION_PROMPT_MONITORS_OFFLINE"


## Local x / z rectangles where the ground of the lot is open: the basement (same format as Landmark).
static func get_ground_holes() -> Array[Rect2]:
	return LandmarksSouthQuarter.STATION_HOLES


## World position of a room point (see ROOM_POINTS and StationWings.SPOTS); Vector3.ZERO for an unknown id.
func get_room_point(room_id: StringName) -> Vector3:
	if ROOM_POINTS.has(room_id):
		return to_global(ROOM_POINTS[room_id])
	return to_global(StationWings.SPOTS[room_id]) if StationWings.SPOTS.has(room_id) else Vector3.ZERO


## Every room id of get_room_point(), all storeys.
static func get_room_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	out.append_array(ROOM_POINTS.keys())
	for id: StringName in StationWings.SPOTS.keys():
		if not out.has(id):
			out.append(id)
	return out


## World position of a person spot (see SPOTS); Vector3.ZERO for an unknown id.
func get_spot(spot_id: StringName) -> Vector3:
	if not SPOTS.has(spot_id):
		return Vector3.ZERO
	return to_global(SPOTS[spot_id])


## Where the officer starts a new game: in the lobby, facing Rafi (who stands toward the counter).
func get_player_start() -> Transform3D:
	var from: Vector3 = get_spot(SPOT_PLAYER_START)
	var to: Vector3 = get_spot(SPOT_RAFI)
	var dir: Vector3 = (to - from) * Vector3(1.0, 0.0, 1.0)
	var yaw: float = atan2(-dir.x, -dir.z)
	return Transform3D(Basis(Vector3.UP, yaw), from)


## World rectangle (x0, z0, x1, z1) the station covers, for clearing a building plot.
func get_footprint_world() -> Rect2:
	var a: Vector3 = to_global(Vector3(-WIDTH * 0.5, 0.0, 0.0))
	var b: Vector3 = to_global(Vector3(WIDTH * 0.5, 0.0, -DEPTH))
	return Rect2(Vector2(minf(a.x, b.x), minf(a.z, b.z)), Vector2(absf(a.x - b.x), absf(a.z - b.z)))


## Pose of a camera that shows the lobby from the entrance (screenshots, tests).
func get_lobby_view() -> Dictionary:
	return {"from": to_global(Vector3(4.3, FLOOR_Y + 1.7, -1.45)), "to": to_global(Vector3(-2.8, FLOOR_Y + 1.15, -6.4))}


## Pose of a camera behind the monitor chair, looking at the screens.
func get_monitor_view() -> Dictionary:
	return {"from": to_global(Vector3(-0.9, FLOOR_Y + 1.7, -4.4)), "to": to_global(SCREENS_CENTER + Vector3(0.0, -0.3, -0.25))}


## Pose of a camera on the street in front of the station.
func get_exterior_view() -> Dictionary:
	return {"from": to_global(Vector3(-9.0, 1.7, 14.0)), "to": to_global(Vector3(1.5, 4.2, -2.0))}


# --- Building ------------------------------------------------------------------------------------------

func _box(mb: StationMesh, key: StringName, center: Vector3, size: Vector3, solid: bool = false,
		color: Color = Color.WHITE) -> void:
	mb.add_box(key, Transform3D(Basis.IDENTITY, center), size, color, false)
	if solid:
		_collide(center, size)


func _collide(center: Vector3, size: Vector3, basis: Basis = Basis.IDENTITY) -> void:
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.shape = shape
	cs.transform = Transform3D(basis, center)
	collision.add_child(cs)


## A wall along X at [param z] from x0 to x1 with door gaps (Vector2(x_from, x_to)); lintels over the gaps.
func _wall_x(mb: StationMesh, z: float, x0: float, x1: float, gaps: Array[Vector2], thick: float,
		key: StringName = &"st_wall", top: float = CEIL_Y) -> void:
	var cursor: float = x0
	var h: float = top - FLOOR_Y
	var cy: float = FLOOR_Y + h * 0.5
	for gap: Vector2 in gaps:
		if gap.x > cursor:
			_box(mb, key, Vector3((cursor + gap.x) * 0.5, cy, z), Vector3(gap.x - cursor, h, thick), true)
		var lintel_h: float = top - DOOR_TOP
		if lintel_h > 0.01:
			_box(mb, key, Vector3((gap.x + gap.y) * 0.5, DOOR_TOP + lintel_h * 0.5, z), Vector3(gap.y - gap.x, lintel_h, thick))
		cursor = gap.y
	if x1 > cursor:
		_box(mb, key, Vector3((cursor + x1) * 0.5, cy, z), Vector3(x1 - cursor, h, thick), true)


## A wall along Z at [param x] from z0 (front, larger) to z1 (back) with door gaps (Vector2(z_from, z_to)).
func _wall_z(mb: StationMesh, x: float, z0: float, z1: float, gaps: Array[Vector2], thick: float,
		key: StringName = &"st_wall") -> void:
	var cursor: float = z0
	var h: float = CEIL_Y - FLOOR_Y
	var cy: float = FLOOR_Y + h * 0.5
	for gap: Vector2 in gaps:
		if gap.x < cursor:
			_box(mb, key, Vector3(x, cy, (cursor + gap.x) * 0.5), Vector3(thick, h, cursor - gap.x), true)
		var lintel_h: float = CEIL_Y - DOOR_TOP
		_box(mb, key, Vector3(x, DOOR_TOP + lintel_h * 0.5, (gap.x + gap.y) * 0.5), Vector3(thick, lintel_h, gap.x - gap.y))
		cursor = gap.y
	if z1 < cursor:
		_box(mb, key, Vector3(x, cy, (cursor + z1) * 0.5), Vector3(thick, h, cursor - z1), true)


func _build_shell(mb: StationMesh) -> void:
	var hw: float = WIDTH * 0.5
	# Floors: tiles in the front rooms and the corridor, concrete in the garage and the cells (the stair hall has its own).
	_floor(mb, &"st_floor", -hw, FRONT_IN, -LOBBY_HALF_W, FRONT_ROOMS_BACK_Z)
	_floor(mb, &"st_floor", -LOBBY_HALF_W, FRONT_IN, LOBBY_HALF_W, FRONT_ROOMS_BACK_Z)
	_floor(mb, &"st_floor", LOBBY_HALF_W, FRONT_IN, hw, FRONT_ROOMS_BACK_Z)
	_floor(mb, &"st_floor", -hw, FRONT_ROOMS_BACK_Z, hw, BACK_ROOMS_FRONT_Z)
	_floor(mb, &"st_concrete", -hw, BACK_ROOMS_FRONT_Z, CELLS_EAST_X, -DEPTH)
	_floor(mb, &"st_concrete", GARAGE_WEST_X, BACK_ROOMS_FRONT_Z, hw, -DEPTH)
	# Solid floor (entrance recess included) round the stairwell, and the ramp over the front steps.
	for r: Rect2 in InteriorKit.cut_rect(Rect2(-hw, -DEPTH, WIDTH, DEPTH), [StationWings.WELL] as Array[Rect2]):
		_collide(Vector3(r.get_center().x, FLOOR_Y * 0.5, r.get_center().y), Vector3(r.size.x, FLOOR_Y, r.size.y))
	var rise: float = FLOOR_Y - StreetKit.CURB_HEIGHT
	var run: float = 1.35
	var slope: float = atan2(rise, run)
	var ramp_basis: Basis = Basis(Vector3.RIGHT, slope)
	var top_center: Vector3 = Vector3(0.0, StreetKit.CURB_HEIGHT + rise * 0.5, run * 0.5)
	_collide(top_center - ramp_basis.y * 0.1, Vector3(PoliceStationBuilder.ENTRANCE_W + 2.2, 0.2, sqrt(rise * rise + run * run) + 0.1), ramp_basis)
	# Ceiling slab, one piece per room (casts the sun's shadow over the rooms; the stair hall has a hole).
	for id: StringName in StationMesh.ZONES.keys():
		var holes: Array[Rect2] = []
		if id == &"stairs":
			holes.append(StationWings.STAIRS)
			holes.append(StationWings.BRIEFING)
		var inside: Rect2 = Rect2(-hw + 0.1, -DEPTH + 0.1, WIDTH - 0.2, DEPTH - 0.2)
		for c: Rect2 in InteriorKit.cut_rect((StationMesh.ZONES[id][0] as Rect2).intersection(inside), holes):
			_box(mb, &"st_ceiling", Vector3(c.get_center().x, CEIL_Y + 0.12, c.get_center().y), Vector3(c.size.x, 0.24, c.size.y))
	# Outer walls from inside. The front is solid between the facade and the inner face (collision too).
	var front_gaps: Array[Vector2] = [Vector2(-ENTRANCE_HALF_W, ENTRANCE_HALF_W)]
	_wall_x(mb, FRONT_IN + OUTER_T * 0.5, -hw, hw, front_gaps, OUTER_T)
	_box(mb, &"st_wall", Vector3(0.0, (PoliceStationBuilder.ARCH_SPRING + CEIL_Y) * 0.5, FRONT_IN + OUTER_T * 0.5),
			Vector3(ENTRANCE_HALF_W * 2.0, CEIL_Y - PoliceStationBuilder.ARCH_SPRING, OUTER_T))
	var front_block_d: float = -FRONT_IN
	for sx: float in [-1.0, 1.0]:
		var x_mid: float = sx * (ENTRANCE_HALF_W + (hw - ENTRANCE_HALF_W) * 0.5)
		_collide(Vector3(x_mid, CEIL_Y * 0.5, -front_block_d * 0.5), Vector3(hw - ENTRANCE_HALF_W, CEIL_Y, front_block_d))
	# The other sides end 2 cm inside the facade of the exterior.
	_wall_z(mb, -hw + OUTER_T * 0.5 + 0.01, FRONT_IN, -DEPTH + 0.02, [], OUTER_T - 0.02)
	_wall_z(mb, hw - OUTER_T * 0.5 - 0.01, FRONT_IN, -DEPTH + 0.02, [], OUTER_T - 0.02)
	var no_gaps: Array[Vector2] = []
	_wall_x(mb, -DEPTH + OUTER_T * 0.5 + 0.01, -hw + 0.02, GARAGE_DOOR_X0, no_gaps, OUTER_T - 0.02)
	_wall_x(mb, -DEPTH + OUTER_T * 0.5 + 0.01, GARAGE_DOOR_X1, hw - 0.02, no_gaps, OUTER_T - 0.02)
	# Wall over the roller door and its casing (the door itself: _build_shut_doors(), then StationWings).
	var door_w: float = GARAGE_DOOR_X1 - GARAGE_DOOR_X0
	var door_cx: float = (GARAGE_DOOR_X0 + GARAGE_DOOR_X1) * 0.5
	_box(mb, &"st_wall", Vector3(door_cx, (FLOOR_Y + GARAGE_DOOR_H + CEIL_Y) * 0.5, -DEPTH + OUTER_T * 0.5 + 0.02),
			Vector3(door_w, CEIL_Y - FLOOR_Y - GARAGE_DOOR_H, OUTER_T - 0.04), true)
	_box(mb, &"st_bars", Vector3(door_cx, FLOOR_Y + GARAGE_DOOR_H + 0.12, -DEPTH + OUTER_T + 0.1), Vector3(door_w + 0.3, 0.3, 0.3))


func _floor(mb: StationMesh, key: StringName, x0: float, z0: float, x1: float, z1: float) -> void:
	mb.add_quad_auto(key, Vector3(x0, FLOOR_Y, z0), Vector3(x1, FLOOR_Y, z0), Vector3(x1, FLOOR_Y, z1), Vector3(x0, FLOOR_Y, z1), Vector3.UP)


func _build_walls(mb: StationMesh) -> void:
	var hw: float = WIDTH * 0.5
	var inner: float = hw - OUTER_T
	# Lobby side walls.
	_wall_z(mb, -LOBBY_HALF_W, FRONT_IN, FRONT_ROOMS_BACK_Z, [], WALL_T)
	_wall_z(mb, LOBBY_HALF_W, FRONT_IN, FRONT_ROOMS_BACK_Z, [], WALL_T)
	# Front rooms' back wall: staff room door, lobby door (behind the counter), locker room door.
	var front_gaps: Array[Vector2] = [Vector2(-7.9, -6.4), Vector2(2.6, 4.4), Vector2(6.0, 7.5)]
	_wall_x(mb, FRONT_ROOMS_BACK_Z, -inner, inner, front_gaps, WALL_T)
	# Back rooms' front wall: cells door, stair hall, garage opening.
	var back_gaps: Array[Vector2] = [Vector2(-8.6, -7.0), Vector2(-3.8, -2.4), Vector2(1.0, 3.8)]
	_wall_x(mb, BACK_ROOMS_FRONT_Z, -inner, inner, back_gaps, WALL_T)
	_wall_z(mb, CELLS_EAST_X, BACK_ROOMS_FRONT_Z, -DEPTH + OUTER_T, [], WALL_T)
	_wall_z(mb, GARAGE_WEST_X, BACK_ROOMS_FRONT_Z, -DEPTH + OUTER_T, [], WALL_T)
	# Door frames (dark trim) around the open doorways.
	for gap: Vector2 in front_gaps:
		_door_frame_x(mb, FRONT_ROOMS_BACK_Z, gap)
	for gap: Vector2 in back_gaps:
		_door_frame_x(mb, BACK_ROOMS_FRONT_Z, gap)
	# Skirting along the long walls of the corridor.
	_box(mb, &"st_wood", Vector3(0.0, FLOOR_Y + 0.06, FRONT_ROOMS_BACK_Z - WALL_T * 0.5 - 0.01), Vector3(inner * 2.0, 0.12, 0.02))
	_box(mb, &"st_wood", Vector3(0.0, FLOOR_Y + 0.06, BACK_ROOMS_FRONT_Z + WALL_T * 0.5 + 0.01), Vector3(inner * 2.0, 0.12, 0.02))


## Doors that stay shut until the wings are ready: planks before the stair hall, the slats of the roller door.
func _build_shut_doors() -> void:
	_shut = Node3D.new()
	_shut.name = "Shut"
	var mb: StationMesh = StationMesh.new()
	var door_w: float = GARAGE_DOOR_X1 - GARAGE_DOOR_X0
	var door_cx: float = (GARAGE_DOOR_X0 + GARAGE_DOOR_X1) * 0.5
	_box(mb, &"st_wood", Vector3(-3.1, FLOOR_Y + (DOOR_TOP - FLOOR_Y) * 0.5, BACK_ROOMS_FRONT_Z), Vector3(1.4, DOOR_TOP - FLOOR_Y, 0.08))
	_box(mb, &"st_steel", Vector3(-2.65, FLOOR_Y + 1.05, BACK_ROOMS_FRONT_Z + 0.05), Vector3(0.12, 0.3, 0.02))
	for k: int in 16:
		var y: float = FLOOR_Y + (float(k) + 0.5) * GARAGE_DOOR_H / 16.0
		var shade: float = 0.85 + 0.15 * float(k % 2)
		_box(mb, &"st_steel", Vector3(door_cx, y, -DEPTH + OUTER_T * 0.5), Vector3(door_w, GARAGE_DOOR_H / 16.0 * 0.92, OUTER_T * 0.6),
				false, Color(shade, shade * 0.93, shade * 0.85))
	_shut.add_child(mb.to_instance("Doors", room_lights, false))
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = Constants.PHYSICS_LAYER_WORLD
	body.collision_mask = 0
	for b: Array in [[Vector3(-3.1, FLOOR_Y + 1.1, BACK_ROOMS_FRONT_Z), Vector3(1.4, 2.25, 0.1)],
			[Vector3(door_cx, FLOOR_Y + GARAGE_DOOR_H * 0.5, -DEPTH + OUTER_T * 0.5), Vector3(door_w, GARAGE_DOOR_H, OUTER_T)]]:
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = b[1]
		var cs: CollisionShape3D = CollisionShape3D.new()
		cs.shape = shape
		cs.position = b[0]
		body.add_child(cs)
	_shut.add_child(body)
	add_child(_shut)


## Planks nailed over some windows of the front and the avenue side (chapter 0).
func _build_window_boards() -> void:
	var mb: StationMesh = StationMesh.new()
	mb.by_room = false
	var cell: float = WIDTH / float(PoliceStationBuilder.COLS)
	var hw: float = WIDTH * 0.5
	var seed_k: int = 0
	for f: int in PoliceStationBuilder.UPPER_FLOORS:
		var y: float = PoliceStationBuilder.GROUND_H + (float(f) + 0.5) * PoliceStationBuilder.FLOOR_H
		for c: int in PoliceStationBuilder.COLS:
			seed_k += 1
			if c != PoliceStationBuilder.COLS / 2 and (c * 3 + f * 2) % 4 != 1:
				_planks(mb, Transform3D(Basis.IDENTITY, Vector3(-hw + (float(c) + 0.5) * cell, y, 0.12)), cell * 0.5, seed_k)
		for q: int in 6:
			seed_k += 1
			if (q + f) % 3 != 0:
				_planks(mb, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-hw - 0.12, y, -DEPTH + (float(q) + 0.5) * DEPTH / 6.0)), DEPTH / 6.0 * 0.5, seed_k)
	_window_boards = mb.to_instance("WindowBoards", room_lights, false)
	_window_boards.visibility_range_end = 150.0
	add_child(_window_boards)


func _planks(mb: StationMesh, at: Transform3D, width: float, seed_k: int) -> void:
	for k: int in 4:
		var tilt: float = (fposmod(float(seed_k * 7 + k * 5) * 0.37, 1.0) - 0.5) * 0.16
		var tint: float = 0.72 + 0.28 * fposmod(float(seed_k + k * 3) * 0.61, 1.0)
		mb.add_box(&"st_plank", at * Transform3D(Basis(Vector3.BACK, tilt), Vector3(0.0, -0.75 + 0.5 * float(k), 0.03 * float(k % 2))),
				Vector3(width + 0.35, 0.22, 0.035), Color(tint, tint, tint), false)


func _on_wings_built() -> void:
	if _wings_up:
		return
	_wings_up = true
	set_process(false)
	_shut.queue_free()
	for id: StringName in rooms_built.keys():
		wings.set_room(id, rooms_built[id])
	wings.set_restored(not run_down)
	if _terminal_handler.is_valid():
		wings.connect_terminals(_terminal_handler)
	wings_ready.emit()


## Follows the game: restored after 0.4, rooms when they are bought. With a StationOps autoload (rooms take time to
## build) that one calls set_room_built() itself.
func _connect_progress() -> void:
	var missions: Node = KitServices.node(&"MissionManager")
	if missions != null:
		missions.connect(&"mission_completed", func(id: StringName) -> void:
			if id == RESTORED_AFTER:
				set_run_down(false))
	var save: Node = KitServices.node(&"SaveSystem")
	if save != null:
		save.connect(&"loaded", func(_slot: int) -> void: sync_progress())
	var economy: Node = KitServices.node(&"EconomySystem")
	if economy != null and KitServices.node(&"StationOps") == null:
		economy.connect(&"purchase_made", func(id: StringName, _cost: int) -> void:
			if StationWings.ROOMS.has(id) or id == &"youth_club":
				set_room_built(id, true))
	sync_progress()


## Takes over what is already done (a loaded game).
func sync_progress() -> void:
	var missions: Node = KitServices.node(&"MissionManager")
	if missions != null and bool(missions.call(&"is_completed", RESTORED_AFTER)) and run_down:
		set_run_down(false)
	if KitServices.node(&"StationOps") != null:
		return
	for id: StringName in StationWings.ROOMS.keys() + [&"youth_club"]:
		if KitServices.owns(id):
			set_room_built(id, true)


func _door_frame_x(mb: StationMesh, z: float, gap: Vector2) -> void:
	var h: float = DOOR_TOP - FLOOR_Y
	for x: float in [gap.x, gap.y]:
		_box(mb, &"st_wood", Vector3(x, FLOOR_Y + h * 0.5, z), Vector3(0.08, h, WALL_T + 0.06))
	_box(mb, &"st_wood", Vector3((gap.x + gap.y) * 0.5, DOOR_TOP, z), Vector3(gap.y - gap.x + 0.08, 0.08, WALL_T + 0.06))


func _build_lobby(mb: StationMesh) -> void:
	# Front counter across the lobby (gap on the east side to walk behind it).
	var counter_z: float = -4.2
	var cx0: float = -LOBBY_HALF_W + WALL_T * 0.5
	var cx1: float = 2.4
	_box(mb, &"st_wood", Vector3((cx0 + cx1) * 0.5, FLOOR_Y + 0.52, counter_z), Vector3(cx1 - cx0, 1.04, 0.6), true)
	_box(mb, &"st_wood_top", Vector3((cx0 + cx1) * 0.5, FLOOR_Y + 1.07, counter_z + 0.04), Vector3(cx1 - cx0 + 0.06, 0.06, 0.74))
	_box(mb, &"st_paper", Vector3(-0.6, FLOOR_Y + 1.105, counter_z + 0.1), Vector3(0.3, 0.01, 0.22))
	_box(mb, &"st_steel", Vector3(0.9, FLOOR_Y + 1.14, counter_z + 0.15), Vector3(0.14, 0.08, 0.1))  # desk bell
	# Visitors' bench by the front wall and a notice board on the east wall.
	_box(mb, &"st_wood_top", Vector3(-3.0, FLOOR_Y + 0.45, FRONT_IN - 0.35), Vector3(2.2, 0.08, 0.45), true)
	for sx: float in [-1.0, 1.0]:
		_box(mb, &"st_bars", Vector3(-3.0 + sx * 0.95, FLOOR_Y + 0.21, FRONT_IN - 0.35), Vector3(0.06, 0.42, 0.4))
	_box(mb, &"st_wood", Vector3(LOBBY_HALF_W - WALL_T * 0.5 - 0.03, FLOOR_Y + 1.6, -2.4), Vector3(0.04, 1.0, 1.6))
	for k: int in 4:
		_box(mb, &"st_paper", Vector3(LOBBY_HALF_W - WALL_T * 0.5 - 0.06, FLOOR_Y + 1.45 + 0.28 * float(k % 2), -2.95 + 0.38 * float(k)),
				Vector3(0.01, 0.28, 0.21))
	# Shalom's dispatch desk with the radio set, microphone and a chair.
	var dz: float = -6.3
	_box(mb, &"st_wood", Vector3(-1.5, FLOOR_Y + 0.38, dz), Vector3(2.2, 0.76, 0.8), true)
	_box(mb, &"st_wood_top", Vector3(-1.5, FLOOR_Y + 0.785, dz), Vector3(2.26, 0.05, 0.86))
	_box(mb, &"st_radio", Vector3(-2.05, FLOOR_Y + 0.98, dz - 0.15), Vector3(0.62, 0.34, 0.36))
	_box(mb, &"st_bars", Vector3(-2.05, FLOOR_Y + 0.98, dz + 0.035), Vector3(0.5, 0.2, 0.01))
	for k: int in 3:
		_box(mb, &"st_led", Vector3(-2.25 + 0.16 * float(k), FLOOR_Y + 1.11, dz + 0.04), Vector3(0.04, 0.03, 0.01))
	_box(mb, &"st_led_red", Vector3(-1.82, FLOOR_Y + 0.92, dz + 0.04), Vector3(0.05, 0.03, 0.01))
	mb.add_cylinder(&"st_bars", Vector3(-1.45, FLOOR_Y + 0.81, dz + 0.05), 0.07, 0.07, 0.03, 8)
	mb.add_cylinder(&"st_bars", Vector3(-1.45, FLOOR_Y + 0.84, dz + 0.05), 0.012, 0.012, 0.3, 6)
	mb.add_sphere(&"st_bars", Vector3(-1.45, FLOOR_Y + 1.16, dz + 0.08), Vector3(0.04, 0.05, 0.04), 4, 6)
	_box(mb, &"st_paper", Vector3(-0.8, FLOOR_Y + 0.815, dz + 0.1), Vector3(0.42, 0.01, 0.3))
	_chair(mb, Vector3(-1.5, FLOOR_Y, dz - 0.75), PI)
	# Monitor corner: a low desk under the screens, the keyboard and the chair that opens the wall.
	_box(mb, &"st_wood", Vector3(-LOBBY_HALF_W + 0.45, FLOOR_Y + 0.37, SCREENS_CENTER.z), Vector3(0.7, 0.74, 2.3), true)
	_box(mb, &"st_wood_top", Vector3(-LOBBY_HALF_W + 0.46, FLOOR_Y + 0.765, SCREENS_CENTER.z), Vector3(0.74, 0.05, 2.36))
	_box(mb, &"st_bars", Vector3(-LOBBY_HALF_W + 0.6, FLOOR_Y + 0.8, SCREENS_CENTER.z), Vector3(0.18, 0.025, 0.5))
	_chair(mb, MONITOR_CHAIR_POS, -PI * 0.5)
	# The steel frame of the 3 x 3 screen wall.
	var total: Vector2 = SCREEN_SIZE * 3.0 + Vector2.ONE * SCREEN_GAP * 4.0
	_box(mb, &"st_bars", SCREENS_CENTER + Vector3(-0.05, 0.0, 0.0), Vector3(0.08, total.y, total.x))
	# A clock above the counter.
	mb.add_cylinder(&"st_board", Vector3(0.0, FLOOR_Y + 2.75, FRONT_ROOMS_BACK_Z + 0.13), 0.2, 0.2, 0.04, 14)


func _chair(mb: StationMesh, base: Vector3, yaw: float) -> void:
	var b: Basis = Basis(Vector3.UP, yaw)
	mb.add_box(&"st_chair", Transform3D(b, base + Vector3(0.0, 0.46, 0.0)), Vector3(0.48, 0.07, 0.46), Color.WHITE, false)
	mb.add_box(&"st_chair", Transform3D(b, base + b * Vector3(0.0, 0.8, -0.22)), Vector3(0.46, 0.56, 0.05), Color.WHITE, false)
	mb.add_cylinder(&"st_bars", base, 0.04, 0.04, 0.44, 6)
	mb.add_box(&"st_bars", Transform3D(b, base + Vector3(0.0, 0.03, 0.0)), Vector3(0.5, 0.04, 0.06), Color.WHITE, false)
	mb.add_box(&"st_bars", Transform3D(b, base + Vector3(0.0, 0.03, 0.0)), Vector3(0.06, 0.04, 0.5), Color.WHITE, false)


func _build_staff_room(mb: StationMesh) -> void:
	var inner: float = WIDTH * 0.5 - OUTER_T
	# Table with chairs, the empty cork board on the corner-side wall, civilian-clothes lockers.
	var table: Vector3 = Vector3(-8.8, FLOOR_Y, -4.0)
	_box(mb, &"st_wood_top", table + Vector3(0.0, 0.76, 0.0), Vector3(2.4, 0.05, 1.1), true)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box(mb, &"st_bars", table + Vector3(sx * 1.1, 0.37, sz * 0.45), Vector3(0.06, 0.74, 0.06))
	_chair(mb, table + Vector3(-0.6, 0.0, 0.85), 0.0)
	_chair(mb, table + Vector3(0.6, 0.0, 0.85), 0.2)
	_chair(mb, table + Vector3(-0.6, 0.0, -0.85), PI)
	_chair(mb, table + Vector3(0.7, 0.0, -0.85), PI - 0.3)
	_box(mb, &"st_wood", Vector3(-inner + 0.04, FLOOR_Y + 1.6, -4.0), Vector3(0.05, 1.2, 2.2))
	_box(mb, &"st_box", Vector3(-inner + 0.07, FLOOR_Y + 1.6, -4.0), Vector3(0.02, 1.08, 2.08), false, Color(0.9, 0.75, 0.6))
	_box(mb, &"st_paper", Vector3(-inner + 0.09, FLOOR_Y + 1.75, -4.4), Vector3(0.01, 0.3, 0.22))
	for k: int in 3:
		var lx: float = -inner + 0.35 + 0.52 * float(k)
		_box(mb, &"st_locker", Vector3(lx, FLOOR_Y + 0.95, FRONT_ROOMS_BACK_Z + WALL_T * 0.5 + 0.27), Vector3(0.5, 1.9, 0.5), true)
		_box(mb, &"st_bars", Vector3(lx + 0.15, FLOOR_Y + 1.1, FRONT_ROOMS_BACK_Z + WALL_T * 0.5 + 0.53), Vector3(0.03, 0.12, 0.02))
	# Coffee corner by the front wall: a low cabinet, a kettle and cups.
	_box(mb, &"st_wood", Vector3(-6.4, FLOOR_Y + 0.45, FRONT_IN - 0.32), Vector3(1.4, 0.9, 0.55), true)
	mb.add_cylinder(&"st_steel", Vector3(-6.7, FLOOR_Y + 0.9, FRONT_IN - 0.32), 0.09, 0.08, 0.22, 10)
	for k: int in 3:
		mb.add_cylinder(&"st_board", Vector3(-6.3 + 0.13 * float(k), FLOOR_Y + 0.9, FRONT_IN - 0.25), 0.04, 0.035, 0.09, 8)


func _build_locker_room(mb: StationMesh) -> void:
	var inner: float = WIDTH * 0.5 - OUTER_T
	# Lockers along the east wall and a bench.
	for k: int in 7:
		var lz: float = FRONT_IN - 0.6 - 0.52 * float(k)
		var tint: float = 0.9 + 0.1 * float(k % 3) / 2.0
		_box(mb, &"st_locker", Vector3(inner - 0.27, FLOOR_Y + 0.95, lz), Vector3(0.5, 1.9, 0.5), false, Color(tint, tint, tint))
		_box(mb, &"st_bars", Vector3(inner - 0.53, FLOOR_Y + 1.1, lz + 0.15), Vector3(0.02, 0.12, 0.03))
		for v: int in 3:
			_box(mb, &"st_bars", Vector3(inner - 0.525, FLOOR_Y + 1.6 + 0.06 * float(v), lz), Vector3(0.01, 0.02, 0.3))
	_collide(Vector3(inner - 0.27, FLOOR_Y + 0.95, FRONT_IN - 0.6 - 0.52 * 3.0), Vector3(0.5, 1.9, 0.52 * 7.0))
	_box(mb, &"st_wood_top", Vector3(8.6, FLOOR_Y + 0.44, -3.2), Vector3(0.4, 0.06, 2.4), true)
	for sz: float in [-1.0, 1.0]:
		_box(mb, &"st_bars", Vector3(8.6, FLOOR_Y + 0.21, -3.2 + sz * 1.0), Vector3(0.36, 0.42, 0.06))
	# Armory: barred partition with an open barred door, the empty weapons locker inside.
	var bar_h: float = DOOR_TOP - FLOOR_Y + 0.2
	var front_x0: float = ARMORY_WEST_X
	var door_x0: float = 9.4
	var door_x1: float = 10.5
	var x: float = front_x0
	while x <= inner:
		if x < door_x0 or x > door_x1:
			_box(mb, &"st_bars", Vector3(x, FLOOR_Y + bar_h * 0.5, ARMORY_FRONT_Z), Vector3(0.04, bar_h, 0.04))
		x += 0.16
	_box(mb, &"st_bars", Vector3((front_x0 + inner) * 0.5, FLOOR_Y + bar_h, ARMORY_FRONT_Z), Vector3(inner - front_x0, 0.08, 0.08))
	_collide(Vector3((door_x1 + inner) * 0.5, FLOOR_Y + bar_h * 0.5, ARMORY_FRONT_Z), Vector3(inner - door_x1, bar_h, 0.1))
	var z: float = ARMORY_FRONT_Z
	while z >= FRONT_ROOMS_BACK_Z:
		_box(mb, &"st_bars", Vector3(front_x0, FLOOR_Y + bar_h * 0.5, z), Vector3(0.04, bar_h, 0.04))
		z -= 0.16
	_collide(Vector3(front_x0, FLOOR_Y + bar_h * 0.5, (ARMORY_FRONT_Z + FRONT_ROOMS_BACK_Z) * 0.5), Vector3(0.1, bar_h, ARMORY_FRONT_Z - FRONT_ROOMS_BACK_Z))
	# The barred door, swung open into the locker room.
	var hinge: Vector3 = Vector3(door_x0, FLOOR_Y, ARMORY_FRONT_Z)
	var door_basis: Basis = Basis(Vector3.UP, -1.2)
	var door_w: float = door_x1 - door_x0
	for k: int in 7:
		var local: Vector3 = Vector3(door_w * (float(k) + 0.5) / 7.0, bar_h * 0.5 - 0.05, 0.0)
		mb.add_box(&"st_bars", Transform3D(door_basis, hinge + door_basis * local), Vector3(0.035, bar_h - 0.1, 0.035), Color.WHITE, false)
	for y: float in [0.1, bar_h - 0.15]:
		mb.add_box(&"st_bars", Transform3D(door_basis, hinge + door_basis * Vector3(door_w * 0.5, y, 0.0)), Vector3(door_w, 0.05, 0.04), Color.WHITE, false)
	# Weapons locker: steel cabinet with its doors open and empty racks.
	var lk: Vector3 = Vector3(11.5, FLOOR_Y, FRONT_ROOMS_BACK_Z + WALL_T * 0.5 + 0.32)
	_box(mb, &"st_steel", lk + Vector3(0.0, 1.0, -0.27), Vector3(1.4, 2.0, 0.06), true)
	for sx: float in [-1.0, 1.0]:
		_box(mb, &"st_steel", lk + Vector3(sx * 0.68, 1.0, 0.0), Vector3(0.04, 2.0, 0.6))
		mb.add_box(&"st_steel", Transform3D(Basis(Vector3.UP, sx * 1.9), lk + Vector3(sx * (0.7 + 0.33 * 0.95), 1.0, 0.3 + 0.1)),
				Vector3(0.66, 1.96, 0.03), Color(0.85, 0.85, 0.85), false)
	for y: float in [0.05, 1.98]:
		_box(mb, &"st_steel", lk + Vector3(0.0, y, 0.0), Vector3(1.4, 0.04, 0.6))
	for y: float in [0.7, 1.35]:
		_box(mb, &"st_bars", lk + Vector3(0.0, y, -0.1), Vector3(1.3, 0.03, 0.3))
	_box(mb, &"st_paper", lk + Vector3(0.25, 1.39, -0.05), Vector3(0.18, 0.01, 0.13))


func _build_cells(mb: StationMesh) -> void:
	var inner: float = WIDTH * 0.5 - OUTER_T
	var back: float = -DEPTH + OUTER_T
	# Two cells: split wall, bars in front with closed barred doors, a concrete bench in each.
	_wall_z(mb, CELL_SPLIT_X, CELL_BARS_Z, back, [], WALL_T, &"st_wall_white")
	var bar_h: float = CEIL_Y - FLOOR_Y
	var x: float = -inner + 0.08
	while x < CELLS_EAST_X - WALL_T * 0.5:
		_box(mb, &"st_bars", Vector3(x, FLOOR_Y + bar_h * 0.5, CELL_BARS_Z), Vector3(0.045, bar_h, 0.045))
		x += 0.15
	for y: float in [FLOOR_Y + 0.12, FLOOR_Y + 1.1, DOOR_TOP]:
		_box(mb, &"st_bars", Vector3((-inner + CELLS_EAST_X) * 0.5, y, CELL_BARS_Z), Vector3(CELLS_EAST_X + inner, 0.06, 0.07))
	_collide(Vector3((-inner + CELLS_EAST_X) * 0.5, FLOOR_Y + bar_h * 0.5, CELL_BARS_Z), Vector3(CELLS_EAST_X + inner, bar_h, 0.12))
	for cx: float in [(-inner + CELL_SPLIT_X) * 0.5, (CELL_SPLIT_X + CELLS_EAST_X) * 0.5]:
		_box(mb, &"st_concrete", Vector3(cx, FLOOR_Y + 0.22, back + 0.35), Vector3(2.4, 0.44, 0.65))
		_box(mb, &"st_steel", Vector3(cx + 0.8, FLOOR_Y + 1.25, CELL_BARS_Z + 0.06), Vector3(0.14, 0.2, 0.08))  # door lock
	# Guard desk with a key board by the door.
	_box(mb, &"st_wood", Vector3(-11.4, FLOOR_Y + 0.38, -12.4), Vector3(0.8, 0.76, 1.6), true)
	_box(mb, &"st_wood_top", Vector3(-11.4, FLOOR_Y + 0.785, -12.4), Vector3(0.86, 0.05, 1.66))
	_chair(mb, Vector3(-10.6, FLOOR_Y, -12.4), PI * 0.5)
	_box(mb, &"st_wood", Vector3(-inner + 0.03, FLOOR_Y + 1.7, -14.2), Vector3(0.04, 0.5, 0.7))
	for k: int in 4:
		_box(mb, &"st_steel", Vector3(-inner + 0.07, FLOOR_Y + 1.6, -12.15 + 0.16 * float(k)), Vector3(0.02, 0.08, 0.03))


func _build_garage(mb: StationMesh) -> void:
	var inner: float = WIDTH * 0.5 - OUTER_T
	# Workbench, tool board, a stack of tyres, oil drums, the yellow line in front of the roller door.
	_box(mb, &"st_wood", Vector3(inner - 0.4, FLOOR_Y + 0.45, -13.2), Vector3(0.75, 0.9, 2.8), true)
	_box(mb, &"st_wood_top", Vector3(inner - 0.4, FLOOR_Y + 0.92, -13.2), Vector3(0.8, 0.06, 2.86))
	_box(mb, &"st_board", Vector3(inner - 0.03, FLOOR_Y + 1.75, -13.2), Vector3(0.04, 0.9, 2.2), false, Color(0.5, 0.5, 0.48))
	for k: int in 5:
		_box(mb, &"st_steel", Vector3(inner - 0.07, FLOOR_Y + 1.6 + 0.2 * float(k % 2), -14.0 + 0.38 * float(k)), Vector3(0.03, 0.3, 0.05))
	_box(mb, &"st_radio", Vector3(inner - 0.45, FLOOR_Y + 1.1, -12.4), Vector3(0.5, 0.3, 0.35))  # tool box
	for k: int in 4:
		mb.add_cylinder(&"st_rubber", Vector3(1.2, FLOOR_Y + 0.24 * float(k), -20.6), 0.36, 0.36, 0.23, 12)
	_collide(Vector3(1.2, FLOOR_Y + 0.5, -20.6), Vector3(0.75, 1.0, 0.75))
	for k: int in 2:
		var dp: Vector3 = Vector3(11.4 - 0.7 * float(k), FLOOR_Y, -20.8)
		mb.add_cylinder(&"st_flag_blue", dp, 0.3, 0.3, 0.9, 12)
		_collide(dp + Vector3(0.0, 0.45, 0.0), Vector3(0.6, 0.9, 0.6))
	_box(mb, &"st_yellow", Vector3((GARAGE_DOOR_X0 + GARAGE_DOOR_X1) * 0.5, FLOOR_Y + 0.004, -DEPTH + OUTER_T + 1.2), Vector3(GARAGE_DOOR_X1 - GARAGE_DOOR_X0, 0.008, 0.12))
	# An oil stain under where the old patrol car used to stand.
	_box(mb, &"st_rubber", Vector3(6.2, FLOOR_Y + 0.003, -16.0), Vector3(1.1, 0.006, 0.8), false, Color(0.6, 0.6, 0.6))


func _build_clutter(mb: StationMesh) -> void:
	# Chapter 0: boxes left behind, papers on the floor, a fallen chair.
	var boxes: Array[Vector4] = [
		Vector4(-4.3, -1.9, 0.55, 0.0), Vector4(-4.3, -1.9, 0.45, 1.0), Vector4(3.9, -6.9, 0.6, 0.0),
		Vector4(-12.0, -1.8, 0.6, 0.0), Vector4(-11.3, -1.9, 0.5, 0.0), Vector4(-12.0, -1.8, 0.45, 1.0),
		Vector4(11.6, -9.0, 0.6, 0.0), Vector4(11.0, -9.1, 0.5, 0.0), Vector4(-0.5, -8.9, 0.55, 0.0),
		Vector4(-5.3, -10.9, 0.6, 0.0), Vector4(9.8, -11.0, 0.7, 0.0), Vector4(10.6, -11.1, 0.6, 0.0),
		Vector4(10.2, -11.0, 0.5, 1.0), Vector4(2.2, -18.8, 0.7, 0.0), Vector4(-7.3, -12.0, 0.5, 0.0),
	]
	for b: Vector4 in boxes:
		var size: float = b.z
		var y: float = FLOOR_Y + size * 0.5 + b.w * 0.6
		var tint: float = 0.85 + 0.15 * fposmod(b.x * 3.1 + b.y, 1.0)
		mb.add_box(&"st_box", Transform3D(Basis(Vector3.UP, b.x * 0.7), Vector3(b.x, y, b.y)), Vector3(size, size * 0.85, size * 0.9),
				Color(tint, tint, tint), false)
	for k: int in 9:
		var p: Vector3 = Vector3(-3.0 + 1.7 * float(k % 5) - float(k / 5) * 6.0, FLOOR_Y + 0.006, -8.4 - 0.35 * float(k % 3))
		mb.add_box(&"st_paper", Transform3D(Basis(Vector3.UP, float(k) * 1.3), p), Vector3(0.3, 0.004, 0.21), Color(0.9, 0.88, 0.8), false)
	var fallen: Basis = Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, 0.4)
	mb.add_box(&"st_chair", Transform3D(fallen, Vector3(6.5, FLOOR_Y + 0.24, -9.2)), Vector3(0.48, 0.07, 0.46), Color.WHITE, false)
	mb.add_box(&"st_chair", Transform3D(fallen, Vector3(6.5, FLOOR_Y + 0.5, -9.45)), Vector3(0.46, 0.56, 0.05), Color.WHITE, false)


func _build_lights() -> void:
	var spots: Array[Vector3] = [
		Vector3(0.0, CEIL_Y - 0.25, -3.6),
		Vector3(-8.8, CEIL_Y - 0.25, -4.0),
		Vector3(8.4, CEIL_Y - 0.25, -4.0),
		Vector3(-9.4, CEIL_Y - 0.25, -14.0),
		Vector3(6.4, CEIL_Y - 0.25, -15.0),
	]
	var lit: StationMesh = StationMesh.new()
	var dead: StationMesh = StationMesh.new()
	var extra: StationMesh = StationMesh.new()
	for p: Vector3 in spots:
		var light: OmniLight3D = OmniLight3D.new()
		light.name = "Light%d" % lights.size()
		light.light_color = LIGHT_COLOR
		light.omni_range = LIGHT_RANGE_M
		light.omni_attenuation = 1.1
		light.shadow_enabled = false
		light.light_specular = 0.3
		light.position = p
		add_child(light)
		lights.append(light)
		_tube(lit, p + Vector3(0.0, 0.15, 0.0), true)
	# Extra fixtures: dead in chapter 0, lit after the restoration.
	var extras: Array[Vector3] = [
		Vector3(-2.6, CEIL_Y - 0.1, -6.2), Vector3(0.0, CEIL_Y - 0.1, -8.8), Vector3(-8.0, CEIL_Y - 0.1, -8.8),
		Vector3(8.0, CEIL_Y - 0.1, -8.8), Vector3(10.0, CEIL_Y - 0.1, -19.0), Vector3(-9.4, CEIL_Y - 0.1, -20.0),
		Vector3(2.6, CEIL_Y - 0.1, -1.9),
	]
	for p: Vector3 in extras:
		_tube(dead, p, false)
		_tube(extra, p, true)
	var lit_mi: MeshInstance3D = lit.to_instance("Tubes", room_lights, false)
	add_child(lit_mi)
	_tubes_dead = dead.to_instance("TubesDead", room_lights, false)
	add_child(_tubes_dead)
	_tubes_extra_lit = extra.to_instance("TubesExtra", room_lights, false)
	add_child(_tubes_extra_lit)


func _tube(mb: StationMesh, p: Vector3, lit: bool) -> void:
	mb.add_box(&"st_steel", Transform3D(Basis.IDENTITY, p + Vector3(0.0, 0.03, 0.0)), Vector3(1.3, 0.05, 0.24), Color.WHITE, false)
	for sz: float in [-0.04, 0.04]:
		mb.add_box(&"st_tube" if lit else &"st_tube_dead", Transform3D(Basis.IDENTITY, p + Vector3(0.0, -0.01, sz)), Vector3(1.2, 0.035, 0.035), Color.WHITE, false)


func _build_screens() -> void:
	var off: StationMesh = StationMesh.new()
	var on: StationMesh = StationMesh.new()
	for row: int in 3:
		for col: int in 3:
			var c: Vector3 = SCREENS_CENTER + Vector3(0.0, (1.0 - float(row)) * (SCREEN_SIZE.y + SCREEN_GAP),
					(float(col) - 1.0) * (SCREEN_SIZE.x + SCREEN_GAP))
			var shade: float = 0.75 + 0.25 * float((row * 3 + col) % 3) / 2.0
			for mb: StationMesh in [off, on]:
				mb.add_box(&"st_bars", Transform3D(Basis.IDENTITY, c), Vector3(0.1, SCREEN_SIZE.y, SCREEN_SIZE.x), Color.WHITE, false)
			off.add_quad_auto(&"st_screen_off", c + Vector3(0.051, -SCREEN_SIZE.y * 0.44, SCREEN_SIZE.x * 0.45),
					c + Vector3(0.051, -SCREEN_SIZE.y * 0.44, -SCREEN_SIZE.x * 0.45), c + Vector3(0.051, SCREEN_SIZE.y * 0.44, -SCREEN_SIZE.x * 0.45),
					c + Vector3(0.051, SCREEN_SIZE.y * 0.44, SCREEN_SIZE.x * 0.45), Vector3.RIGHT)
			on.add_quad_auto(&"st_screen_on", c + Vector3(0.051, -SCREEN_SIZE.y * 0.44, SCREEN_SIZE.x * 0.45),
					c + Vector3(0.051, -SCREEN_SIZE.y * 0.44, -SCREEN_SIZE.x * 0.45), c + Vector3(0.051, SCREEN_SIZE.y * 0.44, -SCREEN_SIZE.x * 0.45),
					c + Vector3(0.051, SCREEN_SIZE.y * 0.44, SCREEN_SIZE.x * 0.45), Vector3.RIGHT, Color(shade, shade, shade))
	_screens_off = off.to_instance("ScreensOff", room_lights, false)
	add_child(_screens_off)
	_screens_on = on.to_instance("ScreensOn", room_lights, false)
	add_child(_screens_on)


func _build_interaction_points() -> void:
	monitor_seat = Interactable.new()
	monitor_seat.name = "MonitorSeat"
	monitor_seat.kind = Interactable.KIND_USE
	monitor_seat.prompt_key = "STATION_PROMPT_MONITORS_OFFLINE"
	monitor_seat.range_m = MONITOR_SEAT_RANGE_M
	monitor_seat.position = MONITOR_CHAIR_POS + Vector3(0.0, 0.6, 0.0)
	monitor_seat.target = self
	add_child(monitor_seat)
	weapons_locker = Interactable.new()
	weapons_locker.name = "WeaponsLocker"
	weapons_locker.kind = Interactable.KIND_USE
	weapons_locker.prompt_key = "SLICE_PROMPT_LOCKER"
	weapons_locker.range_m = LOCKER_RANGE_M
	weapons_locker.position = Vector3(11.5, FLOOR_Y + 1.0, FRONT_ROOMS_BACK_Z + 1.2)
	weapons_locker.target = self
	add_child(weapons_locker)


func _build_labels() -> void:
	_offline_label = _label("STATION_MONITORS_OFFLINE", SCREENS_CENTER + Vector3(0.14, 0.0, 0.0), Color(1.0, 0.55, 0.45))
	_offline_label.rotation.y = PI * 0.5
	_offline_label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	var signs: Array[Array] = [
		["STATION_ROOM_STAFF", Vector3(-7.15, DOOR_TOP + 0.3, FRONT_ROOMS_BACK_Z - WALL_T * 0.5 - 0.02), PI],
		["STATION_ROOM_LOCKERS", Vector3(6.75, DOOR_TOP + 0.3, FRONT_ROOMS_BACK_Z - WALL_T * 0.5 - 0.02), PI],
		["STATION_ROOM_CELLS", Vector3(-7.8, DOOR_TOP + 0.3, BACK_ROOMS_FRONT_Z + WALL_T * 0.5 + 0.02), 0.0],
		["LM_ST_STAIRS", Vector3(-3.1, DOOR_TOP + 0.3, BACK_ROOMS_FRONT_Z + WALL_T * 0.5 + 0.02), 0.0],
		["STATION_ROOM_GARAGE", Vector3(2.4, DOOR_TOP + 0.3, BACK_ROOMS_FRONT_Z + WALL_T * 0.5 + 0.02), 0.0],
		["STATION_ROOM_ARMORY", Vector3(10.9, DOOR_TOP + 0.05, ARMORY_FRONT_Z + 0.06), 0.0],
		["STATION_DISPATCH", Vector3(-1.5, CEIL_Y - 0.32, FRONT_ROOMS_BACK_Z + WALL_T * 0.5 + 0.02), 0.0],
	]
	for s: Array in signs:
		var key: String = s[0]
		var pos: Vector3 = s[1]
		var yaw: float = s[2]
		var label: Label3D = _label(key, pos, Color(0.92, 0.9, 0.82))
		label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		label.rotation.y = yaw


func _label(key: String, pos: Vector3, color: Color) -> Label3D:
	var label: Label3D = Label3D.new()
	label.name = "Label_%s" % key
	label.text = tr(key)
	label.font = UIManager.get_font(&"ui_bold")
	label.font_size = LABEL_FONT_SIZE
	label.pixel_size = LABEL_PIXEL_SIZE
	label.outline_size = 0
	label.modulate = color
	label.double_sided = false
	label.position = pos
	add_child(label)
	return label
