class_name TrafficRenderer
extends Node3D
## Draws traffic as one MultiMesh per model (TrafficVehicleKit): at most a dozen draw calls for all cars in the
## street, whatever their number. TrafficManager calls begin() / add() / finish() every frame.

const START_CAPACITY: int = 8
const BEAM_SIZE: Vector2 = Vector2(4.4, 11.0)
const BEAM_Y: float = 0.07
const BEAM_SHADER_PATH: String = "res://shaders/headlight_pool.gdshader"
## Floats per instance in the buffer: transform 12, colour 4, custom data 4.
const STRIDE: int = 20

var _multi: Dictionary[StringName, MultiMesh] = {}
var _count: Dictionary[StringName, int] = {}
var _nodes: Dictionary[StringName, MultiMeshInstance3D] = {}


var _beams: MultiMesh = null
var _beam_node: MultiMeshInstance3D = null
var _beam_count: int = 0
var _night: float = 0.0


func begin() -> void:
	_beam_count = 0
	_night = TimeWeather.night_factor
	for k: StringName in _count.keys():
		_count[k] = 0


## Draws one vehicle this frame. [param flags]: 1 = braking, 2 = hazard lights, 4 = beacon on.
func add(model: StringName, xform: Transform3D, paint: Color, flags: int) -> void:
	if not _multi.has(model):
		_make(model)
	var mm: MultiMesh = _multi[model]
	var i: int = _count[model]
	if i >= mm.instance_count:
		_grow(mm, i)
	mm.set_instance_transform(i, xform)
	mm.set_instance_color(i, Color.WHITE)
	mm.set_instance_custom_data(i, Color(paint.r, paint.g, paint.b, float(flags)))
	_count[model] = i + 1


func finish() -> void:
	for k: StringName in _multi.keys():
		var n: int = _count[k]
		_multi[k].visible_instance_count = n
		_nodes[k].visible = n > 0
	if _beams != null:
		_beams.visible_instance_count = _beam_count
		_beam_node.visible = _beam_count > 0


## A pool of light on the road in front of a car (seen at night only).
func add_beam(xform: Transform3D, half_len: float) -> void:
	if _night < 0.05:
		return
	if _beams == null:
		_make_beams()
	if _beam_count >= _beams.instance_count:
		var used: PackedFloat32Array = _beams.buffer
		_beams.instance_count *= 2
		var fresh: PackedFloat32Array = _beams.buffer
		for i: int in used.size():
			fresh[i] = used[i]
		_beams.buffer = fresh
	_beams.set_instance_transform(_beam_count, xform * Transform3D(Basis.IDENTITY, Vector3(0.0, BEAM_Y, half_len + BEAM_SIZE.y * 0.5 - 0.3)))
	_beam_count += 1


func _make_beams() -> void:
	_beams = MultiMesh.new()
	_beams.transform_format = MultiMesh.TRANSFORM_3D
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = BEAM_SIZE
	_beams.mesh = plane
	_beams.instance_count = START_CAPACITY * 2
	_beams.custom_aabb = AABB(Vector3(-20000.0, -200.0, -20000.0), Vector3(40000.0, 1000.0, 40000.0))
	_beam_node = MultiMeshInstance3D.new()
	_beam_node.name = "HeadlightPools"
	_beam_node.multimesh = _beams
	_beam_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load(BEAM_SHADER_PATH) as Shader
	_beam_node.material_override = mat
	add_child(_beam_node)


## Vehicles drawn in the last frame (all models together).
func get_drawn_count() -> int:
	var n: int = 0
	for v: int in _count.values():
		n += v
	return n


func _make(model: StringName) -> void:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	# The Compatibility renderer wants the colour slot whenever there is custom data (else COLOR is black).
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = TrafficVehicleKit.mesh_of(model)
	mm.instance_count = START_CAPACITY
	# The street is wherever the player is: never culled as a whole (a few hundred triangles per car).
	mm.custom_aabb = AABB(Vector3(-20000.0, -200.0, -20000.0), Vector3(40000.0, 1000.0, 40000.0))
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.name = "Traffic_%s" % model
	node.multimesh = mm
	node.material_override = TrafficVehicleKit.material()
	add_child(node)
	_multi[model] = mm
	_count[model] = 0
	_nodes[model] = node


static func _grow(mm: MultiMesh, used: int) -> void:
	# Changing instance_count clears the buffer: keep what was written this frame.
	var old: PackedFloat32Array = mm.buffer
	mm.instance_count = maxi(mm.instance_count * 2, used + 1)
	var fresh: PackedFloat32Array = mm.buffer
	for i: int in mini(old.size(), used * STRIDE):
		fresh[i] = old[i]
	mm.buffer = fresh
