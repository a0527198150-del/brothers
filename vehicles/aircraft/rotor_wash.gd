class_name RotorWash
extends Node3D
## Wind of a helicopter's rotor near the ground: blows dust (spray over water) and leans on people - hard to stand and
## slow to walk, nobody is hurt. The dust only exists while it is strong. Boats and drones don't have it.

const GROUP: StringName = &"rotor_wash"
const DUST: int = 46

## 0..1 from the helicopter: rotor speed.
var strength: float = 0.0
var clearance: float = 0.0
var dust: CPUParticles3D = null


func _ready() -> void:
	name = "RotorWash"
	add_to_group(GROUP)
	dust = CPUParticles3D.new()
	dust.name = "Dust"
	dust.top_level = true
	dust.amount = DUST
	dust.lifetime = 1.1
	dust.emitting = false
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	dust.emission_ring_axis = Vector3.UP
	dust.emission_ring_radius = 5.5
	dust.emission_ring_inner_radius = 2.5
	dust.emission_ring_height = 0.2
	dust.direction = Vector3.UP
	dust.spread = 25.0
	dust.initial_velocity_min = 0.5
	dust.initial_velocity_max = 1.4
	dust.radial_accel_min = 9.0
	dust.radial_accel_max = 15.0
	dust.gravity = Vector3(0.0, 0.4, 0.0)
	dust.scale_amount_min = 0.7
	dust.scale_amount_max = 1.9
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * 1.6
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _puff()
	quad.material = m
	dust.mesh = quad
	var fade: Gradient = Gradient.new()
	fade.set_color(0, Color(1.0, 1.0, 1.0, 0.0))
	fade.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	fade.add_point(0.25, Color(1.0, 1.0, 1.0, 0.3))
	dust.color_ramp = fade
	add_child(dust)


static func _puff() -> Texture2D:
	var cached: Variant = VehicleCache.get_value(&"wash_puff")
	if cached is Texture2D:
		return cached
	var g: Gradient = Gradient.new()
	g.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	g.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	var t: GradientTexture2D = GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = 64
	t.height = 64
	VehicleCache.set_value(&"wash_puff", t)
	return t


## 0..1: how strong the wind is on the ground below.
func get_power() -> float:
	return strength * clampf(1.0 - clearance / AircraftNumbers.WASH_HEIGHT_M, 0.0, 1.0) if strength > 0.55 else 0.0


## Push (m/s) on somebody at [param at].
func get_push(at: Vector3) -> Vector3:
	var power: float = get_power()
	if power <= 0.0:
		return Vector3.ZERO
	var out: Vector3 = at - global_position
	var below: float = -out.y
	out.y = 0.0
	var d: float = out.length()
	if d > AircraftNumbers.WASH_RADIUS_M or below < -3.0 or below > AircraftNumbers.WASH_HEIGHT_M + 4.0 or d < 0.05:
		return Vector3.ZERO
	var gust: float = 0.75 + 0.25 * sin(float(Engine.get_physics_frames()) * 0.21 + at.x)
	return out / d * AircraftNumbers.WASH_PUSH_MPS * power * gust * (1.0 - d / AircraftNumbers.WASH_RADIUS_M)


func _physics_process(delta: float) -> void:
	var power: float = get_power()
	var over_water: bool = WaterProbe.is_water(global_position.x, global_position.z)
	dust.emitting = power > 0.12
	if dust.emitting:
		dust.global_position = Vector3(global_position.x, global_position.y - clearance + 0.25, global_position.z)
		var night: float = SpecialWeather.night_factor()
		dust.color = (Color(0.86, 0.9, 0.93, power) if over_water else Color(0.62, 0.56, 0.48, power)) * Color(1.0 - night * 0.75, 1.0 - night * 0.75, 1.0 - night * 0.7, 1.0)
	if power <= 0.0:
		return
	for group: StringName in RideFrame.RIDER_GROUPS:
		for node: Node in get_tree().get_nodes_in_group(group):
			var person: CharacterBody3D = node as CharacterBody3D
			if person == null or person.process_mode == Node.PROCESS_MODE_DISABLED:
				continue
			var push: Vector3 = get_push(person.global_position)
			if push != Vector3.ZERO:
				person.move_and_collide(push * delta)
