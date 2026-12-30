class_name DistrictLayout
extends Resource
## Everything the generator, the streamer, the traffic graph and the map need to know about one district, in
## WORLD coordinates (x = east, z = south, north = -Z, street level y = 0). Built by a layout builder
## (world/generator/layouts/layout_<district_id>.gd, `static func build(seed) -> DistrictLayout`) and saved as
## data/districts/layout/<district_id>_layout.tres. Chunk (cx, cy) covers x in [cx * chunk_size, (cx + 1) *
## chunk_size) and z in [cy * chunk_size, (cy + 1) * chunk_size).
## The full format, with every option and examples: docs/handoff/city.md. Helpers that write these dictionaries
## for you: LayoutKit (world/generator/layouts/layout_kit.gd).

const AXIS_X: int = 0
const AXIS_Z: int = 1

## Stable district id (matches data/districts/<id>.tres and CityPlan.DISTRICT_IDS).
@export var district_id: StringName = &""
## District index (CityPlan / CrimeSystem order).
@export var district_index: int = 0
## Look of the district's ordinary buildings: a DistrictStyle id (&"south_brick", &"downtown_tower", ...).
@export var style: StringName = &"south_brick"
## Seed of every random choice of the generator (same seed -> same chunks).
@export var seed: int = 0
## Side of one streaming chunk in metres.
@export var chunk_size: float = 500.0
## Chunk coordinates that belong to this district.
@export var chunks: Array[Vector2i] = []
## District bounds on the ground plane (x, z).
@export var bounds: Rect2 = Rect2()
## Sidewalk width of every street that does not say otherwise (m).
@export var sidewalk_width: float = 4.0
## Ground material between the lots (a RoadPalette key: &"ground", &"grass", &"gravel", &"concrete" ...).
@export var ground: StringName = &"ground"
## Straight streets along X or Z at street level: {id, name_key, axis (AXIS_X: runs east-west), coord (z or x of
## the centre line), from, to (along the axis), half_road} and optional: sidewalk, lanes, median, parking, kind,
## surface, speed_kmh, lamps, signals, cars, trees.
@export var streets: Array[Dictionary] = []
## Curved / sloped roads: {id, name_key, points (PackedVector3Array, y = road surface), half_road} and optional:
## the same keys as streets, guard_rail, shoulder.
@export var paths: Array[Dictionary] = []
## Lots: {id, kind, rect (Rect2 on x/z), facing (yaw of the front, 0 = front looks +Z / south),
## floors_min, floors_max, block} and optional building options (style, facade, floors, roof, shop, ...).
@export var lots: Array[Dictionary] = []
## Landmarks built at runtime by LandmarkManager: {id, script, position (front centre), yaw, district}.
@export var landmarks: Array[Dictionary] = []
## Single props: {kind, position, yaw, scale} (kinds: PropCatalog).
@export var props: Array[Dictionary] = []
## Fences and walls: {kind, points (PackedVector3Array), height}.
@export var fences: Array[Dictionary] = []
## Overhead power lines: {points (PackedVector3Array), spacing}.
@export var power_lines: Array[Dictionary] = []
## Hebrew signs: {text_key, position, yaw, size (Vector2 m), style}.
@export var signs: Array[Dictionary] = []
## Scripts that add their own geometry: {script (res path), rect (Rect2)}; `static func build_chunk(ctx:
## ChunkContext, layout: DistrictLayout) -> void` runs for every chunk that touches the rect.
@export var custom: Array[Dictionary] = []
## Camera points: {id, position (Vector3), target (Vector3), fov_deg}.
@export var cameras: Array[Dictionary] = []
## Mission locations: {id, position (Vector3), provided_by ("district" or "station")}.
@export var locations: Array[Dictionary] = []
## Hot spots (partA): {id, name_key, position}.
@export var hot_spots: Array[Dictionary] = []
## Places where no shooting starts and boys may be by day: {id, kind (&"court", &"club", &"school"), rect}.
@export var kid_zones: Array[Dictionary] = []
## Posts of gang lookouts (boys who whistle and run): Array of Vector3.
@export var lookout_posts: Array[Vector3] = []
## Elevated line segments: {from (Vector3), to (Vector3)} (runs along Z or X).
@export var elevated: Array[Dictionary] = []


## Chunk that holds the world point [param p].
func chunk_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / chunk_size), floori(p.z / chunk_size))


## Ground rectangle (x, z) of chunk [param coord].
func chunk_rect(coord: Vector2i) -> Rect2:
	return Rect2(Vector2(coord) * chunk_size, Vector2(chunk_size, chunk_size))


## World origin of chunk [param coord] (its north-west corner on the ground).
func chunk_origin(coord: Vector2i) -> Vector3:
	return Vector3(float(coord.x) * chunk_size, 0.0, float(coord.y) * chunk_size)


## True when the district has chunk [param coord].
func has_chunk(coord: Vector2i) -> bool:
	return chunks.has(coord)


## The street dictionary with [param id], or an empty one.
func get_street(id: StringName) -> Dictionary:
	for s: Dictionary in streets:
		if s.get("id", &"") == id:
			return s
	return {}


## The lot dictionary with [param id], or an empty one.
func get_lot(id: StringName) -> Dictionary:
	for l: Dictionary in lots:
		if l.get("id", &"") == id:
			return l
	return {}


## The location dictionary with [param id], or an empty one.
func get_location(id: StringName) -> Dictionary:
	for l: Dictionary in locations:
		if l.get("id", &"") == id:
			return l
	return {}


## The camera point dictionary with [param id], or an empty one.
func get_camera(id: StringName) -> Dictionary:
	for c: Dictionary in cameras:
		if c.get("id", &"") == id:
			return c
	return {}


## World transform of a camera point (Camera3D convention: -Z looks at the target).
func get_camera_transform(id: StringName) -> Transform3D:
	var c: Dictionary = get_camera(id)
	if c.is_empty():
		return Transform3D.IDENTITY
	var p: Vector3 = c.get("position", Vector3.ZERO)
	var t: Vector3 = c.get("target", Vector3.FORWARD)
	return Transform3D(Basis.looking_at(t - p, Vector3.UP), p)


## Yaw / pitch in degrees of a camera point (CameraPoint convention: yaw 0 looks -Z).
func get_camera_yaw_pitch(id: StringName) -> Vector2:
	var c: Dictionary = get_camera(id)
	if c.is_empty():
		return Vector2.ZERO
	var d: Vector3 = (c.get("target", Vector3.FORWARD) as Vector3) - (c.get("position", Vector3.ZERO) as Vector3)
	d = d.normalized()
	return Vector2(rad_to_deg(atan2(-d.x, -d.z)), rad_to_deg(asin(clampf(d.y, -1.0, 1.0))))


## The path dictionary with [param id], or an empty one.
func get_path_by_id(id: StringName) -> Dictionary:
	for p: Dictionary in paths:
		if p.get("id", &"") == id:
			return p
	return {}


## The landmark dictionary with [param id], or an empty one.
func get_landmark(id: StringName) -> Dictionary:
	for l: Dictionary in landmarks:
		if l.get("id", &"") == id:
			return l
	return {}


## Ground rectangle of a street's asphalt + sidewalks.
func street_rect(s: Dictionary) -> Rect2:
	var hr: float = float(s.get("half_road", 6.0)) + float(s.get("sidewalk", sidewalk_width))
	var a: float = float(s.get("from", 0.0))
	var b: float = float(s.get("to", 0.0))
	var c: float = float(s.get("coord", 0.0))
	if int(s.get("axis", AXIS_X)) == AXIS_X:
		return Rect2(a, c - hr, b - a, hr * 2.0)
	return Rect2(c - hr, a, hr * 2.0, b - a)
