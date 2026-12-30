class_name UnitVehicleModel
extends Node3D
## The look of a unit's or a service's vehicle: the same VehicleModel as every other vehicle of the game (body, wheels
## that roll, brake lights, light bar, people inside), plus the city's own signs and ladders. Faces +Z like every car.
## [codeblock]
## var model: UnitVehicleModel = UnitVehicleModel.make(UnitVehicleModel.AMBULANCE)
## model.set_siren(true)
## [/codeblock]

const CRUISER: StringName = &"cruiser"
const PURSUIT: StringName = &"pursuit"
const UNMARKED: StringName = &"unmarked"
const VAN: StringName = &"van"
const COMMAND: StringName = &"command"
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
	&"loaner_cruiser": CRUISER, &"new_cruiser": CRUISER, &"pursuit_cruiser": PURSUIT, &"jeep": JEEP, &"prisoner_van": VAN,
	&"motorcycle": MOTORCYCLE, &"k9_vehicle": K9, &"unmarked_car": UNMARKED, &"armored_cruiser": ARMORED, &"command_vehicle": COMMAND,
}
## Kind -> vehicle of VehicleCatalog.
const TYPES: Dictionary[StringName, StringName] = {
	CRUISER: &"new_cruiser", PURSUIT: &"pursuit_cruiser", UNMARKED: &"unmarked_car", VAN: &"prisoner_van", COMMAND: &"command_vehicle",
	K9: &"k9_vehicle", JEEP: &"jeep", ARMORED: &"armored_cruiser", MOTORCYCLE: &"motorcycle", AMBULANCE: &"ambulance",
	FIRE_ENGINE: &"fire_engine", TOW_TRUCK: &"tow_truck", TECHNICIAN: &"small_van", EXPERT_VAN: &"small_van",
}
const CIVILIAN_TYPE: StringName = &"sedan"
const NAVY: Color = Color(0.05, 0.08, 0.17)
const WHITE: Color = Color(0.9, 0.91, 0.92)
const ORANGE: Color = Color(0.93, 0.42, 0.05)
const YELLOW: Color = Color(0.93, 0.78, 0.1)
const SLATE: Color = Color(0.13, 0.15, 0.16)
const DARK: Color = Color(0.02, 0.02, 0.022)
const BAR_RED: Color = Color(1.0, 0.04, 0.03)
const BAR_BLUE: Color = Color(0.12, 0.34, 1.0)
const LAMP_ON: float = 5.5
const LIGHT_RANGE_M: float = 13.0
const LIGHT_ENERGY: float = 1.1
const HALF_PI_F: float = PI * 0.5

var kind: StringName = CRUISER
## Civilian paint: an ordinary car instead of the police's own unmarked one (alpha 0 = none).
var plain_paint: Color = Color(0, 0, 0, 0)
## Half length and half width (for doors, gaps and parking), metres.
var half_length: float = 2.43
var half_width: float = 0.93
var siren_on: bool = false
var tone: int = PoliceCar.SirenTone.WAIL
var body: VehicleModel = null
var spec: VehicleSpec = null
## A rider sits on the motorcycle.
var has_rider: bool = false

var _spin: float = 0.0
var _light: OmniLight3D = null
var _time: float = 0.0


## Builds the vehicle of [param vehicle_kind] (a constant of this class).
static func make(vehicle_kind: StringName) -> UnitVehicleModel:
	var model: UnitVehicleModel = UnitVehicleModel.new()
	model.kind = vehicle_kind
	model.name = "Model"
	model._measure()
	return model


## Model kind of a police vehicle item (unknown: patrol car).
static func kind_of(vehicle: StringName) -> StringName:
	return OF_VEHICLE.get(vehicle, CRUISER) as StringName


func _measure() -> void:
	spec = VehicleCatalog.get_spec(CIVILIAN_TYPE if plain_paint.a > 0.0 and kind == UNMARKED else TYPES.get(kind, TYPES[CRUISER]) as StringName)
	half_length = spec.length * 0.5
	half_width = spec.width * 0.5


func _ready() -> void:
	_measure()
	body = VehicleModel.new()
	body.name = "Body"
	add_child(body)
	body.setup(spec)
	body.set_people_seed(get_instance_id() % 997)
	var side: float = half_width * 0.985
	match kind:
		UNMARKED:
			if plain_paint.a > 0.0:
				body.set_paint(Color(plain_paint, 1.0), spec.paint_b)
		TECHNICIAN:
			body.set_paint(ORANGE, ORANGE)
			_add_ladder(spec.height + 0.05, 0.3, -1.9)
			_add_sign("OFF_CAR_CITY", 1.42, side, -0.95, ORANGE, WHITE, 0.0032)
		EXPERT_VAN:
			body.set_paint(SLATE, SLATE)
			_add_sign("OFF_CAR_EXPERT", 1.42, side, -0.95, SLATE, YELLOW, 0.0032)
	if spec.has_siren:
		_light = OmniLight3D.new()
		_light.name = "SirenLight"
		_light.omni_range = LIGHT_RANGE_M
		_light.shadow_enabled = false
		_light.visible = false
		_light.position = Vector3(0.0, spec.height + 0.6, 0.0)
		add_child(_light)
	if plain_paint.a > 0.0:
		body.set_seat(0, true, VehicleModel.Who.CRIMINAL)
	elif kind != MOTORCYCLE:
		body.set_seat(0, true, VehicleModel.Who.POLICE if spec.group == &"police" else VehicleModel.Who.CIVILIAN)
	set_rider(has_rider)
	set_siren(siren_on)
	set_brake(false)


# --- behaviour ------------------------------------------------------------------------------------------

func set_siren(on: bool, new_tone: int = -1) -> void:
	siren_on = on
	if new_tone >= 0:
		tone = new_tone
	set_process(on)
	if not on:
		if body != null:
			body.set_bar(Vector4.ZERO)
		if _light != null:
			_light.visible = false


func set_brake(on: bool) -> void:
	if body != null:
		body.set_brake(on)


## The driver at the wheel (false: everybody got out).
func set_driver(on: bool) -> void:
	if body != null and kind != MOTORCYCLE:
		body.set_seat(0, on, body.get_seat_who(0))


## Rolls the wheels by [param metres], with the front wheels turned by [param steer] (radians).
func roll(metres: float, steer: float = 0.0) -> void:
	_spin += metres / maxf(spec.wheel_radius, 0.1)
	if body != null:
		body.set_wheels(_spin, steer)


## The rider on the motorcycle gets on or off.
func set_rider(on: bool) -> void:
	has_rider = on
	if body != null and kind == MOTORCYCLE:
		body.set_seat(0, on, VehicleModel.Who.POLICE)


func _process(delta: float) -> void:
	_time += delta
	var levels: Vector4 = SirenLightPattern.levels(SirenLightPattern.pattern_for_tone(tone), _time, _reduced_flashing())
	body.set_bar(Vector4(levels.x, levels.y, levels.z * DrivableVehicle.BAR_BLUE_BOOST, levels.w * DrivableVehicle.BAR_BLUE_BOOST))
	if _light != null:
		var red: float = maxf(levels.x, levels.y)
		var blue: float = maxf(levels.z, levels.w)
		_light.visible = maxf(red, blue) > 0.05 and TimeWeather.is_night
		_light.light_color = BAR_RED if red >= blue else BAR_BLUE
		_light.light_energy = LIGHT_ENERGY * maxf(red, blue)


static func _reduced_flashing() -> bool:
	return GameSettings.is_booted() and GameSettings.get_current().get_bool(GameSettings.SECTION_SUBTITLES, "reduced_flashing")


# --- pieces ---------------------------------------------------------------------------------------------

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


func _commit(kit: VehicleMeshKit, mats: Dictionary[StringName, Material], node_name: String) -> MeshInstance3D:
	var ids: Array[StringName] = []
	var part: MeshInstance3D = MeshInstance3D.new()
	part.name = node_name
	part.mesh = kit.build(mats, ids)
	add_child(part)
	return part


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
