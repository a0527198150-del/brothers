class_name Drone
extends CharacterBody3D
## The observation drone (rank 10): out of the hand or the car's trunk, three minutes of battery, 400 m of range, wind
## pushes it and costs battery, it turns back when the signal gets weak and lands by itself when the battery is empty.
## Picture from its own camera or from behind; thermal picture (X); T marks what is in the middle; Z takes a photo.
## Forward = +Z. Fly it with the air_* actions, or let it follow somebody / go to a point by itself.

signal launched
signal landed(at: Vector3)
signal recalled
signal battery_low
signal battery_empty
signal signal_weak
signal target_marked(target: Node3D, at: Vector3)
signal photo_taken(targets: Array[Node3D])
## Somebody or something was seen for the first time in this flight.
signal spotted(target: Node3D)
signal exit_requested

enum Mode { MANUAL, GO_TO, FOLLOW, RETURN, LAND }

const GROUP: StringName = &"drones"
const RADIUS: float = 0.3
const SCAN_S: float = 0.35
## Rises by itself this long after the launch.
const LIFT_S: float = 0.8
const SEEN_GROUPS: Array[StringName] = [&"suspects", &"traffic_vehicles", &"special_vehicles", &"evidence", &"drone_targets"]
const WARM_GROUPS: Array[StringName] = [&"human_models", &"drone_targets"]
## The shader turns this colour, which nothing in the city has, into glowing warmth.
const WARM_KEY: Color = Color(1.0, 0.0, 1.0)

var mode: Mode = Mode.MANUAL
var battery_s: float = AircraftNumbers.DRONE_BATTERY_S
var battery_max_s: float = AircraftNumbers.DRONE_BATTERY_S
var home: Node3D = null
var home_at: Vector3 = Vector3.ZERO
var goal: Vector3 = Vector3.ZERO
var target: Node3D = null
var follow_offset: Vector3 = Vector3(0.0, 11.0, -9.0)
var first_person: bool = true
var thermal: bool = false
var input_locked: bool = false
var is_flying: bool = false
var range_m: float = AircraftNumbers.DRONE_RANGE_M
var camera: Camera3D = null
var camera_rig: SpecialCamera = null
var audio: SpecialAudio = null
var seen: Array[Node3D] = []
var wind_share: float = AircraftNumbers.DRONE_WIND_SHARE
var _controlled: bool = false
var _in: Vector3 = Vector3.ZERO
var _yaw_in: float = 0.0
var _yaw: float = 0.0
var _gimbal: float = -0.35
var _air: Vector3 = Vector3.ZERO
var _body: Node3D = null
var _props: MeshInstance3D = null
var _blur: MeshInstance3D = null
var _overlay: CanvasLayer = null
var _screen: ShaderMaterial = null
var _warm: Dictionary[GeometryInstance3D, bool] = {}
var _scan_s: float = 0.0
var _t: float = 0.0
var _low: bool = false
var _weak: bool = false
var _lift_s: float = 0.0


## Launches a drone at [param from] (hand or trunk); [param by] = who it returns to.
static func launch(parent: Node, from: Vector3, by: Node3D, yaw: float = 0.0, long_battery: bool = false) -> Drone:
	var d: Drone = Drone.new()
	d.name = "Drone"
	d.home = by
	d.home_at = from
	d.battery_max_s = AircraftNumbers.DRONE_BATTERY_LONG_S if long_battery else AircraftNumbers.DRONE_BATTERY_S
	d.battery_s = d.battery_max_s
	d._yaw = yaw
	parent.add_child(d)
	d.global_position = from
	d.rotation.y = yaw
	d.is_flying = true
	d._lift_s = LIFT_S
	d.launched.emit()
	return d


func _ready() -> void:
	add_to_group(GROUP)
	collision_layer = 0
	collision_mask = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(RADIUS * 2.0, 0.2, RADIUS * 2.0)
	shape.shape = box
	shape.position.y = 0.11
	add_child(shape)
	_body = Node3D.new()
	add_child(_body)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = DroneBuilder.mesh()
	_body.add_child(mi)
	_props = MeshInstance3D.new()
	_props.mesh = DroneBuilder.props_mesh(false)
	_body.add_child(_props)
	_blur = MeshInstance3D.new()
	_blur.mesh = DroneBuilder.props_mesh(true)
	_blur.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.add_child(_blur)
	camera = Camera3D.new()
	camera.name = "Eye"
	camera.fov = AircraftNumbers.DRONE_FOV
	camera.far = 1200.0
	camera.near = 0.05
	camera.cull_mask = Constants.PLAYER_CAMERA_CULL_MASK
	add_child(camera)
	camera_rig = SpecialCamera.new()
	camera_rig.set_view(2.6, 0.4, -0.25)
	add_child(camera_rig)
	camera_rig.exclude(self)
	audio = SpecialAudio.new()
	add_child(audio)
	audio.add_sound(&"rotors", "drone_rotors", Constants.BUS_VEHICLES, 2.2, 60.0, -6.0)


func _exit_tree() -> void:
	_set_warm(false)


# ------------------------------------------------------------------------------------------------- control
func set_controlled(value: bool) -> void:
	_controlled = value
	if value:
		_show_view()
		_overlay = CanvasLayer.new()
		_overlay.layer = 1
		var rect: ColorRect = ColorRect.new()
		rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_screen = ShaderMaterial.new()
		_screen.shader = load("res://shaders/drone_view.gdshader") as Shader
		rect.material = _screen
		_overlay.add_child(rect)
		add_child(_overlay)
	else:
		set_thermal(false)
		camera.current = false
		camera_rig.set_active(false)
		if _overlay != null:
			_overlay.queue_free()
			_overlay = null
		_in = Vector3.ZERO
		_yaw_in = 0.0


func is_controlled() -> bool:
	return _controlled


## x = side (+ left), y = up, z = forward, and turn; each -1..1.
func set_flight_input(move: Vector3, turn: float) -> void:
	_in = move.clamp(Vector3.ONE * -1.0, Vector3.ONE)
	_yaw_in = clampf(turn, -1.0, 1.0)


func get_speed_kmh() -> float:
	return velocity.length() * 3.6


func get_battery() -> float:
	return clampf(battery_s / battery_max_s, 0.0, 1.0)


func get_home() -> Vector3:
	return home.global_position if is_instance_valid(home) else home_at


func get_distance_m() -> float:
	return global_position.distance_to(get_home())


## 1 = clear picture, 0 = lost.
func get_signal() -> float:
	return clampf(1.0 - (get_distance_m() - range_m * 0.55) / (range_m * 0.45), 0.0, 1.0)


func get_altitude_m() -> float:
	return _clearance(200.0)


func get_camera() -> Camera3D:
	return camera if first_person else camera_rig.camera


func set_first_person(on: bool) -> void:
	first_person = on
	if _controlled:
		_show_view()


func _show_view() -> void:
	camera_rig.set_active(not first_person)
	if first_person:
		camera.make_current()


## Flies to a point by itself (the drone room's order by radio).
func go_to(at: Vector3) -> void:
	goal = at
	mode = Mode.GO_TO


## Stays with a person or a car.
func follow(node: Node3D) -> void:
	target = node
	mode = Mode.FOLLOW


## Comes back to its owner and lands beside him.
func return_home() -> void:
	mode = Mode.RETURN
	recalled.emit()


func land_now() -> void:
	mode = Mode.LAND


func take_manual() -> void:
	if battery_s > 0.0 and is_flying:
		mode = Mode.MANUAL


func _physics_process(delta: float) -> void:
	_t += delta
	if is_flying:
		_use_battery(delta)
		if _controlled and not input_locked:
			_read_player_input()
		_fly(delta)
	_animate(delta)
	if _controlled:
		_picture(delta)
	_scan_s -= delta
	if _scan_s <= 0.0 and is_flying:
		_scan_s = SCAN_S
		_scan()


func _use_battery(delta: float) -> void:
	var wind: float = SpecialWeather.get_wind(global_position, _t).length() if wind_share > 0.0 else 0.0
	battery_s = maxf(0.0, battery_s - delta * (1.0 + maxf(0.0, wind - 3.0) * AircraftNumbers.DRONE_WIND_DRAIN))
	if not _low and get_battery() < AircraftNumbers.DRONE_LOW_BATTERY:
		_low = true
		battery_low.emit()
	if battery_s <= 0.0 and mode != Mode.LAND:
		# It comes down where it is, sometimes at a bad place.
		mode = Mode.LAND
		battery_empty.emit()
	var weak: bool = get_distance_m() > AircraftNumbers.DRONE_WARN_RANGE_M * range_m / AircraftNumbers.DRONE_RANGE_M
	if weak and not _weak:
		signal_weak.emit()
	_weak = weak
	if get_distance_m() > range_m and mode in [Mode.MANUAL, Mode.GO_TO, Mode.FOLLOW]:
		return_home()


func _fly(delta: float) -> void:
	var move: Vector3 = _in
	var turn: float = _yaw_in
	match mode:
		Mode.GO_TO:
			var r: Array = _steer_to(goal, 1.5)
			move = r[0]
			turn = r[1]
		Mode.FOLLOW:
			if is_instance_valid(target):
				var yaw: float = target.global_rotation.y
				var r: Array = _steer_to(target.global_position + Basis(Vector3.UP, yaw) * follow_offset, 0.5, target.global_position)
				move = r[0]
				turn = r[1]
			else:
				mode = Mode.MANUAL
		Mode.RETURN:
			var to: Vector3 = get_home() + Basis(Vector3.UP, 0.8) * Vector3(1.6, 0.0, 0.0)
			var flat: float = Vector2(to.x - global_position.x, to.z - global_position.z).length()
			var r: Array = _steer_to(to + Vector3.UP * (12.0 if flat > 14.0 else 1.4), 0.4)
			move = r[0]
			turn = r[1]
			if flat < 1.2 and absf(global_position.y - to.y) < 2.2:
				mode = Mode.LAND
		Mode.LAND:
			move = Vector3(0.0, -0.45 if _clearance(6.0) > 2.0 else -0.2, 0.0)
			turn = 0.0
	if _lift_s > 0.0:
		_lift_s -= delta
		move.y = maxf(move.y, 0.8)
	_yaw = wrapf(_yaw + turn * AircraftNumbers.DRONE_YAW_RATE * delta, -PI, PI)
	var want: Vector3 = Basis(Vector3.UP, _yaw) * Vector3(move.x, 0.0, move.z).limit_length(1.0) * AircraftNumbers.DRONE_SPEED_MPS
	want.y = move.y * AircraftNumbers.DRONE_CLIMB_MPS
	if global_position.y > AircraftNumbers.DRONE_CEILING_M:
		want.y = minf(want.y, 0.0)
	_air = _air.move_toward(want, AircraftNumbers.DRONE_ACCEL * delta)
	velocity = _air
	if wind_share > 0.0 and mode != Mode.LAND:
		var wind: Vector3 = SpecialWeather.get_wind(global_position, _t) * wind_share
		velocity += Vector3(wind.x, sin(_t * 2.1) * wind.length() * 0.06, wind.z)
	rotation = Vector3(0.0, _yaw, 0.0)
	move_and_slide()
	for i: int in get_slide_collision_count():
		var n: Vector3 = get_slide_collision(i).get_normal()
		_air = _air.slide(n) + n * 1.2
	if WaterProbe.is_water(global_position.x, global_position.z):
		# It floats down onto the water only when it must; otherwise it keeps above the waves.
		var water: float = WaterProbe.get_height(global_position.x, global_position.z)
		if global_position.y < water + (0.0 if mode == Mode.LAND else 1.0):
			global_position.y = water + (0.0 if mode == Mode.LAND else 1.0)
			if mode == Mode.LAND:
				_touch_down()
	elif mode == Mode.LAND and _clearance(3.0) < 0.16:
		_touch_down()


func _touch_down() -> void:
	is_flying = false
	velocity = Vector3.ZERO
	_air = Vector3.ZERO
	landed.emit(global_position)


## [move, turn] toward a point; looks at [param look] when given.
func _steer_to(at: Vector3, near: float, look: Vector3 = Vector3.INF) -> Array:
	var to: Vector3 = at - global_position
	var flat: Vector3 = Vector3(to.x, 0.0, to.z)
	var wind: Vector3 = velocity - _air
	var want: Vector3 = flat.normalized() * minf(1.0, sqrt(2.0 * AircraftNumbers.DRONE_ACCEL * 0.5 * maxf(0.0, flat.length() - near * 0.3)) / AircraftNumbers.DRONE_SPEED_MPS)
	want -= Vector3(wind.x, 0.0, wind.z) / AircraftNumbers.DRONE_SPEED_MPS
	var blocked: bool = _wall_ahead(flat)
	var up: float = clampf(to.y * 0.5, -1.0, 1.0)
	if blocked:
		want *= 0.15
		up = 1.0
	var local: Vector3 = Basis(Vector3.UP, _yaw).inverse() * want
	var face: Vector3 = (look - global_position) if look.is_finite() else flat
	var turn: float = clampf(wrapf(atan2(face.x, face.z) - _yaw, -PI, PI) * 2.0, -1.0, 1.0) if Vector2(face.x, face.z).length() > 0.8 else 0.0
	return [Vector3(local.x, up, local.z), turn]


func _wall_ahead(flat: Vector3) -> bool:
	if flat.length() < 2.0:
		return false
	var from: Vector3 = global_position + Vector3.UP * 0.1
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + flat.normalized() * minf(flat.length(), 3.0 + _air.length()), Constants.PHYSICS_LAYER_WORLD, [get_rid()])
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _clearance(reach: float) -> float:
	var from: Vector3 = global_position + Vector3.UP * 0.15
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * reach, collision_mask, [get_rid()])
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	return maxf(0.0, from.y - (hit["position"] as Vector3).y - 0.15) if not hit.is_empty() else reach


func _animate(delta: float) -> void:
	var local: Vector3 = Basis(Vector3.UP, _yaw).inverse() * _air
	var k: float = 1.0 - exp(-7.0 * delta)
	_body.rotation.x = lerpf(_body.rotation.x, clampf(local.z * 0.026, -0.4, 0.4) if is_flying else 0.0, k)
	_body.rotation.z = lerpf(_body.rotation.z, clampf(-local.x * 0.026, -0.4, 0.4) if is_flying else 0.0, k)
	_props.visible = not is_flying
	_blur.visible = is_flying
	audio.set_loop(&"rotors", 1.0 if is_flying else 0.0, 0.92 + 0.02 * _air.length() + 0.03 * _air.y)


# ------------------------------------------------------------------------------------------------- picture
func _read_player_input() -> void:
	var slide: bool = Input.is_action_pressed(&"air_slide")
	var lateral: float = Input.get_axis(&"air_yaw_right", &"air_yaw_left")
	var move: Vector3 = Vector3(lateral if slide else 0.0, Input.get_axis(&"air_down", &"air_up"), Input.get_axis(&"air_back", &"air_forward"))
	set_flight_input(move, 0.0 if slide else lateral)
	if mode != Mode.MANUAL and (move.length() > 0.2 or absf(lateral) > 0.2):
		take_manual()
	if Input.is_action_just_pressed(&"air_exit"):
		exit_requested.emit()
	if Input.is_action_just_pressed(&"air_view"):
		set_first_person(not first_person)
	if Input.is_action_just_pressed(&"air_thermal"):
		set_thermal(not thermal)
	if Input.is_action_just_pressed(&"air_camera"):
		take_photo()
	if Input.is_action_just_pressed(&"mark"):
		mark()


func _unhandled_input(event: InputEvent) -> void:
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion == null or not _controlled or input_locked or not first_person or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	# The mouse turns the drone and tips its camera.
	_yaw = wrapf(_yaw - motion.relative.x * SpecialCamera.MOUSE_SENSITIVITY, -PI, PI)
	_gimbal = clampf(_gimbal - motion.relative.y * SpecialCamera.MOUSE_SENSITIVITY, -1.5, 0.35)


func _picture(delta: float) -> void:
	if first_person:
		camera.position = DroneBuilder.CAMERA_AT + Vector3(0.0, 0.0, 0.05)
		camera.rotation = Vector3(_gimbal, PI, _body.rotation.z * 0.35)
	else:
		camera_rig.follow(global_position, _yaw, _body.rotation.z, _air.length() / AircraftNumbers.DRONE_SPEED_MPS, false, delta)
	if _screen != null:
		_screen.set_shader_parameter(&"thermal", 1.0 if thermal else 0.0)
		_screen.set_shader_parameter(&"noise_amount", 0.03 + 0.6 * pow(1.0 - get_signal(), 1.5))
		_screen.set_shader_parameter(&"time_s", fposmod(_t, 60.0))


## Points the camera (radians: 0 = level, -PI/2 = straight down).
func set_gimbal(angle: float) -> void:
	_gimbal = clampf(angle, -1.5, 0.35)
	camera.rotation = Vector3(_gimbal, PI, 0.0)
	camera.position = DroneBuilder.CAMERA_AT + Vector3(0.0, 0.0, 0.05)


func set_heading(yaw: float) -> void:
	_yaw = yaw
	rotation.y = yaw


func get_heading() -> float:
	return _yaw


## Thermal picture: warm people and running cars glow.
func set_thermal(on: bool) -> void:
	thermal = on
	_set_warm(on)


func _set_warm(on: bool) -> void:
	if not on:
		for g: Variant in _warm.keys():
			if is_instance_valid(g):
				(g as GeometryInstance3D).material_overlay = null
		_warm.clear()
		return
	var glow: Material = _glow_material()
	for group: StringName in WARM_GROUPS:
		for node: Node in get_tree().get_nodes_in_group(group):
			var person: Node3D = node as Node3D
			if person == null or person.global_position.distance_to(global_position) > AircraftNumbers.DRONE_THERMAL_M:
				continue
			for mesh: Node in person.find_children("*", "GeometryInstance3D", true, false):
				var g: GeometryInstance3D = mesh as GeometryInstance3D
				if not _warm.has(g) and g is MeshInstance3D:
					g.material_overlay = glow
					_warm[g] = true


static func _glow_material() -> Material:
	var cached: Variant = VehicleCache.get_value(&"drone_warm")
	if cached is Material:
		return cached
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = WARM_KEY
	m.disable_fog = true
	VehicleCache.set_value(&"drone_warm", m)
	return m


func _scan() -> void:
	if thermal:
		_set_warm(true)
	for t: Node3D in AirSight.visible_targets(camera, SEEN_GROUPS, AircraftNumbers.DRONE_SEE_M):
		if not seen.has(t):
			seen.append(t)
			spotted.emit(t)


## Who of [param group] was seen in this flight ("find all three people in the tower").
func get_seen(group: StringName) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for i: int in range(seen.size() - 1, -1, -1):
		if not is_instance_valid(seen[i]):
			seen.remove_at(i)
		elif seen[i].is_in_group(group):
			out.append(seen[i])
	return out


## Marks what is in the middle of the picture (T): a person or a car is followed by the mark, else the place.
func mark() -> Vector3:
	var eye: Camera3D = get_camera()
	var from: Vector3 = eye.global_position
	var to: Vector3 = from - eye.global_basis.z * 260.0
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES | Constants.PHYSICS_LAYER_CHARACTERS, [get_rid()])
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return Vector3.INF
	var node: Node3D = hit["collider"] as Node3D
	var is_target: bool = node != null and (node is CharacterBody3D or node is VehicleBody3D or node is RigidBody3D)
	target_marked.emit(node if is_target else null, hit["position"])
	return hit["position"]


func take_photo() -> Array[Node3D]:
	var found: Array[Node3D] = AirSight.visible_targets(camera, SEEN_GROUPS, AircraftNumbers.DRONE_SEE_M * 1.5)
	photo_taken.emit(found)
	return found


## Seconds of charging in the car still needed for a full battery.
func get_charge_time_s() -> float:
	return (1.0 - get_battery()) * AircraftNumbers.DRONE_CHARGE_S
