class_name LevelCrossing
extends Node3D
## A level crossing: two barrier arms, red wig-wag lights, bell, white crossbucks, paved strip between the rails.
## Local +Z = along the ROAD (the track crosses along X). Closes about ten seconds before the train arrives, opens
## after the last car.
## For traffic: [method is_closed]; or use it like a TrafficLight ([method is_go], [method get_state], signal
## phase_changed); [method get_stop_points] gives where the cars wait. Group "level_crossings".

signal closed(crossing: LevelCrossing)
signal opened(crossing: LevelCrossing)
## Same meaning as TrafficLight.phase_changed (both axes get the road's state).
signal phase_changed(axis_x_state: int, axis_z_state: int)

const GROUP: StringName = &"level_crossings"
const ARM_S: float = 3.0
const BLINK_HZ: float = 1.1
const VIEW_M: float = 220.0

@export var crossing_id: StringName = &"crossing"
@export var half_road: float = 7.0
@export var half_track: float = 2.6
@export var angle_to_track: float = 0.0

var s: float = 0.0
var is_down: bool = false
## A mission or a policeman holds the traffic (side mission: runaway wagon).
var held_closed: bool = false
var audio: SpecialAudio = null
var _arms: Array[Node3D] = []
var _arm_bodies: Array[CollisionShape3D] = []
var _lamps: Array[StandardMaterial3D] = []
var _open_ratio: float = 1.0
var _t: float = 0.0


func _ready() -> void:
	add_to_group(GROUP)
	audio = SpecialAudio.new()
	add_child(audio)
	audio.add_sound(&"bell", "crossing_bell", Constants.BUS_SFX, 14.0, 240.0, -3.0)
	for i: int in 2:
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.albedo_color = Color(0.25, 0.02, 0.02)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.06, 0.03)
		m.emission_energy_multiplier = 0.0
		_lamps.append(m)
	var kit: SpecialMeshKit = SpecialMeshKit.new()
	# Timber panels between and beside the rails, stop lines, "X" marks.
	for x: float in [-1.35, 0.0, 1.35]:
		kit.add_box(&"wood_plank", Vector3(1.15 if x == 0.0 else 0.9, 0.42, half_road * 2.0), Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.0, 0.2, x)))
	for side: float in [-1.0, 1.0]:
		kit.add_box(&"paint_white", Vector3(half_road - 0.4, 0.02, 0.45), Transform3D(Basis.IDENTITY, Vector3(side * half_road * 0.5, 0.02, side * (half_track + 3.4))))
		# Ramps up to the rail height.
		kit.add_panel(&"concrete_dark", Vector3(-half_road, 0.0, side * 4.6), Vector3(half_road, 0.0, side * 4.6), Vector3(half_road, 0.41, side * 1.8), Vector3(-half_road, 0.41, side * 1.8), Vector3.UP)
	add_child(SpecialMaterials.commit(kit, "Paving", false))
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = Constants.PHYSICS_LAYER_WORLD
	body.collision_mask = 0
	add_child(body)
	# Drivable hump: two sloped boxes and the flat top.
	BoatHull.add_box(body, Vector3(0.0, 0.2, 0.0), Vector3(half_road * 2.0, 0.42, 3.7), "Top")
	for side: float in [-1.0, 1.0]:
		var ramp: CollisionShape3D = BoatHull.add_box(body, Vector3(0.0, 0.2 - 0.1, side * 3.2), Vector3(half_road * 2.0, 0.2, 2.95), "Ramp")
		ramp.rotation.x = side * atan2(0.41, 2.8)
	for side: float in [-1.0, 1.0]:
		_post(side, body)


## Mast with crossbuck, lamps, and the barrier arm on the right side of its approach.
func _post(side: float, body: StaticBody3D) -> void:
	var at: Vector3 = Vector3(side * (half_road + 0.7), 0.0, side * (half_track + 1.9))
	var root: Node3D = Node3D.new()
	root.name = "Post%s" % ("A" if side > 0.0 else "B")
	root.position = at
	# Faces the cars that come toward the track.
	root.rotation.y = 0.0 if side > 0.0 else PI
	add_child(root)
	var kit: SpecialMeshKit = SpecialMeshKit.new()
	kit.add_cylinder(&"steel", 0.08, 4.2, Transform3D(Basis.IDENTITY, Vector3(0.0, 2.1, 0.0)), 10)
	kit.add_box(&"concrete", Vector3(0.7, 0.3, 0.7), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.15, 0.0)))
	for a: float in [0.62, -0.62]:
		kit.add_box(&"warn_white", Vector3(1.5, 0.2, 0.03), Transform3D(Basis(Vector3.BACK, a), Vector3(0.0, 3.75, 0.1 + a * 0.02)))
		kit.add_box(&"warn_red", Vector3(1.56, 0.06, 0.028), Transform3D(Basis(Vector3.BACK, a), Vector3(0.0, 3.75, 0.1 + a * 0.02)))
	kit.add_box(&"steel_dark", Vector3(1.1, 0.09, 0.09), Transform3D(Basis.IDENTITY, Vector3(0.0, 2.75, 0.05)))
	kit.add_box(&"steel_dark", Vector3(0.45, 0.9, 0.45), Transform3D(Basis.IDENTITY, Vector3(0.0, 1.0, -0.4)))
	for x: float in [-0.42, 0.42]:
		kit.add_cylinder(&"steel_dark", 0.2, 0.06, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x, 2.75, 0.1)), 14)
	root.add_child(SpecialMaterials.commit(kit, "Mast"))
	for i: int in 2:
		var lamp: MeshInstance3D = MeshInstance3D.new()
		var disc: CylinderMesh = CylinderMesh.new()
		disc.top_radius = 0.14
		disc.bottom_radius = 0.14
		disc.height = 0.05
		disc.radial_segments = 14
		lamp.mesh = disc
		lamp.rotation.x = PI * 0.5
		lamp.position = Vector3(-0.42 if i == 0 else 0.42, 2.75, 0.15)
		lamp.material_override = _lamps[i]
		root.add_child(lamp)
	# Arm: pivots up; reaches over its half of the road.
	var arm: Node3D = Node3D.new()
	arm.name = "Arm"
	arm.position = Vector3(0.0, 1.05, -0.4)
	root.add_child(arm)
	var arm_kit: SpecialMeshKit = SpecialMeshKit.new()
	var reach: float = half_road + 0.4
	# The post stands on the right of its approach, the road is on its local -X side.
	for i: int in 8:
		var w: float = reach / 8.0
		arm_kit.add_box(&"warn_red" if i % 2 == 0 else &"warn_white", Vector3(w, 0.13, 0.05), Transform3D(Basis.IDENTITY, Vector3(-w * (float(i) + 0.5) - 0.2, 0.0, 0.0)))
	arm_kit.add_box(&"steel_dark", Vector3(0.7, 0.3, 0.14), Transform3D(Basis.IDENTITY, Vector3(0.35, 0.0, 0.0)))
	for x: float in [reach * 0.4, reach * 0.95]:
		arm_kit.add_cylinder(&"nav_red", 0.06, 0.1, Transform3D(Basis.IDENTITY, Vector3(-x, 0.12, 0.0)), 8)
	arm.add_child(SpecialMaterials.commit(arm_kit, "Boom"))
	_arms.append(arm)
	var toward: float = -side
	var shape: CollisionShape3D = BoatHull.add_box(body, at + Vector3(toward * (reach * 0.5 + 0.2), 0.95, -side * 0.4), Vector3(reach, 0.9, 0.12), "ArmShape")
	shape.disabled = true
	_arm_bodies.append(shape)


func is_closed() -> bool:
	return is_down or held_closed


## TrafficLight-like: may a car on [param _axis] go?
func is_go(_axis: int) -> bool:
	return not is_closed()


func get_state(_axis: int) -> int:
	return TrafficLight.LightState.RED if is_closed() else TrafficLight.LightState.GREEN


## Where cars wait (world transforms, +Z = driving direction toward the track), one per approach.
func get_stop_points() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for side: float in [-1.0, 1.0]:
		var basis: Basis = global_basis * Basis(Vector3.UP, 0.0 if side < 0.0 else PI)
		out.append(Transform3D(basis, to_global(Vector3(side * half_road * 0.5, 0.0, side * (half_track + 3.8)))))
	return out


## True when a car at [param at] driving along [param heading] must wait here now.
func blocks(at: Vector3, heading: Vector3) -> bool:
	if not is_closed():
		return false
	var p: Vector3 = to_local(at)
	var h: Vector3 = global_basis.inverse() * heading
	return absf(p.x) < half_road + 1.0 and p.z * h.z < 0.0 and absf(p.z) > half_track and absf(p.z) < 40.0


func set_down(down: bool) -> void:
	if down == is_down:
		return
	var before: bool = is_closed()
	is_down = down
	_report(before)


## A policeman (or a mission) stops the traffic here, with or without a train.
func hold(on: bool) -> void:
	var before: bool = is_closed()
	held_closed = on
	_report(before)


func _report(before: bool) -> void:
	if before == is_closed():
		return
	if is_closed():
		closed.emit(self)
	else:
		opened.emit(self)
	phase_changed.emit(get_state(0), get_state(1))


func _process(delta: float) -> void:
	var target: float = 0.0 if is_closed() else 1.0
	if _open_ratio != target:
		_open_ratio = move_toward(_open_ratio, target, delta / ARM_S)
		for arm: Node3D in _arms:
			arm.rotation.z = lerpf(0.0, -PI * 0.46, smoothstep(0.0, 1.0, _open_ratio))
		for shape: CollisionShape3D in _arm_bodies:
			shape.disabled = _open_ratio > 0.35
	audio.set_loop(&"bell", 0.9 if is_closed() else 0.0)
	if is_closed():
		_t += delta
		var first: bool = fposmod(_t * BLINK_HZ, 1.0) < 0.5
		_lamps[0].emission_energy_multiplier = 5.0 if first else 0.0
		_lamps[1].emission_energy_multiplier = 0.0 if first else 5.0
	elif _t > 0.0:
		_t = 0.0
		_lamps[0].emission_energy_multiplier = 0.0
		_lamps[1].emission_energy_multiplier = 0.0
