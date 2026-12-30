class_name UnitVehicleModel
extends Node3D
## The look of a unit's or a service's vehicle: body, wheels that roll, brake lights and a light bar. All kinds are
## built here (one function per kind), so real models can replace them later. Faces +Z like every car.
## [codeblock]
## var model: UnitVehicleModel = UnitVehicleModel.make(UnitVehicleModel.AMBULANCE)
## model.set_siren(true)
## [/codeblock]

const CRUISER: StringName = &"cruiser"
const UNMARKED: StringName = &"unmarked"
const VAN: StringName = &"van"
const K9: StringName = &"k9"
const JEEP: StringName = &"jeep"
const ARMORED: StringName = &"armored"
const MOTORCYCLE: StringName = &"motorcycle"
const AMBULANCE: StringName = &"ambulance"
const FIRE_ENGINE: StringName = &"fire_engine"
const TOW_TRUCK: StringName = &"tow_truck"
const TECHNICIAN: StringName = &"technician"
const EXPERT_VAN: StringName = &"expert_van"

## Model of a unit's vehicle (EconomySystem item id -> kind).
const OF_VEHICLE: Dictionary = {
	&"loaner_cruiser": CRUISER, &"new_cruiser": CRUISER, &"pursuit_cruiser": CRUISER, &"jeep": JEEP, &"prisoner_van": VAN,
	&"motorcycle": MOTORCYCLE, &"k9_vehicle": K9, &"unmarked_car": UNMARKED, &"armored_cruiser": ARMORED, &"command_vehicle": VAN,
}
const NAVY: Color = Color(0.05, 0.08, 0.17)
const WHITE: Color = Color(0.9, 0.91, 0.92)
const FIRE_RED: Color = Color(0.62, 0.05, 0.04)
const ORANGE: Color = Color(0.93, 0.42, 0.05)
const AMBER: Color = Color(1.0, 0.6, 0.08)
const YELLOW: Color = Color(0.93, 0.78, 0.1)
const DARK: Color = Color(0.02, 0.02, 0.022)
const LAMP_ON: float = 5.5
const BRAKE_ON: float = 3.8
const TAIL_ON: float = 0.35
const LIGHT_RANGE_M: float = 13.0
const LIGHT_ENERGY: float = 1.1
const NIGHT_HEAD: float = 3.5

var kind: StringName = CRUISER
## Civilian paint of an UNMARKED body (alpha 0 = the police's own dark one, with hidden lamps).
var plain_paint: Color = Color(0, 0, 0, 0)
## Half length and half width (for doors, gaps and parking), metres.
var half_length: float = 2.65
var half_width: float = 0.98
var siren_on: bool = false
var tone: int = PoliceCar.SirenTone.WAIL
var _wheels: MultiMeshInstance3D = null
var _wheel_at: PackedVector3Array = PackedVector3Array()
var _wheel_radius: float = 0.36
var _roll: float = 0.0
var _steer: float = 0.0
var _red: Array[StandardMaterial3D] = []
var _blue: Array[StandardMaterial3D] = []
var _tail: StandardMaterial3D = null
var _head: StandardMaterial3D = null
var _traffic_car: TrafficCar = null
var _light: OmniLight3D = null
var _time: float = 0.0
var _bar_z: float = 0.0
var _bar_y: float = 1.6
var rider: HumanModel = null


## Builds the vehicle of [param vehicle_kind] (a constant of this class).
static func make(vehicle_kind: StringName) -> UnitVehicleModel:
	var model: UnitVehicleModel = UnitVehicleModel.new()
	model.kind = vehicle_kind
	model.name = "Model"
	return model


## Model kind of a police vehicle item (unknown: patrol car).
static func kind_of(vehicle: StringName) -> StringName:
	return OF_VEHICLE.get(vehicle, CRUISER) as StringName


func _ready() -> void:
	match kind:
		UNMARKED:
			_build_from_traffic(TrafficCar.Variant.SEDAN, Color(0.09, 0.1, 0.12) if plain_paint.a == 0.0 else plain_paint)
			if plain_paint.a == 0.0:
				_add_bar(0.95, 0.2, 0.5, false, true)
		VAN:
			_build_from_traffic(TrafficCar.Variant.VAN, WHITE)
			_add_stripe(NAVY, 0.62, 0.3, 2.2, -2.3, 0.965)
			_add_bar(1.96, 0.65, 1.3, false, false)
			_add_sign("OFF_CAR_POLICE", 1.42, 0.955, -0.95, WHITE.darkened(0.2), NAVY, 0.0032)
		K9:
			_build_from_traffic(TrafficCar.Variant.VAN, NAVY)
			_add_stripe(WHITE, 0.62, 0.26, 2.2, -2.3, 0.965)
			_add_bar(1.96, 0.65, 1.3, false, false)
			_add_sign("OFF_CAR_K9", 1.42, 0.955, -0.95, NAVY, WHITE, 0.0032)
		JEEP:
			_build_from_traffic(TrafficCar.Variant.PICKUP, WHITE)
			_add_stripe(NAVY, 0.7, 0.2, 2.1, -2.3, 0.985)
			_add_bar(1.86, 0.25, 1.2, false, false)
		ARMORED:
			_build_armored()
		MOTORCYCLE:
			_build_motorcycle()
		AMBULANCE:
			_build_from_traffic(TrafficCar.Variant.VAN, Color(0.95, 0.95, 0.94))
			_add_stripe(ORANGE, 0.66, 0.26, 2.2, -2.3, 0.965)
			_add_bar(1.96, 0.65, 1.3, true, false)
			_add_sign("OFF_CAR_AMBULANCE", 1.42, 0.955, -0.95, WHITE, ORANGE.darkened(0.25), 0.0032)
		FIRE_ENGINE:
			_build_fire_engine()
		TOW_TRUCK:
			_build_from_traffic(TrafficCar.Variant.PICKUP, YELLOW)
			_add_tow_crane()
			_add_bar(1.86, 0.25, 1.1, false, false, AMBER)
		TECHNICIAN:
			_build_from_traffic(TrafficCar.Variant.VAN, ORANGE)
			_add_ladder(1.99, 0.0, -2.0)
			_add_bar(1.98, 0.75, 0.6, false, false, AMBER)
			_add_sign("OFF_CAR_CITY", 1.42, 0.955, -0.95, ORANGE, WHITE, 0.0032)
		EXPERT_VAN:
			_build_from_traffic(TrafficCar.Variant.VAN, Color(0.13, 0.15, 0.16))
			_add_stripe(YELLOW, 0.66, 0.16, 2.2, -2.3, 0.965)
			_add_bar(1.96, 0.65, 1.3, false, false)
			_add_sign("OFF_CAR_EXPERT", 1.42, 0.955, -0.95, DARK, YELLOW, 0.0032)
		_:
			_build_cruiser()
	set_siren(siren_on)
	set_brake(false)


# --- behaviour ------------------------------------------------------------------------------------------

func set_siren(on: bool, new_tone: int = -1) -> void:
	siren_on = on
	if new_tone >= 0:
		tone = new_tone
	if not on:
		for mat: StandardMaterial3D in _red + _blue:
			mat.emission_energy_multiplier = 0.0
		if _light != null:
			_light.visible = false


func set_brake(on: bool) -> void:
	if _traffic_car != null:
		_traffic_car.set_brake_lights(on)
	if _tail != null:
		_tail.emission_energy_multiplier = BRAKE_ON if on else TAIL_ON


## Rolls the wheels by [param metres], with the front wheels turned by [param steer] (radians).
func roll(metres: float, steer: float = 0.0) -> void:
	_roll = fmod(_roll + metres / maxf(_wheel_radius, 0.1), TAU)
	_steer = steer
	if _wheels != null:
		_place_wheels()


func _process(delta: float) -> void:
	if not siren_on:
		return
	_time += delta
	var levels: Vector4 = SirenLightPattern.levels(SirenLightPattern.pattern_for_tone(tone), _time, _reduced_flashing())
	for i: int in _red.size():
		_red[i].emission_energy_multiplier = LAMP_ON * (levels.x if i % 2 == 0 else levels.y)
	for i: int in _blue.size():
		_blue[i].emission_energy_multiplier = LAMP_ON * (levels.z if i % 2 == 0 else levels.w)
	if _light != null:
		var red: float = maxf(levels.x, levels.y)
		var blue: float = maxf(levels.z, levels.w)
		_light.visible = maxf(red, blue) > 0.05 and TimeWeather.is_night
		_light.light_color = _red[0].emission if red >= blue or _blue.is_empty() else _blue[0].emission
		_light.light_energy = LIGHT_ENERGY * maxf(red, blue)


static func _reduced_flashing() -> bool:
	return GameSettings.is_booted() and GameSettings.get_current().get_bool(GameSettings.SECTION_SUBTITLES, "reduced_flashing")


# --- kinds ----------------------------------------------------------------------------------------------

func _build_cruiser() -> void:
	var mats: Dictionary[StringName, StandardMaterial3D] = PoliceCarBuilder.make_materials()
	var ids: Array[StringName] = []
	var body: MeshInstance3D = MeshInstance3D.new()
	body.name = "Body"
	body.mesh = PoliceCarBuilder.get_body_mesh(ids)
	add_child(body)
	PoliceCarBuilder.apply_materials(body, ids, mats)
	_red.assign([mats[&"bar_red_a"], mats[&"bar_red_b"]])
	_blue.assign([mats[&"bar_blue_a"], mats[&"bar_blue_b"]])
	_tail = mats[&"tail"]
	_head = mats[&"head"]
	var x: float = PoliceCarBuilder.WHEEL_X
	_wheel_radius = PoliceCarBuilder.WHEEL_REST_Y
	_add_wheels(PoliceCarBuilder.get_wheel_mesh(), [mats[&"trim"], mats[&"chrome"], mats[&"trim"]], PackedVector3Array([
		Vector3(x, _wheel_radius, PoliceCarBuilder.WHEEL_FRONT_Z), Vector3(-x, _wheel_radius, PoliceCarBuilder.WHEEL_FRONT_Z),
		Vector3(x, _wheel_radius, PoliceCarBuilder.WHEEL_REAR_Z), Vector3(-x, _wheel_radius, PoliceCarBuilder.WHEEL_REAR_Z)]))
	for label: Label3D in PoliceCarBuilder.make_door_labels(tr(PoliceCar.DOOR_TEXT_KEY), UIManager.get_font(&"ui_black")):
		label.visibility_range_end = 35.0
		add_child(label)
	_bar_y = PoliceCarBuilder.LIGHT_BAR_Y
	_bar_z = PoliceCarBuilder.LIGHT_BAR_Z
	_add_light()


func _build_from_traffic(variant: int, paint: Color) -> void:
	_traffic_car = TrafficCar.new()
	_traffic_car.name = "Body"
	_traffic_car.variant = variant
	_traffic_car.body_type = variant
	_traffic_car.paint_color = paint
	add_child(_traffic_car)
	half_length = 2.5
	half_width = 0.98


## Roof light bar: [param width] metres, red and blue halves (one [param single] colour for city services), or lamps low
## behind the grille ([param hidden]: unmarked cars).
func _add_bar(y: float, z: float, width: float, red_only: bool, hidden: bool, single: Color = Color(0, 0, 0, 0)) -> void:
	_bar_y = y
	_bar_z = z
	var red_color: Color = PoliceCarBuilder.COLOR_BAR_RED if single.a == 0.0 else single
	var blue_color: Color = PoliceCarBuilder.COLOR_BAR_BLUE if single.a == 0.0 and not red_only else red_color
	var kit: VehicleMeshKit = VehicleMeshKit.new()
	var mats: Dictionary[StringName, Material] = {&"base": _paint(DARK, 0.5)}
	var red: StandardMaterial3D = _lamp(red_color)
	var red_b: StandardMaterial3D = _lamp(red_color)
	var blue: StandardMaterial3D = _lamp(blue_color)
	var blue_b: StandardMaterial3D = _lamp(blue_color)
	mats[&"ra"] = red
	mats[&"rb"] = red_b
	mats[&"ba"] = blue
	mats[&"bb"] = blue_b
	var q: float = width * 0.25
	if hidden:
		for side: float in [1.0, -1.0]:
			kit.add_box(&"ra" if side > 0.0 else &"ba", Vector3(0.12, 0.05, 0.03), Transform3D(Basis.IDENTITY, Vector3(0.2 * side, 0.62, 2.47)))
			kit.add_box(&"rb" if side > 0.0 else &"bb", Vector3(0.12, 0.05, 0.03), Transform3D(Basis.IDENTITY, Vector3(0.3 * side, 1.25, -1.28)))
	else:
		kit.add_box(&"base", Vector3(width, 0.05, 0.3), Transform3D(Basis.IDENTITY, Vector3(0.0, y, z)))
		var names: Array[StringName] = [&"ra", &"rb", &"bb", &"ba"]
		for i: int in 4:
			kit.append_mesh(names[i], CarShapeBuilder.rounded_box(Vector3(q - 0.02, 0.11, 0.26), 0.03),
					Transform3D(Basis.IDENTITY, Vector3(width * 0.5 - q * (float(i) + 0.5), y + 0.08, z)))
	_red.assign([red, red_b])
	_blue.assign([blue, blue_b])
	_commit(kit, mats, "Bar")
	_add_light()


func _add_light() -> void:
	_light = OmniLight3D.new()
	_light.name = "BarLight"
	_light.omni_range = LIGHT_RANGE_M
	_light.position = Vector3(0.0, _bar_y + 0.35, _bar_z)
	_light.visible = false
	add_child(_light)


## Coloured band along both sides.
func _add_stripe(color: Color, y: float, height: float, z_front: float, z_rear: float, x: float) -> void:
	var kit: VehicleMeshKit = VehicleMeshKit.new()
	var parts: Array[Vector2] = [Vector2(z_front - 1.05, z_rear + 1.25)]
	for side: float in [1.0, -1.0]:
		for part: Vector2 in parts:
			kit.add_box(&"stripe", Vector3(0.012, height, absf(part.x - part.y)), Transform3D(Basis.IDENTITY,
					Vector3(x * side, y, (part.x + part.y) * 0.5)))
	_commit(kit, {&"stripe": _paint(color, 0.35)}, "Stripe")


## Words on both sides (Hebrew text from [param key]).
func _add_sign(key: String, y: float, x: float, z: float, _back: Color, ink: Color, pixel: float) -> void:
	for side: float in [1.0, -1.0]:
		var label: Label3D = Label3D.new()
		label.text = tr(key)
		label.font = UIManager.get_font(&"ui_black")
		label.font_size = 72
		label.pixel_size = pixel
		label.modulate = ink
		label.outline_size = 0
		label.shaded = true
		label.double_sided = false
		label.position = Vector3((x + 0.012) * side, y, z)
		label.rotation.y = HALF_PI_F * side
		label.visibility_range_end = 45.0
		add_child(label)


const HALF_PI_F: float = PI * 0.5


func _add_ladder(y: float, z_from: float, z_to: float) -> void:
	var kit: VehicleMeshKit = VehicleMeshKit.new()
	var length: float = absf(z_from - z_to)
	var mid: float = (z_from + z_to) * 0.5
	for side: float in [1.0, -1.0]:
		kit.add_box(&"metal", Vector3(0.04, 0.07, length), Transform3D(Basis.IDENTITY, Vector3(0.28 * side, y, mid)))
	var steps: int = roundi(length / 0.3)
	for i: int in steps:
		kit.add_box(&"metal", Vector3(0.54, 0.03, 0.03), Transform3D(Basis.IDENTITY, Vector3(0.0, y, z_to + (float(i) + 0.5) * length / float(steps))))
	_commit(kit, {&"metal": _paint(Color(0.7, 0.71, 0.73), 0.3, 0.8)}, "Ladder")


func _add_tow_crane() -> void:
	var kit: VehicleMeshKit = VehicleMeshKit.new()
	for side: float in [1.0, -1.0]:
		kit.add_box(&"metal", Vector3(0.12, 1.3, 0.12), Transform3D(Basis.IDENTITY, Vector3(0.45 * side, 1.35, -0.75)))
		kit.add_box(&"metal", Vector3(0.1, 0.1, 2.0), Transform3D(Basis(Vector3.RIGHT, deg_to_rad(18.0)), Vector3(0.3 * side, 1.75, -1.65)))
	kit.add_box(&"metal", Vector3(1.0, 0.1, 0.1), Transform3D(Basis.IDENTITY, Vector3(0.0, 2.0, -0.75)))
	kit.add_box(&"dark", Vector3(0.03, 1.1, 0.03), Transform3D(Basis.IDENTITY, Vector3(0.0, 1.5, -2.55)))
	kit.add_box(&"dark", Vector3(1.5, 0.1, 0.14), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.55, -2.75)))
	_commit(kit, {&"metal": _paint(Color(0.2, 0.21, 0.23), 0.4, 0.6), &"dark": _paint(DARK, 0.6)}, "Crane")


func _build_fire_engine() -> void:
	half_length = 3.9
	half_width = 1.22
	_wheel_radius = 0.5
	var kit: VehicleMeshKit = VehicleMeshKit.new()
	var red: StandardMaterial3D = _paint(FIRE_RED, 0.28, 0.2)
	var mats: Dictionary[StringName, Material] = {&"red": red, &"white": _paint(WHITE, 0.4), &"glass": _paint(Color(0.03, 0.04, 0.05), 0.08, 0.5),
			&"dark": _paint(DARK, 0.7), &"metal": _paint(Color(0.68, 0.7, 0.72), 0.3, 0.8), &"yellow": _paint(YELLOW, 0.4)}
	_tail = _lamp(PoliceCarBuilder.COLOR_TAIL)
	_head = _lamp(PoliceCarBuilder.COLOR_HEAD)
	_head.emission_energy_multiplier = 0.6
	mats[&"tail"] = _tail
	mats[&"head"] = _head
	# Chassis, cab, equipment body.
	kit.append_mesh(&"dark", CarShapeBuilder.rounded_box(Vector3(2.2, 0.35, 7.6), 0.05), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.62, 0.0)))
	kit.append_mesh(&"red", CarShapeBuilder.rounded_extrusion(PackedVector2Array([Vector2(3.9, 0.7), Vector2(3.92, 1.65), Vector2(3.7, 2.6),
			Vector2(3.55, 2.72), Vector2(1.75, 2.75), Vector2(1.7, 2.7), Vector2(1.7, 0.7)]), 1.21, 1.17, 0.09), Transform3D.IDENTITY)
	kit.append_mesh(&"glass", CarShapeBuilder.rounded_box(Vector3(2.12, 0.86, 0.05), 0.04), Transform3D(Basis(Vector3.RIGHT, -0.23), Vector3(0.0, 2.1, 3.84)))
	for side: float in [1.0, -1.0]:
		kit.append_mesh(&"glass", CarShapeBuilder.rounded_box(Vector3(0.05, 0.7, 0.8), 0.04), Transform3D(Basis.IDENTITY, Vector3(1.18 * side, 2.15, 3.05)))
		kit.append_mesh(&"glass", CarShapeBuilder.rounded_box(Vector3(0.05, 0.7, 0.62), 0.04), Transform3D(Basis.IDENTITY, Vector3(1.18 * side, 2.15, 2.2)))
		kit.add_box(&"white", Vector3(0.02, 0.24, 7.2), Transform3D(Basis.IDENTITY, Vector3(1.225 * side, 1.18, 0.0)))
		kit.add_box(&"yellow", Vector3(0.022, 0.07, 7.2), Transform3D(Basis.IDENTITY, Vector3(1.227 * side, 1.02, 0.0)))
		# Rolling shutters of the equipment lockers.
		for z: float in [0.9, -0.35, -1.6, -2.85]:
			kit.append_mesh(&"metal", CarShapeBuilder.rounded_box(Vector3(0.04, 1.05, 1.08), 0.03), Transform3D(Basis.IDENTITY, Vector3(1.2 * side, 1.95, z)))
			for line: int in 6:
				kit.add_box(&"dark", Vector3(0.045, 0.012, 1.04), Transform3D(Basis.IDENTITY, Vector3(1.2 * side, 1.52 + 0.17 * float(line), z)))
		kit.add_box(&"head", Vector3(0.34, 0.2, 0.05), Transform3D(Basis.IDENTITY, Vector3(0.86 * side, 1.02, 3.92)))
		kit.add_box(&"tail", Vector3(0.2, 0.42, 0.05), Transform3D(Basis.IDENTITY, Vector3(1.0 * side, 1.2, -3.82)))
	kit.append_mesh(&"red", CarShapeBuilder.rounded_box(Vector3(2.4, 1.9, 5.35), 0.07), Transform3D(Basis.IDENTITY, Vector3(0.0, 1.72, -1.1)))
	kit.append_mesh(&"metal", CarShapeBuilder.rounded_box(Vector3(2.3, 0.3, 0.25), 0.06), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.72, 3.95)))
	kit.add_box(&"dark", Vector3(1.5, 0.36, 0.05), Transform3D(Basis.IDENTITY, Vector3(0.0, 1.08, 3.93)))
	# Ladder on the roof.
	for side2: float in [1.0, -1.0]:
		kit.add_box(&"metal", Vector3(0.07, 0.14, 6.6), Transform3D(Basis.IDENTITY, Vector3(0.36 * side2, 2.86, -0.4)))
	for i: int in 18:
		kit.add_box(&"metal", Vector3(0.7, 0.05, 0.05), Transform3D(Basis.IDENTITY, Vector3(0.0, 2.86, -3.5 + 0.37 * float(i))))
	_commit(kit, mats, "Body")
	_make_simple_wheels(PackedVector3Array([Vector3(1.02, 0.5, 2.6), Vector3(-1.02, 0.5, 2.6), Vector3(1.02, 0.5, -1.9),
			Vector3(-1.02, 0.5, -1.9)]), 0.5, 0.34)
	_add_bar(2.8, 3.1, 1.7, true, false)
	_add_sign("OFF_CAR_FIRE", 2.72, 1.215, -1.1, FIRE_RED, WHITE, 0.0026)


func _build_armored() -> void:
	half_length = 2.95
	half_width = 1.12
	var kit: VehicleMeshKit = VehicleMeshKit.new()
	var mats: Dictionary[StringName, Material] = {&"body": _paint(Color(0.1, 0.12, 0.16), 0.55, 0.3), &"glass": _paint(Color(0.03, 0.04, 0.05), 0.1, 0.5),
			&"dark": _paint(DARK, 0.7)}
	_tail = _lamp(PoliceCarBuilder.COLOR_TAIL)
	_head = _lamp(PoliceCarBuilder.COLOR_HEAD)
	_head.emission_energy_multiplier = 0.6
	mats[&"tail"] = _tail
	mats[&"head"] = _head
	kit.append_mesh(&"body", CarShapeBuilder.rounded_extrusion(PackedVector2Array([Vector2(2.95, 0.55), Vector2(2.95, 1.2), Vector2(2.75, 1.42),
			Vector2(1.75, 1.52), Vector2(1.2, 2.28), Vector2(1.0, 2.36), Vector2(-2.8, 2.36), Vector2(-2.92, 2.2), Vector2(-2.92, 0.6)]), 1.12, 1.0, 0.05), Transform3D.IDENTITY)
	kit.append_mesh(&"glass", CarShapeBuilder.rounded_box(Vector3(1.7, 0.72, 0.05), 0.04), Transform3D(Basis(Vector3.RIGHT, -0.63), Vector3(0.0, 1.93, 1.5)))
	for side: float in [1.0, -1.0]:
		kit.append_mesh(&"glass", CarShapeBuilder.rounded_box(Vector3(0.05, 0.42, 0.62), 0.03), Transform3D(Basis(Vector3.BACK, 0.09 * side), Vector3(1.045 * side, 1.85, 0.62)))
		for z: float in [-0.35, -1.35]:
			kit.append_mesh(&"glass", CarShapeBuilder.rounded_box(Vector3(0.05, 0.24, 0.5), 0.03), Transform3D(Basis(Vector3.BACK, 0.09 * side), Vector3(1.04 * side, 1.95, z)))
		kit.add_box(&"dark", Vector3(0.16, 0.08, 3.6), Transform3D(Basis.IDENTITY, Vector3(1.14 * side, 0.55, -0.1)))
		kit.add_box(&"head", Vector3(0.3, 0.16, 0.05), Transform3D(Basis.IDENTITY, Vector3(0.8 * side, 1.05, 2.96)))
		kit.add_box(&"tail", Vector3(0.14, 0.3, 0.05), Transform3D(Basis.IDENTITY, Vector3(0.95 * side, 1.15, -2.93)))
	kit.append_mesh(&"dark", CarShapeBuilder.rounded_box(Vector3(2.0, 0.34, 0.22), 0.05), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.68, 2.98)))
	kit.add_box(&"dark", Vector3(1.2, 0.26, 0.05), Transform3D(Basis.IDENTITY, Vector3(0.0, 1.05, 2.96)))
	_commit(kit, mats, "Body")
	_make_simple_wheels(PackedVector3Array([Vector3(0.95, 0.46, 1.85), Vector3(-0.95, 0.46, 1.85), Vector3(0.95, 0.46, -1.75),
			Vector3(-0.95, 0.46, -1.75)]), 0.46, 0.3)
	_add_bar(2.4, 0.7, 1.3, false, false)
	_add_sign("OFF_CAR_POLICE", 1.35, 1.1, -0.85, DARK, WHITE, 0.003)


func _build_motorcycle() -> void:
	half_length = 1.15
	half_width = 0.4
	var kit: VehicleMeshKit = VehicleMeshKit.new()
	var mats: Dictionary[StringName, Material] = {&"white": _paint(WHITE, 0.25, 0.2), &"navy": _paint(NAVY, 0.3, 0.3), &"dark": _paint(DARK, 0.6),
			&"metal": _paint(Color(0.62, 0.63, 0.66), 0.3, 0.85), &"glass": _paint(Color(0.3, 0.36, 0.42), 0.05, 0.3)}
	_tail = _lamp(PoliceCarBuilder.COLOR_TAIL)
	_head = _lamp(PoliceCarBuilder.COLOR_HEAD)
	_head.emission_energy_multiplier = 0.7
	mats[&"tail"] = _tail
	mats[&"head"] = _head
	# Engine, frame, tank, seat, fairing, side bags, handlebar, exhausts.
	kit.append_mesh(&"metal", CarShapeBuilder.rounded_box(Vector3(0.34, 0.36, 0.5), 0.06), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.46, 0.08)))
	kit.append_mesh(&"white", CarShapeBuilder.rounded_extrusion(PackedVector2Array([Vector2(0.5, 0.72), Vector2(0.52, 0.92), Vector2(0.3, 1.02),
			Vector2(-0.02, 0.92), Vector2(-0.05, 0.76)]), 0.17, 0.13, 0.05), Transform3D.IDENTITY)
	kit.append_mesh(&"dark", CarShapeBuilder.rounded_box(Vector3(0.3, 0.11, 0.78), 0.05), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.8, -0.38)))
	kit.append_mesh(&"white", CarShapeBuilder.rounded_extrusion(PackedVector2Array([Vector2(0.95, 0.72), Vector2(0.92, 0.95), Vector2(0.62, 1.12),
			Vector2(0.5, 1.02), Vector2(0.56, 0.7)]), 0.25, 0.2, 0.05), Transform3D.IDENTITY)
	kit.append_mesh(&"glass", CarShapeBuilder.rounded_box(Vector3(0.36, 0.34, 0.02), 0.01), Transform3D(Basis(Vector3.RIGHT, -0.6), Vector3(0.0, 1.2, 0.62)))
	for side: float in [1.0, -1.0]:
		kit.append_mesh(&"navy", CarShapeBuilder.rounded_box(Vector3(0.2, 0.32, 0.5), 0.05), Transform3D(Basis.IDENTITY, Vector3(0.28 * side, 0.68, -0.68)))
		kit.add_cylinder(&"metal", 0.045, 0.9, Transform3D(Basis(Vector3.RIGHT, HALF_PI_F), Vector3(0.2 * side, 0.33, -0.42)), 10)
		kit.add_box(&"metal", Vector3(0.05, 0.62, 0.05), Transform3D(Basis(Vector3.RIGHT, 0.4), Vector3(0.1 * side, 0.6, 0.72)))
		kit.add_cylinder(&"dark", 0.02, 0.2, Transform3D(Basis(Vector3.BACK, HALF_PI_F), Vector3(0.33 * side, 1.06, 0.38)), 8)
	kit.add_box(&"metal", Vector3(0.62, 0.03, 0.03), Transform3D(Basis.IDENTITY, Vector3(0.0, 1.06, 0.42)))
	kit.add_box(&"head", Vector3(0.18, 0.12, 0.03), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.86, 0.96)))
	kit.add_box(&"tail", Vector3(0.14, 0.06, 0.03), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.8, -0.98)))
	kit.add_box(&"white", Vector3(0.14, 0.04, 0.5), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.66, 0.78)))
	kit.add_box(&"dark", Vector3(0.03, 0.35, 0.03), Transform3D(Basis.IDENTITY, Vector3(0.0, 1.05, -0.92)))
	_commit(kit, mats, "Body")
	_make_simple_wheels(PackedVector3Array([Vector3(0.0, 0.33, 0.82), Vector3(0.0, 0.33, -0.72)]), 0.33, 0.13)
	_bar_y = 1.25
	_bar_z = -0.92
	var lamp_kit: VehicleMeshKit = VehicleMeshKit.new()
	var red: StandardMaterial3D = _lamp(PoliceCarBuilder.COLOR_BAR_RED)
	var blue: StandardMaterial3D = _lamp(PoliceCarBuilder.COLOR_BAR_BLUE)
	lamp_kit.add_cylinder(&"r", 0.05, 0.09, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.26, -0.92)), 10)
	for side3: float in [1.0, -1.0]:
		lamp_kit.add_box(&"r" if side3 > 0.0 else &"b", Vector3(0.07, 0.07, 0.03), Transform3D(Basis.IDENTITY, Vector3(0.17 * side3, 0.98, 0.9)))
	_commit(lamp_kit, {&"r": red, &"b": blue}, "Lamps")
	_red.assign([red])
	_blue.assign([blue])
	_add_light()


## Puts a rider with [param look] on the motorcycle (null takes him off).
func set_rider(look: HumanLook) -> void:
	if rider != null:
		rider.queue_free()
		rider = null
	if look == null:
		return
	rider = HumanModel.new()
	rider.look = look
	rider.rotation.y = PI
	add_child(rider)
	rider.position = Vector3(0.0, 0.33, -0.22)
	rider.set_pose(HumanModel.Pose.SIT_RIDE)
	rider.snap_pose()
	rider.anim_interval_s = 0.5


# --- pieces ---------------------------------------------------------------------------------------------

func _commit(kit: VehicleMeshKit, mats: Dictionary[StringName, Material], node_name: String) -> MeshInstance3D:
	var ids: Array[StringName] = []
	var part: MeshInstance3D = MeshInstance3D.new()
	part.name = node_name
	part.mesh = kit.build(mats, ids)
	add_child(part)
	return part


func _make_simple_wheels(at: PackedVector3Array, radius: float, width: float) -> void:
	_wheel_radius = radius
	var kit: VehicleMeshKit = VehicleMeshKit.new()
	CarShapeBuilder.add_wheel(kit, &"tire", &"rim", Vector3.ZERO, 1.0, radius, width, 0.6, CarShapeBuilder.RimStyle.HUBCAP, true, 14)
	var tire: StandardMaterial3D = _paint(DARK, 0.85)
	var rim: StandardMaterial3D = _paint(Color(0.6, 0.61, 0.63), 0.35, 0.8)
	var ids: Array[StringName] = []
	var mesh: ArrayMesh = kit.build({&"tire": tire, &"rim": rim}, ids)
	var mats: Array[Material] = []
	for id: StringName in ids:
		mats.append(tire if id == &"tire" else rim)
	_add_wheels(mesh, mats, at)


## Wheels as one MultiMesh (their materials on a copy of the mesh), so rolling costs no draw calls.
func _add_wheels(mesh: ArrayMesh, mats: Array, at: PackedVector3Array) -> void:
	var own: ArrayMesh = mesh.duplicate() as ArrayMesh
	for i: int in own.get_surface_count():
		if i < mats.size():
			own.surface_set_material(i, mats[i] as Material)
	_wheel_at = at
	_wheels = MultiMeshInstance3D.new()
	_wheels.name = "Wheels"
	_wheels.multimesh = MultiMesh.new()
	_wheels.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_wheels.multimesh.mesh = own
	_wheels.multimesh.instance_count = at.size()
	add_child(_wheels)
	_place_wheels()


func _place_wheels() -> void:
	for i: int in _wheel_at.size():
		var p: Vector3 = _wheel_at[i]
		var basis: Basis = Basis(Vector3.UP, _steer if p.z > 0.0 else 0.0) * Basis(Vector3.RIGHT, _roll)
		if p.x < 0.0:
			basis = basis * Basis(Vector3.UP, PI)
		_wheels.multimesh.set_instance_transform(i, Transform3D(basis, p))


static func _paint(color: Color, roughness: float, metallic: float = 0.0) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	return mat


static func _lamp(color: Color) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color.darkened(0.55)
	mat.roughness = 0.2
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 0.0
	return mat
