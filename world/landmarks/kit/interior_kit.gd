class_name InteriorKit
extends RefCounted
## Builds a landmark from a floor plan, in code, fast (docs/handoff/landmarks.md has the guide). One kit per
## landmark (make it with Landmark.make_kit()); everything is in the landmark's local frame: front at z = 0 facing
## +Z, building toward -Z, ground at y 0. Typical use:
##   kit.begin_storey(0, 0.15, 3.1)
##   kit.room(&"shop", Rect2(-9, -14, 18, 14), {"floor": &"in_floor_checker", "wall": &"in_plaster_cream"})
##   kit.opening(&"door", Vector2(0, 0), 1.2, {"id": &"front", "style": &"glass"})
##   kit.build_storey()
##   kit.enter(&"shop"); kit.put(&"counter", Vector3(4, 0, -4), 0.0, {"length": 3.0})
##   kit.roof(Rect2(-9, -14, 18, 14), 3.55)
##   kit.finish()
## No scene tree, tr() or autoload is touched before [method dress] (it runs in Landmark._ready()), so the whole
## build may run on a worker thread. Static geometry is merged per material, group and storey.

## Mesh groups: OUTER (facade, roof; seen from far, casts the sun's shadow), DETAIL (trims, metal; mid distance),
## SHELL (inner walls, floors, ceilings), CEILING (kept apart: the roof cut hides it), FURNITURE, SMALL (cups,
## papers: only close by).
enum Group { OUTER, DETAIL, SHELL, CEILING, FURNITURE, SMALL }

const WALL_IN: float = 0.14
const WALL_OUT: float = 0.3
const DEFAULT_SLAB: float = 0.3
const DOOR_H: float = 2.12
const STEP_RISE: float = 0.175
const RAIL_H: float = 1.0
## Height and thickness of a roof guard (roof_guard()).
const GUARD_M: float = 2.6
const GUARD_T: float = 0.14
## Solid for people and cars, but looks, shots of the camera arm and sight rays pass: glass, bars, wire mesh.
const SEE_THROUGH_LAYER: int = Constants.PHYSICS_LAYER_VEHICLES
const GROUP_COVER: StringName = &"cover_points"
const GROUP_HIDING: StringName = &"hiding_spots"
## Visibility range of each group (m from the edge of its box; 0 = as far as the city).
const GROUP_RANGE_M: Array[float] = [0.0, 130.0, 42.0, 42.0, 34.0, 13.0]
const GROUP_NAMES: Array[String] = ["Outer", "Detail", "Shell", "Ceiling", "Furniture", "Small"]
const WHITE: Color = Color.WHITE
const LAMP_WARM: Color = Color(1.0, 0.82, 0.58)
const LAMP_NEUTRAL: Color = Color(1.0, 0.94, 0.82)
const LAMP_COLD: Color = Color(0.88, 0.95, 1.0)
## Mesh keys of the parts made between begin_set() and end_set() start at multiples of this.
const SET_STRIDE: int = 1024
## Which class makes which piece of put().
const CATALOGS: Array[GDScript] = [preload("res://world/landmarks/kit/kit_furniture.gd"),
		preload("res://world/landmarks/kit/kit_industrial.gd"), preload("res://world/landmarks/kit/kit_outdoor.gd"),
		preload("res://world/landmarks/kit/kit_leisure.gd"), preload("res://world/landmarks/kit/kit_police.gd")]

var root: Node3D
var materials: InteriorMaterials = InteriorMaterials.new()
var lights: LandmarkLights
var runtime: LandmarkRuntime
var body: StaticBody3D
var glass_body: StaticBody3D
var doors: Dictionary[StringName, LandmarkDoor] = {}
var ladders: Array[LandmarkLadder] = []
var elevators: Array[LandmarkElevator] = []
var interactables: Dictionary[StringName, Interactable] = {}
var mesh_nodes: Array[MeshInstance3D] = []
## Material of the outside faces of exterior walls and the trim round their openings.
var facade: StringName = &"facade_brick_red"
var trim: StringName = &"trim_stone"
var frame_color: Color = Color(0.16, 0.17, 0.17)
## Current frame of box() and friends (put() sets it).
var frame: Transform3D = Transform3D.IDENTITY
var group: Group = Group.FURNITURE
var storey: int = 0
var floor_y: float = 0.0
var clear_h: float = 3.0
var slab: float = DEFAULT_SLAB
var zone: int = 0
## Random numbers for goods on shelves and the like: the same landmark always looks the same.
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _meshes: Dictionary[int, InteriorMesh] = {}
var _rooms: Array[Dictionary] = []
var _all_rooms: Dictionary[StringName, Dictionary] = {}
var _openings: Array[Dictionary] = []
var _holes: Array[Rect2] = []
var _ceiling_holes: Array[Rect2] = []
var _labels: Array[Dictionary] = []
var _signs: Array[Dictionary] = []
## Inner wall faces: {room, side, from, to, plane}, filled by build_storey() for put_wall().
var _faces: Array[Dictionary] = []
var _room_id: StringName = &""
var _neons: Array[Dictionary] = []
var _deferred: Array[Callable] = []
## Meshes that still have to go to the graphics card: {node, parts, reach, mesh}.
var _uploads: Array[Dictionary] = []
var _dress_stage: int = 0
var _storey_info: Dictionary[int, Dictionary] = {}
## Lower and upper ends of every flight and ladder (the runtime draws the next storey near them).
var _stair_ends: PackedVector3Array = PackedVector3Array()
var _door_meshes: Array[MeshInstance3D] = []
var _doors_done: int = 0
var _bounds: AABB = AABB()
var _has_bounds: bool = false
var _finished: bool = false
## Slabs between the storeys as one mesh that is only seen by the sun's shadow map: sun through a window upstairs
## does not reach the room below.
var _slabs: InteriorMesh = InteriorMesh.new()
var _catalog_cache: Dictionary[StringName, GDScript] = {}
## Parts that can be shown and hidden: id -> {holder, body, glass, shown, index}.
var _sets: Dictionary[StringName, Dictionary] = {}
var _set_id: StringName = &""


func _init(parent: Node3D, seed_value: int = 1) -> void:
	root = parent
	rng.seed = seed_value
	lights = LandmarkLights.new(materials)
	body = _make_body("Collision", Constants.PHYSICS_LAYER_WORLD)
	glass_body = _make_body("SeeThrough", SEE_THROUGH_LAYER)


func _make_body(node_name: String, layer: int) -> StaticBody3D:
	var b: StaticBody3D = StaticBody3D.new()
	b.name = node_name
	b.collision_layer = layer
	b.collision_mask = 0
	return b


# --- Storeys, rooms, openings ------------------------------------------------------------------------------

## Starts storey [param index] with its floor at [param y] and [param height] m of clear height. [param slab_t] is
## the thickness up to the next floor. A cellar has a negative index.
func begin_storey(index: int, y: float, height: float, slab_t: float = DEFAULT_SLAB) -> void:
	storey = index
	floor_y = y
	clear_h = height
	slab = slab_t
	zone = 0
	_rooms.clear()
	_openings.clear()
	_holes.clear()
	_ceiling_holes.clear()
	if not _storey_info.has(index):
		_storey_info[index] = {"y0": y, "y1": y + height, "clear": height, "nodes": [], "stairs": PackedVector3Array(), "closed": true}
	else:
		_storey_info[index]["y0"] = minf(y, float(_storey_info[index]["y0"]))
		_storey_info[index]["y1"] = maxf(y + height, float(_storey_info[index]["y1"]))


## A room: [param rect] is x / z in the local frame; rooms that touch share a wall, an edge that touches nothing is
## an outside wall (its outer face on the edge). Options: floor, wall, ceiling (material keys; &"" = none), lamp
## (Color), level (light level 0..1.2), day (share of daylight), height (own clear height), zone (id of another
## room to share its light zone), partition (id of the hall: this room is a cabin inside it, its walls end above its
## own ceiling and the hall's outer walls and ceiling go on over it), top (material on a cabin's roof), wall_t
## (thickness of its outside walls, default 0.3; thin when it stands inside an older building).
func room(id: StringName, rect: Rect2, opts: Dictionary = {}) -> void:
	var r: Dictionary = opts.duplicate()
	r["id"] = id
	r["rect"] = rect.abs()
	r["storey"] = storey
	r["floor_y"] = floor_y
	var zone_id: StringName = StringName(str(opts.get("zone", id)))
	r["zone"] = lights.add_zone(zone_id, opts.get("lamp", LAMP_NEUTRAL), float(opts.get("level", 0.7)), float(opts.get("day", 0.15)), storey, rect.abs())
	_rooms.append(r)
	_all_rooms[id] = r


## A light zone for things put() into a room that something else built (an older building): the inner faces of its
## walls are the edges of [param rect]. No walls, floor or ceiling. enter() it like a room.
func zone_only(id: StringName, rect: Rect2, opts: Dictionary = {}) -> void:
	var r: Dictionary = opts.duplicate()
	r["id"] = id
	r["rect"] = rect.abs()
	r["storey"] = storey
	r["floor_y"] = floor_y
	r["zone"] = lights.add_zone(id, opts.get("lamp", LAMP_NEUTRAL), float(opts.get("level", 0.7)), float(opts.get("day", 0.15)), storey, rect.abs())
	_all_rooms[id] = r


## The room is not a rectangle: gives it these pieces instead of its rect (an L-shaped hall round a cabin). They keep
## its id, light zone and look; there is no wall between them.
func replace_room(id: StringName, pieces: Array) -> void:
	var first: Dictionary = {}
	for k: int in _rooms.size():
		if _rooms[k]["id"] == id:
			first = _rooms[k]
			_rooms.remove_at(k)
			break
	if first.is_empty():
		return
	for piece: Variant in pieces:
		var r: Dictionary = first.duplicate()
		r["rect"] = (piece as Rect2).abs()
		_rooms.append(r)


## A hole in a wall of this storey at [param at] (x, z on the wall line), [param width] wide. Kinds: door (with a
## LandmarkDoor), gap (open doorway), window (glass), shopfront (glass nearly to the floor), open (no wall at all
## there, full height). Options: h, sill, id, style, door_kind, locked, key_flag, pickable, breachable,
## locked_prompt, swing (+1 / -1), no_glass, frame (false = no trim), bars (window bars), boarded, shutter.
func opening(kind: StringName, at: Vector2, width: float, opts: Dictionary = {}) -> void:
	var o: Dictionary = opts.duplicate()
	o["kind"] = kind
	o["at"] = at
	o["w"] = width
	match kind:
		&"window":
			o["sill"] = float(opts.get("sill", 0.9))
			o["h"] = float(opts.get("h", 1.35))
		&"shopfront":
			o["sill"] = float(opts.get("sill", 0.5))
			o["h"] = float(opts.get("h", 2.3))
		&"open":
			o["sill"] = 0.0
			o["h"] = 99.0
		_:
			o["sill"] = float(opts.get("sill", 0.0))
			o["h"] = float(opts.get("h", DOOR_H))
	_openings.append(o)


## Hole in this storey's floor (stairs from below come up here).
func floor_hole(rect: Rect2) -> void:
	_holes.append(rect.abs())


## Hole in this storey's ceiling (stairs go up here).
func ceiling_hole(rect: Rect2) -> void:
	_ceiling_holes.append(rect.abs())


## Makes the walls, floors, ceilings, doors and windows of the storey from the rooms and openings given so far.
## [param base_y]: the outside faces start here (ground storey: 0 or lower). [param ceilings_solid]: the ceiling
## stops bodies (nothing above it brings its own floor).
func build_storey(base_y: float = INF, ceilings_solid: bool = false) -> void:
	var outer_y0: float = floor_y if base_y == INF else base_y
	for r: Dictionary in _rooms:
		zone = r["zone"]
		_build_floor(r)
		_build_ceiling(r, ceilings_solid)
	_build_walls(outer_y0)
	zone = 0


## Boxes and put() from now on belong to this room: its light zone, storey and floor height.
func enter(id: StringName) -> void:
	var r: Dictionary = _all_rooms.get(id, {})
	if r.is_empty():
		push_warning("InteriorKit: no room %s" % id)
		return
	zone = r["zone"]
	storey = r["storey"]
	floor_y = r["floor_y"]
	clear_h = float(r.get("height", _storey_info[storey]["clear"]))
	_room_id = id


## Rectangle of a room.
func get_room_rect(id: StringName) -> Rect2:
	return (_all_rooms.get(id, {}) as Dictionary).get("rect", Rect2())


## Outdoor things (yard, canopy) from now on: daylight zone.
func enter_outside(y: float = 0.0, storey_index: int = 0) -> void:
	zone = 0
	storey = storey_index
	floor_y = y
	if _storey_info.has(storey):
		_storey_info[storey]["closed"] = false


## Everything made from here to [method end_set] can be shown and hidden together, collision included (dust and
## boards before a repair, a radio base that comes later). The landmark's state "set:<id>" = true / false does it.
func begin_set(id: StringName, shown: bool = true) -> void:
	if not _sets.has(id):
		var holder: Node3D = Node3D.new()
		holder.name = "Set_%s" % id
		_sets[id] = {"holder": holder, "body": _make_body("Collision", Constants.PHYSICS_LAYER_WORLD),
				"glass": _make_body("SeeThrough", SEE_THROUGH_LAYER), "shown": shown, "index": _sets.size() + 1, "uses": [], "doors": []}
	_set_id = id


func end_set() -> void:
	_set_id = &""


## Shows or hides a set; true when the kit has it.
func set_shown(id: StringName, shown: bool) -> bool:
	if not _sets.has(id):
		return false
	var part: Dictionary = _sets[id]
	part["shown"] = shown
	(part["holder"] as Node3D).visible = shown
	(part["body"] as StaticBody3D).collision_layer = Constants.PHYSICS_LAYER_WORLD if shown else 0
	(part["glass"] as StaticBody3D).collision_layer = SEE_THROUGH_LAYER if shown else 0
	for item: Interactable in part["uses"]:
		item.enabled = shown
	for d: LandmarkDoor in part["doors"]:
		d.set_present(shown)
	return true


func is_shown(id: StringName) -> bool:
	return _sets.has(id) and bool(_sets[id]["shown"])


# --- Pieces -------------------------------------------------------------------------------------------------

func mesh_of(g: Group) -> InteriorMesh:
	# Outer and detail meshes belong to the whole building, the rest to a storey.
	var k: int = int(g) if g <= Group.DETAIL else int(g) + (storey + 8) * 16
	if _set_id != &"":
		k += int(_sets[_set_id]["index"]) * SET_STRIDE
	var im: InteriorMesh = _meshes.get(k)
	if im == null:
		im = InteriorMesh.new()
		_meshes[k] = im
	im.zone = zone
	im.floor_y = floor_y
	return im


## A box in the current frame; [param solid] = with collision.
func box(key: StringName, center: Vector3, size: Vector3, color: Color = WHITE, solid: bool = false,
		skip_bottom: bool = true) -> void:
	mesh_of(group).add_box(key, frame * Transform3D(Basis.IDENTITY, center), size, color, skip_bottom)
	if solid:
		collide(center, size)


## A turned box in the current frame.
func box_xf(key: StringName, xform: Transform3D, size: Vector3, color: Color = WHITE, solid: bool = false) -> void:
	mesh_of(group).add_box(key, frame * xform, size, color, false)
	if solid:
		_add_shape(_body_now(), frame * xform, size)


## A box with cut edges (cushions, counters, machines).
func soft_box(key: StringName, center: Vector3, size: Vector3, bevel: float, color: Color = WHITE, solid: bool = false) -> void:
	mesh_of(group).add_bevel_box(key, frame * Transform3D(Basis.IDENTITY, center), size, bevel, color)
	if solid:
		collide(center, size)


## Upright cylinder standing on [param base]; [param tilt] turns it.
func cyl(key: StringName, base: Vector3, radius: float, height: float, color: Color = WHITE, segments: int = 10,
		radius_top: float = -1.0, tilt: Basis = Basis.IDENTITY, solid: bool = false) -> void:
	mesh_of(group).add_cylinder(key, frame * base, radius, radius if radius_top < 0.0 else radius_top, height, segments,
			frame.basis * tilt, color)
	if solid:
		collide(base + tilt.y * height * 0.5, (tilt * Vector3(radius * 1.8, height, radius * 1.8)).abs())


func ball(key: StringName, center: Vector3, radius: Vector3, color: Color = WHITE, rings: int = 5, segments: int = 8) -> void:
	mesh_of(group).add_sphere(key, frame * center, radius, rings, segments, color)


## A flat quad on the floor / wall / table: corners in the current frame.
func quad(key: StringName, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3, color: Color = WHITE) -> void:
	mesh_of(group).add_quad_auto(key, frame * a, frame * b, frame * c, frame * d, (frame.basis * normal).normalized(), color)


## A thin rod from [param a] to [param b] (pipes, legs, cables).
func rod(key: StringName, a: Vector3, b: Vector3, radius: float, color: Color = WHITE, segments: int = 6) -> void:
	var dir: Vector3 = b - a
	var length: float = dir.length()
	if length < 0.001:
		return
	var y: Vector3 = dir / length
	var x: Vector3 = y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.BACK).normalized()
	mesh_of(group).add_cylinder(key, frame * a, radius, radius, length, segments, frame.basis * Basis(x, y, x.cross(y)), color)


## Collision box in the current frame (see-through = glass, bars).
func collide(center: Vector3, size: Vector3, see_through: bool = false) -> void:
	_add_shape(_body_now(see_through), frame * Transform3D(Basis.IDENTITY, center), size)


func _body_now(see_through: bool = false) -> StaticBody3D:
	if _set_id != &"":
		return _sets[_set_id]["glass" if see_through else "body"]
	return glass_body if see_through else body


func _add_shape(target: StaticBody3D, xform: Transform3D, size: Vector3) -> void:
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size.maxf(0.02)
	var owner_id: int = target.create_shape_owner(target)
	target.shape_owner_set_transform(owner_id, xform.orthonormalized())
	target.shape_owner_add_shape(owner_id, shape)
	_grow(xform * AABB(-size * 0.5, size))


func _grow(box_aabb: AABB) -> void:
	_bounds = _bounds.merge(box_aabb) if _has_bounds else box_aabb
	_has_bounds = true


## Soft shadow on the floor under a thing of [param size] (x, z) at [param center] (floor point).
func contact(center: Vector3, size: Vector2, strength: float = 1.0) -> void:
	var h: Vector2 = size * 0.5 + Vector2(0.2, 0.2)
	var y: float = center.y + 0.006
	var uvs: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	mesh_of(Group.FURNITURE).add_quad(&"in_contact", frame * Vector3(center.x - h.x, y, center.z - h.y),
			frame * Vector3(center.x + h.x, y, center.z - h.y), frame * Vector3(center.x + h.x, y, center.z + h.y),
			frame * Vector3(center.x - h.x, y, center.z + h.y), frame.basis.y, uvs, uvs, Color(1.0, 1.0, 1.0, strength))


## Furniture and props by name (KitFurniture, KitIndustrial): at [param at] (x, z; y = above the room's floor),
## turned by [param yaw]; its back is toward local -Z... see the catalog in docs/handoff/landmarks.md.
func put(piece: StringName, at: Vector3, yaw: float = 0.0, opts: Dictionary = {}) -> void:
	var catalog: GDScript = _catalog_cache.get(piece)
	if catalog == null:
		for c: GDScript in CATALOGS:
			for m: Dictionary in c.get_script_method_list():
				if m["name"] == String(piece):
					catalog = c
					break
			if catalog != null:
				break
		if catalog == null:
			push_warning("InteriorKit: unknown piece %s" % piece)
			return
		_catalog_cache[piece] = catalog
	var before: Transform3D = frame
	var before_group: Group = group
	frame = before * Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, at.y + (floor_y if before == Transform3D.IDENTITY else 0.0), at.z))
	group = Group.FURNITURE
	catalog.call(piece, self, opts)
	group = before_group
	frame = before


## Like put(), with the back of the piece on a wall of the present room (enter() it first): [param side] &"front"
## (z max), &"back" (z min), &"left" (x min), &"right" (x max); [param along] = the x or z on that wall.
func put_wall(piece: StringName, side: StringName, along: float, opts: Dictionary = {}) -> void:
	var at: Array = wall_at(side, along, float(opts.get("gap", 0.01)))
	put(piece, (at[0] as Vector3) + Vector3(0.0, float(opts.get("up", 0.0)), 0.0), float(at[1]), opts)


## [floor point (y 0), yaw] on the inner face of a wall of the present room, [param gap] m in front of it, facing
## into the room.
func wall_at(side: StringName, along: float, gap: float = 0.01) -> Array:
	var r: Rect2 = get_room_rect(_room_id)
	var plane: float = {&"front": r.end.y, &"back": r.position.y, &"left": r.position.x, &"right": r.end.x}[side]
	for f: Dictionary in _faces:
		if f["room"] == _room_id and f["side"] == side and along >= float(f["from"]) - 0.01 and along <= float(f["to"]) + 0.01:
			plane = f["plane"]
			break
	match side:
		&"front":
			return [Vector3(along, 0.0, plane - gap), PI]
		&"back":
			return [Vector3(along, 0.0, plane + gap), 0.0]
		&"left":
			return [Vector3(plane + gap, 0.0, along), PI * 0.5]
	return [Vector3(plane - gap, 0.0, along), -PI * 0.5]


func _note_face(axis: int, r: Dictionary, room_low: bool, s0: float, s1: float, plane: float) -> void:
	var side: StringName = &"front" if axis == 0 and room_low else (&"back" if axis == 0 else (&"right" if room_low else &"left"))
	_faces.append({"room": r["id"], "side": side, "from": s0, "to": s1, "plane": plane})


# --- Interaction, markers, lamps, texts ----------------------------------------------------------------------

## A working door with the middle of its opening at [param at] (floor); see LandmarkDoor for the options. outside:
## +1 / -1 = its +Z / -Z side is out of doors.
func door(id: StringName, at: Vector3, yaw: float, width: float, opts: Dictionary = {}) -> LandmarkDoor:
	var d: LandmarkDoor = LandmarkDoor.new()
	d.name = "Door_%s" % id
	d.door_id = id
	d.kind = opts.get("door_kind", LandmarkDoor.Kind.DOUBLE if width > 1.45 else LandmarkDoor.Kind.HINGED)
	d.width = width
	d.height = float(opts.get("h", DOOR_H))
	d.style = StringName(str(opts.get("style", "wood")))
	d.locked = bool(opts.get("locked", false))
	d.pickable = bool(opts.get("pickable", true))
	d.breachable = bool(opts.get("breachable", true))
	d.key_flag = StringName(str(opts.get("key_flag", "")))
	d.locked_prompt = str(opts.get("locked_prompt", LandmarkDoor.PROMPT_LOCKED))
	d.lock_handler = bool(opts.get("lock_handler", false))
	d.opens_for_people = bool(opts.get("opens_for_people", true))
	d.usable = bool(opts.get("usable", true))
	d.transform = frame * Transform3D(Basis(Vector3.UP, yaw), at)
	d.build(zone, floor_y, float(opts.get("outside", 0.0)))
	if bool(opts.get("start_open", false)):
		d.open_ratio = 1.0
		d._target = 1.0
		d._side = float(opts.get("swing", 1.0))
		d._apply()
	root.add_child(d)
	if _set_id != &"":
		(_sets[_set_id]["doors"] as Array).append(d)
	doors[id] = d
	_door_meshes.append_array(d.meshes)
	if _storey_info.has(storey) and zone != 0:
		(_storey_info[storey]["nodes"] as Array).append_array(d.meshes)
	return d


## Something to press E on (options: kind, hold, range, enabled, group). Missions connect to [code]landmark.interactables[id].interaction_completed[/code].
func interact(id: StringName, at: Vector3, prompt_key: String, opts: Dictionary = {}) -> Interactable:
	var item: Interactable = Interactable.new()
	item.name = "Use_%s" % id
	item.kind = StringName(str(opts.get("kind", Interactable.KIND_USE)))
	item.prompt_key = prompt_key
	item.hold_seconds = float(opts.get("hold", -1.0))
	item.range_m = float(opts.get("range", 1.7))
	item.enabled = bool(opts.get("enabled", true))
	item.position = frame * (at + Vector3(0.0, floor_y if frame == Transform3D.IDENTITY else 0.0, 0.0))
	item.target = root
	if opts.has("group"):
		item.add_to_group(opts["group"] as StringName)
	root.add_child(item)
	interactables[id] = item
	if _set_id != &"":
		(_sets[_set_id]["uses"] as Array).append(item)
	return item


## A place to take cover: he stands at [param at] with the cover in the direction of [param toward] (flat vector).
func cover(at: Vector3, toward: Vector3, low: bool = true) -> void:
	_marker(GROUP_COVER, at, toward, {"low": low})


## A place where somebody can hide (behind crates, in a wardrobe).
func hide_spot(at: Vector3, facing: Vector3 = Vector3.BACK) -> void:
	_marker(GROUP_HIDING, at, facing, {})


func _marker(group_name: StringName, at: Vector3, toward: Vector3, meta: Dictionary) -> void:
	var m: Marker3D = Marker3D.new()
	m.name = "%s_%d" % [group_name, root.get_child_count()]
	m.gizmo_extents = 0.1
	var p: Vector3 = frame * (at + Vector3(0.0, floor_y if frame == Transform3D.IDENTITY else 0.0, 0.0))
	var dir: Vector3 = (frame.basis * toward) * Vector3(1.0, 0.0, 1.0)
	m.transform = Transform3D(Basis(Vector3.UP, atan2(-dir.x, -dir.z)), p)
	for k: Variant in meta.keys():
		m.set_meta(StringName(str(k)), meta[k])
	m.add_to_group(group_name)
	root.add_child(m)


## A lamp of the present room: its fixture and a candidate for the real light pool. Kinds: tube, panel, bulb,
## pendant, dome, wall, none (light only). [param at].y counts from the floor; default = the ceiling.
func lamp(kind: StringName, at: Vector2, opts: Dictionary = {}) -> void:
	var y: float = float(opts.get("y", clear_h))
	var energy: float = float(opts.get("energy", 0.9))
	var reach: float = float(opts.get("range", 7.0))
	var color: Color = opts.get("color", lights.zones[zone]["color"])
	var before: Group = group
	group = Group.CEILING if kind in [&"tube", &"panel", &"dome"] else Group.FURNITURE
	var before_frame: Transform3D = frame
	frame = before_frame * Transform3D(Basis(Vector3.UP, float(opts.get("yaw", 0.0))), Vector3(at.x, floor_y + y, at.y))
	var drop: float = 0.2
	match kind:
		&"tube":
			box(&"in_metal", Vector3(0.0, -0.03, 0.0), Vector3(1.26, 0.05, 0.2), Color(0.72, 0.72, 0.7))
			box(&"in_lamp", Vector3(0.0, -0.07, 0.05), Vector3(1.2, 0.035, 0.035), color, false, false)
			box(&"in_lamp", Vector3(0.0, -0.07, -0.05), Vector3(1.2, 0.035, 0.035), color, false, false)
		&"panel":
			box(&"in_metal", Vector3(0.0, -0.01, 0.0), Vector3(1.24, 0.03, 0.64), Color(0.7, 0.7, 0.7))
			box(&"in_lamp", Vector3(0.0, -0.02, 0.0), Vector3(1.14, 0.03, 0.54), color, false, false)
		&"dome":
			cyl(&"in_metal", Vector3(0.0, -0.03, 0.0), 0.2, 0.03, Color(0.6, 0.55, 0.4), 12)
			ball(&"in_lamp", Vector3(0.0, -0.05, 0.0), Vector3(0.17, 0.1, 0.17), color, 4, 10)
		&"bulb":
			drop = float(opts.get("drop", 0.5))
			rod(&"in_solid", Vector3(0.0, 0.0, 0.0), Vector3(0.0, -drop + 0.05, 0.0), 0.008, Color(0.05, 0.05, 0.05), 4)
			cyl(&"in_solid", Vector3(0.0, -drop, 0.0), 0.022, 0.07, Color(0.1, 0.1, 0.1), 6)
			ball(&"in_lamp", Vector3(0.0, -drop - 0.04, 0.0), Vector3(0.04, 0.055, 0.04), color, 5, 8)
		&"pendant":
			drop = float(opts.get("drop", 0.9))
			rod(&"in_solid", Vector3(0.0, 0.0, 0.0), Vector3(0.0, -drop + 0.1, 0.0), 0.01, Color(0.05, 0.05, 0.05), 4)
			cyl(&"in_metal", Vector3(0.0, -drop, 0.0), 0.24, 0.16, opts.get("shade", Color(0.16, 0.24, 0.2)), 14, 0.05)
			cyl(&"in_lamp", Vector3(0.0, -drop - 0.01, 0.0), 0.2, 0.012, color, 14)
			ball(&"in_lamp", Vector3(0.0, -drop - 0.01, 0.0), Vector3(0.07, 0.06, 0.07), color, 4, 8)
			drop += 0.15
		&"wall":
			box(&"in_metal", Vector3(0.0, 0.0, 0.03), Vector3(0.1, 0.16, 0.05), Color(0.5, 0.45, 0.33))
			ball(&"in_lamp", Vector3(0.0, 0.05, 0.12), Vector3(0.08, 0.1, 0.08), color, 5, 8)
			drop = 0.0
	frame = before_frame
	group = before
	var forward: Vector3 = Basis(Vector3.UP, float(opts.get("yaw", 0.0))) * Vector3(0.0, 0.0, 0.4 if kind == &"wall" else 0.0)
	lights.add_fixture(zone, frame * (Vector3(at.x, floor_y + y - drop - 0.1, at.y) + forward), color, energy, reach)


## A text on a wall or door (tr key), facing +Z turned by [param yaw]. Options: size (letter height m), color, wall
## (false = it glows by itself), id (to change it later: kit.get_label(id)).
func label(text_key: String, at: Vector3, yaw: float, opts: Dictionary = {}) -> void:
	_labels.append({"key": text_key, "xf": frame * Transform3D(Basis(Vector3.UP, yaw), at + Vector3(0.0, floor_y if frame == Transform3D.IDENTITY else 0.0, 0.0)),
			"size": float(opts.get("size", 0.16)), "color": opts.get("color", Color(0.92, 0.9, 0.84)), "zone": zone,
			"glow": bool(opts.get("glow", false)), "id": StringName(str(opts.get("id", text_key))), "range": float(opts.get("range", 24.0)),
			"storey": storey if zone != 0 else 99, "set": _set_id})


## A painted / lit sign board (WorldSignFactory) of [param size] m, facing +Z turned by [param yaw].
func sign_board(text_key: String, size: Vector2, at: Vector3, yaw: float, opts: Dictionary = {}) -> void:
	_signs.append({"key": text_key, "size": size, "xf": frame * Transform3D(Basis(Vector3.UP, yaw), at), "bg": opts.get("bg", Color(0.08, 0.1, 0.12)),
			"fg": opts.get("fg", Color(0.96, 0.93, 0.82)), "border": opts.get("border", Color(0.8, 0.72, 0.45)), "night": float(opts.get("night", 1.2)),
			"day": float(opts.get("day", 0.1)), "id": StringName(str(opts.get("id", text_key))), "set": _set_id})


# --- Stairs, ladders, rails, roofs ---------------------------------------------------------------------------

## A straight flight in the current frame's floor plan: foot at [param foot] (x, z), climbing toward -Z turned by
## [param yaw], up [param rise] m over [param run] m. Options: style (&"solid", &"open" = steel), rails
## (&"both", &"left", &"right", &"none"), tread / side (keys + colours), y (height of the foot above the floor).
func stairs(foot: Vector2, yaw: float, width: float, rise: float, run: float, opts: Dictionary = {}) -> void:
	var before: Transform3D = frame
	var y0: float = floor_y + float(opts.get("y", 0.0))
	frame = before * Transform3D(Basis(Vector3.UP, yaw), Vector3(foot.x, y0, foot.y))
	var g: Group = group
	group = opts.get("group", Group.SHELL)
	_flight(width, rise, run, opts)
	group = g
	frame = before
	_stairs_points(before * Vector3(foot.x, y0, foot.y), before * (Vector3(foot.x, y0 + rise, foot.y) + Basis(Vector3.UP, yaw) * Vector3(0.0, 0.0, -run)))


func _flight(width: float, rise: float, run: float, opts: Dictionary) -> void:
	var open_style: bool = opts.get("style", &"solid") == &"open"
	var tread_key: StringName = opts.get("tread", &"in_grating" if open_style else &"in_concrete")
	var tread_color: Color = opts.get("tread_color", WHITE)
	var n: int = maxi(2, ceili(rise / STEP_RISE))
	var r: float = rise / float(n)
	var t: float = run / float(n)
	for k: int in n:
		var y: float = float(k + 1) * r
		var z: float = -(float(k) + 0.5) * t
		if open_style:
			box(tread_key, Vector3(0.0, y - 0.02, z), Vector3(width, 0.04, t + 0.03), tread_color, false, false)
		else:
			var h: float = minf(y, r + 0.34)
			box(tread_key, Vector3(0.0, y - h * 0.5, z), Vector3(width, h, t), tread_color, false, false)
			box(&"in_solid", Vector3(0.0, y - 0.015, z + t * 0.5 + 0.004), Vector3(width, 0.03, 0.012), opts.get("nosing", Color(0.3, 0.29, 0.27)))
	# Walk surface: a ramp through the middle of the treads, then the last bit flat.
	var angle: float = atan2(r, t)
	var length: float = sqrt(rise * rise + run * run)
	var up: Vector3 = Vector3(0.0, cos(angle), sin(angle))
	var mid: Vector3 = Vector3(0.0, rise * 0.5, -run * 0.5 + t * 0.5) - up * 0.1
	_add_shape(_body_now(), frame * Transform3D(Basis(Vector3.RIGHT, angle), mid), Vector3(width, 0.2, length))
	_add_shape(_body_now(), frame * Transform3D(Basis.IDENTITY, Vector3(0.0, rise - 0.1, -run + t * 0.25 - 0.06)), Vector3(width, 0.2, t * 0.5 + 0.12))
	if open_style:
		for sx: float in [-1.0, 1.0]:
			box_xf(&"in_metal", Transform3D(Basis(Vector3.RIGHT, angle), Vector3(sx * (width * 0.5 + 0.02), rise * 0.5 - 0.08, -run * 0.5)), Vector3(0.05, 0.2, length), Color(0.2, 0.21, 0.22))
	elif bool(opts.get("closed", true)):
		# Nobody walks into the low space under a solid flight.
		for q: int in range(1, 4):
			var hq: float = rise * float(q) / 4.0 - 0.12
			if hq > 0.05:
				collide(Vector3(0.0, hq * 0.5, -run * (float(q) + 0.5) / 4.0), Vector3(width, hq, run * 0.25))
	var rails: StringName = opts.get("rails", &"both")
	for side: float in [-1.0, 1.0]:
		if rails == &"none" or (rails == &"left" and side > 0.0) or (rails == &"right" and side < 0.0):
			continue
		_slope_rail(side * (width * 0.5 - 0.03), rise, run, angle, length, opts.get("rail_color", Color(0.14, 0.15, 0.16)))


func _slope_rail(x: float, rise: float, run: float, angle: float, length: float, color: Color) -> void:
	var b: Basis = Basis(Vector3.RIGHT, angle)
	box_xf(&"in_metal", Transform3D(b, Vector3(x, rise * 0.5 + 0.95, -run * 0.5)), Vector3(0.05, 0.05, length), color)
	box_xf(&"in_metal", Transform3D(b, Vector3(x, rise * 0.5 + 0.5, -run * 0.5)), Vector3(0.025, 0.025, length), color)
	var posts: int = maxi(2, int(run / 0.9))
	for k: int in posts + 1:
		var f: float = float(k) / float(posts)
		box(&"in_metal", Vector3(x, rise * f + 0.47, -run * f), Vector3(0.035, 0.95, 0.035), color)
	_add_shape(_body_now(true), frame * Transform3D(b, Vector3(x, rise * 0.5 + 0.55, -run * 0.5)), Vector3(0.05, 1.0, length))


## A stair well with two flights and a landing, filling [param rect] (at least 2.5 x 4.2 m): the way in and the way
## out are both at the side [param front_yaw] looks to (0 = +Z). It goes from this storey's floor up to
## [param y_top] (absolute); cut the ceiling here and the floor above with the same rect. [param rail_top]: guard
## the edge on the upper floor (false when the next flight starts there). [param mirror]: start on the left;
## [param landing]: its depth (default = the width of a flight).
func stairs_u(rect: Rect2, front_yaw: float, y_top: float, rail_top: bool = true, opts: Dictionary = {}) -> void:
	var r: Rect2 = rect.abs()
	var turned: bool = absf(sin(front_yaw)) > 0.5
	var w: float = r.size.y if turned else r.size.x
	var d: float = r.size.x if turned else r.size.y
	var c: Vector2 = r.get_center()
	var fwd: Vector3 = Basis(Vector3.UP, front_yaw) * Vector3(0.0, 0.0, d * 0.5)
	var before: Transform3D = frame
	var g: Group = group
	group = Group.SHELL
	var base: Transform3D = before * Transform3D(Basis(Vector3.UP, front_yaw), Vector3(c.x + fwd.x, floor_y, c.y + fwd.z))
	var rise: float = y_top - floor_y
	var lane: float = (w - 0.12) * 0.5
	var landing: float = float(opts.get("landing", lane))
	var run: float = d - landing
	var m: float = -1.0 if bool(opts.get("mirror", false)) else 1.0
	var flight_opts: Dictionary = opts.duplicate()
	flight_opts["rails"] = &"left" if m > 0.0 else &"right"
	# Over another flight the space below must stay free (heads of people on the stairs there).
	for hole: Rect2 in _holes:
		if hole.intersects(r.grow(-0.2)):
			flight_opts["closed"] = false
	var tread_key: StringName = opts.get("tread", &"in_grating" if opts.get("style", &"solid") == &"open" else &"in_concrete")
	# Lower flight on the right, landing at the back, upper flight on the left coming back.
	frame = base * Transform3D(Basis.IDENTITY, Vector3(m * (lane + 0.12) * 0.5, 0.0, 0.0))
	_flight(lane, rise * 0.5, run, flight_opts)
	frame = base
	box(tread_key, Vector3(0.0, rise * 0.5 - 0.1, -d + landing * 0.5), Vector3(w, 0.2, landing), opts.get("tread_color", WHITE), true, false)
	frame = base * Transform3D(Basis(Vector3.UP, PI), Vector3(-m * (lane + 0.12) * 0.5, rise * 0.5, -run))
	flight_opts["closed"] = false
	_flight(lane, rise * 0.5, run, flight_opts)
	if rail_top:
		frame = base
		_rail_line(Vector3(m * 0.06, rise, 0.03), Vector3(m * w * 0.5, rise, 0.03), Color(0.14, 0.15, 0.16))
	frame = before
	group = g
	_stairs_points(base.origin, base.origin + Vector3(0.0, rise, 0.0))


func _stairs_points(low: Vector3, high: Vector3) -> void:
	_stair_ends.append(low)
	_stair_ends.append(high)


## Guard rail from [param a] to [param b] (floor points, absolute y), with collision.
func rail(a: Vector3, b: Vector3, color: Color = Color(0.14, 0.15, 0.16)) -> void:
	var g: Group = group
	if group == Group.FURNITURE:
		group = Group.SHELL if zone != 0 else Group.DETAIL
	_rail_line(a, b, color)
	group = g


func _rail_line(a: Vector3, b: Vector3, color: Color) -> void:
	var dir: Vector3 = b - a
	var length: float = dir.length()
	if length < 0.05:
		return
	var yaw: float = atan2(-dir.z, dir.x)
	var mid: Vector3 = (a + b) * 0.5
	var basis: Basis = Basis(Vector3.UP, yaw)
	for y: float in [RAIL_H, RAIL_H * 0.55, 0.12]:
		box_xf(&"in_metal", Transform3D(basis, mid + Vector3(0.0, y, 0.0)), Vector3(length, 0.045 if y == RAIL_H else 0.025, 0.045 if y == RAIL_H else 0.025), color)
	var posts: int = maxi(1, int(length / 1.1))
	for k: int in posts + 1:
		box(&"in_metal", a.lerp(b, float(k) / float(posts)) + Vector3(0.0, RAIL_H * 0.5, 0.0), Vector3(0.04, RAIL_H, 0.04), color)
	_add_shape(_body_now(true), frame * Transform3D(basis, mid + Vector3(0.0, RAIL_H * 0.5, 0.0)), Vector3(length, RAIL_H, 0.06))


## A ladder: foot at [param foot] (absolute y), leaning on what is behind it (-Z turned by [param yaw]), [param
## height] m up. Options: top_exit (local point), prompt_up, prompt_down, cage (safety hoops), color.
func ladder(foot: Vector3, yaw: float, height: float, opts: Dictionary = {}) -> LandmarkLadder:
	var node: LandmarkLadder = LandmarkLadder.new()
	node.name = "Ladder%d" % ladders.size()
	node.transform = frame * Transform3D(Basis(Vector3.UP, yaw), foot)
	node.height = height
	node.top_exit = opts.get("top_exit", Vector3.INF)
	node.prompt_up = str(opts.get("prompt_up", LandmarkLadder.PROMPT_UP))
	node.prompt_down = str(opts.get("prompt_down", LandmarkLadder.PROMPT_DOWN))
	node.build()
	root.add_child(node)
	ladders.append(node)
	var before: Transform3D = frame
	var g: Group = group
	group = Group.SHELL if zone != 0 else Group.DETAIL
	frame = node.transform
	var color: Color = opts.get("color", Color(0.22, 0.23, 0.24))
	var top: float = height + (0.95 if bool(opts.get("grab", true)) else 0.0)
	for sx: float in [-0.23, 0.23]:
		box(&"in_metal", Vector3(sx, top * 0.5, 0.08), Vector3(0.05, top, 0.03), color)
	var rungs: int = int(height / 0.3)
	for k: int in rungs:
		box(&"in_metal", Vector3(0.0, 0.25 + float(k) * 0.3, 0.08), Vector3(0.44, 0.028, 0.028), color, false, false)
	for y: float in [0.5, height - 0.4]:
		for sx2: float in [-0.23, 0.23]:
			box(&"in_metal", Vector3(sx2, y, 0.02), Vector3(0.03, 0.03, 0.12), color, false, false)
	if bool(opts.get("cage", false)):
		var yc: float = 2.4
		while yc < top:
			for q: int in 7:
				var a0: float = PI * float(q) / 7.0
				var a1: float = PI * float(q + 1) / 7.0
				rod(&"in_metal", Vector3(cos(a0) * 0.38, yc, 0.08 + sin(a0) * 0.62), Vector3(cos(a1) * 0.38, yc, 0.08 + sin(a1) * 0.62), 0.012, color, 4)
			yc += 0.9
		for q2: int in 5:
			var a2: float = PI * (float(q2) + 1.0) / 6.0
			rod(&"in_metal", Vector3(cos(a2) * 0.38, 2.4, 0.08 + sin(a2) * 0.62), Vector3(cos(a2) * 0.38, top, 0.08 + sin(a2) * 0.62), 0.01, color, 4)
	frame = before
	group = g
	_stairs_points(node.transform.origin, node.transform * Vector3(0.0, height, 0.0))
	return node


## Fire escape on the front (z = [param z]) from x0 to x1 (at least 6.5 m): steel platforms at the [param levels]
## (absolute floor heights) joined by flights one can walk (up toward x0, back along the wall to x1), and at the
## bottom a ladder (E) at the x1 end. Needs 3 m of free sidewalk. The last level may be the roof edge: give the
## roof a parapet gap from x0 to x0 + 1.05 (roof option "gaps": [&"front", x0, x0 + 1.05]).
func fire_escape(x0: float, x1: float, z: float, levels: Array[float], opts: Dictionary = {}) -> LandmarkLadder:
	var g: Group = group
	group = Group.DETAIL
	var before_zone: int = zone
	zone = 0
	var depth: float = float(opts.get("depth", 2.4))
	var color: Color = Color(0.12, 0.13, 0.13)
	var cx: float = (x0 + x1) * 0.5
	var len_x: float = x1 - x0
	var lane: float = depth * 0.5
	var end_w: float = 1.05
	for k: int in levels.size():
		var y: float = levels[k]
		var last: bool = k + 1 == levels.size()
		box(&"in_grating", Vector3(cx, y - 0.03, z + lane * 0.5), Vector3(len_x, 0.05, lane), WHITE, true, false)
		for side: float in [-1.0, 1.0]:
			# The outer strip exists only at the ends: x0 = where the flight from below arrives, x1 = where the next starts.
			if (side < 0.0 and k == 0) or (side > 0.0 and last):
				continue
			var ex: float = x0 + end_w * 0.5 if side < 0.0 else x1 - end_w * 0.5
			box(&"in_grating", Vector3(ex, y - 0.03, z + lane * 1.5), Vector3(end_w, 0.05, lane), WHITE, true, false)
			_rail_line(Vector3(x0 if side < 0.0 else x1, y, z + 0.05), Vector3(x0 if side < 0.0 else x1, y, z + depth), color)
			if not (k == 0 and side > 0.0):
				_rail_line(Vector3(ex - end_w * 0.5, y, z + depth), Vector3(ex + end_w * 0.5, y, z + depth), color)
			for bz: float in [z + 0.1, z + depth - 0.05]:
				box(&"in_metal", Vector3(ex, y - 0.09, bz), Vector3(end_w, 0.08, 0.06), color)
			rod(&"in_metal", Vector3(ex, y - 0.06, z + depth - 0.1), Vector3(ex, y - 1.0, z + 0.02), 0.025, color, 5)
		if k == 0:
			_rail_line(Vector3(x0, y, z + 0.05), Vector3(x0, y, z + lane), color)
		if last:
			_rail_line(Vector3(x1, y, z + 0.05), Vector3(x1, y, z + lane), color)
		box(&"in_metal", Vector3(cx, y - 0.09, z + lane), Vector3(len_x, 0.1, 0.06), color)
		_rail_line(Vector3(x0 + (end_w if k > 0 else 0.0), y, z + lane), Vector3(x1 - (end_w if not last else 0.0), y, z + lane), color)
		if not last:
			var f: Transform3D = frame
			frame = f * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x1 - end_w, y, z + lane * 1.5))
			_flight(lane - 0.08, levels[k + 1] - y, len_x - end_w * 2.0, {"style": &"open", "rails": &"right"})
			frame = f
	var ground_y: float = float(opts.get("ground_y", 0.15))
	var lad: LandmarkLadder = ladder(Vector3(x1 - end_w * 0.5, ground_y, z + depth + 0.1), 0.0, levels[0] - ground_y,
			{"top_exit": Vector3(0.0, levels[0] - ground_y, -0.6), "prompt_up": "LM_FIRE_ESCAPE_UP", "grab": false, "color": color})
	zone = before_zone
	group = g
	return lad


## A floor slab in the air (gallery, landing, office roof): top at [param y] (absolute), with collision. Options:
## top, under (keys), edge (Color of the rim), t (thickness).
func deck(rect: Rect2, y: float, opts: Dictionary = {}) -> void:
	var r: Rect2 = rect.abs()
	var t: float = float(opts.get("t", 0.18))
	var g: Group = group
	if group == Group.FURNITURE:
		group = Group.SHELL if zone != 0 else Group.DETAIL
	var c: Vector2 = r.get_center()
	quad(opts.get("top", &"in_grating"), Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, y, r.position.y), Vector3(r.end.x, y, r.end.y), Vector3(r.position.x, y, r.end.y), Vector3.UP)
	quad(opts.get("under", &"in_corrugated"), Vector3(r.position.x, y - t, r.position.y), Vector3(r.end.x, y - t, r.position.y), Vector3(r.end.x, y - t, r.end.y), Vector3(r.position.x, y - t, r.end.y), Vector3.DOWN)
	var edge: Color = opts.get("edge", Color(0.28, 0.3, 0.32))
	for e: Array in [[Vector3(c.x, y - t * 0.5, r.position.y + 0.03), Vector3(r.size.x, t, 0.06)], [Vector3(c.x, y - t * 0.5, r.end.y - 0.03), Vector3(r.size.x, t, 0.06)],
			[Vector3(r.position.x + 0.03, y - t * 0.5, c.y), Vector3(0.06, t, r.size.y)], [Vector3(r.end.x - 0.03, y - t * 0.5, c.y), Vector3(0.06, t, r.size.y)]]:
		box(&"in_metal", e[0] as Vector3, (e[1] as Vector3) + Vector3(0.002, 0.002, 0.002), edge, false, false)
	collide(Vector3(c.x, y - t * 0.5, c.y), Vector3(r.size.x, t, r.size.y))
	group = g


## Flat roof over [param rect] with its surface at [param y]: slab, parapet, collision. Options: parapet (height,
## 0 = none), gaps (Array of [side, from, to]: side &"front" / &"back" / &"left" / &"right", along x or z), key,
## holes (Array[Rect2], for a hatch or stairs), coping, facade.
func roof(rect: Rect2, y: float, opts: Dictionary = {}) -> void:
	var r: Rect2 = rect.abs()
	var g: Group = group
	var before_zone: int = zone
	group = Group.OUTER
	zone = 0
	var im: InteriorMesh = mesh_of(Group.OUTER)
	var key: StringName = opts.get("key", &"in_roof")
	var holes: Array[Rect2] = []
	for h: Variant in opts.get("holes", []) as Array:
		holes.append((h as Rect2).abs())
	for piece: Rect2 in cut_rect(r, holes):
		im.add_quad_auto(key, frame * Vector3(piece.position.x, y, piece.position.y), frame * Vector3(piece.end.x, y, piece.position.y),
				frame * Vector3(piece.end.x, y, piece.end.y), frame * Vector3(piece.position.x, y, piece.end.y), Vector3.UP)
		collide(Vector3(piece.get_center().x, y - 0.12, piece.get_center().y), Vector3(piece.size.x, 0.24, piece.size.y))
	var ph: float = float(opts.get("parapet", 0.9))
	if ph > 0.0:
		var t: float = 0.28
		var wall_key: StringName = opts.get("facade", facade)
		var gaps: Array = opts.get("gaps", [])
		for side: StringName in [&"front", &"back", &"left", &"right"]:
			var along_x: bool = side == &"front" or side == &"back"
			var s0: float = r.position.x if along_x else r.position.y
			var s1: float = r.end.x if along_x else r.end.y
			var at: float = 0.0
			match side:
				&"front":
					at = r.end.y - t * 0.5
				&"back":
					at = r.position.y + t * 0.5
				&"left":
					at = r.position.x + t * 0.5
				&"right":
					at = r.end.x - t * 0.5
			var cursor: float = s0
			var cuts: Array[Vector2] = []
			for gap: Variant in gaps:
				if StringName(str((gap as Array)[0])) == side:
					cuts.append(Vector2(float((gap as Array)[1]), float((gap as Array)[2])))
			cuts.sort()
			cuts.append(Vector2(s1, s1))
			for cut: Vector2 in cuts:
				if cut.x - cursor > 0.02:
					var cc: float = (cursor + cut.x) * 0.5
					var ln: float = cut.x - cursor
					var center: Vector3 = Vector3(cc, y + ph * 0.5, at) if along_x else Vector3(at, y + ph * 0.5, cc)
					var size: Vector3 = Vector3(ln, ph, t) if along_x else Vector3(t, ph, ln)
					box(wall_key, center, size, Color(0.5, 0.5, 0.0, 0.3), true)
					var gg: Group = group
					group = Group.DETAIL
					box(opts.get("coping", trim), center + Vector3(0.0, ph * 0.5 + 0.04, 0.0), size * Vector3(1.0, 0.0, 1.0) + Vector3(0.1 if not along_x else 0.0, 0.08, 0.1 if along_x else 0.0))
					group = gg
				cursor = cut.y
	group = g
	zone = before_zone


## The guard nobody sees along the edges of a roof one can walk on: nobody falls off by mistake (partE, roofs). It lets
## looks and shots through. [param gaps] = [side, from, to] like in roof(): where the way goes on.
func roof_guard(rect: Rect2, y: float, gaps: Array = []) -> void:
	var r: Rect2 = rect.abs().grow(-0.12)
	for side: StringName in [&"front", &"back", &"left", &"right"]:
		var along_x: bool = side == &"front" or side == &"back"
		var from: float = r.position.x if along_x else r.position.y
		var to: float = r.end.x if along_x else r.end.y
		var cuts: Array[Vector2] = []
		for gap: Variant in gaps:
			if StringName(str((gap as Array)[0])) == side:
				cuts.append(Vector2(float((gap as Array)[1]), float((gap as Array)[2])))
		cuts.sort()
		cuts.append(Vector2(to, to))
		for cut: Vector2 in cuts:
			if cut.x - from > 0.05:
				if along_x:
					var z: float = r.end.y if side == &"front" else r.position.y
					guard_line(Vector3(from, y, z), Vector3(cut.x, y, z))
				else:
					var x: float = r.end.x if side == &"right" else r.position.x
					guard_line(Vector3(x, y, from), Vector3(x, y, cut.x))
			from = maxf(from, cut.y)


## One piece of such a guard between two floor points in line with the axes (beside a plank).
func guard_line(a: Vector3, b: Vector3) -> void:
	collide((a + b) * 0.5 + Vector3.UP * GUARD_M * 0.5, Vector3(maxf(absf(b.x - a.x), GUARD_T), GUARD_M, maxf(absf(b.z - a.z), GUARD_T)), true)


## Upper floors nobody enters: a block with the city's window shader from y0 to y1 over [param rect] (walls only, one
## collision box). Options: floors, cols / side_cols (window columns; 0 = plain), window (w, h), rnd, sides (which
## faces: "fblr"), trims (sills and lintels on the front).
func facade_block(rect: Rect2, y0: float, y1: float, opts: Dictionary = {}) -> void:
	var r: Rect2 = rect.abs()
	var im: InteriorMesh = mesh_of(Group.OUTER)
	var key: StringName = opts.get("facade", facade)
	var floors: int = int(opts.get("floors", maxi(1, roundi((y1 - y0) / 3.3))))
	var cols: int = int(opts.get("cols", maxi(1, roundi(r.size.x / 3.1))))
	var side_cols: int = int(opts.get("side_cols", maxi(1, roundi(r.size.y / 3.6))))
	var win: Vector2 = opts.get("window", Vector2(0.42, 0.52))
	var rnd: float = float(opts.get("rnd", 0.4))
	var sides: String = str(opts.get("sides", "fblr"))
	var h: float = y1 - y0
	var x0: float = r.position.x
	var x1: float = r.end.x
	var z0: float = r.end.y
	var z1: float = r.position.y
	for s: String in sides:
		var n: int = cols if s in ["f", "b"] else side_cols
		var color: Color = Color(win.x, win.y, 1.0 if n > 0 else 0.0, rnd)
		n = maxi(n, 1)
		match s:
			"f":
				_facade_quad(im, key, Vector3(x0, y0, z0), Vector3(x1, y0, z0), h, Vector3.BACK, n, floors, color)
			"b":
				_facade_quad(im, key, Vector3(x1, y0, z1), Vector3(x0, y0, z1), h, Vector3.FORWARD, n, floors, color)
			"l":
				_facade_quad(im, key, Vector3(x0, y0, z1), Vector3(x0, y0, z0), h, Vector3.LEFT, n, floors, color)
			"r":
				_facade_quad(im, key, Vector3(x1, y0, z0), Vector3(x1, y0, z1), h, Vector3.RIGHT, n, floors, color)
	if bool(opts.get("solid", true)):
		collide(Vector3(r.get_center().x, (y0 + y1) * 0.5, r.get_center().y), Vector3(r.size.x, h, r.size.y))
	if bool(opts.get("trims", true)) and cols > 0 and sides.contains("f"):
		var g: Group = group
		group = Group.DETAIL
		var cell: float = r.size.x / float(cols)
		var fh: float = h / float(floors)
		for f: int in floors:
			var y_sill: float = y0 + (float(f) + BuildingKit.WINDOW_TOP_OFFSET) * fh
			for k: int in cols:
				var cx: float = x0 + (float(k) + 0.5) * cell
				box(trim, Vector3(cx, y_sill - 0.05, z0 + 0.07), Vector3(cell * win.x + 0.3, 0.1, 0.16))
				box(trim, Vector3(cx, y_sill + win.y * fh + 0.12, z0 + 0.04), Vector3(cell * win.x + 0.36, 0.22, 0.1))
		group = g


func _facade_quad(im: InteriorMesh, key: StringName, a: Vector3, b: Vector3, h: float, normal: Vector3, cols: int, rows: int, color: Color) -> void:
	var up: Vector3 = Vector3(0.0, h, 0.0)
	var length: float = a.distance_to(b)
	var u0: float = a.x + a.z
	im.add_quad(key, frame * a, frame * b, frame * (b + up), frame * (a + up), (frame.basis * normal).normalized(),
			PackedVector2Array([Vector2.ZERO, Vector2(cols, 0.0), Vector2(cols, rows), Vector2(0.0, rows)]),
			PackedVector2Array([Vector2(u0, a.y), Vector2(u0 + length, a.y), Vector2(u0 + length, a.y + h), Vector2(u0, a.y + h)]), color)


## Cornice and belt course along the front (and optionally the sides) of [param rect] at height [param y].
func cornice(rect: Rect2, y: float, opts: Dictionary = {}) -> void:
	var r: Rect2 = rect.abs()
	var g: Group = group
	group = Group.DETAIL
	var key: StringName = opts.get("key", trim)
	var out: float = float(opts.get("out", 0.4))
	var h: float = float(opts.get("h", 0.45))
	var z0: float = r.end.y
	box(key, Vector3(r.get_center().x, y - h * 0.5, z0 + out * 0.5), Vector3(r.size.x + out * 2.0, h, out), WHITE, false, false)
	if bool(opts.get("brackets", true)):
		var n: int = maxi(2, int(r.size.x / 1.5))
		for k: int in n + 1:
			box(key, Vector3(r.position.x + r.size.x * float(k) / float(n), y - h - 0.18, z0 + 0.1), Vector3(0.18, 0.38, 0.2), WHITE, false, false)
	group = g


## Ground slab of the lot over [param rect]: top at the sidewalk's height (0.15), with a sloped edge so people can
## step on it from the bare ground. [param key]: sidewalk, asphalt, ground or an in_* floor.
func ground_slab(rect: Rect2, key: StringName = &"sidewalk", holes: Array[Rect2] = [], y: float = StreetKit.CURB_HEIGHT,
		skirts: bool = true) -> void:
	var r: Rect2 = rect.abs()
	var g: Group = group
	group = Group.OUTER
	var before_zone: int = zone
	zone = 0
	var im: InteriorMesh = mesh_of(Group.OUTER)
	for piece: Rect2 in cut_rect(r, holes):
		im.add_quad_auto(key, frame * Vector3(piece.position.x, y, piece.position.y), frame * Vector3(piece.end.x, y, piece.position.y),
				frame * Vector3(piece.end.x, y, piece.end.y), frame * Vector3(piece.position.x, y, piece.end.y), Vector3.UP)
		collide(Vector3(piece.get_center().x, y - 0.2, piece.get_center().y), Vector3(piece.size.x, 0.4, piece.size.y))
	if skirts and y > 0.02:
		var w: float = 0.6
		var angle: float = atan2(y, w)
		var ln: float = sqrt(y * y + w * w)
		var c: Vector2 = r.get_center()
		for side: Array in [[Vector3(c.x, 0.0, r.position.y), PI, r.size.x], [Vector3(r.position.x, 0.0, c.y), -PI * 0.5, r.size.y], [Vector3(r.end.x, 0.0, c.y), PI * 0.5, r.size.y]]:
			var f: Transform3D = frame
			frame = f * Transform3D(Basis(Vector3.UP, float(side[1])), side[0] as Vector3)
			var up: Vector3 = Vector3(0.0, cos(angle), sin(angle))
			_add_shape(_body_now(), frame * Transform3D(Basis(Vector3.RIGHT, angle), Vector3(0.0, y * 0.5, w * 0.5) - up * 0.1), Vector3(float(side[2]), 0.2, ln))
			im.add_quad_auto(&"curb", frame * Vector3(-float(side[2]) * 0.5, y, 0.0), frame * Vector3(float(side[2]) * 0.5, y, 0.0),
					frame * Vector3(float(side[2]) * 0.5, 0.0, w), frame * Vector3(-float(side[2]) * 0.5, 0.0, w), frame.basis * up)
			frame = f
	group = g
	zone = before_zone


# --- Walls -------------------------------------------------------------------------------------------------

func _build_walls(outer_y0: float) -> void:
	# Every room edge as [axis, coordinate, from, to, side]: side -1 = the room is on the smaller side of the line.
	var lines: Dictionary[String, Array] = {}
	for r: Dictionary in _rooms:
		var q: Rect2 = r["rect"]
		for e: Array in [[0, q.position.y, q.position.x, q.end.x, 1], [0, q.end.y, q.position.x, q.end.x, -1],
				[1, q.position.x, q.position.y, q.end.y, 1], [1, q.end.x, q.position.y, q.end.y, -1]]:
			var key: String = "%d|%d" % [e[0], roundi(float(e[1]) * 100.0)]
			if not lines.has(key):
				lines[key] = []
			lines[key].append([e, r])
	var keys: Array = lines.keys()
	keys.sort()
	for key2: String in keys:
		var axis: int = int(key2.get_slice("|", 0))
		var edges: Array = lines[key2]
		var c: float = float((edges[0][0] as Array)[1])
		var stops: Array[float] = []
		for item: Array in edges:
			for s: float in [float(item[0][2]), float(item[0][3])]:
				if not _has_near(stops, s):
					stops.append(s)
		stops.sort()
		var run: Dictionary = {}
		for k: int in stops.size() - 1:
			var mid: float = (stops[k] + stops[k + 1]) * 0.5
			var low: Dictionary = {}
			var high: Dictionary = {}
			for item2: Array in edges:
				var e2: Array = item2[0]
				if mid > float(e2[2]) and mid < float(e2[3]):
					if int(e2[4]) < 0:
						low = item2[1]
					else:
						high = item2[1]
			var same: bool = not run.is_empty() and run["low"] == low and run["high"] == high
			if same:
				run["to"] = stops[k + 1]
			else:
				if not run.is_empty():
					_wall_run(axis, c, run, outer_y0)
				run = {"low": low, "high": high, "from": stops[k], "to": stops[k + 1]}
		if not run.is_empty():
			_wall_run(axis, c, run, outer_y0)


static func _has_near(list: Array[float], v: float) -> bool:
	for x: float in list:
		if absf(x - v) < 0.01:
			return true
	return false


func _wall_run(axis: int, c: float, run: Dictionary, outer_y0: float) -> void:
	var low: Dictionary = run["low"]
	var high: Dictionary = run["high"]
	if (low.is_empty() and high.is_empty()) or (not low.is_empty() and not high.is_empty() and low["id"] == high["id"]):
		return
	var s0: float = run["from"]
	var s1: float = run["to"]
	var mine: Array[Dictionary] = []
	for o: Dictionary in _openings:
		var at: Vector2 = o["at"]
		var along: float = at.x if axis == 0 else at.y
		var across: float = at.y if axis == 0 else at.x
		if absf(across - c) < 0.2 and along > s0 and along < s1:
			var cut: Dictionary = o.duplicate()
			cut["a"] = along - float(o["w"]) * 0.5
			cut["b"] = along + float(o["w"]) * 0.5
			mine.append(cut)
	mine.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return float(p["a"]) < float(q["a"]))
	var exterior: bool = low.is_empty() or high.is_empty()
	var y0: float = floor_y
	var y1: float = floor_y + clear_h
	if exterior:
		var room_low: bool = high.is_empty()
		var r: Dictionary = low if room_low else high
		var wall_t: float = float(r.get("wall_t", WALL_OUT))
		var inner: float = c - wall_t if room_low else c + wall_t
		y1 = floor_y + float(r.get("height", clear_h))
		zone = r["zone"]
		if not mine.is_empty():
			_storey_info[storey]["closed"] = false
		_note_face(axis, r, room_low, s0, s1, inner)
		# Outside face, inside face, solid.
		_face(axis, c, s0, s1, outer_y0, floor_y + clear_h + slab, 1.0 if room_low else -1.0, r.get("facade", facade), mine, false, Group.OUTER)
		_face(axis, inner, s0, s1, y0, y1, -1.0 if room_low else 1.0, r.get("wall", &"in_plaster_white"), mine, true, Group.SHELL)
		if r.has("partition"):
			var hall: Dictionary = _all_rooms[r["partition"]]
			zone = hall["zone"]
			_face(axis, inner, s0, s1, y1 + 0.2, floor_y + clear_h, -1.0 if room_low else 1.0, hall.get("wall", &"in_plaster_white"), mine, true, Group.SHELL)
			zone = r["zone"]
		_wall_solid(axis, (c + inner) * 0.5, wall_t, s0, s1, minf(outer_y0, y0), floor_y + clear_h + slab, mine)
		for o2: Dictionary in mine:
			_fill_opening(axis, c, inner, o2, true, 1.0 if room_low else -1.0, r)
	else:
		var h: float = WALL_IN * 0.5
		var h1: float = maxf(float(low.get("height", clear_h)), float(high.get("height", clear_h)))
		for part: Dictionary in [low, high]:
			if part.has("partition"):
				h1 = float(part.get("height", clear_h)) + 0.2
		_note_face(axis, low, true, s0, s1, c - h)
		_note_face(axis, high, false, s0, s1, c + h)
		var e0: float = s0 - h
		var e1: float = s1 + h
		zone = low["zone"]
		_face(axis, c - h, e0, e1, y0, floor_y + minf(float(low.get("height", clear_h)), h1), -1.0, low.get("wall", &"in_plaster_white"), mine, true, Group.SHELL)
		zone = high["zone"]
		_face(axis, c + h, e0, e1, y0, floor_y + minf(float(high.get("height", clear_h)), h1), 1.0, high.get("wall", &"in_plaster_white"), mine, true, Group.SHELL)
		_wall_solid(axis, c, WALL_IN, e0, e1, y0, floor_y + h1, mine)
		# Ends (visible where the wall stops in the open).
		for s: float in [e0 + 0.003, e1 - 0.003]:
			var sg: float = -1.0 if s < (e0 + e1) * 0.5 else 1.0
			var covered: bool = false
			for o3: Dictionary in mine:
				if o3["kind"] == &"open" and s > float(o3["a"]) - 0.1 and s < float(o3["b"]) + 0.1:
					covered = true
			if not covered:
				_end_cap(axis, s, c - h, c + h, y0, floor_y + h1, sg, low.get("wall", &"in_plaster_white"))
		for o4: Dictionary in mine:
			_fill_opening(axis, c + h, c - h, o4, false, 1.0, high)


func _pt(axis: int, along: float, y: float, across: float) -> Vector3:
	return Vector3(along, y, across) if axis == 0 else Vector3(across, y, along)


func _n(axis: int, sgn: float) -> Vector3:
	return Vector3(0.0, 0.0, sgn) if axis == 0 else Vector3(sgn, 0.0, 0.0)


func _opening_y(o: Dictionary) -> Vector2:
	var y0: float = floor_y + float(o["sill"])
	return Vector2(y0, y0 + float(o["h"]))


## One face of a wall with its openings left out; [param ao]: darker toward corners, floor and ceiling.
func _face(axis: int, c: float, s0: float, s1: float, y0: float, y1: float, sgn: float, key: StringName, cuts: Array[Dictionary],
		ao: bool, g: Group) -> void:
	if key == &"":
		return
	var im: InteriorMesh = mesh_of(g)
	var xs: Array[float] = [s0, s1]
	var ys: Array[float] = [y0, y1]
	if ao:
		for v: float in [s0 + 0.55, s1 - 0.55]:
			if v > s0 and v < s1:
				xs.append(v)
		for v2: float in [y0 + 0.4, y1 - 0.4]:
			if v2 > y0 and v2 < y1:
				ys.append(v2)
	for o: Dictionary in cuts:
		var oy: Vector2 = _opening_y(o)
		for v3: float in [clampf(float(o["a"]), s0, s1), clampf(float(o["b"]), s0, s1)]:
			if not _has_near(xs, v3):
				xs.append(v3)
		for v4: float in [clampf(oy.x, y0, y1), clampf(oy.y, y0, y1)]:
			if not _has_near(ys, v4):
				ys.append(v4)
	xs.sort()
	ys.sort()
	var normal: Vector3 = _n(axis, sgn)
	var tint: Color = Color(0.5, 0.5, 0.0, 0.3) if String(key).begins_with("facade_") else WHITE
	for i: int in xs.size() - 1:
		var mx: float = (xs[i] + xs[i + 1]) * 0.5
		var j: int = 0
		while j < ys.size() - 1:
			var my: float = (ys[j] + ys[j + 1]) * 0.5
			var hit: bool = false
			for o2: Dictionary in cuts:
				var oy2: Vector2 = _opening_y(o2)
				if mx > float(o2["a"]) and mx < float(o2["b"]) and my > oy2.x and my < oy2.y:
					hit = true
					break
			if not hit:
				var a: Vector3 = frame * _pt(axis, xs[i], ys[j], c)
				var b: Vector3 = frame * _pt(axis, xs[i + 1], ys[j], c)
				var d: Vector3 = frame * _pt(axis, xs[i + 1], ys[j + 1], c)
				var e: Vector3 = frame * _pt(axis, xs[i], ys[j + 1], c)
				var n: Vector3 = (frame.basis * normal).normalized()
				if ao:
					im.add_quad_ao(key, a, b, d, e, n, Vector4(_ao(xs[i], ys[j], s0, s1, y0, y1), _ao(xs[i + 1], ys[j], s0, s1, y0, y1),
							_ao(xs[i + 1], ys[j + 1], s0, s1, y0, y1), _ao(xs[i], ys[j + 1], s0, s1, y0, y1)), tint)
				else:
					im.add_quad_auto(key, a, b, d, e, n, tint)
			j += 1


static func _ao(s: float, y: float, s0: float, s1: float, y0: float, y1: float) -> float:
	var k: float = 1.0
	if minf(s - s0, s1 - s) < 0.1:
		k *= 0.78
	if y - y0 < 0.05:
		k *= 0.72
	elif y1 - y < 0.05:
		k *= 0.84
	return k


## Collision of a wall: full-height pieces between openings, sills below and lintels above them.
func _wall_solid(axis: int, c: float, t: float, s0: float, s1: float, y0: float, y1: float, cuts: Array[Dictionary]) -> void:
	var cursor: float = s0
	for o: Dictionary in cuts:
		var a: float = maxf(float(o["a"]), s0)
		var b: float = minf(float(o["b"]), s1)
		if a - cursor > 0.02:
			_solid_piece(axis, c, t, cursor, a, y0, y1)
		var oy: Vector2 = _opening_y(o)
		if oy.x - floor_y > 0.03:
			_solid_piece(axis, c, t, a, b, y0, oy.x)
		if y1 - oy.y > 0.03:
			_solid_piece(axis, c, t, a, b, oy.y, y1)
		cursor = b
	if s1 - cursor > 0.02:
		_solid_piece(axis, c, t, cursor, s1, y0, y1)


func _solid_piece(axis: int, c: float, t: float, s0: float, s1: float, y0: float, y1: float) -> void:
	collide(_pt(axis, (s0 + s1) * 0.5, (y0 + y1) * 0.5, c), Vector3(s1 - s0, y1 - y0, t) if axis == 0 else Vector3(t, y1 - y0, s1 - s0))


func _end_cap(axis: int, s: float, c0: float, c1: float, y0: float, y1: float, sgn: float, key: StringName) -> void:
	if key == &"":
		return
	mesh_of(Group.SHELL).add_quad_auto(key, frame * _pt(axis, s, y0, c0), frame * _pt(axis, s, y0, c1), frame * _pt(axis, s, y1, c1), frame * _pt(axis, s, y1, c0),
			(frame.basis * _n(1 - axis, sgn)).normalized())


## Reveals, frame, glass or door of an opening. c_out / c_in: the two faces of the wall; [param out_sgn]: direction
## from the wall to its c_out side.
func _fill_opening(axis: int, c_out: float, c_in: float, o: Dictionary, exterior: bool, out_sgn: float, r: Dictionary) -> void:
	var kind: StringName = o["kind"]
	if kind == &"open":
		return
	var a: float = o["a"]
	var b: float = o["b"]
	var oy: Vector2 = _opening_y(o)
	var im: InteriorMesh = mesh_of(Group.SHELL)
	var reveal: StringName = o.get("reveal", trim if exterior else &"in_solid")
	var rc: Color = WHITE if exterior else Color(0.62, 0.6, 0.55)
	var om: InteriorMesh = mesh_of(Group.OUTER) if exterior else im
	var bn: Basis = frame.basis
	for side: Array in [[a, 1.0], [b, -1.0]]:
		var s: float = side[0]
		om.add_quad_auto(reveal, frame * _pt(axis, s, oy.x, c_out), frame * _pt(axis, s, oy.x, c_in), frame * _pt(axis, s, oy.y, c_in),
				frame * _pt(axis, s, oy.y, c_out), (bn * _n(1 - axis, float(side[1]))).normalized(), rc)
	om.add_quad_auto(reveal, frame * _pt(axis, a, oy.y, c_out), frame * _pt(axis, b, oy.y, c_out), frame * _pt(axis, b, oy.y, c_in),
			frame * _pt(axis, a, oy.y, c_in), Vector3.DOWN, rc)
	om.add_quad_auto(reveal, frame * _pt(axis, a, oy.x, c_out), frame * _pt(axis, b, oy.x, c_out), frame * _pt(axis, b, oy.x, c_in),
			frame * _pt(axis, a, oy.x, c_in), Vector3.UP, rc)
	# A local frame for what fills the hole: x along the wall, +z toward the outside (or the "high" room).
	var mid: float = (a + b) * 0.5
	var c_mid: float = (c_out + c_in) * 0.5
	var yaw: float = (0.0 if out_sgn > 0.0 else PI) if axis == 0 else (PI * 0.5 if out_sgn > 0.0 else -PI * 0.5)
	var before: Transform3D = frame
	var before_group: Group = group
	var w: float = b - a
	var h: float = oy.y - oy.x
	var depth: float = absf(c_out - c_in)
	frame = before * Transform3D(Basis(Vector3.UP, yaw), _pt(axis, mid, oy.x, c_mid))
	if bool(o.get("frame", true)):
		_trim_opening(kind, w, h, depth, exterior, o)
	match kind:
		&"door":
			var f2: Transform3D = frame
			frame = before
			var opts: Dictionary = o.duplicate()
			var id: StringName = StringName(str(o.get("id", "door_%d_%d" % [storey, doors.size()])))
			if exterior:
				opts["outside"] = 1.0
			door(id, _pt(axis, mid, oy.x, c_mid + (0.0 if not exterior else (c_out - c_mid) * 0.35)), yaw, w - 0.06, opts)
			frame = f2
		&"window", &"shopfront":
			_window(kind, w, h, depth, o)
	frame = before
	group = before_group


func _trim_opening(kind: StringName, w: float, h: float, depth: float, exterior: bool, o: Dictionary) -> void:
	var is_door: bool = kind == &"door" or kind == &"gap"
	if exterior and not is_door:
		group = Group.DETAIL
		box(trim, Vector3(0.0, -0.06, depth * 0.5 + 0.06), Vector3(w + 0.3, 0.12, 0.2), WHITE, false, false)
		box(trim, Vector3(0.0, h + 0.13, depth * 0.5 + 0.03), Vector3(w + 0.36, 0.26, 0.1), WHITE, false, false)
	elif exterior:
		group = Group.DETAIL
		box(trim, Vector3(0.0, h + 0.13, depth * 0.5 + 0.04), Vector3(w + 0.5, 0.26, 0.12), WHITE, false, false)
		for sx: float in [-1.0, 1.0]:
			box(trim, Vector3(sx * (w * 0.5 + 0.1), h * 0.5, depth * 0.5 + 0.03), Vector3(0.2, h, 0.08), WHITE)
	# Casing on the room side(s).
	group = Group.SHELL
	var c: Color = o.get("casing", Color(0.34, 0.22, 0.13) if String(o.get("style", "wood")).begins_with("wood") else Color(0.3, 0.31, 0.32))
	var key: StringName = &"in_wood" if String(o.get("style", "wood")).begins_with("wood") else &"in_metal"
	if o.get("style", &"") in [&"wood_white", &"wood_green"]:
		key = &"in_solid"
		c = Color(0.8, 0.79, 0.74)
	for sz: float in ([-1.0] if exterior else [-1.0, 1.0]):
		var z: float = sz * (depth * 0.5 + 0.012)
		for sx2: float in [-1.0, 1.0]:
			box(key, Vector3(sx2 * (w * 0.5 + 0.04), h * 0.5, z), Vector3(0.1, h + (0.0 if is_door else 0.0), 0.025), c)
		box(key, Vector3(0.0, h + 0.045, z), Vector3(w + 0.18, 0.09, 0.03), c, false, false)
		if not is_door:
			box(key, Vector3(0.0, -0.03, z + sz * 0.05), Vector3(w + 0.22, 0.05, 0.14), c, false, false)
	if is_door:
		for sx3: float in [-1.0, 1.0]:
			box(key, Vector3(sx3 * (w * 0.5 - 0.014), h * 0.5, 0.0), Vector3(0.028, h, minf(depth, 0.14) + 0.01), c.darkened(0.1))


func _window(kind: StringName, w: float, h: float, depth: float, o: Dictionary) -> void:
	group = Group.SHELL
	var c: Color = o.get("frame_color", frame_color)
	var z: float = depth * 0.22
	var f: float = 0.06
	var open_way: bool = bool(o.get("no_glass", false))
	for sx: float in [-1.0, 1.0]:
		box(&"in_solid", Vector3(sx * (w * 0.5 - f * 0.5), h * 0.5, z), Vector3(f, h, 0.07), c, false, false)
	for y: float in [f * 0.5, h - f * 0.5]:
		box(&"in_solid", Vector3(0.0, y, z), Vector3(w, f, 0.07), c, false, false)
	if not open_way:
		var panes: int = maxi(1, roundi(w / (2.2 if kind == &"shopfront" else 0.95)))
		for k: int in range(1, panes):
			box(&"in_solid", Vector3(-w * 0.5 + w * float(k) / float(panes), h * 0.5, z), Vector3(0.04, h, 0.05), c, false, false)
		if kind == &"window" and h > 1.0:
			box(&"in_solid", Vector3(0.0, h * 0.55, z), Vector3(w, 0.045, 0.06), c, false, false)
		mesh_of(Group.SHELL).add_quad_auto(o.get("glass", &"in_glass"), frame * Vector3(-w * 0.5 + f, f, z), frame * Vector3(w * 0.5 - f, f, z), frame * Vector3(w * 0.5 - f, h - f, z),
				frame * Vector3(-w * 0.5 + f, h - f, z), frame.basis * Vector3.BACK)
		collide(Vector3(0.0, h * 0.5, z), Vector3(w, h, 0.06), true)
	if bool(o.get("bars", false)):
		group = Group.DETAIL
		for k2: int in maxi(2, int(w / 0.16)):
			box(&"metal_dark", Vector3(-w * 0.5 + (float(k2) + 0.5) * w / float(maxi(2, int(w / 0.16))), h * 0.5, depth * 0.5 - 0.02), Vector3(0.02, h, 0.02))
		for y2: float in [h * 0.25, h * 0.75]:
			box(&"metal_dark", Vector3(0.0, y2, depth * 0.5 - 0.02), Vector3(w, 0.03, 0.03))
	if bool(o.get("boarded", false)):
		group = Group.DETAIL
		for k3: int in maxi(2, int(h / 0.32)):
			var tilt: Basis = Basis(Vector3.BACK, 0.05 * sin(float(k3) * 2.3 + w))
			box_xf(&"in_crate", Transform3D(tilt, Vector3(0.0, 0.16 + float(k3) * 0.32, depth * 0.5 - 0.01)), Vector3(w + 0.1, 0.2, 0.03), Color(0.8, 0.8, 0.8))
	if bool(o.get("shutter", false)):
		group = Group.OUTER
		box(&"in_shutter", Vector3(0.0, h * 0.5, depth * 0.5 - 0.03), Vector3(w, h, 0.04))


# --- Floors and ceilings -------------------------------------------------------------------------------------

## [param r] without the holes, as rectangles.
static func cut_rect(r: Rect2, holes: Array[Rect2]) -> Array[Rect2]:
	var out: Array[Rect2] = [r]
	for hole: Rect2 in holes:
		var next: Array[Rect2] = []
		for p: Rect2 in out:
			var q: Rect2 = p.intersection(hole)
			if q.size.x < 0.01 or q.size.y < 0.01:
				next.append(p)
				continue
			if q.position.y - p.position.y > 0.01:
				next.append(Rect2(p.position.x, p.position.y, p.size.x, q.position.y - p.position.y))
			if p.end.y - q.end.y > 0.01:
				next.append(Rect2(p.position.x, q.end.y, p.size.x, p.end.y - q.end.y))
			if q.position.x - p.position.x > 0.01:
				next.append(Rect2(p.position.x, q.position.y, q.position.x - p.position.x, q.size.y))
			if p.end.x - q.end.x > 0.01:
				next.append(Rect2(q.end.x, q.position.y, p.end.x - q.end.x, q.size.y))
		out = next
	return out


func _build_floor(r: Dictionary) -> void:
	var key: StringName = r.get("floor", &"in_floor_concrete")
	var rect: Rect2 = r["rect"]
	if key != &"":
		_flat(rect, floor_y, key, Vector3.UP, _holes, Group.SHELL)
		for piece: Rect2 in cut_rect(rect, _holes):
			collide(Vector3(piece.get_center().x, floor_y - slab * 0.5, piece.get_center().y), Vector3(piece.size.x, slab, piece.size.y))


func _build_ceiling(r: Dictionary, solid: bool) -> void:
	var key: StringName = r.get("ceiling", &"in_ceiling")
	if key == &"":
		return
	var rect: Rect2 = r["rect"]
	var y: float = floor_y + float(r.get("height", clear_h))
	_flat(rect, y, key, Vector3.DOWN, _ceiling_holes, Group.CEILING)
	for shade: Rect2 in cut_rect(rect, _ceiling_holes):
		_slabs.add_box(&"in_solid", frame * Transform3D(Basis.IDENTITY, Vector3(shade.get_center().x, y + 0.12, shade.get_center().y)), Vector3(shade.size.x, 0.08, shade.size.y), WHITE, false)
	if r.has("partition"):
		var hall: Dictionary = _all_rooms[r["partition"]]
		zone = hall["zone"]
		_flat(rect, floor_y + clear_h, hall.get("ceiling", &"in_ceiling"), Vector3.DOWN, _ceiling_holes, Group.CEILING)
		_flat(rect.grow(WALL_IN * 0.5), y + 0.2, r.get("top", &"in_board"), Vector3.UP, [], Group.CEILING)
		collide(Vector3(rect.get_center().x, y + 0.1, rect.get_center().y), Vector3(rect.size.x, 0.2, rect.size.y))
		zone = r["zone"]
	if solid:
		for piece: Rect2 in cut_rect(rect, _ceiling_holes):
			collide(Vector3(piece.get_center().x, y + 0.1, piece.get_center().y), Vector3(piece.size.x, 0.2, piece.size.y))
	# The edge of the slab in a stair hole.
	for hole: Rect2 in _ceiling_holes:
		if not rect.intersects(hole):
			continue
		var im: InteriorMesh = mesh_of(Group.SHELL)
		var top: float = floor_y + clear_h + slab
		var x0: float = hole.position.x
		var x1: float = hole.end.x
		var z0: float = hole.position.y
		var z1: float = hole.end.y
		for e: Array in [[Vector3(x0, 0, z0), Vector3(x1, 0, z0), Vector3.BACK], [Vector3(x0, 0, z1), Vector3(x1, 0, z1), Vector3.FORWARD],
				[Vector3(x0, 0, z0), Vector3(x0, 0, z1), Vector3.RIGHT], [Vector3(x1, 0, z0), Vector3(x1, 0, z1), Vector3.LEFT]]:
			var p0: Vector3 = e[0]
			var p1: Vector3 = e[1]
			im.add_quad_auto(&"in_plaster_grey", frame * Vector3(p0.x, y, p0.z), frame * Vector3(p1.x, y, p1.z), frame * Vector3(p1.x, top, p1.z),
					frame * Vector3(p0.x, top, p0.z), e[2] as Vector3)


## A floor or ceiling over [param rect]: darker along its walls (baked occlusion).
func _flat(rect: Rect2, y: float, key: StringName, normal: Vector3, holes: Array[Rect2], g: Group) -> void:
	var im: InteriorMesh = mesh_of(g)
	var edge: float = 0.6
	var xs: Array[float] = [rect.position.x, rect.end.x]
	var zs: Array[float] = [rect.position.y, rect.end.y]
	if rect.size.x > edge * 2.5:
		xs.append_array([rect.position.x + edge, rect.end.x - edge])
	if rect.size.y > edge * 2.5:
		zs.append_array([rect.position.y + edge, rect.end.y - edge])
	for h: Rect2 in holes:
		if rect.intersects(h):
			for v: float in [clampf(h.position.x, rect.position.x, rect.end.x), clampf(h.end.x, rect.position.x, rect.end.x)]:
				if not _has_near(xs, v):
					xs.append(v)
			for v2: float in [clampf(h.position.y, rect.position.y, rect.end.y), clampf(h.end.y, rect.position.y, rect.end.y)]:
				if not _has_near(zs, v2):
					zs.append(v2)
	xs.sort()
	zs.sort()
	for i: int in xs.size() - 1:
		for j: int in zs.size() - 1:
			var c: Vector2 = Vector2((xs[i] + xs[i + 1]) * 0.5, (zs[j] + zs[j + 1]) * 0.5)
			var hit: bool = false
			for h2: Rect2 in holes:
				if h2.has_point(c):
					hit = true
			if hit:
				continue
			var ao: Vector4 = Vector4(_ao_flat(xs[i], zs[j], rect), _ao_flat(xs[i + 1], zs[j], rect), _ao_flat(xs[i + 1], zs[j + 1], rect), _ao_flat(xs[i], zs[j + 1], rect))
			im.add_quad_ao(key, frame * Vector3(xs[i], y, zs[j]), frame * Vector3(xs[i + 1], y, zs[j]), frame * Vector3(xs[i + 1], y, zs[j + 1]),
					frame * Vector3(xs[i], y, zs[j + 1]), normal, ao)


static func _ao_flat(x: float, z: float, r: Rect2) -> float:
	var k: float = 1.0
	if minf(x - r.position.x, r.end.x - x) < 0.1:
		k *= 0.75
	if minf(z - r.position.y, r.end.y - z) < 0.1:
		k *= 0.75
	return k


# --- Finish ------------------------------------------------------------------------------------------------

## Makes the nodes of everything collected (still no materials). Last call of _build_landmark().
func finish() -> void:
	if _finished:
		return
	_finished = true
	var keys: Array = _meshes.keys()
	keys.sort()
	for k: int in keys:
		var im: InteriorMesh = _meshes[k]
		if im.is_empty():
			continue
		var part: Dictionary = {}
		for id: StringName in _sets.keys():
			if int(_sets[id]["index"]) == k / SET_STRIDE:
				part = _sets[id]
		k = k % SET_STRIDE
		var g: int = k % 16
		var index: int = k / 16 - 8
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = GROUP_NAMES[g] if g <= Group.DETAIL else "%s_%d" % [GROUP_NAMES[g], index]
		_uploads.append({"node": mi, "parts": im.prepare(), "reach": GROUP_RANGE_M[g]})
		if g != Group.OUTER:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if g == Group.SMALL:
			mi.layers = Constants.RENDER_LAYER_SMALL_DETAILS
		(part.get("holder", root) as Node3D).add_child(mi)
		mesh_nodes.append(mi)
		if g > Group.DETAIL and _storey_info.has(index):
			(_storey_info[index]["nodes"] as Array).append(mi)
	_meshes.clear()
	if not _slabs.is_empty():
		var shade: MeshInstance3D = MeshInstance3D.new()
		shade.name = "SlabShadow"
		_uploads.append({"node": shade, "parts": _slabs.prepare(), "reach": 0.0, "bare": true})
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		root.add_child(shade)
	for b: StaticBody3D in [body, glass_body]:
		root.add_child(b)
	for id2: StringName in _sets.keys():
		var part2: Dictionary = _sets[id2]
		root.add_child(part2["holder"] as Node3D)
		(part2["holder"] as Node3D).add_child(part2["body"] as StaticBody3D)
		(part2["holder"] as Node3D).add_child(part2["glass"] as StaticBody3D)
		set_shown(id2, bool(part2["shown"]))
	runtime = LandmarkRuntime.new()
	runtime.name = "Runtime"
	runtime.landmark = root
	runtime.lights = lights
	for storey_index: int in _storey_info.keys():
		_storey_info[storey_index]["stairs"] = _stair_ends
	runtime.storeys = _storey_info
	runtime.bounds = _bounds
	for d: LandmarkDoor in doors.values():
		runtime.doors.append(d)
	root.add_child(runtime)


## Lets go of what still waits for dress() (a landmark freed half way): waiting callables may hold this kit.
func release() -> void:
	_deferred.clear()
	_uploads.clear()


## Meshes, materials, texts, signs and lamp lights; main thread, inside the tree. With a [param budget_us] it stops
## after that time and returns false: call it again next frame (LandmarkManager does; Landmark._ready() does it all).
func dress(budget_us: int = 0) -> bool:
	var end: int = Time.get_ticks_usec() + budget_us
	while _dress_one():
		if budget_us > 0 and Time.get_ticks_usec() >= end:
			return false
	return true


## The next small piece of work; false when nothing is left.
func _dress_one() -> bool:
	if not _uploads.is_empty():
		var job: Dictionary = _uploads.back()
		var mi: MeshInstance3D = job["node"]
		var parts: Array[Dictionary] = job["parts"]
		var mesh: ArrayMesh = job.get("mesh", null)
		if mesh == null:
			mesh = ArrayMesh.new()
			job["mesh"] = mesh
		InteriorMesh.upload(mesh, parts.pop_back() as Dictionary)
		if parts.is_empty():
			_uploads.pop_back()
			mi.mesh = mesh
			if not bool(job.get("bare", false)):
				materials.apply_to(mi)
			if float(job["reach"]) > 0.0:
				mi.visibility_range_end = float(job["reach"]) + mesh.get_aabb().size.length() * 0.5
		return true
	match _dress_stage:
		0:
			if _doors_done < _door_meshes.size():
				InteriorMesh.fill(_door_meshes[_doors_done])
				materials.apply_to(_door_meshes[_doors_done])
				_doors_done += 1
				return true
			lights.make_pool(root)
			lights.apply()
		1:
			if not _labels.is_empty():
				_make_label(_labels.pop_back() as Dictionary)
				return true
		2:
			if not _signs.is_empty():
				_make_sign(_signs.pop_back() as Dictionary)
				return true
		3:
			if not _neons.is_empty():
				_make_neon(_neons.pop_back() as Dictionary)
				return true
		4:
			if not _deferred.is_empty():
				(_deferred.pop_front() as Callable).call()
				return true
		_:
			return false
	_dress_stage += 1
	return true


## The Label3D of a text placed with id (after dress()).
func get_label(id: StringName) -> Label3D:
	return root.find_child("Text_%s" % id, true, false) as Label3D


func _holder_of(item: Dictionary) -> Node3D:
	var id: StringName = item.get("set", &"")
	return _sets[id]["holder"] if _sets.has(id) else root


func _make_label(l: Dictionary) -> void:
	var t: Label3D = Label3D.new()
	t.name = "Text_%s" % String(l["id"]).replace("/", "_")
	t.text = root.tr(str(l["key"]))
	t.font = KitServices.get_font()
	t.font_size = 64
	t.pixel_size = float(l["size"]) / 48.0
	t.outline_size = 0
	t.modulate = l["color"]
	t.double_sided = false
	t.transform = l["xf"]
	t.visibility_range_end = float(l["range"])
	_holder_of(l).add_child(t, true)
	if not bool(l["glow"]) and int(l["zone"]) != 0:
		runtime.add_label(t, int(l["zone"]), l["color"])
	var index: int = int(l["storey"])
	if _storey_info.has(index):
		(_storey_info[index]["nodes"] as Array).append(t)


func _make_sign(s: Dictionary) -> void:
	var size: Vector2 = s["size"]
	var ppm: float = minf(WorldSignFactory.SIGN_PIXELS_PER_METER, 1024.0 / maxf(size.x, 0.1))
	var px: Vector2i = Vector2i(maxi(32, roundi(size.x * ppm)), maxi(24, roundi(size.y * ppm)))
	var holder: Node3D = Node3D.new()
	holder.name = "Sign_%s" % s["id"]
	_holder_of(s).add_child(holder, true)
	holder.transform = s["xf"]
	var text: String = root.tr(str(s["key"]))
	var font_px: int = roundi(minf(float(px.y) * 0.62, float(px.x) * 1.6 / float(maxi(text.length(), 1))))
	var tex: Texture2D = WorldSignFactory.make_text_texture(holder, str(s["key"]), px, s["bg"], s["fg"], font_px, s["border"])
	var q: MeshInstance3D = WorldSignFactory.make_sign_quad(tex, size, float(s["night"]), float(s["day"]))
	q.name = "Board"
	q.visibility_range_end = 140.0
	holder.add_child(q)


## Top-down pictures and cut-aways: ceilings and roof parts off / on.
func set_roof_visible(value: bool) -> void:
	for mi: MeshInstance3D in mesh_nodes:
		var n: String = String(mi.name)
		if n.begins_with("Ceiling") or n == "Outer" or n == "Detail":
			mi.visible = value
	runtime.storey_culling = value


## Mesh surfaces (= draw calls at most) of the whole landmark.
func get_surface_count() -> int:
	var n: int = 0
	for mi: MeshInstance3D in mesh_nodes:
		n += mi.mesh.get_surface_count() if mi.mesh != null else 0
	for mi2: MeshInstance3D in _door_meshes:
		n += mi2.mesh.get_surface_count() if mi2.mesh != null else 0
	return n


## A lift with its cab in the shaft at [param at] (cab middle, x / z; the shaft needs 2.0 x 2.0 m), doors toward
## [param yaw] (0 = +Z). [param levels]: absolute floor heights, lowest first. Give every storey a "gap" opening
## 1.1 m wide in the wall 0.3 m in front of the cab.
func elevator(at: Vector2, yaw: float, levels: Array[float], first_number: int = 0) -> LandmarkElevator:
	var e: LandmarkElevator = LandmarkElevator.new()
	e.name = "Elevator%d" % elevators.size()
	e.transform = frame * Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, levels[0], at.y))
	var local: Array[float] = []
	for y: float in levels:
		local.append(y - levels[0])
	e.levels = local
	e.first_number = first_number
	e.build(zone)
	root.add_child(e)
	elevators.append(e)
	_door_meshes.append_array(e.meshes)
	return e


## The police emblem on a wall, [param size] m, facing +Z turned by [param yaw] (absolute y).
func emblem(at: Vector3, yaw: float, size: float, night: float = 0.5) -> void:
	var xf: Transform3D = frame * Transform3D(Basis(Vector3.UP, yaw), at)
	deferred(func() -> void:
		var q: MeshInstance3D = WorldSignFactory.make_sign_quad(WorldSignFactory.make_emblem_texture(root, 256), Vector2(size, size), night, 0.12)
		q.name = "EmblemPlaque"
		q.transform = xf
		q.visibility_range_end = 45.0
		root.add_child(q, true))


## Neon letters (one light per letter, so one may be dead) facing +Z turned by [param yaw]. Options: size (letter
## height m), color, dead (index of the dark letter, -1), spacing.
func neon(text_key: String, at: Vector3, yaw: float, opts: Dictionary = {}) -> void:
	_neons.append({"key": text_key, "xf": frame * Transform3D(Basis(Vector3.UP, yaw), at), "size": float(opts.get("size", 0.45)),
			"color": opts.get("color", Color(1.0, 0.32, 0.2)), "dead": int(opts.get("dead", -1)), "spacing": float(opts.get("spacing", 0.78))})


func _make_neon(s: Dictionary) -> void:
	var text: String = root.tr(str(s["key"]))
	var n: int = text.length()
	for i: int in n:
		if text[i] == " ":
			continue
		var t: Label3D = Label3D.new()
		t.name = "Neon_%d" % i
		t.text = text[i]
		t.font = KitServices.get_font()
		t.font_size = 72
		t.pixel_size = float(s["size"]) / 50.0
		var lit: bool = i != int(s["dead"])
		var c: Color = s["color"]
		t.modulate = c if lit else Color(0.2, 0.17, 0.16)
		t.outline_size = 10 if lit else 4
		t.outline_modulate = Color(c.r, c.g, c.b, 0.28) if lit else Color(0.1, 0.1, 0.1, 0.8)
		t.double_sided = false
		t.visibility_range_end = 110.0
		# Right to left: the first letter stands on the reader's right.
		t.transform = (s["xf"] as Transform3D) * Transform3D(Basis.IDENTITY, Vector3((float(n - 1) * 0.5 - float(i)) * float(s["size"]) * float(s["spacing"]), 0.0, 0.0))
		root.add_child(t, true)


## Runs [param work] on the main thread when the landmark is dressed (things that need the tree: parked cars made by
## the vehicle code, sounds).
func deferred(work: Callable) -> void:
	_deferred.append(work)


## The big outside mesh, for the city's own kit functions (BuildingKit._awning, _water_tank...).
func outer_mesh() -> InteriorMesh:
	var before: int = zone
	zone = 0
	var im: InteriorMesh = mesh_of(Group.OUTER)
	zone = before
	return im


## Same for trims and metal (ends at mid distance).
func detail_mesh() -> InteriorMesh:
	return mesh_of(Group.DETAIL)
