class_name DogModel
extends Node3D
## Raam, a German shepherd (partB): black saddle, tan legs and face, upright ears, bushy tail, dark harness with a white
## patch. Procedural: smooth ellipsoid parts merged per moving piece (body, head, tail, eight leg pieces), one vertex
## colour material. Looks along -Z, origin between the paws. animate() swings the legs by speed; poses: stand, sit,
## sniff (nose down), hold (leaning back, gripping a sleeve). A real rigged model can replace this class.

enum Pose { STAND, SIT, SNIFF, HOLD }

const TAN: Color = Color(0.62, 0.42, 0.24)
const TAN_LIGHT: Color = Color(0.76, 0.6, 0.4)
const SADDLE: Color = Color(0.09, 0.08, 0.075)
const NOSE: Color = Color(0.04, 0.04, 0.045)
const HARNESS: Color = Color(0.1, 0.14, 0.26)
const PATCH: Color = Color(0.9, 0.92, 0.95)
const EYE: Color = Color(0.16, 0.09, 0.04)
const SEGMENTS: int = 10
const RINGS: int = 6
const SHOULDER_Y: float = 0.55
const LEG_UPPER_M: float = 0.26
const LEG_LOWER_M: float = 0.27
const FRONT_Z: float = -0.27
const REAR_Z: float = 0.27
const LEG_X: float = 0.095
const STRIDE_WALK_M: float = 0.7
const STRIDE_RUN_M: float = 1.7
const RUN_FROM: float = 2.6
const BLEND: float = 10.0

var pose: Pose = Pose.STAND
var move_speed: float = 0.0

var _body: MeshInstance3D
var _head: Node3D
var _tail: Node3D
var _uppers: Array[Node3D] = []
var _lowers: Array[Node3D] = []
var _phase: float = 0.0
var _time: float = 0.0

static var _meshes: Dictionary = {}
static var _material: StandardMaterial3D = null


func _ready() -> void:
	_body = _part("body", [
		[Vector3(0.0, 0.0, -0.17), Vector3(0.27, 0.34, 0.42), Vector3.ZERO, SADDLE],
		[Vector3(0.0, -0.07, -0.2), Vector3(0.23, 0.27, 0.36), Vector3.ZERO, TAN],
		[Vector3(0.0, 0.01, 0.1), Vector3(0.24, 0.27, 0.5), Vector3.ZERO, SADDLE],
		[Vector3(0.0, -0.045, 0.1), Vector3(0.2, 0.2, 0.42), Vector3.ZERO, TAN],
		[Vector3(0.0, -0.01, 0.3), Vector3(0.23, 0.27, 0.27), Vector3.ZERO, SADDLE],
		[Vector3(0.085, -0.07, 0.29), Vector3(0.12, 0.27, 0.24), Vector3.ZERO, TAN],
		[Vector3(-0.085, -0.07, 0.29), Vector3(0.12, 0.27, 0.24), Vector3.ZERO, TAN],
		[Vector3(0.0, 0.11, -0.36), Vector3(0.17, 0.3, 0.22), Vector3(-38.0, 0.0, 0.0), SADDLE],
		[Vector3(0.0, 0.05, -0.4), Vector3(0.14, 0.26, 0.16), Vector3(-38.0, 0.0, 0.0), TAN_LIGHT],
		[Vector3(0.0, 0.01, -0.1), Vector3(0.292, 0.36, 0.09), Vector3.ZERO, HARNESS],
		[Vector3(0.0, 0.14, -0.02), Vector3(0.12, 0.08, 0.26), Vector3.ZERO, HARNESS],
		[Vector3(0.134, 0.04, -0.1), Vector3(0.03, 0.09, 0.075), Vector3.ZERO, PATCH],
		[Vector3(-0.134, 0.04, -0.1), Vector3(0.03, 0.09, 0.075), Vector3.ZERO, PATCH],
	])
	_body.position.y = SHOULDER_Y + 0.03
	add_child(_body)
	_head = Node3D.new()
	_head.position = Vector3(0.0, 0.25, -0.45)
	_body.add_child(_head)
	_head.add_child(_part("head", [
		[Vector3(0.0, 0.0, 0.0), Vector3(0.19, 0.18, 0.22), Vector3.ZERO, TAN],
		[Vector3(0.0, 0.035, 0.02), Vector3(0.18, 0.14, 0.2), Vector3.ZERO, SADDLE],
		[Vector3(0.0, -0.025, -0.14), Vector3(0.1, 0.09, 0.2), Vector3(4.0, 0.0, 0.0), SADDLE],
		[Vector3(0.0, -0.05, -0.12), Vector3(0.085, 0.06, 0.18), Vector3.ZERO, TAN_LIGHT],
		[Vector3(0.0, -0.01, -0.235), Vector3(0.045, 0.04, 0.035), Vector3.ZERO, NOSE],
		[Vector3(0.05, 0.03, -0.085), Vector3(0.028, 0.026, 0.02), Vector3.ZERO, EYE],
		[Vector3(-0.05, 0.03, -0.085), Vector3(0.028, 0.026, 0.02), Vector3.ZERO, EYE],
		[Vector3(0.065, 0.14, 0.03), Vector3(0.065, 0.17, 0.035), Vector3(6.0, 0.0, -9.0), SADDLE],
		[Vector3(-0.065, 0.14, 0.03), Vector3(0.065, 0.17, 0.035), Vector3(6.0, 0.0, 9.0), SADDLE],
	]))
	_tail = Node3D.new()
	_tail.position = Vector3(0.0, 0.05, 0.41)
	_body.add_child(_tail)
	_tail.add_child(_part("tail", [
		[Vector3(0.0, -0.09, 0.05), Vector3(0.075, 0.24, 0.085), Vector3(-24.0, 0.0, 0.0), SADDLE],
		[Vector3(0.0, -0.25, 0.12), Vector3(0.095, 0.27, 0.1), Vector3(-20.0, 0.0, 0.0), SADDLE],
		[Vector3(0.0, -0.36, 0.17), Vector3(0.07, 0.15, 0.08), Vector3(-14.0, 0.0, 0.0), TAN],
	]))
	for i: int in 4:
		var is_front: bool = i < 2
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var upper: Node3D = Node3D.new()
		upper.position = Vector3(LEG_X * side, SHOULDER_Y - 0.03, FRONT_Z if is_front else REAR_Z)
		add_child(upper)
		upper.add_child(_part("upper_front" if is_front else "upper_rear", [
			[Vector3(0.0, -LEG_UPPER_M * 0.45, 0.0), Vector3(0.095 if is_front else 0.13, LEG_UPPER_M * 1.25, 0.12 if is_front else 0.17), Vector3.ZERO, TAN],
		]))
		var lower: Node3D = Node3D.new()
		lower.position.y = -LEG_UPPER_M
		upper.add_child(lower)
		lower.add_child(_part("lower", [
			[Vector3(0.0, -LEG_LOWER_M * 0.45, 0.0), Vector3(0.058, LEG_LOWER_M * 1.08, 0.064), Vector3.ZERO, TAN_LIGHT],
			[Vector3(0.0, -LEG_LOWER_M + 0.025, -0.025), Vector3(0.075, 0.05, 0.12), Vector3.ZERO, TAN],
		]))
		_uppers.append(upper)
		_lowers.append(lower)


func _process(delta: float) -> void:
	animate(delta)


## Moves legs, head, tail for this frame.
func animate(delta: float) -> void:
	_time += delta
	var k: float = 1.0 - exp(-BLEND * delta)
	var is_run: bool = move_speed > RUN_FROM
	_phase = fmod(_phase + move_speed / (STRIDE_RUN_M if is_run else STRIDE_WALK_M) * TAU * delta, TAU)
	var body_pitch: float = 0.0
	var body_y: float = SHOULDER_Y + 0.03
	var head_pitch: float = 4.0 + sin(_time * 1.3) * 2.0
	var tail_pitch: float = 0.0
	for i: int in 4:
		var upper_deg: float = 0.0
		var lower_deg: float = 6.0 if i < 2 else -14.0
		if i >= 2:
			upper_deg = 12.0
		if move_speed > 0.15:
			var amount: float = 38.0 if is_run else 24.0
			# A walk / trot moves diagonal legs together, a run front and rear pairs.
			var offset: float = (0.0 if i < 2 else PI * 0.85) + (0.5 if i % 2 == 0 else 0.0) if is_run else (0.0 if i == 0 or i == 3 else PI)
			var wave: float = sin(_phase + offset)
			upper_deg += wave * amount
			lower_deg += maxf(0.0, cos(_phase + offset)) * -48.0
		if pose == Pose.SIT and i >= 2:
			upper_deg = -62.0
			lower_deg = 118.0
		elif pose == Pose.HOLD:
			upper_deg = -26.0 if i < 2 else -30.0
		_uppers[i].rotation_degrees.x = lerpf(_uppers[i].rotation_degrees.x, -upper_deg, k)
		_lowers[i].rotation_degrees.x = lerpf(_lowers[i].rotation_degrees.x, lower_deg, k)
	match pose:
		Pose.SIT:
			body_pitch = 33.0
			body_y -= 0.13
			head_pitch = -26.0
		Pose.SNIFF:
			head_pitch = -52.0 + sin(_time * 9.0) * 4.0
			body_pitch = -5.0
			tail_pitch = 22.0
		Pose.HOLD:
			head_pitch = 12.0 + sin(_time * 14.0) * 5.0
			body_pitch = -8.0
			body_y -= 0.06
			tail_pitch = 40.0
	if move_speed > RUN_FROM:
		body_pitch += sin(_phase) * 5.0
		body_y += absf(sin(_phase)) * 0.05
		tail_pitch = 48.0
	_body.position.y = lerpf(_body.position.y, body_y, k)
	_body.rotation_degrees.x = lerpf(_body.rotation_degrees.x, body_pitch, k)
	_head.rotation_degrees.x = lerpf(_head.rotation_degrees.x, head_pitch, k)
	_tail.rotation_degrees.x = lerpf(_tail.rotation_degrees.x, tail_pitch, k)
	_tail.rotation_degrees.y = sin(_time * (7.0 if move_speed < 0.2 else 3.0)) * 14.0


## Nose position (sniffing, gripping).
func get_nose_position() -> Vector3:
	return _head.global_transform * Vector3(0.0, -0.02, -0.24)


static func _part(key: String, blobs: Array) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	if not _meshes.has(key):
		_meshes[key] = _merge(blobs)
	instance.mesh = _meshes[key] as Mesh
	instance.material_override = _get_material()
	return instance


static func _get_material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.roughness = 0.85
	return _material


## Merges ellipsoids [centre, size, rotation, colour] into one smooth mesh.
static func _merge(blobs: Array) -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var colors: PackedColorArray = PackedColorArray()
	var indices: PackedInt32Array = PackedInt32Array()
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = SEGMENTS
	ball.rings = RINGS
	var arrays: Array = ball.get_mesh_arrays()
	var ball_verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var ball_indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for blob: Array in blobs:
		var size: Vector3 = blob[1]
		var turn: Vector3 = blob[2]
		var basis: Basis = Basis.from_euler(turn * (PI / 180.0))
		var start: int = verts.size()
		for v: Vector3 in ball_verts:
			verts.append(basis * (v * size) + (blob[0] as Vector3))
			normals.append((basis * (v / size)).normalized())
			colors.append(blob[3] as Color)
		for index: int in ball_indices:
			indices.append(start + index)
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_COLOR] = colors
	out[Mesh.ARRAY_INDEX] = indices
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return mesh
