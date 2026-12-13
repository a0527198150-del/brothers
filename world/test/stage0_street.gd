class_name Stage0Street
extends Node3D
## Stage-0 test street (CLAUDE.md 8.1): ~300 m South-Quarter street (Street 3 – the grocery's street, key SIGN_STREET_3, along X) crossing an
## avenue along Z, one intersection with a hanging traffic light, sidewalks, 20 modular buildings,
## street lamps in MultiMesh, Hebrew signs, 10 traffic cars and 15 pedestrians (men).
## Everything is generated in code from this tiny scene. API for the menu / benchmark agents:
## set_night, set_rain, set_fog, set_shadows, set_occlusion, get_spawn_transform,
## get_spawn_driving_direction, get_camera_path, get_camera_path_duration,
## get_security_camera_transform.

const SEED: int = 4404
## Height of the junction security camera on its pole (the camera screen looks at the junction from here).
const SECURITY_CAMERA_HEIGHT_M: float = 7.0
## Radius of the collision cylinder of lamp posts and the camera pole.
const POST_COLLISION_RADIUS_M: float = 0.16
const STREET_HALF_LENGTH: float = 150.0
const LANE_EXTRA_M: float = 20.0
const CROSS_HALF_LENGTH: float = 90.0
const BUILDING_SEGMENT_COUNT: int = 4
const BUILDINGS_PER_SEGMENT: int = 5
const LAMP_SPACING_M: float = 30.0
const LAMP_CURB_OFFSET: float = 0.7
const POOL_LIGHTS: int = 7
const CAMERA_PATH_SECONDS: float = 60.0
const SHOP_KEYS: Array[String] = ["WORLD_SHOP_DINER", "WORLD_SHOP_BARBER", "WORLD_SHOP_HARDWARE",
		"WORLD_SHOP_LAUNDRY", "WORLD_SHOP_SHOES", "WORLD_SHOP_BOOKS", "WORLD_SHOP_PRODUCE",
		"WORLD_SHOP_WATCHES", "WORLD_SHOP_ELECTRIC", "WORLD_SHOP_BAKERY", "WORLD_SHOP_TAILOR",
		"WORLD_SHOP_PHARMACY"]
const GROCERY_KEY: String = "SIGN_SHAUL_GROCERY"
## The VEHICLE agent's traffic car (Node3D, front +Z). When it is missing, CarKit meshes are used.
const TRAFFIC_CAR_SCENE_PATH: String = "res://vehicles/traffic_car.tscn"
const TRAFFIC_CAR_VARIANT_TAXI: int = 1
const STREET_SIGN_KEY: String = "SIGN_STREET_3"
const AVENUE_SIGN_KEY: String = "WORLD_SIGN_LIBERTY_AVE"

## Start pose of the free-fly debug camera: above the parking lane of Street 3, looking at the junction.
const DEBUG_CAMERA_FROM: Vector3 = Vector3(-48.0, 7.0, 3.8)
const DEBUG_CAMERA_TARGET: Vector3 = Vector3(4.0, 2.5, -2.0)

## Free-fly debug camera, only when this scene runs on its own (not when another scene instances it).
@export var debug_camera_enabled: bool = true

## Ground, sidewalks, buildings and posts on the "world" physics layer (the player car drives on it).
var collision: WorldCollision
var layout: StreetKit.Layout = StreetKit.Layout.new()
var env_rig: WorldEnvironmentRig
var traffic_light: TrafficLight
var traffic: TrafficManager
var crowd: PedestrianCrowd
var light_pool: LampLightPool
var debug_camera: FreeFlyCamera
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _occluders: Array[OccluderInstance3D] = []
var _security_camera_xform: Transform3D = Transform3D.IDENTITY


func _ready() -> void:
	_rng.seed = SEED
	env_rig = WorldEnvironmentRig.new()
	env_rig.name = "Environment"
	add_child(env_rig)
	collision = WorldCollision.new()
	add_child(collision)
	_build_streets()
	_build_buildings()
	_build_props()
	_build_signs()
	_build_traffic()
	_build_pedestrians()
	_build_security_camera()
	if debug_camera_enabled and get_tree().current_scene == self:
		debug_camera = FreeFlyCamera.new()
		debug_camera.name = "DebugCamera"
		debug_camera.far = Constants.QUALITY_VIEW_DISTANCE_M[Constants.QUALITY_HIGH]
		debug_camera.cull_mask = Constants.PLAYER_CAMERA_CULL_MASK
		add_child(debug_camera)
		debug_camera.set_view(DEBUG_CAMERA_FROM, DEBUG_CAMERA_TARGET)
		debug_camera.current = true


# --- API -------------------------------------------------------------------------------------------

func set_night(enabled: bool) -> void:
	var tw: Node = get_node_or_null(^"/root/TimeWeather")
	if tw != null:
		tw.call(&"set_night", enabled)
	env_rig.update_now()


func set_rain(enabled: bool) -> void:
	var tw: Node = get_node_or_null(^"/root/TimeWeather")
	if tw != null:
		tw.call(&"set_rain", enabled)


func set_fog(enabled: bool) -> void:
	var tw: Node = get_node_or_null(^"/root/TimeWeather")
	if tw != null:
		tw.call(&"set_fog", enabled)


func set_shadows(enabled: bool) -> void:
	env_rig.set_shadows(enabled)


func set_occlusion(enabled: bool) -> void:
	get_viewport().use_occlusion_culling = enabled
	for o: OccluderInstance3D in _occluders:
		o.visible = enabled


## Where the police car starts: parking lane of Street 3, west of the intersection.
## basis.z points along the driving direction (+X world); see get_spawn_driving_direction().
func get_spawn_transform() -> Transform3D:
	var dir: Vector3 = get_spawn_driving_direction()
	var rot: Basis = Basis.looking_at(-dir, Vector3.UP)
	return Transform3D(rot, Vector3(-45.0, 0.6, layout.half_road - 1.3))


func get_spawn_driving_direction() -> Vector3:
	return Vector3.RIGHT


## Fixed fly-through for the benchmark (about CAMERA_PATH_SECONDS long at constant speed).
## Sample with curve.sample_baked(offset) and look at sample_baked(offset + 10).
func get_camera_path() -> Curve3D:
	var pts: Array[Vector3] = [
		Vector3(-140.0, 6.0, 3.0), Vector3(-100.0, 5.0, -1.0), Vector3(-60.0, 4.0, 2.0),
		Vector3(-28.0, 6.0, 0.0), Vector3(-8.0, 8.0, 4.0), Vector3(3.0, 7.0, 25.0),
		Vector3(-2.0, 5.0, 55.0), Vector3(2.0, 9.0, 30.0), Vector3(8.0, 8.0, 4.0),
		Vector3(35.0, 5.0, -1.0), Vector3(75.0, 3.5, 2.0), Vector3(110.0, 6.0, -1.0),
		Vector3(140.0, 8.0, 0.0),
	]
	var curve: Curve3D = Curve3D.new()
	curve.bake_interval = 0.5
	for k: int in pts.size():
		var prev: Vector3 = pts[maxi(k - 1, 0)]
		var next: Vector3 = pts[mini(k + 1, pts.size() - 1)]
		var tangent: Vector3 = (next - prev) / 6.0
		curve.add_point(pts[k], -tangent, tangent)
	return curve


func get_camera_path_duration() -> float:
	return CAMERA_PATH_SECONDS


## A pole-mounted security camera at the south-east corner, looking at the intersection.
func get_security_camera_transform() -> Transform3D:
	return _security_camera_xform


func get_intersection_position() -> Vector3:
	return Vector3.ZERO


## Shots for the screenshot script: name -> {from, to, fov, night, rain}.
func get_capture_shots() -> Array[Dictionary]:
	return [
		{"name": "street_day", "from": Vector3(-58.0, 8.5, 3.5), "to": Vector3(4.0, 3.0, -2.0), "fov": 62.0,
				"night": false, "rain": false},
		{"name": "street_night_rain", "from": Vector3(-34.0, 2.6, 4.4), "to": Vector3(10.0, 3.6, -3.0), "fov": 64.0,
				"night": true, "rain": true},
		{"name": "security_camera", "from": _security_camera_xform.origin,
				"to": _security_camera_xform.origin - _security_camera_xform.basis.z * 10.0, "fov": 62.0,
				"night": false, "rain": false, "cull_mask": Constants.SECURITY_CAMERA_CULL_MASK,
				"far": Constants.CAMERA_FAR_M},
	]


# --- Building ---------------------------------------------------------------------------------------

func _build_streets() -> void:
	var streets: Node3D = Node3D.new()
	streets.name = "Streets"
	add_child(streets)
	var hr: float = layout.half_road
	var street_end: float = STREET_HALF_LENGTH + LANE_EXTRA_M
	StreetKit.build_street(streets, StreetKit.AXIS_X, -street_end, -hr, 0.0, layout, "Street4West")
	StreetKit.build_street(streets, StreetKit.AXIS_X, hr, street_end, 0.0, layout, "Street4East")
	StreetKit.build_street(streets, StreetKit.AXIS_Z, -CROSS_HALF_LENGTH, -hr, 0.0, layout, "AvenueSouth")
	StreetKit.build_street(streets, StreetKit.AXIS_Z, hr, CROSS_HALF_LENGTH, 0.0, layout, "AvenueNorth")
	StreetKit.build_intersection(streets, Vector3.ZERO, layout)
	StreetKit.build_ground(streets, Vector2(street_end + 60.0, CROSS_HALF_LENGTH + 60.0))
	StreetKit.add_street_collision(collision, StreetKit.AXIS_X, -street_end, -hr, layout)
	StreetKit.add_street_collision(collision, StreetKit.AXIS_X, hr, street_end, layout)
	StreetKit.add_street_collision(collision, StreetKit.AXIS_Z, -CROSS_HALF_LENGTH, -hr, layout)
	StreetKit.add_street_collision(collision, StreetKit.AXIS_Z, hr, CROSS_HALF_LENGTH, layout)
	StreetKit.add_intersection_collision(collision, Vector3.ZERO, layout)
	StreetKit.add_ground_collision(collision, Vector2(street_end + 60.0, CROSS_HALF_LENGTH + 60.0))


func _build_buildings() -> void:
	var holder: Node3D = Node3D.new()
	holder.name = "Buildings"
	add_child(holder)
	var front: float = layout.half_road + layout.sidewalk_width
	var seg_len: float = STREET_HALF_LENGTH - front
	var shop_index: int = 0
	var count: int = 0
	for seg: int in BUILDING_SEGMENT_COUNT:
		var side: float = 1.0 if seg < 2 else -1.0  # +1 north (z > 0), -1 south
		var dir: float = 1.0 if seg % 2 == 0 else -1.0  # +1 east of the avenue, -1 west
		var weights: Array[float] = []
		var total_w: float = 0.0
		for k: int in BUILDINGS_PER_SEGMENT:
			var wv: float = _rng.randf_range(0.7, 1.3)
			weights.append(wv)
			total_w += wv
		var gaps: float = 2.5 * float(BUILDINGS_PER_SEGMENT - 1)
		var cursor: float = front
		for k: int in BUILDINGS_PER_SEGMENT:
			var width: float = (seg_len - gaps) * weights[k] / total_w
			var depth: float = 26.0 if k == 0 else _rng.randf_range(15.0, 20.0)
			var spec: BuildingKit.Spec = BuildingKit.random_spec(_rng, width, depth, 2, 6)
			if k == 0:
				spec.floors = maxi(spec.floors, 4)
			var units: int = 2 if width > 15.0 else 1
			var is_grocery: bool = seg == 3 and k == 0
			if spec.has_shop or is_grocery:
				spec.has_shop = true
				for u: int in units:
					if is_grocery and u == units - 1:
						spec.shop_sign_keys.append(GROCERY_KEY)
						spec.shop_open = true
					else:
						spec.shop_sign_keys.append(SHOP_KEYS[shop_index % SHOP_KEYS.size()])
						shop_index += 1
			var center_x: float = dir * (cursor + width * 0.5)
			var b: Node3D = BuildingKit.build(spec, "Building%02d" % count)
			b.position = Vector3(center_x, 0.0, side * front)
			b.rotation.y = PI if side > 0.0 else 0.0
			holder.add_child(b)
			var body_size: Vector3 = Vector3(width, spec.ground_floor_height + spec.floor_height * float(spec.floors - 1), depth)
			_add_occluder(holder, b.position, body_size, side)
			collision.add_box(b.position + Vector3(0.0, body_size.y * 0.5, side * depth * 0.5), body_size)
			cursor += width + 2.5
			count += 1


func _add_occluder(holder: Node3D, front_center: Vector3, size: Vector3, side: float) -> void:
	var occ: OccluderInstance3D = OccluderInstance3D.new()
	var box: BoxOccluder3D = BoxOccluder3D.new()
	box.size = size * Vector3(0.94, 0.96, 0.9)
	occ.occluder = box
	occ.position = front_center + Vector3(0.0, size.y * 0.48, side * size.z * 0.5)
	holder.add_child(occ)
	_occluders.append(occ)


func _build_props() -> void:
	var props: Node3D = Node3D.new()
	props.name = "Props"
	add_child(props)
	var hr: float = layout.half_road
	var lamp_xf: Array[Transform3D] = []
	var light_pos: PackedVector3Array = PackedVector3Array()
	var x: float = -STREET_HALF_LENGTH + 10.0
	while x < STREET_HALF_LENGTH:
		if absf(x) > hr + 6.0:
			for side: float in [-1.0, 1.0]:
				var xf: Transform3D = Transform3D(Basis(Vector3.UP, side * PI * 0.5),
						Vector3(x + side * 4.0, StreetKit.CURB_HEIGHT, side * (hr + LAMP_CURB_OFFSET)))
				lamp_xf.append(xf)
				collision.add_pole(xf.origin, POST_COLLISION_RADIUS_M, PropKit.LAMP_HEIGHT)
				light_pos.append(xf * PropKit.LAMP_LIGHT_OFFSET)
		x += LAMP_SPACING_M
	var z: float = -CROSS_HALF_LENGTH + 15.0
	while z < CROSS_HALF_LENGTH:
		if absf(z) > hr + 6.0:
			for side: float in [-1.0, 1.0]:
				var yaw: float = PI if side > 0.0 else 0.0
				var xf2: Transform3D = Transform3D(Basis(Vector3.UP, yaw), Vector3(side * (hr + LAMP_CURB_OFFSET), StreetKit.CURB_HEIGHT, z))
				lamp_xf.append(xf2)
				collision.add_pole(xf2.origin, POST_COLLISION_RADIUS_M, PropKit.LAMP_HEIGHT)
				light_pos.append(xf2 * PropKit.LAMP_LIGHT_OFFSET)
		z += LAMP_SPACING_M
	props.add_child(PropKit.make_multimesh(PropKit.lamp_mesh(), lamp_xf, "Lamps"))
	light_pool = LampLightPool.new()
	light_pool.name = "LampLightPool"
	props.add_child(light_pool)
	light_pool.setup(light_pos, POOL_LIGHTS)
	# Small props (small_details layer, short visibility range).
	var hyd: Array[Transform3D] = []
	var cans: Array[Transform3D] = []
	var meters: Array[Transform3D] = []
	var x2: float = -STREET_HALF_LENGTH + 20.0
	while x2 < STREET_HALF_LENGTH:
		if absf(x2) > hr + 6.0:
			for side: float in [-1.0, 1.0]:
				hyd.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), Vector3(x2, StreetKit.CURB_HEIGHT, side * (hr + 0.6))))
				cans.append(Transform3D(Basis.IDENTITY, Vector3(x2 + 9.0, StreetKit.CURB_HEIGHT, side * (hr + 0.7))))
		x2 += 55.0
	var x3: float = -STREET_HALF_LENGTH + 12.0
	while x3 < STREET_HALF_LENGTH:
		if absf(x3) > hr + 8.0:
			for side: float in [-1.0, 1.0]:
				meters.append(Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3(x3, StreetKit.CURB_HEIGHT, side * (hr + 0.45))))
		x3 += 7.0
	var corner: float = hr + 1.2
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			cans.append(Transform3D(Basis.IDENTITY, Vector3(sx * (corner + 2.4), StreetKit.CURB_HEIGHT, sz * corner)))
	var mail: Array[Transform3D] = [
		Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-(corner + 4.0), StreetKit.CURB_HEIGHT, -corner)),
		Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(corner + 5.0, StreetKit.CURB_HEIGHT, corner)),
	]
	var news: Array[Transform3D] = [
		Transform3D(Basis(Vector3.UP, PI), Vector3(corner + 3.2, StreetKit.CURB_HEIGHT, corner)),
		Transform3D(Basis.IDENTITY, Vector3(-(corner + 3.2), StreetKit.CURB_HEIGHT, -corner)),
		Transform3D(Basis.IDENTITY, Vector3(-(corner + 4.6), StreetKit.CURB_HEIGHT, -corner)),
	]
	var detail_range: float = Constants.QUALITY_SMALL_DETAIL_DISTANCE_M[Constants.QUALITY_HIGH]
	var small: int = Constants.RENDER_LAYER_SMALL_DETAILS
	props.add_child(PropKit.make_multimesh(PropKit.hydrant_mesh(), hyd, "Hydrants", detail_range, small, false))
	props.add_child(PropKit.make_multimesh(PropKit.trash_can_mesh(), cans, "TrashCans", detail_range, small, false))
	props.add_child(PropKit.make_multimesh(PropKit.parking_meter_mesh(), meters, "ParkingMeters", detail_range, small, false))
	props.add_child(PropKit.make_multimesh(PropKit.mailbox_mesh(), mail, "Mailboxes", detail_range, small, false))
	props.add_child(PropKit.make_multimesh(PropKit.news_box_mesh(), news, "NewsBoxes", detail_range, small, false))


func _build_signs() -> void:
	var hr: float = layout.half_road
	var blades: Array[Dictionary] = [
		{"key": STREET_SIGN_KEY, "yaw": 0.0},
		{"key": AVENUE_SIGN_KEY, "yaw": PI * 0.5},
	]
	for corner: Vector3 in [Vector3(hr + 0.7, StreetKit.CURB_HEIGHT, hr + 0.7), Vector3(-(hr + 0.7), StreetKit.CURB_HEIGHT, -(hr + 0.7))]:
		var post: Node3D = PropKit.make_street_sign(self, blades, "StreetSign")
		post.position = corner
		post.rotation.y = 0.0 if corner.x > 0.0 else PI


func _build_traffic() -> void:
	traffic_light = TrafficLight.new()
	traffic_light.name = "TrafficLight"
	traffic_light.half_road = layout.half_road
	add_child(traffic_light)
	traffic = TrafficManager.new()
	traffic.name = "Traffic"
	traffic.light = traffic_light
	add_child(traffic)
	var stop: float = StreetKit.stop_line_distance(layout)
	var half_car: float = CarKit.LENGTH * 0.5
	var lx: float = STREET_HALF_LENGTH + LANE_EXTRA_M
	var lz: float = CROSS_HALF_LENGTH
	var lane_off: float = layout.lane_half_offset
	var east: TrafficManager.Lane = traffic.add_lane(Vector3(-lx, 0.0, lane_off), Vector3(lx, 0.0, lane_off), StreetKit.AXIS_X, lx - stop - half_car)
	var west: TrafficManager.Lane = traffic.add_lane(Vector3(lx, 0.0, -lane_off), Vector3(-lx, 0.0, -lane_off), StreetKit.AXIS_X, lx - stop - half_car)
	var south: TrafficManager.Lane = traffic.add_lane(Vector3(-lane_off, 0.0, -lz), Vector3(-lane_off, 0.0, lz), StreetKit.AXIS_Z, lz - stop - half_car)
	var north: TrafficManager.Lane = traffic.add_lane(Vector3(lane_off, 0.0, lz), Vector3(lane_off, 0.0, -lz), StreetKit.AXIS_Z, lz - stop - half_car)
	var plan: Array = [
		[east, 30.0, &"taxi"], [east, 75.0, &"sedan_car_paint_maroon"], [east, 150.0, &"sedan_car_paint_navy"],
		[east, 230.0, &"sedan_car_paint_beige"], [west, 40.0, &"sedan_car_paint_grey"], [west, 120.0, &"taxi"],
		[west, 200.0, &"sedan_car_paint_green"], [south, 20.0, &"sedan_car_paint_white"],
		[south, 95.0, &"taxi"], [north, 50.0, &"sedan_car_paint_black"],
	]
	var traffic_scene: PackedScene = null
	if ResourceLoader.exists(TRAFFIC_CAR_SCENE_PATH):
		traffic_scene = load(TRAFFIC_CAR_SCENE_PATH) as PackedScene
	var k: int = 0
	for entry: Array in plan:
		var lane: TrafficManager.Lane = entry[0]
		var offset: float = entry[1]
		var kind: StringName = entry[2]
		var car_name: String = "Car%02d" % k
		var speed_factor: float = _rng.randf_range(0.8, 1.05)
		var node: Node3D = traffic_scene.instantiate() as Node3D if traffic_scene != null else null
		if node != null:
			node.name = car_name
			var _car: TrafficManager.Car = traffic.add_car_node(lane, offset, node, speed_factor, true)
			if kind == &"taxi":
				node.call(&"set_variant", TRAFFIC_CAR_VARIANT_TAXI)
			else:
				node.call(&"set_paint_color", CarKit.get_paint_color(kind))
		else:
			var _mesh_car: TrafficManager.Car = traffic.add_car(lane, offset, CarKit.get_mesh(kind), car_name, speed_factor)
		k += 1


func _build_pedestrians() -> void:
	crowd = PedestrianCrowd.new()
	crowd.name = "Pedestrians"
	crowd.light = traffic_light
	crowd.half_road = layout.half_road
	crowd.street_half_length = STREET_HALF_LENGTH - 10.0
	add_child(crowd)
	crowd.spawn(Constants.STAGE0_PEDESTRIAN_COUNT, SEED + 1)


func _build_security_camera() -> void:
	var hr: float = layout.half_road
	var base: Vector3 = Vector3(hr + 1.0, StreetKit.CURB_HEIGHT, -(hr + 1.4))
	var mb: WorldMeshBuilder = WorldMeshBuilder.new()
	mb.add_cylinder(&"lamp_pole", base, 0.09, 0.07, SECURITY_CAMERA_HEIGHT_M + 0.1, 8)
	var cam_pos: Vector3 = base + Vector3(-0.35, SECURITY_CAMERA_HEIGHT_M, 0.35)
	var target: Vector3 = Vector3(-2.0, 0.5, 2.0)
	var rot: Basis = Basis.looking_at(target - cam_pos, Vector3.UP)
	mb.add_box(&"camera_body", Transform3D(rot, cam_pos), Vector3(0.22, 0.2, 0.45))
	mb.add_box(&"metal_dark", Transform3D(Basis.IDENTITY, base + Vector3(-0.18, SECURITY_CAMERA_HEIGHT_M + 0.12, 0.18)), Vector3(0.45, 0.05, 0.05))
	collision.add_pole(base, POST_COLLISION_RADIUS_M, SECURITY_CAMERA_HEIGHT_M)
	var mi: MeshInstance3D = mb.commit_instance("SecurityCameraPole")
	add_child(mi)
	_security_camera_xform = Transform3D(rot, cam_pos - rot.z * 0.3)
