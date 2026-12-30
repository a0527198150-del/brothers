class_name Landmark
extends Node3D
## Base of every landmark building / place with an interior or special parts (bank, warehouse, lighthouse...).
## Local frame like a lot: the front (street side) centre at the origin, front facing +Z, building toward -Z, ground at
## y 0 (basements below). A landmark is built in code, only while the player is near (LandmarkManager), and freed
## when he is far. Everything a mission needs is declared up front (get_spots / get_size), without building it.
##
## Rules: collision on Constants.PHYSICS_LAYER_WORLD in simple boxes; doors at least 1.1 m wide and 2.1 m high; the
## officer (capsule r 0.35, h 1.8) must be able to WALK from the street to every spot (stairs = ramps / steps up to
## 0.3 m); few draw calls (merge static geometry per material; interior meshes with a visibility range), no
## shadow lights, at most 4 OmniLights lit near the player.
##
## How to write one: docs/handoff/landmarks.md. _build_landmark() may run on a worker thread: no scene tree, no
## autoloads, no tr() there (InteriorKit keeps to that); what needs the tree goes into _on_landmark_ready().

## Emitted when build() is done (spots can be used, doors exist).
signal built()
## A switch of [method set_state] changed, or a door was opened / unlocked / broken by somebody (LandmarkManager
## keeps these values while the landmark is not built and in the save).
signal state_changed(key: StringName, value: Variant)

const STATE_LIGHTS: StringName = &"lights"
const LIGHTS_PREFIX: String = "lights:"
const DOOR_PREFIX: String = "door:"
const SET_PREFIX: String = "set:"

## Set by LandmarkManager from the layout's landmark entry.
var landmark_id: StringName = &""
var district: int = 0
var is_built: bool = false
## Set before it enters the tree: _ready() leaves the dressing to [method dress_step].
var dress_later: bool = false
var is_dressed: bool = false
## Main kit (first make_kit()); null for landmarks that don't use one.
var kit: InteriorKit
## Values given to set_state() (and door words), by key.
var states: Dictionary[StringName, Variant] = {}

var _kits: Array[InteriorKit] = []
var _restoring: bool = false


## Footprint of the lot in metres: (width along the street, depth). Used for the paved slab, the map and the HLOD.
static func get_size() -> Vector2:
	return Vector2(30.0, 30.0)


## Height of the far-away box (HLOD) in metres.
static func get_height() -> float:
	return 8.0


## Named local spots: id -> Vector3 (local). Each becomes the world location "loc_<landmark_id>_<spot>". Give every
## place where a mission step, a person, an item or a camera can be. "door" (outside, in front) is required.
static func get_spots() -> Dictionary[StringName, Vector3]:
	return {&"door": Vector3(0.0, 0.0, 1.5)}


## Optional: yaw (radians, local) a person at the spot faces.
static func get_spot_yaws() -> Dictionary[StringName, float]:
	return {}


## Optional: rectangles (local x / z) where the chunk's ground and slab must be open, because a cellar's stairs or
## rooms are there. Everything built below y 0 has to lie inside one of them.
static func get_ground_holes() -> Array[Rect2]:
	return []


## Optional: what stands there while the landmark is not built and he looks from far: boxes {center (Vector3),
## size (Vector3), facade (material key), cols, rows (window grid of the front; 0 = plain)}. Default: one box.
static func get_far_boxes() -> Array[Dictionary]:
	return []


## Far-away boxes of an entry in the world: [{center, size, facade, cols, rows}] ([] for places without a block).
static func far_boxes_of(e: Dictionary) -> Array[Dictionary]:
	var script: GDScript = load(str(e["script"])) as GDScript
	var xf: Transform3D = Transform3D(Basis(Vector3.UP, float(e.get("yaw", 0.0))), e["position"])
	var out: Array[Dictionary] = []
	var boxes: Array[Dictionary] = script.call(&"get_far_boxes")
	if boxes.is_empty():
		var size: Vector2 = script.call(&"get_size")
		var h: float = script.call(&"get_height")
		if h > 0.5:
			boxes = [{"center": Vector3(0.0, h * 0.5, -size.y * 0.5), "size": Vector3(size.x * 0.9, h, size.y * 0.9), "facade": &"facade_brick_brown", "cols": 0, "rows": 1}]
	for b: Dictionary in boxes:
		var d: Dictionary = b.duplicate()
		d["center"] = xf * (b["center"] as Vector3)
		out.append(d)
	return out


## Optional: camera poses for pictures: name -> [from, to] (local) or [from, to, options {night, fov, state...}].
static func get_views() -> Dictionary[StringName, Array]:
	return {}


## Optional: guard / patrol routes, name -> points (local). For missions.
static func get_patrols() -> Dictionary[StringName, PackedVector3Array]:
	return {}


## Optional: the switches (set_state) with which every spot can be reached, for places that open bit by bit. The
## reach checker, the tests and pictures of the finished place use them.
static func get_open_states() -> Dictionary[StringName, Variant]:
	return {}


## Builds everything once. Override _build_landmark(), not this.
func build() -> void:
	if is_built:
		return
	is_built = true
	_build_landmark()
	for k: InteriorKit in _kits:
		k.finish()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for k: InteriorKit in _kits:
			k.release()


func _ready() -> void:
	build()
	if not dress_later:
		dress_step(0)


## Meshes, materials, signs and lights of the kits. With a [param budget_us] it works about that long and returns
## false while something is left (LandmarkManager calls it every frame, so nothing hitches). 0 = all at once.
func dress_step(budget_us: int) -> bool:
	if is_dressed:
		return true
	for k: InteriorKit in _kits:
		if not k.dress(budget_us):
			return false
	is_dressed = true
	for k2: InteriorKit in _kits:
		_connect_doors(k2)
	_on_landmark_ready()
	built.emit()
	return true


## A kit that builds into this landmark (or into [param parent], a child of it: a part that comes later, like a
## bought room; then call [method adopt_kit] when it is built).
func make_kit(seed_value: int = 1, parent: Node3D = null) -> InteriorKit:
	var k: InteriorKit = InteriorKit.new(self if parent == null else parent, seed_value)
	if kit == null:
		kit = k
	_kits.append(k)
	return k


## Finishes and dresses a kit made after the landmark was built.
func adopt_kit(k: InteriorKit) -> void:
	k.finish()
	k.dress()
	_connect_doors(k)


func _connect_doors(k: InteriorKit) -> void:
	for id: StringName in k.doors.keys():
		k.doors[id].state_changed.connect(_on_door_changed)


## Virtual: create meshes, collision, doors, lights, interactables (may run off the main thread).
func _build_landmark() -> void:
	pass


## Virtual: runs once in the tree after the build (connect to autoloads, start sounds).
func _on_landmark_ready() -> void:
	pass


## World transform of a spot (its yaw from get_spot_yaws()).
func get_spot_transform(spot: StringName) -> Transform3D:
	var spots: Dictionary = get_script().call(&"get_spots")
	var yaws: Dictionary = get_script().call(&"get_spot_yaws")
	var at: Vector3 = spots.get(spot, Vector3.ZERO)
	return global_transform * Transform3D(Basis(Vector3.UP, float(yaws.get(spot, 0.0))), at)


# --- States ---------------------------------------------------------------------------------------------------

## Named switches a mission may flip (lights off, door locked, alarm, vault open...). Known everywhere:
## "lights" / "lights:<room>" = "on" | "dim" | "off" | "blackout"; "door:<id>" = "open" | "closed" | "locked" |
## "broken"; "set:<id>" = true | false (parts made with kit.begin_set()). Others go to [method _apply_state]. The value is remembered and saved (use JSON-safe values).
func set_state(key: StringName, value: Variant) -> void:
	states[key] = value
	_restoring = true
	_apply_known_state(key, value)
	_restoring = false
	state_changed.emit(key, value)


func get_state(key: StringName, default_value: Variant = null) -> Variant:
	return states.get(key, default_value)


## Virtual: the landmark's own switches.
func _apply_state(_key: StringName, _value: Variant) -> void:
	pass


func _apply_known_state(key: StringName, value: Variant) -> void:
	var text: String = String(key)
	if key == STATE_LIGHTS or text.begins_with(LIGHTS_PREFIX):
		var word: String = str(value)
		if LandmarkLights.STATE_NAMES.has(word):
			for k: InteriorKit in _kits:
				k.lights.set_state(LandmarkLights.STATE_NAMES[word] as LandmarkLights.State, &"" if key == STATE_LIGHTS else StringName(text.trim_prefix(LIGHTS_PREFIX)))
		return
	if text.begins_with(DOOR_PREFIX):
		var d: LandmarkDoor = get_door(StringName(text.trim_prefix(DOOR_PREFIX)))
		if d != null:
			d.apply_state(str(value))
		return
	if text.begins_with(SET_PREFIX):
		for k2: InteriorKit in _kits:
			k2.set_shown(StringName(text.trim_prefix(SET_PREFIX)), bool(value))
		return
	_apply_state(key, value)


func _on_door_changed(d: LandmarkDoor) -> void:
	if _restoring:
		return
	var key: StringName = StringName(DOOR_PREFIX + String(d.door_id))
	states[key] = d.get_state()
	state_changed.emit(key, states[key])


# --- What it is made of -------------------------------------------------------------------------------------------

## A door by id, or null.
func get_door(id: StringName) -> LandmarkDoor:
	for k: InteriorKit in _kits:
		if k.doors.has(id):
			return k.doors[id]
	return null


## Every door.
func get_doors() -> Array[LandmarkDoor]:
	var out: Array[LandmarkDoor] = []
	for k: InteriorKit in _kits:
		for d: LandmarkDoor in k.doors.values():
			out.append(d)
	return out


## Something to press E on by id, or null.
func get_interactable(id: StringName) -> Interactable:
	for k: InteriorKit in _kits:
		if k.interactables.has(id):
			return k.interactables[id]
	return null


## World positions of the cover points (or [constant InteriorKit.GROUP_HIDING]) of this landmark.
func get_markers(group_name: StringName = InteriorKit.GROUP_COVER) -> Array[Marker3D]:
	var out: Array[Marker3D] = []
	for node: Node in find_children("*", "Marker3D", true, false):
		if node.is_in_group(group_name):
			out.append(node as Marker3D)
	return out


## Pairs of world points that are joined by something other than walking: ladders, lifts, windows to climb through.
## [{from, to, kind}]. The reach checker (and AI) use them. Override _get_extra_links() for special ones.
func get_links() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k: InteriorKit in _kits:
		for l: LandmarkLadder in k.ladders:
			if l.enabled:
				out.append({"from": l.get_bottom(), "to": l.get_top(), "kind": &"ladder"})
		for e: LandmarkElevator in k.elevators:
			for q: int in range(1, e.levels.size()):
				out.append({"from": e.get_landing(q - 1), "to": e.get_landing(q), "kind": &"elevator"})
	out.append_array(_get_extra_links())
	return out


## Virtual: more links, in world coordinates.
func _get_extra_links() -> Array[Dictionary]:
	return []


## Mesh surfaces of the kits (upper bound of draw calls with everything visible).
func get_surface_count() -> int:
	var n: int = 0
	for k: InteriorKit in _kits:
		n += k.get_surface_count()
	return n


## Cut-away view: roofs, facades and ceilings off (pictures, planning).
func set_roof_visible(value: bool) -> void:
	for k: InteriorKit in _kits:
		k.set_roof_visible(value)
