class_name BarrierGate
extends Node3D
## A road barrier: a post with a red-and-white arm that comes down across the road, two blinking red lights and a bell.
## Used by the opening bridge; made for the level crossings too:
##     var g := BarrierGate.new(); g.arm_length = 7.0; g.position = ...; g.rotation.y = ...; add_child(g); g.set_closed(true)
## The node's -Z looks at the cars that wait; the arm reaches along +X (with [member mirrored] along -X). It only blocks
## bodies while it is down.

signal arm_down
signal arm_up

const ARM_Y: float = 1.05
const UP_ANGLE: float = 1.45
const MOVE_S: float = 3.2
const BLINK_S: float = 0.5
const BELL_PATH: String = "res://audio/sfx/bridge_bell.wav"
const STRIPE_M: float = 0.7
const BODY_THICKNESS_M: float = 0.18

@export var arm_length: float = 7.0
## Only one gate of a group needs to ring.
@export var has_bell: bool = true
@export var mirrored: bool = false

var closed: bool = false
var _arm: Node3D
var _lift: float = 1.0
var _time: float = 0.0
var _lights: Array[MeshInstance3D] = []
var _bell: AudioStreamPlayer3D = null
var _shape: CollisionShape3D

static var _post_mesh: ArrayMesh = null
static var _light_on: Material = null


func _ready() -> void:
	var post: MeshInstance3D = MeshInstance3D.new()
	post.name = "Post"
	post.mesh = _post()
	add_child(post)
	_arm = Node3D.new()
	_arm.name = "Arm"
	_arm.position = Vector3(0.0, ARM_Y, -0.2)
	add_child(_arm)
	var am: MeshInstance3D = MeshInstance3D.new()
	am.name = "ArmMesh"
	am.mesh = _arm_mesh()
	_arm.add_child(am)
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = Constants.PHYSICS_LAYER_WORLD
	body.collision_mask = 0
	_shape = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(arm_length, 0.5, BODY_THICKNESS_M)
	_shape.shape = box
	_shape.position = Vector3(_side() * arm_length * 0.5, ARM_Y - 0.1, -0.2)
	_shape.disabled = true
	body.add_child(_shape)
	add_child(body)
	for side: float in [-1.0, 1.0]:
		var lamp: MeshInstance3D = MeshInstance3D.new()
		var s: SphereMesh = SphereMesh.new()
		s.radius = 0.11
		s.height = 0.22
		s.radial_segments = 10
		s.rings = 5
		lamp.mesh = s
		lamp.material_override = _red()
		lamp.position = Vector3(0.24 * side, 2.32, -0.14)
		lamp.visible = false
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(lamp)
		_lights.append(lamp)
	if has_bell:
		_bell = AudioStreamPlayer3D.new()
		_bell.name = "Bell"
		_bell.stream = load(BELL_PATH) as AudioStream
		_bell.bus = &"SFX"
		_bell.unit_size = 14.0
		_bell.max_distance = 220.0
		_bell.position = Vector3(0.0, 2.6, 0.0)
		add_child(_bell)
	_apply()


## Lowers or raises the arm; lights and bell run while it is closed (and until the arm is up again).
func set_closed(value: bool, at_once: bool = false) -> void:
	closed = value
	if at_once:
		_lift = 0.0 if value else 1.0
		_apply()
	if value and _bell != null and _bell.is_inside_tree() and not _bell.playing:
		_bell.play()


## The arm is all the way down.
func is_down() -> bool:
	return _lift <= 0.0


func _process(delta: float) -> void:
	if not closed and _lift >= 1.0:
		return
	_time += delta
	var before: float = _lift
	_lift = move_toward(_lift, 0.0 if closed else 1.0, delta / MOVE_S)
	if _lift != before:
		_apply()
		if _lift == 0.0:
			arm_down.emit()
		elif _lift == 1.0:
			arm_up.emit()
			if _bell != null:
				_bell.stop()
	var on: bool = fposmod(_time, BLINK_S * 2.0) < BLINK_S
	_lights[0].visible = on and _lift < 1.0
	_lights[1].visible = not on and _lift < 1.0


func _side() -> float:
	return -1.0 if mirrored else 1.0


func _apply() -> void:
	_arm.rotation.z = _side() * UP_ANGLE * smoothstep(0.0, 1.0, _lift)
	# The body may only change outside the physics step.
	_shape.set_deferred(&"disabled", _lift > 0.35)


static func _red() -> Material:
	if _light_on == null:
		_light_on = WorldMaterials.make_glow(Color(1.0, 0.1, 0.05), Color(1.0, 0.1, 0.05), 3.0, 4.0)
	return _light_on


static func _post() -> ArrayMesh:
	if _post_mesh != null:
		return _post_mesh
	var before: bool = WorldMeshBuilder.capture
	WorldMeshBuilder.capture = false
	var mb: WorldMeshBuilder = WorldMeshBuilder.new()
	mb.add_box(&"concrete_light", Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 0.0)), Vector3(0.6, 0.2, 0.6))
	mb.add_box(&"steel_grey", Transform3D(Basis.IDENTITY, Vector3(0.0, 0.7, 0.0)), Vector3(0.36, 1.05, 0.32))
	mb.add_cylinder(&"steel_grey", Vector3(0.0, 1.2, 0.0), 0.06, 0.06, 1.45, 8)
	mb.add_box(&"signal_housing", Transform3D(Basis.IDENTITY, Vector3(0.0, 2.32, -0.02)), Vector3(0.82, 0.34, 0.1))
	mb.add_cylinder(&"brass", Vector3(0.0, 2.62, 0.0), 0.14, 0.05, 0.12, 10)
	for s: float in [-1.0, 1.0]:
		mb.add_box(&"barrier_white" if s > 0.0 else &"steel_red", Transform3D(Basis(Vector3.BACK, 0.75 * s), Vector3(0.0, 1.85, -0.09)), Vector3(0.95, 0.14, 0.03))
	WorldMeshBuilder.capture = before
	_post_mesh = KitMesh.merge(mb)
	return _post_mesh


func _arm_mesh() -> ArrayMesh:
	var before: bool = WorldMeshBuilder.capture
	WorldMeshBuilder.capture = false
	var mb: WorldMeshBuilder = WorldMeshBuilder.new()
	var n: int = maxi(1, roundi(arm_length / STRIPE_M))
	var w: float = arm_length / float(n)
	for k: int in n:
		var key: StringName = &"steel_red" if k % 2 == 0 else &"barrier_white"
		mb.add_box(key, Transform3D(Basis.IDENTITY, Vector3(_side() * w * (float(k) + 0.5), 0.0, 0.0)), Vector3(w, lerpf(0.2, 0.12, float(k) / float(n)), 0.06))
	mb.add_box(&"metal_dark", Transform3D(Basis.IDENTITY, Vector3(-0.38 * _side(), 0.0, 0.0)), Vector3(0.6, 0.32, 0.12))
	WorldMeshBuilder.capture = before
	return KitMesh.merge(mb)


## Frees the shared meshes and materials (end of the game, tests).
static func clear_cache() -> void:
	_post_mesh = null
	_light_on = null
