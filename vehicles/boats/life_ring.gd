class_name LifeRing
extends Node3D
## The life ring on its line: thrown from a boat in an arc, floats, and a swimmer within reach takes it; then it is
## pulled in with him. A miss is hauled back after a few seconds and can be thrown again.

signal landed(at: Vector3)
signal caught(swimmer: Swimmer)
signal stowed

const GRAVITY: float = 9.8
const FLOAT_S: float = 5.0
const HAUL_SPEED: float = 6.0
const LINE_SEGMENTS: int = 8
const SAG_M: float = 0.7

var boat: Boat = null
var swimmer: Swimmer = null
var in_air: bool = false
var _velocity: Vector3 = Vector3.ZERO
var _float_s: float = 0.0
var _hauling: bool = false
var _line: MeshInstance3D = null


## Throws a ring from [param from_boat] to the water at [param target]. Add nothing yourself: it is put under the
## boat's parent.
static func throw_from(from_boat: Boat, target: Vector3) -> LifeRing:
	var ring: LifeRing = LifeRing.new()
	ring.name = "LifeRing"
	ring.boat = from_boat
	from_boat.get_parent().add_child(ring)
	var side: float = signf(from_boat.to_local(target).x)
	ring.global_position = from_boat.to_global(Vector3(side * 0.6, from_boat.spec.deck_y + 1.4, -from_boat.spec.length_m * 0.1))
	var to: Vector3 = target - ring.global_position
	var flat: Vector3 = Vector3(to.x, 0.0, to.z)
	var time: float = clampf(flat.length() / 11.0, 0.45, 1.6)
	ring._velocity = flat / time + Vector3.UP * (to.y / time + 0.5 * GRAVITY * time)
	ring.in_air = true
	from_boat.audio.play(&"small_splash", 1.5, 0.2)
	return ring


func _ready() -> void:
	var kit: SpecialMeshKit = SpecialMeshKit.new()
	BoatBuilder._life_ring(kit, Vector3.ZERO, Basis(Vector3.RIGHT, PI * 0.5), 0.33)
	add_child(SpecialMaterials.commit(kit, "Ring"))
	_line = MeshInstance3D.new()
	_line.name = "Line"
	_line.top_level = true
	_line.mesh = ImmediateMesh.new()
	_line.material_override = SpecialMaterials.get_material(&"rope")
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_line)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(boat):
		queue_free()
		return
	if in_air:
		_velocity.y -= GRAVITY * delta
		global_position += _velocity * delta
		rotation.y += delta * 5.0
		var level: float = WaterProbe.get_height(global_position.x, global_position.z)
		if global_position.y <= level:
			in_air = false
			global_position.y = level
			_float_s = 0.0
			boat.audio.play(&"small_splash")
			landed.emit(global_position)
			_offer()
	elif swimmer == null:
		_float_s += delta
		_offer()
		if _float_s > FLOAT_S:
			_hauling = true
		if _hauling:
			var home: Vector3 = boat.to_global(Vector3(0.0, boat.spec.deck_y, -boat.spec.length_m * 0.1))
			global_position = global_position.move_toward(home, HAUL_SPEED * delta)
			if global_position.distance_to(home) < 1.6:
				stow()
				return
		global_position.y = WaterProbe.get_height(global_position.x, global_position.z)
	_draw_line()


func _offer() -> void:
	for node: Node in get_tree().get_nodes_in_group(Swimmer.GROUP):
		var s: Swimmer = node as Swimmer
		if s != null and s.can_reach(global_position) and s.grab(self):
			swimmer = s
			_hauling = false
			caught.emit(s)
			return


## Back on its hook.
func stow() -> void:
	stowed.emit()
	queue_free()


func _draw_line() -> void:
	var mesh: ImmediateMesh = _line.mesh as ImmediateMesh
	mesh.clear_surfaces()
	var a: Vector3 = boat.to_global(Vector3(0.0, boat.spec.deck_y + 0.9, -boat.spec.length_m * 0.1))
	RopeDrawing.draw(mesh, a, global_position, SAG_M, 0.012, LINE_SEGMENTS)
	_line.global_transform = Transform3D.IDENTITY
