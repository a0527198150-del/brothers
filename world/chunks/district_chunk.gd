class_name DistrictChunk
extends Node3D
## Root of a generated chunk scene (world/chunks/chunk_x_y.tscn, made by DistrictGenerator).
## On entering the tree it puts the shared WorldMaterials back on the merged tile meshes (surfaces are
## named by material key), gives the prop MultiMeshes their meshes, builds the Hebrew street-name signs
## and shop boards (text textures cannot be baked headless), and registers its camera points with
## CameraSystem and its mission locations with MissionManager (undone on exit).

## Chunk coordinate (x, y) in the city grid.
@export var coord: Vector2i = Vector2i.ZERO
## Street-name sign posts (chunk-local) and their two blade keys (east-west street, north-south avenue).
@export var sign_positions: Array[Vector3] = []
@export var sign_keys: Array[PackedStringArray] = []
## Shop boards (chunk-local position, yaw, text key, width in metres).
@export var board_positions: Array[Vector3] = []
@export var board_yaws: Array[float] = []
@export var board_keys: Array[String] = []
@export var board_widths: Array[float] = []
## Mission locations in this chunk (world positions); owner "station" = the station scene registers it.
@export var location_ids: Array[StringName] = []
@export var location_positions: Array[Vector3] = []
@export var location_owners: Array[String] = []
## Camera points in this chunk (world transforms, Camera3D convention).
@export var camera_ids: Array[StringName] = []
@export var camera_transforms: Array[Transform3D] = []
## Street props (chunk-local transforms): lamps every 30 m, hydrants, trash cans. Built as MultiMeshes
## (one draw call each) when the chunk enters the tree.
@export var lamp_transforms: Array[Transform3D] = []
@export var hydrant_transforms: Array[Transform3D] = []
@export var can_transforms: Array[Transform3D] = []
## When false (tests / previews) nothing is registered with the autoloads.
@export var register_with_systems: bool = true

const BOARD_HEIGHT_M: float = 0.62
const BOARD_PX: Vector2i = Vector2i(960, 150)
const BOARD_FONT_PX: int = 96
const LAMP_VIEW_DISTANCE_M: float = 200.0
const LAMP_TILE_M: float = 125.0
## Small building details (trims, metal, fire escapes) end at this share of the view distance.
const DETAIL_VIEW_RATIO: float = 0.5
const BLADE_YAW_AVENUE: float = PI * 0.5

## Full-detail distance; 0 = take it from the quality preset when entering the tree.
var view_distance: float = 0.0
var _registered_locations: Array[StringName] = []
var _registered_cameras: Array[StringName] = []

static var _prop_meshes: Dictionary = {}


## Shared prop mesh by name (lamp, hydrant, trash_can).
static func prop_mesh(prop: StringName) -> Mesh:
	if _prop_meshes.has(prop):
		return _prop_meshes[prop]
	var m: Mesh = null
	match prop:
		&"lamp":
			m = PropKit.lamp_mesh()
		&"hydrant":
			m = PropKit.hydrant_mesh()
		&"trash_can":
			m = PropKit.trash_can_mesh()
		_:
			m = PropKit.trash_can_mesh()
	_prop_meshes[prop] = m
	return m


func _ready() -> void:
	_apply_materials()
	_apply_props()
	_build_signs()
	if view_distance <= 0.0:
		var preset: Dictionary = Constants.get_quality_preset(_quality_level())
		view_distance = float(preset.get("view_distance_m", Constants.QUALITY_VIEW_DISTANCE_M[0]))
	apply_view_distance(view_distance)
	if register_with_systems:
		_register()


## Quality level of GameState (0 when the autoload is missing, e.g. in a -s script).
func _quality_level() -> int:
	var gs: Node = get_node_or_null(^"/root/GameState")
	if gs == null:
		return 0
	return int(gs.get(&"quality_level"))


func _exit_tree() -> void:
	var cams: Node = get_node_or_null(^"/root/CameraSystem")
	var missions: Node = get_node_or_null(^"/root/MissionManager")
	for id: StringName in _registered_cameras:
		if cams != null:
			cams.call(&"clear_point_transform", id)
	for id2: StringName in _registered_locations:
		if missions != null:
			missions.call(&"unregister_location", id2)
	_registered_cameras.clear()
	_registered_locations.clear()


## Full-detail meshes end at [param distance] m (the HLOD of the same tile begins there).
func apply_view_distance(distance: float) -> void:
	view_distance = distance
	for child: Node in get_children():
		if child is MeshInstance3D and child.has_meta(&"tile"):
			var mi: MeshInstance3D = child
			mi.visibility_range_end = distance * (DETAIL_VIEW_RATIO if mi.has_meta(&"detail") else 1.0)
		elif child is MultiMeshInstance3D and String(child.name).begins_with("Lamps"):
			var mm: MultiMeshInstance3D = child
			mm.visibility_range_end = minf(distance, LAMP_VIEW_DISTANCE_M)


## Number of merged tile meshes (tests).
func get_tile_mesh_count() -> int:
	var n: int = 0
	for child: Node in get_children():
		if child is MeshInstance3D and child.has_meta(&"tile"):
			n += 1
	return n


func _apply_materials() -> void:
	for child: Node in get_children():
		if child is MeshInstance3D and child.has_meta(&"tile"):
			var mi: MeshInstance3D = child
			for s: int in mi.mesh.get_surface_count():
				var key: StringName = StringName((mi.mesh as ArrayMesh).surface_get_name(s))
				mi.set_surface_override_material(s, WorldMaterials.get_material(key))


func _apply_props() -> void:
	var small: int = Constants.RENDER_LAYER_SMALL_DETAILS
	var preset: Dictionary = Constants.get_quality_preset(_quality_level())
	var detail_range: float = float(preset.get("small_detail_distance_m", Constants.QUALITY_SMALL_DETAIL_DISTANCE_M[0]))
	# Lamps: one MultiMesh per tile, so the visibility range is measured to the tile, not to the chunk.
	var by_tile: Dictionary = {}
	for xf: Transform3D in lamp_transforms:
		var t: int = clampi(floori(xf.origin.x / LAMP_TILE_M), 0, 99) + 100 * clampi(floori(xf.origin.z / LAMP_TILE_M), 0, 99)
		if not by_tile.has(t):
			by_tile[t] = [] as Array[Transform3D]
		(by_tile[t] as Array[Transform3D]).append(xf)
	var tiles: Array = by_tile.keys()
	tiles.sort()
	for t2: Variant in tiles:
		var list: Array[Transform3D] = by_tile[t2]
		add_child(PropKit.make_multimesh(prop_mesh(&"lamp"), list, "Lamps_%d" % int(t2), 0.0,
				Constants.RENDER_LAYER_WORLD, false))
	if not hydrant_transforms.is_empty():
		add_child(PropKit.make_multimesh(prop_mesh(&"hydrant"), hydrant_transforms, "Hydrants", detail_range, small, false))
	if not can_transforms.is_empty():
		add_child(PropKit.make_multimesh(prop_mesh(&"trash_can"), can_transforms, "TrashCans", detail_range, small, false))


func _build_signs() -> void:
	for k: int in mini(sign_positions.size(), sign_keys.size()):
		var keys: PackedStringArray = sign_keys[k]
		var blades: Array[Dictionary] = []
		if keys.size() > 0 and keys[0] != "":
			blades.append({"key": keys[0], "yaw": 0.0})
		if keys.size() > 1 and keys[1] != "":
			blades.append({"key": keys[1], "yaw": BLADE_YAW_AVENUE})
		var post: Node3D = PropKit.make_street_sign(self, blades, "StreetSign_%d" % k)
		post.position = sign_positions[k]
	for b: int in mini(board_positions.size(), board_keys.size()):
		var tex: Texture2D = WorldSignFactory.make_text_texture(self, board_keys[b], BOARD_PX,
				Color(0.08, 0.22, 0.12), Color(0.98, 0.94, 0.8), BOARD_FONT_PX, Color(0.85, 0.7, 0.3))
		var quad: MeshInstance3D = WorldSignFactory.make_sign_quad(tex, Vector2(board_widths[b], BOARD_HEIGHT_M), 1.3)
		quad.name = "Board_%d" % b
		quad.position = board_positions[b]
		quad.rotation = Vector3(0.0, board_yaws[b], 0.0)
		add_child(quad)


func _register() -> void:
	var cams: Node = get_node_or_null(^"/root/CameraSystem")
	var missions: Node = get_node_or_null(^"/root/MissionManager")
	if cams != null:
		for k: int in mini(camera_ids.size(), camera_transforms.size()):
			cams.call(&"set_point_transform", camera_ids[k], camera_transforms[k])
			_registered_cameras.append(camera_ids[k])
	if missions != null:
		for k2: int in mini(location_ids.size(), location_positions.size()):
			if k2 < location_owners.size() and location_owners[k2] != "district":
				continue
			missions.call(&"register_location_position", location_ids[k2], location_positions[k2])
			_registered_locations.append(location_ids[k2])
