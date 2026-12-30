class_name CameraSites
extends RefCounted
## What the camera system knows about the streets around a camera, from the district layouts (data only): the pose
## of a camera whose chunk is not loaded, and the traffic lanes and sidewalks a far or a recorded picture shows.

const LAYOUT_DIR: String = "res://data/districts/layout"
const LAYOUT_END: String = "_layout.tres"
const LANE_SHARE: float = 0.45
const SIDEWALK_OUT_M: float = 1.8
## Used when no layout knows the place: a road through the picture's middle.
const DEFAULT_HALF_ROAD_M: float = 7.0
const FALLBACK_LOOK_M: float = 16.0
const MIN_PATH_M: float = 20.0

static var _layouts: Array[DistrictLayout] = []
static var _loaded: bool = false
static var _paths: Dictionary[StringName, Dictionary] = {}


static func get_layouts() -> Array[DistrictLayout]:
	if not _loaded:
		_loaded = true
		for file: String in ResourceLoader.list_directory(LAYOUT_DIR):
			if file.ends_with(LAYOUT_END):
				var layout: DistrictLayout = load(LAYOUT_DIR + "/" + file) as DistrictLayout
				if layout != null:
					_layouts.append(layout)
	return _layouts


## Pose of a camera from the layouts (Camera3D convention), or an empty dictionary.
static func find_pose(camera_id: StringName) -> Dictionary:
	for layout: DistrictLayout in get_layouts():
		for camera: Dictionary in layout.cameras:
			if StringName(str(camera["id"])) == camera_id:
				var from: Vector3 = camera["position"]
				var target: Vector3 = camera["target"]
				if from.distance_to(target) < 0.1:
					return {}
				return {"transform": Transform3D(Basis.IDENTITY, from).looking_at(target, Vector3.UP), "fov": float(camera.get("fov_deg", 0.0))}
	return {}


## Where the middle of the picture meets the street.
static func get_focus(pose: Transform3D) -> Vector3:
	var forward: Vector3 = -pose.basis.z
	if forward.y < -0.02:
		var hit: Vector3 = pose.origin + forward * (-pose.origin.y / forward.y)
		if hit.distance_to(pose.origin) < Constants.CAMERA_BUBBLE_RADIUS_M * 0.5:
			return Vector3(hit.x, 0.0, hit.z)
	var flat: Vector3 = Vector3(forward.x, 0.0, forward.z).normalized()
	return Vector3(pose.origin.x, 0.0, pose.origin.z) + flat * FALLBACK_LOOK_M


## {"cars": Array[PackedVector3Array], "walks": Array[PackedVector3Array], "roads": [{"a", "b", "half"}]} around a
## camera: every lane in its direction of travel (right-hand traffic), every sidewalk both ways.
static func get_paths(camera_id: StringName) -> Dictionary:
	if _paths.has(camera_id):
		return _paths[camera_id]
	var pose: Transform3D = CameraSystem.get_point_transform(camera_id)
	var focus: Vector3 = get_focus(pose)
	var roads: Array[Dictionary] = _roads_near(focus)
	if roads.is_empty():
		var side: Vector3 = Vector3.RIGHT if absf(pose.basis.z.z) > absf(pose.basis.z.x) else Vector3.BACK
		var reach: float = Constants.CAMERA_BUBBLE_RADIUS_M
		roads.append({"a": focus - side * reach, "b": focus + side * reach, "half": DEFAULT_HALF_ROAD_M, "walk": 4.0})
	var cars: Array[PackedVector3Array] = []
	var walks: Array[PackedVector3Array] = []
	for road: Dictionary in roads:
		var a: Vector3 = road["a"]
		var b: Vector3 = road["b"]
		var dir: Vector3 = (b - a).normalized()
		var right: Vector3 = dir.cross(Vector3.UP)
		var half: float = road["half"]
		var lane: Vector3 = right * half * LANE_SHARE
		cars.append(PackedVector3Array([a + lane, b + lane]))
		cars.append(PackedVector3Array([b - lane, a - lane]))
		var walk: Vector3 = right * (half + SIDEWALK_OUT_M)
		for offset: Vector3 in [walk, -walk]:
			walks.append(PackedVector3Array([a + offset, b + offset]))
			walks.append(PackedVector3Array([b + offset, a + offset]))
	var result: Dictionary = {"cars": cars, "walks": walks, "roads": roads}
	_paths[camera_id] = result
	return result


static func _roads_near(focus: Vector3) -> Array[Dictionary]:
	var reach: float = Constants.CAMERA_BUBBLE_RADIUS_M
	var found: Array[Dictionary] = []
	for layout: DistrictLayout in get_layouts():
		if not layout.bounds.grow(reach).has_point(Vector2(focus.x, focus.z)):
			continue
		for street: Dictionary in layout.streets:
			var along_x: bool = int(street.get("axis", DistrictLayout.AXIS_X)) == DistrictLayout.AXIS_X
			var coord: float = float(street["coord"])
			var across: float = (focus.z if along_x else focus.x) - coord
			if absf(across) > reach:
				continue
			var middle: float = focus.x if along_x else focus.z
			var from: float = clampf(middle - reach, float(street["from"]), float(street["to"]))
			var to: float = clampf(middle + reach, float(street["from"]), float(street["to"]))
			if to - from < MIN_PATH_M:
				continue
			var a: Vector3 = Vector3(from, 0.0, coord) if along_x else Vector3(coord, 0.0, from)
			var b: Vector3 = Vector3(to, 0.0, coord) if along_x else Vector3(coord, 0.0, to)
			found.append({"a": a, "b": b, "half": float(street.get("half_road", DEFAULT_HALF_ROAD_M)), "walk": float(street.get("sidewalk", layout.sidewalk_width)), "d": absf(across)})
	found.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["d"]) < float(y["d"]))
	return found


## The compass direction a car drives to (text key): north, south, east, west.
static func get_direction_key(direction: Vector3) -> String:
	if absf(direction.x) > absf(direction.z):
		return "WITNESS_DIRECTION_3" if direction.x > 0.0 else "WITNESS_DIRECTION_4"
	return "WITNESS_DIRECTION_2" if direction.z > 0.0 else "WITNESS_DIRECTION_1"


## Forgets the read layouts (tests, a rebuilt city).
static func clear_cache() -> void:
	_layouts.clear()
	_paths.clear()
	_loaded = false
