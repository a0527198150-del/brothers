class_name TowRope
extends Node3D
## A tow line from the stern of one boat to the bow of another: slack until it is stretched, then pulls both.
## Pull gently: a jerk (or full power against a heavy boat) stretches it past its limit and it parts; then tie on
## again. [signal strain_changed] drives the HUD.

signal attached(tug: Boat, towed: Node3D)
signal strain_changed(strain: float)
## Too much strain: the line parted (nobody stands near it).
signal parted
signal released

const DRAG: float = 1200.0
const MIN_LENGTH_M: float = 7.0
const SEGMENTS: int = 12

@export var length_m: float = 12.0
## Force (N) per metre of stretch, and the force at which it parts.
@export var stiffness: float = 5200.0
@export var break_force: float = 26000.0
@export var break_after_s: float = 1.1

var tug: Boat = null
var towed: Node3D = null
var strain: float = 0.0
var _over_s: float = 0.0
var _mesh: ImmediateMesh = null
var _view: MeshInstance3D = null
var _towed_point: Vector3 = Vector3.ZERO


## Ties [param tug] to [param towed] (a Boat or any RigidBody3D). The rope is put under the tug's parent.
static func tie(new_tug: Boat, new_towed: Node3D, rope_length: float = 12.0) -> TowRope:
	var rope: TowRope = TowRope.new()
	rope.name = "TowRope"
	rope.tug = new_tug
	rope.towed = new_towed
	rope.length_m = maxf(MIN_LENGTH_M, rope_length)
	new_tug.get_parent().add_child(rope)
	return rope


func _ready() -> void:
	_mesh = ImmediateMesh.new()
	_view = MeshInstance3D.new()
	_view.mesh = _mesh
	_view.top_level = true
	_view.material_override = SpecialMaterials.get_material(&"rope")
	_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_view)
	tug.tow_rope = self
	tug.set_simple(false)
	var other: Boat = towed as Boat
	if other != null:
		other.tow_rope = self
		other.set_simple(false)
		if other.mooring != null:
			other.unmoor()
		_towed_point = Vector3(0.0, BoatHull.rim_y(other.spec, 0.95) * 0.7, other.spec.length_m * 0.46)
		# A heavier boat needs a stronger line.
		break_force = maxf(break_force, other.mass * 1.9)
		stiffness = maxf(stiffness, other.mass * 0.7)
	tug.audio.play(&"creak")
	attached.emit(tug, towed)


func _exit_tree() -> void:
	if is_instance_valid(tug) and tug.tow_rope == self:
		tug.tow_rope = null
	var other: Boat = towed as Boat if is_instance_valid(towed) else null
	if other != null and other.tow_rope == self:
		other.tow_rope = null


func get_tug_point() -> Vector3:
	return tug.to_global(Vector3(0.0, tug.spec.freeboard_m + 0.1, -tug.spec.length_m * 0.42))


func get_towed_point() -> Vector3:
	return towed.to_global(_towed_point)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(tug) or not is_instance_valid(towed):
		queue_free()
		return
	var a: Vector3 = get_tug_point()
	var b: Vector3 = get_towed_point()
	var d: Vector3 = b - a
	var dist: float = d.length()
	var stretch: float = dist - length_m
	var force: float = 0.0
	if stretch > 0.0:
		var dir: Vector3 = d / dist
		var va: Vector3 = tug.linear_velocity
		var body: RigidBody3D = towed as RigidBody3D
		var vb: Vector3 = body.linear_velocity if body != null else Vector3.ZERO
		force = maxf(0.0, stretch * stiffness + (vb - va).dot(dir) * DRAG * maxf(1.0, stiffness / 5200.0))
		var pull: Vector3 = dir * force
		pull.y *= 0.3
		tug.apply_force(pull, a - tug.global_position)
		if body != null:
			body.apply_force(-pull, b - body.global_position)
	var now: float = clampf(force / break_force, 0.0, 1.2)
	if absf(now - strain) > 0.01:
		strain = now
		strain_changed.emit(strain)
	_over_s = _over_s + delta if strain >= 1.0 else maxf(0.0, _over_s - delta)
	if _over_s > break_after_s:
		tug.audio.play(&"clank", 1.4)
		parted.emit()
		queue_free()
		return
	_mesh.clear_surfaces()
	_view.global_transform = Transform3D.IDENTITY
	RopeDrawing.draw(_mesh, a, b, clampf(-stretch * 0.35, 0.05, 2.5), 0.03, SEGMENTS)


## Casts off.
func release() -> void:
	released.emit()
	queue_free()
