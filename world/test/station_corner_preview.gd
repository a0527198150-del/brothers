class_name StationCornerPreview
extends Node3D
## "First look" preview: the corner of Street 4 and Liberty Avenue in the South Quarter at night after
## rain. The old brick police station with its sign and emblem, neighbouring buildings with fire
## escapes, the elevated train on green steel over the next avenue, street lamps, a wet street and a
## parked black-and-white patrol car with its light bar on. No people.

const SEED: int = 1977
const STREET_FROM: float = -110.0
const STREET_TO: float = 120.0
const AVENUE_HALF: float = 80.0
const TRAIN_AVENUE_X: float = 80.0
const LAMP_SPACING_M: float = 28.0
const HALO_SIZE_M: float = 1.6
const LIGHTBAR_HALO_Y: float = CarKit.BODY_TOP + 0.75

## Free-fly debug camera, only when this scene runs on its own (not when another scene instances it).
@export var debug_camera_enabled: bool = true

var layout: StreetKit.Layout = StreetKit.Layout.new()
var env_rig: WorldEnvironmentRig
var light_pool: LampLightPool
var debug_camera: FreeFlyCamera
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = SEED
	var tw: Node = get_node_or_null(^"/root/TimeWeather")
	if tw != null:
		tw.call(&"set_night", true)
		tw.call(&"set_clock_paused", true)
		tw.call(&"set_rain", false, true)
		tw.call(&"set_wetness_immediate", 1.0)
	env_rig = WorldEnvironmentRig.new()
	env_rig.name = "Environment"
	add_child(env_rig)
	_build_streets()
	_build_buildings()
	_build_props()
	_build_cars()
	if debug_camera_enabled and get_tree().current_scene == self:
		debug_camera = FreeFlyCamera.new()
		debug_camera.name = "DebugCamera"
		debug_camera.far = 600.0
		add_child(debug_camera)
		var hero: Dictionary = get_capture_shots()[0]
		var hero_from: Vector3 = hero["from"]
		var hero_to: Vector3 = hero["to"]
		var hero_fov: float = hero["fov"]
		debug_camera.set_view(hero_from, hero_to)
		debug_camera.fov = hero_fov
		debug_camera.current = true


## Camera positions for the screenshot script (night, wet street, no rain).
## Sun/moon shadows on or off (same switch as the stage-0 street).
func set_shadows(enabled: bool) -> void:
	env_rig.set_shadows(enabled)


func get_capture_shots() -> Array[Dictionary]:
	var hr: float = layout.half_road
	return [
		# Eye level (1.7 m) on the corner, night after rain: the honest "in-game" views (look_* shots).
		{"name": "look_corner", "from": Vector3(-8.5, 1.7, 5.2), "to": Vector3(24.0, 4.6, -12.0), "fov": 62.0, "night": true, "wet": 1.0},
		# Chase-camera height behind the parked patrol car, light bar on.
		{"name": "look_patrol", "from": Vector3(38.5, 1.9, -(hr - 3.4)), "to": Vector3(24.0, 1.3, -(hr + 0.6)), "fov": 62.0, "night": true, "wet": 1.0},
		{"name": "corner_1", "from": Vector3(-9.0, 2.1, 4.6), "to": Vector3(24.0, 4.8, -12.0), "fov": 60.0, "night": true, "wet": 1.0},
		{"name": "corner_2", "from": Vector3(15.5, 1.75, 3.2), "to": Vector3(24.0, 4.2, -10.0), "fov": 58.0, "night": true, "wet": 1.0},
		{"name": "corner_3", "from": Vector3(-5.0, 30.0, 17.0), "to": Vector3(26.0, 0.0, -13.0), "fov": 55.0, "night": true, "wet": 1.0},
		{"name": "corner_4", "from": Vector3(6.0, 2.6, 3.4), "to": Vector3(78.0, 6.5, -2.0), "fov": 60.0, "night": true, "wet": 1.0},
	]


func _build_streets() -> void:
	var streets: Node3D = Node3D.new()
	streets.name = "Streets"
	add_child(streets)
	var hr: float = layout.half_road
	StreetKit.build_street(streets, StreetKit.AXIS_X, STREET_FROM, -hr, 0.0, layout, "Street4West")
	StreetKit.build_street(streets, StreetKit.AXIS_X, hr, TRAIN_AVENUE_X - hr, 0.0, layout, "Street4Mid")
	StreetKit.build_street(streets, StreetKit.AXIS_X, TRAIN_AVENUE_X + hr, STREET_TO, 0.0, layout, "Street4East")
	for ax: float in [0.0, TRAIN_AVENUE_X]:
		StreetKit.build_street(streets, StreetKit.AXIS_Z, -AVENUE_HALF, -hr, ax, layout, "Avenue%dS" % int(ax))
		StreetKit.build_street(streets, StreetKit.AXIS_Z, hr, AVENUE_HALF, ax, layout, "Avenue%dN" % int(ax))
		StreetKit.build_intersection(streets, Vector3(ax, 0.0, 0.0), layout)
	StreetKit.build_ground(streets, Vector2(200.0, 160.0))
	var light: TrafficLight = TrafficLight.new()
	light.name = "TrafficLight"
	light.half_road = hr
	add_child(light)
	var blades: Array[Dictionary] = [
		{"key": "SIGN_STREET_4", "yaw": 0.0},
		{"key": "WORLD_SIGN_LIBERTY_AVE", "yaw": PI * 0.5},
	]
	var post: Node3D = PropKit.make_street_sign(self, blades, "StreetSign")
	post.position = Vector3(hr + 0.8, StreetKit.CURB_HEIGHT, -(hr + 0.8))
	post.rotation.y = PI * 0.5
	var bridge: Node3D = ElevatedTrainBuilder.build(AVENUE_HALF * 2.0, true, -26.0, "ElevatedLine")
	bridge.position = Vector3(TRAIN_AVENUE_X, 0.0, 0.0)
	add_child(bridge)


func _build_buildings() -> void:
	var holder: Node3D = Node3D.new()
	holder.name = "Buildings"
	add_child(holder)
	var front: float = layout.half_road + layout.sidewalk_width
	var station: Node3D = PoliceStationBuilder.build("PoliceStation")
	station.position = Vector3(front + PoliceStationBuilder.WIDTH * 0.5, 0.0, -front)
	holder.add_child(station)
	# [x0, x1, side(+1 north / -1 south), floors, facade, fire escape, shop sign keys, has water tank]
	var lots: Array = [
		[37.5, 52.5, -1.0, 5, &"facade_brick_brown", true, ["WORLD_SHOP_BARBER"], false],
		[54.0, 70.0, -1.0, 4, &"facade_brick_dark", true, ["WORLD_SHOP_HARDWARE", "WORLD_SHOP_LAUNDRY"], true],
		[10.0, 27.0, 1.0, 5, &"facade_brick_orange", true, ["WORLD_SHOP_DINER", "WORLD_SHOP_BAKERY"], true],
		[28.5, 47.0, 1.0, 6, &"facade_brick_red", true, ["WORLD_SHOP_SHOES", "WORLD_SHOP_BOOKS"], false],
		[48.5, 70.0, 1.0, 4, &"facade_stone_beige", false, ["WORLD_SHOP_PRODUCE", "WORLD_SHOP_WATCHES"], true],
		[-32.0, -10.0, 1.0, 5, &"facade_brick_brown", true, ["WORLD_SHOP_TAILOR", "SIGN_SHAUL_GROCERY"], true],
		[-58.0, -33.5, 1.0, 3, &"facade_brick_red", true, ["WORLD_SHOP_ELECTRIC"], false],
		[-30.0, -10.0, -1.0, 4, &"facade_brick_dark", true, ["WORLD_SHOP_PHARMACY"], false],
		[-56.0, -31.5, -1.0, 6, &"facade_stone_grey", true, ["WORLD_SHOP_BOOKS", "WORLD_SHOP_GARAGE"], true],
		[90.0, 112.0, 1.0, 5, &"facade_brick_red", true, ["WORLD_SHOP_DINER"], true],
		[90.0, 112.0, -1.0, 4, &"facade_brick_brown", true, ["WORLD_SHOP_LAUNDRY"], false],
	]
	var k: int = 0
	for lot: Array in lots:
		var x0: float = lot[0]
		var x1: float = lot[1]
		var side: float = lot[2]
		var floors: int = lot[3]
		var facade: StringName = lot[4]
		var fire_escape: bool = lot[5]
		var keys: Array = lot[6]
		var water_tank: bool = lot[7]
		var spec: BuildingKit.Spec = BuildingKit.random_spec(_rng, x1 - x0, _rng.randf_range(16.0, 22.0), 3, 6)
		spec.floors = floors
		spec.facade_key = facade
		spec.has_fire_escape = fire_escape
		spec.has_shop = true
		spec.shop_open = true
		spec.shop_sign_keys.clear()
		for key: String in keys:
			spec.shop_sign_keys.append(key)
		spec.has_water_tank = water_tank
		spec.fire_escape_column = 1 if k % 2 == 0 else 3
		var b: Node3D = BuildingKit.build(spec, "Building%02d" % k)
		b.position = Vector3((x0 + x1) * 0.5, 0.0, side * front)
		b.rotation.y = PI if side > 0.0 else 0.0
		holder.add_child(b)
		k += 1


func _build_props() -> void:
	var props: Node3D = Node3D.new()
	props.name = "Props"
	add_child(props)
	var hr: float = layout.half_road
	var lamp_xf: Array[Transform3D] = []
	var light_pos: PackedVector3Array = PackedVector3Array()
	var x: float = STREET_FROM + 12.0
	while x < STREET_TO:
		if absf(x) > hr + 6.0 and absf(x - TRAIN_AVENUE_X) > hr + 6.0:
			for side: float in [-1.0, 1.0]:
				var xf: Transform3D = Transform3D(Basis(Vector3.UP, side * PI * 0.5),
						Vector3(x + side * 6.0, StreetKit.CURB_HEIGHT, side * (hr + 0.7)))
				lamp_xf.append(xf)
				light_pos.append(xf * PropKit.LAMP_LIGHT_OFFSET)
		x += LAMP_SPACING_M
	for z: float in [-60.0, -32.0, 24.0, 52.0]:
		for side: float in [-1.0, 1.0]:
			var xf2: Transform3D = Transform3D(Basis(Vector3.UP, PI if side > 0.0 else 0.0),
					Vector3(side * (hr + 0.7), StreetKit.CURB_HEIGHT, z))
			lamp_xf.append(xf2)
			light_pos.append(xf2 * PropKit.LAMP_LIGHT_OFFSET)
	props.add_child(PropKit.make_multimesh(PropKit.lamp_mesh(), lamp_xf, "Lamps"))
	light_pool = LampLightPool.new()
	light_pool.name = "LampLightPool"
	props.add_child(light_pool)
	light_pool.setup(light_pos, WorldEnvironmentRig.get_pool_light_count())
	var c: float = hr + 1.2
	var hyd: Array[Transform3D] = [Transform3D(Basis.IDENTITY, Vector3(c + 1.0, StreetKit.CURB_HEIGHT, -(hr + 0.6))),
			Transform3D(Basis.IDENTITY, Vector3(-30.0, StreetKit.CURB_HEIGHT, hr + 0.6)),
			Transform3D(Basis.IDENTITY, Vector3(44.0, StreetKit.CURB_HEIGHT, hr + 0.6))]
	var cans: Array[Transform3D] = [Transform3D(Basis.IDENTITY, Vector3(-(c + 2.5), StreetKit.CURB_HEIGHT, c)),
			Transform3D(Basis.IDENTITY, Vector3(c + 2.6, StreetKit.CURB_HEIGHT, c)),
			Transform3D(Basis.IDENTITY, Vector3(40.0, StreetKit.CURB_HEIGHT, -(hr + 0.8)))]
	var mail: Array[Transform3D] = [Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(c + 4.5, StreetKit.CURB_HEIGHT, -(hr + 0.9)))]
	var news: Array[Transform3D] = [Transform3D(Basis(Vector3.UP, PI), Vector3(-(c + 4.0), StreetKit.CURB_HEIGHT, c)),
			Transform3D(Basis(Vector3.UP, PI), Vector3(-(c + 5.0), StreetKit.CURB_HEIGHT, c))]
	var meters: Array[Transform3D] = []
	for mx: float in [16.0, 23.0, 30.0, 37.0, 44.0, 51.0, 58.0, 65.0, -16.0, -23.0, -30.0, -37.0, -44.0]:
		for side: float in [-1.0, 1.0]:
			meters.append(Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3(mx, StreetKit.CURB_HEIGHT, side * (hr + 0.45))))
	props.add_child(PropKit.make_multimesh(PropKit.hydrant_mesh(), hyd, "Hydrants", 0.0, 1, false))
	props.add_child(PropKit.make_multimesh(PropKit.trash_can_mesh(), cans, "TrashCans", 0.0, 1, false))
	props.add_child(PropKit.make_multimesh(PropKit.mailbox_mesh(), mail, "Mailboxes", 0.0, 1, false))
	props.add_child(PropKit.make_multimesh(PropKit.news_box_mesh(), news, "NewsBoxes", 0.0, 1, false))
	props.add_child(PropKit.make_multimesh(PropKit.parking_meter_mesh(), meters, "ParkingMeters", 60.0, 1, false))


func _build_cars() -> void:
	var hr: float = layout.half_road
	var patrol: Node3D = Node3D.new()
	patrol.name = "PatrolCar"
	var body: MeshInstance3D = MeshInstance3D.new()
	body.mesh = CarKit.get_mesh(&"patrol")
	patrol.add_child(body)
	CarKit.add_patrol_lightbar(patrol)
	patrol.position = Vector3(31.0, 0.0, -(hr - 1.25))
	patrol.rotation.y = PI * 0.5
	add_child(patrol)
	var red: BlinkingLight = BlinkingLight.new()
	red.light_color = Color(1.0, 0.1, 0.06)
	red.omni_range = 12.0
	red.on_energy = 2.6
	red.position = Vector3(-0.4, 2.0, 0.25)
	patrol.add_child(red)
	var blue: BlinkingLight = BlinkingLight.new()
	blue.light_color = Color(0.15, 0.3, 1.0)
	blue.omni_range = 12.0
	blue.on_energy = 3.2
	blue.phase = 0.5
	blue.position = Vector3(0.4, 2.0, 0.25)
	patrol.add_child(blue)
	# Soft red / blue halos over the light bar, flashing with it (cheap billboards, both renderers).
	for halo_spec: Array in [[Vector3(-0.36, LIGHTBAR_HALO_Y, 0.25), Color(1.0, 0.08, 0.05), 0.0],
			[Vector3(0.36, LIGHTBAR_HALO_Y, 0.25), Color(0.15, 0.3, 1.0), 0.5]]:
		var halo: MeshInstance3D = MeshInstance3D.new()
		var quad: QuadMesh = QuadMesh.new()
		quad.size = Vector2.ONE * HALO_SIZE_M
		halo.mesh = quad
		var halo_pos: Vector3 = halo_spec[0]
		var halo_color: Color = halo_spec[1]
		var halo_phase: float = halo_spec[2]
		halo.material_override = WorldMaterials.make_halo(halo_color, 0.9, 2.0, halo_phase, 0.35)
		halo.position = halo_pos
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		halo.extra_cull_margin = HALO_SIZE_M
		patrol.add_child(halo)
	# A few parked cars along the curbs.
	var parked: Array = [
		[Vector3(-24.0, 0.0, hr - 1.25), -PI * 0.5, &"sedan_car_paint_maroon"],
		[Vector3(40.0, 0.0, hr - 1.25), -PI * 0.5, &"taxi"],
		[Vector3(56.0, 0.0, -(hr - 1.25)), PI * 0.5, &"sedan_car_paint_navy"],
		[Vector3(-hr + 1.25, 0.0, 28.0), 0.0, &"sedan_car_paint_beige"],
		[Vector3(16.0, 0.0, hr - 1.25), -PI * 0.5, &"sedan_car_paint_green"],
	]
	for entry: Array in parked:
		var mi: MeshInstance3D = MeshInstance3D.new()
		var car_pos: Vector3 = entry[0]
		var car_yaw: float = entry[1]
		var car_kind: StringName = entry[2]
		mi.mesh = CarKit.get_mesh(car_kind)
		mi.position = car_pos
		mi.rotation.y = car_yaw
		add_child(mi)
