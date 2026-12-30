class_name VehicleModel
extends Node3D
## The visible vehicle: a near mesh (body + see-through glass) and a simple far mesh of the same type, switched by
## distance, with ONE shared material each. Paint, lamps, light bar, dents, wheels, plate and the people inside are
## instance uniforms, so 25 different cars cost 25-50 draw calls. Used by traffic cars and by DrivableVehicle.
## Meshes are built in code by VehicleBodies the first time a type is seen (about 10 ms here for one type).

enum Who { CIVILIAN, POLICE, CRIMINAL, RAFI, MEIR, PRISONER }

const BODY_SHADER: String = "res://shaders/vehicle_body.gdshader"
const GLASS_SHADER: String = "res://shaders/vehicle_glass.gdshader"
const NEAR_BY_QUALITY: Array[float] = [26.0, 42.0, 70.0]
const MAX_SEAT_KINDS: int = 8
const HEAD_LEFT: int = 1
## Bit of v_people.x (vehicle_body.gdshader).
const INSIDE_BIT: int = 20
const HEAD_RIGHT: int = 2
const TAIL_LEFT: int = 4
const TAIL_RIGHT: int = 8

var spec: VehicleSpec = null
var near: MeshInstance3D = null
var far: MeshInstance3D = null
## Meshes of the fitted accessories (push bar, side spotlight).
var accessories: Dictionary[StringName, MeshInstance3D] = {}
var paint_a: Color = Color.GRAY
var paint_b: Color = Color.WHITE
var lamps: Vector4 = Vector4.ZERO
var bar: Vector4 = Vector4.ZERO
var dents: Vector4 = Vector4.ZERO
var wheels: Vector4 = Vector4.ZERO
var suspension: Vector4 = Vector4.ZERO
var people: Vector4 = Vector4.ZERO
var _inside: bool = false
var plate: Vector4 = Vector4(482.0, 18.0, 17.0, 0.0)
var extra: Vector4 = Vector4.ZERO
var plate_text: String = ""

var _view_end: float = 0.0
var _people_mask: int = 0
var _people_kinds: int = 0
var _broken_lamps: int = 0
var _flat_wheels: int = 0


## A model of [param type] (not in the tree yet).
static func create(type: StringName) -> VehicleModel:
	var model: VehicleModel = VehicleModel.new()
	model.name = "Model"
	model.setup(VehicleCatalog.get_spec(type))
	return model


func setup(new_spec: VehicleSpec) -> void:
	spec = new_spec
	if near == null:
		near = _make_part("Near")
		far = _make_part("Far")
	near.mesh = get_mesh(spec, false)
	far.mesh = get_mesh(spec, true)
	paint_a = spec.paint_a
	paint_b = spec.paint_b
	for part: MeshInstance3D in [near, far]:
		part.set_surface_override_material(0, get_body_material())
	if near.mesh.get_surface_count() > 1:
		near.set_surface_override_material(1, get_glass_material())
	_apply_ranges()
	push_all()


func _make_part(part_name: String) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()
	part.name = part_name
	add_child(part)
	return part


## The shared mesh of [param of_spec] (built the first time, then kept; prewarm() builds them ahead).
static func get_mesh(of_spec: VehicleSpec, simple: bool) -> ArrayMesh:
	var suffix: String = "_far" if simple else "_near"
	var key: StringName = StringName("vehicle_mesh_" + String(of_spec.id) + suffix)
	var mesh: ArrayMesh = VehicleCache.get_value(key) as ArrayMesh
	if mesh == null:
		mesh = VehicleBodies.build(of_spec, simple)
		VehicleCache.set_value(key, mesh)
	return mesh


## Builds one missing mesh of [param types] (call it once per frame while the world loads). True when all exist.
static func prewarm(types: Array[StringName]) -> bool:
	for type: StringName in types:
		for suffix: String in ["_far", "_near"]:
			if VehicleCache.get_value(StringName("vehicle_mesh_" + String(type) + suffix)) == null:
				get_mesh(VehicleCatalog.get_spec(type), suffix == "_far")
				return false
	return true


static func get_body_material() -> ShaderMaterial:
	var material: ShaderMaterial = VehicleCache.get_value(&"vehicle_body_material") as ShaderMaterial
	if material == null:
		material = ShaderMaterial.new()
		material.shader = load(BODY_SHADER) as Shader
		material.set_shader_parameter(&"decal_atlas", load(VehicleDecals.ATLAS_PATH))
		VehicleCache.set_value(&"vehicle_body_material", material)
	return material


static func get_glass_material() -> ShaderMaterial:
	var material: ShaderMaterial = VehicleCache.get_value(&"vehicle_glass_material") as ShaderMaterial
	if material == null:
		material = ShaderMaterial.new()
		material.shader = load(GLASS_SHADER) as Shader
		VehicleCache.set_value(&"vehicle_glass_material", material)
	return material


# --- look -----------------------------------------------------------------------------------------------------

func set_paint(a: Color, b: Color = Color(-1.0, 0.0, 0.0)) -> void:
	paint_a = a
	if b.r >= 0.0:
		paint_b = b
	_push(&"v_paint_a", Color(paint_a.r, paint_a.g, paint_a.b, spec.metallic))
	_push(&"v_paint_b", Color(paint_b.r, paint_b.g, paint_b.b, 0.08))


## Head lamps: -1 off (also at night), 0 by themselves at night, 1 high beam.
func set_head_lamps(level: float) -> void:
	_set_lamps(Vector4(level, lamps.y, lamps.z, lamps.w))


func set_brake(on: bool) -> void:
	_set_lamps(Vector4(lamps.x, 1.0 if on else 0.0, lamps.z, lamps.w))


func set_reverse(on: bool) -> void:
	_set_lamps(Vector4(lamps.x, lamps.y, 1.0 if on else 0.0, lamps.w))


## Indicators: 0 none, 1 left, 2 right, 3 hazard lights.
func set_indicator(state: int) -> void:
	_set_lamps(Vector4(lamps.x, lamps.y, lamps.z, float(state)))


func _set_lamps(value: Vector4) -> void:
	if value != lamps:
		lamps = value
		_push(&"v_lamps", lamps)


## Light-bar levels (red a, red b, blue a, blue b), 0..1.
func set_bar(levels: Vector4) -> void:
	if levels != bar:
		bar = levels
		_push(&"v_bar", bar)


## Dents 0..1: front, rear, left, right.
func set_dents(value: Vector4) -> void:
	dents = value
	_push(&"v_dent", dents)


func set_grime(amount: float) -> void:
	wheels.z = clampf(amount, 0.0, 1.0)
	_push(&"v_wheel", wheels)


## Wheel spin angle (radians) and front steering angle.
func set_wheels(spin: float, steer: float) -> void:
	wheels.x = fmod(spin, TAU)
	wheels.y = steer
	_push(&"v_wheel", wheels)


func set_suspension(offsets: Vector4) -> void:
	if offsets.distance_squared_to(suspension) > 0.000004:
		suspension = offsets
		_push(&"v_susp", suspension)


## Flat tyre on wheel [param number] (1 = front left, 2 = front right, 3 / 4 = rear).
func set_tire_flat(number: int, is_flat: bool) -> void:
	var bit: int = 1 << (number - 1)
	_flat_wheels = (_flat_wheels | bit) if is_flat else (_flat_wheels & ~bit)
	wheels.w = float(_flat_wheels)
	_push(&"v_wheel", wheels)


## Breaks (or mends) lamps: HEAD_LEFT | HEAD_RIGHT | TAIL_LEFT | TAIL_RIGHT.
func set_broken_lamps(mask: int) -> void:
	if mask == _broken_lamps:
		return
	_broken_lamps = mask
	_push_people()


func get_broken_lamps() -> int:
	return _broken_lamps


## Tint of the windows (0 normal, 1 black: criminal cars, the Fox's sedans).
func set_window_tint(amount: float) -> void:
	extra.x = clampf(amount, 0.0, 1.0)
	_push(&"v_extra", extra)


## Dirt on the plate (a sign of a criminal car).
func set_plate_dirt(amount: float) -> void:
	extra.y = clampf(amount, 0.0, 1.0)
	_push(&"v_extra", extra)


## The plate, format "482-ק17".
func set_plate(text: String) -> void:
	plate_text = text
	var v: Vector3 = VehicleDecals.plate_values(text)
	plate = Vector4(v.x, v.y, v.z, plate.w)
	_push(&"v_plate", plate)


## The number painted on a police car, a racer or the bus line (0 = none).
func set_fleet_number(number: int) -> void:
	plate.w = float(clampi(number, 0, 999))
	_push(&"v_plate", plate)


## Shows or hides the man in [param seat] and dresses him.
func set_seat(seat: int, taken: bool, who: int = Who.CIVILIAN) -> void:
	_people_mask = (_people_mask | (1 << seat)) if taken else (_people_mask & ~(1 << seat))
	if seat < MAX_SEAT_KINDS:
		_people_kinds = (_people_kinds & ~(7 << (seat * 3))) | (who << (seat * 3))
	_push_people()


func is_seat_shown(seat: int) -> bool:
	return (_people_mask >> seat) & 1 == 1


func get_seat_who(seat: int) -> int:
	return (_people_kinds >> (seat * 3)) & 7 if seat < MAX_SEAT_KINDS else 0


## Seed of the clothes and faces.
func set_people_seed(value: int) -> void:
	people.w = float(absi(value) % 997)
	_push_people()


## The camera sits on the driver's seat: the lid that darkens the cabin from outside is not drawn.
func set_seen_from_inside(on: bool) -> void:
	_inside = on
	_push_people()


func _push_people() -> void:
	people.x = float(_people_mask | ((1 << INSIDE_BIT) if _inside else 0))
	people.y = float(_people_kinds)
	people.z = float(_broken_lamps)
	_push(&"v_people", people)


# --- accessories ------------------------------------------------------------------------------------------------

## Fits or removes an accessory (&"push_bar", &"side_spotlight").
func set_accessory(accessory: StringName, fitted: bool) -> void:
	if fitted == accessories.has(accessory):
		return
	if not fitted:
		accessories[accessory].queue_free()
		accessories.erase(accessory)
		return
	var key: StringName = StringName("vehicle_accessory_%s_%s" % [spec.id, accessory])
	var mesh: ArrayMesh = VehicleCache.get_value(key) as ArrayMesh
	if mesh == null:
		mesh = VehicleBodies.build_accessory(spec, accessory)
		VehicleCache.set_value(key, mesh)
	var part: MeshInstance3D = _make_part(String(accessory).to_pascal_case())
	part.mesh = mesh
	part.set_surface_override_material(0, get_body_material())
	part.visibility_range_end = _near_distance() * 2.0
	accessories[accessory] = part


# --- distances ----------------------------------------------------------------------------------------------------

## Nothing of the car is drawn beyond [param distance] metres (0 = no limit).
func set_view_distance(distance: float) -> void:
	_view_end = distance
	_apply_ranges()


## Draws the detailed mesh at every distance (the player's own car, pictures).
func force_near(on: bool) -> void:
	near.visibility_range_end = 0.0 if on else _near_distance()
	far.visible = not on


func _near_distance() -> float:
	return NEAR_BY_QUALITY[clampi(GameState.quality_level, 0, NEAR_BY_QUALITY.size() - 1)]


func _apply_ranges() -> void:
	var cut: float = _near_distance()
	near.visibility_range_end = cut
	far.visibility_range_begin = cut
	far.visibility_range_end = _view_end
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _push(param: StringName, value: Variant) -> void:
	if near == null:
		return
	near.set_instance_shader_parameter(param, value)
	far.set_instance_shader_parameter(param, value)
	for part: MeshInstance3D in accessories.values():
		part.set_instance_shader_parameter(param, value)


## Sends every value again (after the type changed).
func push_all() -> void:
	set_paint(paint_a, paint_b)
	_push(&"v_lamps", lamps)
	_push(&"v_bar", bar)
	_push(&"v_dent", dents)
	_push(&"v_wheel", wheels)
	_push(&"v_susp", suspension)
	_push(&"v_plate", plate)
	_push(&"v_extra", extra)
	_push_people()
