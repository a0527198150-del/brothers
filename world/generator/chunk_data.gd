class_name ChunkData
extends Resource
## Everything baked for one 500 x 500 m chunk (world/chunks/chunk_x_y.res, written by district_build.gd, read by
## ChunkCooker on a worker thread, shown by DistrictChunk). Compact on purpose: boxes are 14 bytes each, meshes
## use compressed attributes, props are only places. Positions are chunk-local (origin = north-west corner, y 0)
## unless they say "world".

const VERSION: int = 1
const TILES_PER_SIDE: int = 4
const TILE_M: float = 125.0
const SUB_PER_SIDE: int = 8
const SUB_M: float = 62.5
## Layers of tile_meshes: road and ground, buildings, thin round parts.
const LAYER_FLAT: int = 0
const LAYER_SOLID: int = 1
const LAYER_DETAIL: int = 2
const LAYER_COUNT: int = 3
## Quantisation of boxes: position step, size step (m) and bytes per box.
const POS_STEP: float = 0.005
const SIZE_STEP: float = 0.0025
const BOX_BYTES: int = 14
## Floats of a turned box (Transform3D rows, kit index, brightness) and the byte value of brightness 1.
const TURNED_FLOATS: int = 14
const BRIGHT_ONE: float = 128.0
## Box LOD thresholds: the second largest side of a box (m). box counts hold, per threshold, how many boxes
## (sorted from big to small) are at least that big.
const LOD_SIZES: Array[float] = [0.0, 0.04, 0.08, 0.13, 0.2, 0.3, 0.5, 0.9]

@export var version: int = VERSION
@export var coord: Vector2i = Vector2i.ZERO
@export var district: int = 0
## Highest point of anything in each 125 m tile (for the shared culling box of its meshes).
@export var tile_top: PackedFloat32Array = PackedFloat32Array()
@export var tile_bottom: PackedFloat32Array = PackedFloat32Array()
## Merged meshes; mesh_ids[i] = tile * LAYER_COUNT + layer. Surfaces are named by material key.
@export var meshes: Array[ArrayMesh] = []
@export var mesh_ids: PackedInt32Array = PackedInt32Array()
## Box batches. batch_ids: >= 0 = big boxes of tile n; < 0 = small boxes of sub tile (-1 - n).
@export var batch_ids: PackedInt32Array = PackedInt32Array()
@export var batch_boxes: Array[PackedByteArray] = []
## Turned or huge boxes of the batch: TURNED_FLOATS floats each (Transform3D rows, kit index, brightness).
@export var batch_turned: Array[PackedFloat32Array] = []
## Far meshes: one per 125 m tile (shown beyond the view distance while the chunk is loaded).
@export var far_tiles: Array[ArrayMesh] = []
## Collision: boxes (centre, size, yaw = 7 floats), poles (base, radius, height = 5 floats), triangles.
@export var col_boxes: PackedFloat32Array = PackedFloat32Array()
@export var col_poles: PackedFloat32Array = PackedFloat32Array()
@export var col_faces: PackedVector3Array = PackedVector3Array()
## Street lamps: x, y, z, yaw, kind (0 cobra, 1 old lantern), the random value that decides when it is broken.
@export var lamps: PackedFloat32Array = PackedFloat32Array()
## Props by kind (PropCatalog): x, y, z, yaw, scale (5 floats each).
@export var props: Dictionary[StringName, PackedFloat32Array] = {}
## Parked cars: x, y, z, yaw, body kind, colour index.
@export var parked: PackedFloat32Array = PackedFloat32Array()
## Graffiti on walls: x, y, z, yaw, width, height, seed (shown while the random part of seed < crime / 100).
@export var graffiti: PackedFloat32Array = PackedFloat32Array()
## Steam vents (x, y, z).
@export var steam: PackedFloat32Array = PackedFloat32Array()
## Street-name sign posts: chunk-local position, the two name keys, the blades' yaws.
@export var sign_positions: PackedVector3Array = PackedVector3Array()
@export var sign_keys: Array[PackedStringArray] = []
@export var sign_yaws: PackedVector2Array = PackedVector2Array()
## Hebrew boards: {text_key, position (chunk-local), yaw, size, style}.
@export var boards: Array[Dictionary] = []
## Camera points of the chunk (world transforms) and their poles are part of the meshes.
@export var camera_ids: Array[StringName] = []
@export var camera_transforms: Array[Transform3D] = []


## Path of the baked data of chunk [param c].
static func path_of(c: Vector2i) -> String:
	return "res://world/chunks/chunk_%d_%d.res" % [c.x, c.y]


## Path of the far mesh of chunk [param c] (the whole chunk in one mesh, always loaded).
static func far_path_of(c: Vector2i) -> String:
	return "res://world/hlod/hlod_%d_%d.res" % [c.x, c.y]


## Number of boxes baked in all batches (tests, reports).
func box_count() -> int:
	var n: int = 0
	for b: PackedByteArray in batch_boxes:
		n += b.size() / BOX_BYTES
	for t: PackedFloat32Array in batch_turned:
		n += t.size() / TURNED_FLOATS
	return n
