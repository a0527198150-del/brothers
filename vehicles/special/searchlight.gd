class_name Searchlight
extends Node3D
## Searchlight of the police boat, the helicopter and the lighthouse-style lamps: one shadowless spot light, a
## soft visible beam and a lamp head that turns to the aim. aim_at() a point, or lock() a target and it follows.
## is_lit(node) tells missions whether somebody stands in the beam.

signal target_changed(target: Node3D)

const BEAM_SHADER_PATH: String = "res://shaders/special_beam.gdshader"
const TURN_RATE: float = 5.0
const BEAM_SEGMENTS: int = 18
const LIT_EXTRA_DEG: float = 1.5

@export var range_m: float = 140.0
@export var angle_deg: float = 7.0
@export var energy: float = 9.0
@export var color: Color = Color(0.93, 0.97, 1.0)
## Draw the lamp itself.
@export var show_head: bool = true

var on: bool = false
var light: SpotLight3D = null
var beam: MeshInstance3D = null
var head: MeshInstance3D = null
var target: Node3D = null
var _aim: Vector3 = Vector3.FORWARD
var _direction: Vector3 = Vector3.FORWARD


func _ready() -> void:
	light = SpotLight3D.new()
	light.name = "Spot"
	light.spot_range = range_m
	light.spot_angle = angle_deg
	light.spot_attenuation = 0.4
	light.spot_angle_attenuation = 0.7
	light.light_energy = energy
	light.light_color = color
	light.shadow_enabled = false
	add_child(light)
	var kit: SpecialMeshKit = SpecialMeshKit.new()
	var forward: Basis = Basis(Vector3.RIGHT, PI * 0.5)
	kit.add_cylinder(&"steel_dark", 0.13, 0.24, Transform3D(forward, Vector3(0.0, 0.0, 0.02)), 16)
	kit.add_cylinder(&"chrome", 0.14, 0.03, Transform3D(forward, Vector3(0.0, 0.0, -0.1)), 16)
	kit.add_cylinder(&"head_lamp", 0.115, 0.02, Transform3D(forward, Vector3(0.0, 0.0, -0.115)), 16)
	kit.add_box(&"steel_dark", Vector3(0.06, 0.18, 0.06), Transform3D(Basis.IDENTITY, Vector3(0.0, -0.17, 0.05)))
	head = SpecialMaterials.commit(kit, "Head", false)
	head.visible = show_head
	add_child(head)
	beam = MeshInstance3D.new()
	beam.name = "Beam"
	var cone: CylinderMesh = CylinderMesh.new()
	cone.top_radius = 0.12
	cone.bottom_radius = tan(deg_to_rad(angle_deg)) * range_m * 0.75
	cone.height = range_m * 0.75
	cone.radial_segments = BEAM_SEGMENTS
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false
	beam.mesh = cone
	beam.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	beam.position = Vector3(0.0, 0.0, -range_m * 0.375)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load(BEAM_SHADER_PATH) as Shader
	mat.set_shader_parameter(&"beam_color", color)
	beam.material_override = mat
	add_child(beam)
	_direction = -global_basis.z
	_aim = global_position + _direction * range_m
	_apply()


func set_on(value: bool) -> void:
	on = value
	_apply()


func toggle() -> bool:
	set_on(not on)
	return on


## Points at [param world_point] (ignored while locked on a target).
func aim_at(world_point: Vector3) -> void:
	_aim = world_point


func aim_direction(direction: Vector3) -> void:
	_aim = global_position + direction.normalized() * range_m


## Follows [param node] by itself (null = free again).
func lock(node: Node3D) -> void:
	if node == target:
		return
	target = node
	target_changed.emit(target)


func _process(delta: float) -> void:
	if target != null and not is_instance_valid(target):
		lock(null)
	if not on:
		return
	var point: Vector3 = target.global_position + Vector3.UP if target != null else _aim
	var wanted: Vector3 = (point - global_position).normalized()
	if wanted.length() < 0.5:
		return
	_direction = _direction.slerp(wanted, 1.0 - exp(-TURN_RATE * delta)).normalized() if _direction.dot(wanted) > -0.99 else wanted
	var up: Vector3 = Vector3.UP if absf(_direction.y) < 0.98 else Vector3.FORWARD
	global_basis = Basis.looking_at(_direction, up)


## True when [param node] is inside the beam (distance and angle; walls are the caller's business).
func is_lit(node: Node3D, extra_deg: float = LIT_EXTRA_DEG) -> bool:
	return on and node != null and is_point_lit(node.global_position + Vector3.UP * 0.5, extra_deg)


func is_point_lit(point: Vector3, extra_deg: float = LIT_EXTRA_DEG) -> bool:
	var to: Vector3 = point - global_position
	return on and to.length() <= range_m and rad_to_deg((-global_basis.z).angle_to(to)) <= angle_deg + extra_deg


func get_direction() -> Vector3:
	return -global_basis.z


func _apply() -> void:
	if light != null:
		light.visible = on
		beam.visible = on
