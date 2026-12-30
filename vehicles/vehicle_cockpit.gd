class_name VehicleCockpit
extends Node3D
## The view from the driver's seat (partE §6.5): dashboard with working dials, a steering wheel that turns with two
## hands on it, windshield posts, roof edge and a mirror with the road behind. Built from the seat position of the
## spec, so it fits every closed vehicle. Only exists after the player has chosen this camera once.

const EYE_BACK_M: float = 0.02
const DIAL_SIZE: Vector2i = Vector2i(512, 128)
const MIRROR_SIZE: Vector2i = Vector2i(192, 64)
const MIRROR_INTERVAL_S: float = 0.1
const WHEEL_TURNS: float = 4.2
const LOOK_RATE: float = 6.0
const MAX_FOV: float = 68.0
const SKIN: Color = Color(0.72, 0.52, 0.4)

var camera: Camera3D = null
var _wheel: Node3D = null
var _dials: Control = null
var _dial_view: SubViewport = null
var _mirror_view: SubViewport = null
var _mirror_camera: Camera3D = null
var _mirror_timer: float = 0.0
var _look: float = 0.0
var _parts: MeshInstance3D = null


## The dials: speed on the left, rpm on the right, gear and warnings in the middle.
class Dials:
	extends Node2D
	var speed_kmh: float = 0.0
	var max_kmh: float = 160.0
	var rpm: float = 0.0
	var gear: int = 1
	var siren: bool = false
	var stage: int = 0
	var night: float = 0.0
	var font: Font = null

	func _draw() -> void:
		draw_rect(Rect2(0, 0, 512, 128), Color(0.012, 0.013, 0.016))
		_dial(Vector2(120, 66), 56.0, clampf(speed_kmh / max_kmh, 0.0, 1.0), 9, max_kmh)
		_dial(Vector2(392, 66), 56.0, clampf(rpm / 7000.0, 0.0, 1.0), 8, 7.0)
		var letter: String = "R" if gear < 0 else str(gear)
		var digits: String = str(roundi(speed_kmh))
		var width: float = font.get_string_size(digits, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x
		draw_string(font, Vector2(256.0 - width * 0.5, 54), digits, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, Color(0.95, 0.96, 0.98))
		draw_string(font, Vector2(247, 86), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.92, 0.72, 0.28))
		draw_circle(Vector2(256, 100), 6.0, Color(0.2, 0.45, 1.0) if siren else Color(0.05, 0.07, 0.12))
		draw_circle(Vector2(282, 100), 6.0, Color(1.0, 0.55, 0.05) if stage >= 2 else Color(0.1, 0.06, 0.03))
		draw_circle(Vector2(230, 100), 6.0, Color(0.15, 0.85, 0.35) if night > 0.3 else Color(0.03, 0.1, 0.05))

	func _dial(c: Vector2, r: float, t: float, marks: int, top: float) -> void:
		draw_arc(c, r, PI * 0.75, PI * 2.25, 32, Color(0.75, 0.78, 0.82), 2.5)
		for i: int in marks:
			var a: float = lerpf(PI * 0.75, PI * 2.25, float(i) / float(marks - 1))
			var dir: Vector2 = Vector2.from_angle(a)
			draw_line(c + dir * (r - 8.0), c + dir * r, Color(0.9, 0.92, 0.95), 2.0)
			if i % 2 == 0:
				var value: String = str(roundi(top * float(i) / float(marks - 1)))
				draw_string(font, c + dir * (r - 20.0) - Vector2(8, -5), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.75, 0.78, 0.82))
		var needle: Vector2 = Vector2.from_angle(lerpf(PI * 0.75, PI * 2.25, t))
		draw_line(c - needle * 8.0, c + needle * (r - 12.0), Color(1.0, 0.25, 0.1), 3.5)
		draw_circle(c, 6.0, Color(0.2, 0.2, 0.22))


func setup(vehicle: DrivableVehicle) -> void:
	var head: Vector3 = vehicle.spec.seats[0]
	position = Vector3(head.x, head.y, head.z)
	camera = Camera3D.new()
	camera.name = "DriverCamera"
	camera.cull_mask = Constants.PLAYER_CAMERA_CULL_MASK
	camera.near = 0.06
	camera.position = Vector3(0.0, 0.03, EYE_BACK_M)
	camera.rotation = Vector3(0.0, PI, 0.0)
	add_child(camera)
	var width: float = vehicle.spec.width
	var kit: VehicleKit = VehicleKit.new()
	var center_x: float = -head.x
	kit.use(VehicleKit.Part.FIXED, Color(0.13, 0.13, 0.14), VehicleKit.Finish.CLOTH)
	kit.slab(Vector3(center_x, -0.4, 0.78), Vector3(width * 0.94, 0.26, 0.5), 0.06)
	kit.slab(Vector3(center_x, -0.345, 1.18), Vector3(width * 0.94, 0.17, 0.5), 0.03)
	kit.slab(Vector3(0.0, -0.265, 0.66), Vector3(0.42, 0.09, 0.26), 0.035)
	kit.use(VehicleKit.Part.FIXED, Color(0.1, 0.1, 0.105), VehicleKit.Finish.CLOTH)
	# Doors, floor and the lap: nothing of the street shows through the body.
	for side: float in [1.0, -1.0]:
		kit.slab(Vector3(center_x + width * 0.48 * side, -0.56, 0.1), Vector3(0.05, 0.56, 1.9), 0.02)
	kit.slab(Vector3(center_x, -0.86, 0.1), Vector3(width * 0.96, 0.06, 2.0), 0.02)
	# Windshield posts, roof edge, door sills.
	var roof: float = vehicle.spec.height - head.y - 0.02
	if vehicle.spec.has_siren and vehicle.spec.kind == VehicleSpec.KIND_CAR:
		roof -= 0.12
	roof = clampf(roof, 0.17, 0.75)
	for side: float in [1.0, -1.0]:
		var x: float = center_x + width * 0.42 * side
		kit.bar(Vector3(center_x + width * 0.46 * side, -0.3, 0.98), Vector3(x - 0.06 * side, roof, 0.3), 0.06, 0.075)
		kit.bar(Vector3(center_x + width * 0.47 * side, -0.27, 1.0), Vector3(center_x + width * 0.47 * side, -0.27, -0.6), 0.07)
	kit.slab(Vector3(center_x, roof + 0.045, 0.06), Vector3(width * 0.84, 0.05, 0.46), 0.02)
	kit.slab(Vector3(center_x, roof - 0.075, 0.36), Vector3(0.27, 0.09, 0.03), 0.015)
	_parts = MeshInstance3D.new()
	_parts.mesh = kit.build_mesh()
	_parts.set_surface_override_material(0, VehicleModel.get_body_material())
	_parts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_parts)
	_build_wheel()
	_build_dials(vehicle)
	_build_mirror(vehicle, Vector3(center_x, roof - 0.075, 0.342))


func _build_wheel() -> void:
	_wheel = Node3D.new()
	_wheel.name = "SteeringWheel"
	_wheel.transform = Transform3D(Basis(Vector3.RIGHT, 0.42), Vector3(0.0, -0.3, 0.44))
	add_child(_wheel)
	var kit: VehicleKit = VehicleKit.new()
	kit.use(VehicleKit.Part.FIXED, Color(0.03, 0.03, 0.032), VehicleKit.Finish.SATIN)
	kit.ring(Transform3D.IDENTITY, 0.18, 0.015, 24, 7)
	kit.slab(Vector3.ZERO, Vector3(0.11, 0.09, 0.04), 0.02)
	for a: float in [0.0, PI, -PI * 0.5]:
		kit.bar(Vector3.ZERO, Vector3(cos(a), sin(a), 0.0) * 0.175, 0.018, 0.04)
	# Hands at ten to two, sleeves of the uniform.
	kit.use(VehicleKit.Part.FIXED, SKIN, VehicleKit.Finish.MATTE)
	for side: float in [1.0, -1.0]:
		var at: Vector3 = Vector3(0.165 * side, 0.07, -0.01)
		kit.ball(at, Vector3(0.036, 0.05, 0.036), 8)
		kit.use(VehicleKit.Part.FIXED, Color(0.1, 0.15, 0.32), VehicleKit.Finish.CLOTH)
		kit.rod(at + Vector3(0.012 * side, -0.02, -0.03), at + Vector3(0.09 * side, -0.24, -0.3), 0.036, 0.05, 8, false)
		kit.use(VehicleKit.Part.FIXED, SKIN, VehicleKit.Finish.MATTE)
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.mesh = kit.build_mesh()
	mesh.set_surface_override_material(0, VehicleModel.get_body_material())
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wheel.add_child(mesh)


func _build_dials(vehicle: DrivableVehicle) -> void:
	_dial_view = SubViewport.new()
	_dial_view.name = "DialView"
	_dial_view.size = DIAL_SIZE
	_dial_view.disable_3d = true
	_dial_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_dial_view)
	var dials: Dials = Dials.new()
	dials.font = UIManager.get_font(&"ui_bold")
	dials.max_kmh = ceilf(vehicle.tuning.max_speed_kmh / 40.0) * 40.0
	_dial_view.add_child(dials)
	var quad: MeshInstance3D = MeshInstance3D.new()
	var plane: QuadMesh = QuadMesh.new()
	plane.size = Vector2(0.38, 0.095)
	quad.mesh = plane
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_texture = _dial_view.get_texture()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	quad.material_override = material
	quad.transform = Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -0.18), Vector3(0.0, -0.205, 0.6))
	add_child(quad)
	set_meta(&"dials", dials)


func _build_mirror(vehicle: DrivableVehicle, at: Vector3) -> void:
	_mirror_view = SubViewport.new()
	_mirror_view.name = "MirrorView"
	_mirror_view.size = MIRROR_SIZE
	_mirror_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_mirror_view)
	_mirror_camera = Camera3D.new()
	_mirror_camera.fov = 26.0
	_mirror_camera.far = 90.0
	_mirror_camera.cull_mask = Constants.RENDER_LAYER_WORLD
	_mirror_view.add_child(_mirror_camera)
	var quad: MeshInstance3D = MeshInstance3D.new()
	var plane: QuadMesh = QuadMesh.new()
	plane.size = Vector2(0.25, 0.074)
	quad.mesh = plane
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_texture = _mirror_view.get_texture()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.uv1_scale = Vector3(-1.0, 1.0, 1.0)
	material.albedo_color = Color(0.85, 0.87, 0.9)
	quad.material_override = material
	quad.transform = Transform3D(Basis(Vector3.UP, PI + 0.12), at)
	add_child(quad)
	set_meta(&"mirror_z", -vehicle.spec.length * 0.5 - 0.3)


## Switches the view on or off; the driver's own figure is hidden while looking through his eyes.
func set_active(vehicle: DrivableVehicle, on: bool) -> void:
	visible = on
	vehicle.model.set_seat(0, not on and vehicle.is_seat_taken(0), vehicle.model.get_seat_who(0))
	vehicle.model.set_seen_from_inside(on)
	_dial_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if on:
		camera.make_current()
	else:
		camera.current = false


func update(vehicle: DrivableVehicle, delta: float, fov: float) -> void:
	camera.fov = minf(fov, MAX_FOV)
	var back: bool = Input.is_action_pressed(&"look_back")
	var turn: float = PI if back else clampf(vehicle.steering * 0.5, -0.25, 0.25)
	_look = lerpf(_look, turn, 1.0 - exp(-LOOK_RATE * delta))
	camera.rotation = Vector3(0.0, PI + _look, 0.0)
	_wheel.transform.basis = Basis(Vector3.RIGHT, 0.42) * Basis(Vector3.BACK, -vehicle.steering * WHEEL_TURNS)
	var dials: Dials = get_meta(&"dials") as Dials
	dials.speed_kmh = absf(vehicle.get_speed_kmh())
	dials.rpm = vehicle.get_rpm()
	dials.gear = vehicle.get_gear()
	dials.siren = vehicle.siren_on
	dials.stage = vehicle.get_damage_stage()
	dials.night = TimeWeather.night_factor
	dials.queue_redraw()
	_mirror_timer -= delta
	if _mirror_timer <= 0.0 and GameState.quality_level > Constants.QUALITY_LOW:
		_mirror_timer = MIRROR_INTERVAL_S
		_mirror_camera.global_transform = vehicle.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, vehicle.spec.seats[0].y, float(get_meta(
				&"mirror_z"))))
		_mirror_view.render_target_update_mode = SubViewport.UPDATE_ONCE
