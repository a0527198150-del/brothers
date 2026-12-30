class_name TrafficLight
extends Node3D
## Hanging American traffic light for a 4-way intersection: two corner masts, a span wire across the
## intersection and four signal heads hanging in the middle (one per approach). Two phases (X axis /
## Z axis) cycle green -> yellow -> all red. Cars ask is_go(axis); pedestrians ask can_cross(axis).

signal phase_changed(axis_x_state: int, axis_z_state: int)

enum LightState { GREEN, YELLOW, RED }

const GREEN_S: float = 9.0
const YELLOW_S: float = 2.5
const ALL_RED_S: float = 1.5
const WIRE_HEIGHT: float = 7.4
const HEAD_DROP: float = 1.25
const LAMP_ON_ENERGY: float = 5.0
const LAMP_RADIUS: float = 0.13
const LAMP_COLORS: Array[Color] = [Color(0.1, 1.0, 0.35), Color(1.0, 0.65, 0.05), Color(1.0, 0.08, 0.04)]

var half_road: float = 6.0
var _phase: int = 0  # 0 X green, 1 X yellow, 2 all red, 3 Z green, 4 Z yellow, 5 all red
var _timer: float = GREEN_S
var _lamp_mats: Array = [[], []]  # [axis][LightState] -> ShaderMaterial


## When true the light keeps its phase (tests, cut-scenes).
var hold_phase: bool = false


func _ready() -> void:
	_build()
	_apply()


## When true the light keeps its phase (tests, cut-scenes).
var hold_phase: bool = false
## True while the light is broken (see set_out_of_order()).
var out_of_order: bool = false
var _out_lit: bool = false
var _out_directed: bool = false


func _process(delta: float) -> void:
	if hold_phase:
		return
	_timer -= delta
	if _timer <= 0.0:
		_phase = (_phase + 1) % 6
		_timer = _phase_length(_phase)
		_apply()


## State of the lights that face traffic moving along [param axis] (StreetKit.AXIS_X / AXIS_Z).
func get_state(axis: int) -> int:
	var x_state: int = LightState.RED
	var z_state: int = LightState.RED
	match _phase:
		0:
			x_state = LightState.GREEN
		1:
			x_state = LightState.YELLOW
		3:
			z_state = LightState.GREEN
		4:
			z_state = LightState.YELLOW
	return x_state if axis == StreetKit.AXIS_X else z_state


## Out of order (dispatch call "broken light"): the yellow lamps blink ([param lit]) and every approach has to stop,
## unless an officer directs the traffic by hand ([param directed]): then the two streets take turns.
func set_out_of_order(lit: bool, directed: bool) -> void:
	out_of_order = true
	_out_lit = lit
	_out_directed = directed
	hold_phase = not directed
	if not directed:
		_phase = 2
	_apply()


## Works again (green for the X street first).
func repair() -> void:
	out_of_order = false
	force_phase(0)


## Jumps to [param phase] (0 X green, 1 X yellow, 2 all red, 3 Z green, 4 Z yellow, 5 all red).
## [param hold] keeps it there until hold_phase is cleared.
func force_phase(phase: int, hold: bool = false) -> void:
	_phase = clampi(phase, 0, 5)
	_timer = _phase_length(_phase)
	hold_phase = hold
	if is_inside_tree():
		_apply()


## True while the light only blinks yellow (side streets late at night): the smaller street stops, then goes.
func is_flashing() -> bool:
	return false


## The bigger street of the junction (it keeps driving while the light only blinks).
func get_main_axis() -> int:
	return StreetKit.AXIS_X


func is_go(axis: int) -> bool:
	return get_state(axis) == LightState.GREEN


## Pedestrians may cross the street that runs along [param street_axis] while its cars have red
## (and the other street has green, so nobody turns into them).
func can_cross(street_axis: int) -> bool:
	var other: int = StreetKit.AXIS_Z if street_axis == StreetKit.AXIS_X else StreetKit.AXIS_X
	return get_state(street_axis) == LightState.RED and get_state(other) == LightState.GREEN and _timer > 3.0


func _phase_length(p: int) -> float:
	match p:
		0, 3:
			return GREEN_S
		1, 4:
			return YELLOW_S
	return ALL_RED_S


func _apply() -> void:
	for axis: int in 2:
		var st: int = get_state(axis)
		for k: int in 3:
			var m: ShaderMaterial = _lamp_mats[axis][k]
			var on: float = LAMP_ON_ENERGY if k == st else 0.0
			if out_of_order:
				on = LAMP_ON_ENERGY if k == LightState.YELLOW and _out_lit else 0.0
			m.set_shader_parameter(&"day_energy", on)
			m.set_shader_parameter(&"night_energy", on)
	phase_changed.emit(get_state(StreetKit.AXIS_X), get_state(StreetKit.AXIS_Z))


func _build() -> void:
	var mb: WorldMeshBuilder = WorldMeshBuilder.new()
	var corner: float = half_road + 0.7
	var mast_a: Vector3 = Vector3(-corner, 0.0, -corner)
	var mast_b: Vector3 = Vector3(corner, 0.0, corner)
	for m: Vector3 in [mast_a, mast_b]:
		mb.add_cylinder(&"lamp_pole", m, 0.2, 0.2, 0.4, 8)
		mb.add_cylinder(&"lamp_pole", m + Vector3(0.0, 0.4, 0.0), 0.14, 0.11, WIRE_HEIGHT + 0.4, 8)
	# Span wire with a little sag, made of short segments.
	var segs: int = 8
	var top_a: Vector3 = mast_a + Vector3(0.0, WIRE_HEIGHT, 0.0)
	var top_b: Vector3 = mast_b + Vector3(0.0, WIRE_HEIGHT, 0.0)
	for k: int in segs:
		var t0: float = float(k) / float(segs)
		var t1: float = float(k + 1) / float(segs)
		var p0: Vector3 = top_a.lerp(top_b, t0) - Vector3(0.0, 0.5 * sin(PI * t0), 0.0)
		var p1: Vector3 = top_a.lerp(top_b, t1) - Vector3(0.0, 0.5 * sin(PI * t1), 0.0)
		var dir: Vector3 = p1 - p0
		var rot: Basis = Basis.looking_at(dir.normalized(), Vector3.UP)
		mb.add_box(&"wire", Transform3D(rot, (p0 + p1) * 0.5), Vector3(0.03, 0.03, dir.length()))
	var center: Vector3 = Vector3(0.0, WIRE_HEIGHT - 0.5, 0.0)
	mb.add_box(&"wire", Transform3D(Basis.IDENTITY, center - Vector3(0.0, 0.2, 0.0)), Vector3(0.04, 0.4, 0.04))
	# Lamp meshes: one builder per (axis, colour) so each group switches with one material.
	var lamp_builders: Array = [[], []]
	for axis: int in 2:
		var axis_builders: Array = lamp_builders[axis]
		var axis_mats: Array = _lamp_mats[axis]
		for k: int in 3:
			axis_builders.append(WorldMeshBuilder.new())
			var mat: ShaderMaterial = WorldMaterials.make_glow(LAMP_COLORS[k] * 0.25, LAMP_COLORS[k], 0.0, 0.0)
			axis_mats.append(mat)
	# Four heads: facing +X, -X (cars on the X street) and +Z, -Z (cars on the Z street).
	var facings: Array[Vector3] = [Vector3(-1, 0, 0), Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 0, 1)]
	for fi: int in facings.size():
		var face: Vector3 = facings[fi]
		var axis: int = StreetKit.AXIS_X if absf(face.x) > 0.5 else StreetKit.AXIS_Z
		var head_rot: Basis = Basis.looking_at(-face, Vector3.UP)
		var head_center: Vector3 = center - Vector3(0.0, HEAD_DROP * 0.5 + 0.35, 0.0) + face * 0.22
		mb.add_box(&"signal_housing", Transform3D(head_rot, head_center), Vector3(0.42, HEAD_DROP, 0.3))
		for k: int in 3:
			# Order top to bottom: red, yellow, green.
			var slot: int = 2 - k
			var lamp_pos: Vector3 = head_center + Vector3(0.0, 0.38 - float(k) * 0.38, 0.0) + face * 0.155
			var lb: WorldMeshBuilder = lamp_builders[axis][slot]
			lb.add_cylinder(&"wire", lamp_pos, LAMP_RADIUS, LAMP_RADIUS, 0.02, 10, _facing_basis(face))
			# Visor above each lamp.
			mb.add_box(&"signal_housing", Transform3D(head_rot, lamp_pos + Vector3(0.0, LAMP_RADIUS + 0.02, 0.0) + face * 0.1),
					Vector3(0.3, 0.025, 0.22))
	add_child(mb.commit_instance("Structure"))
	for axis: int in 2:
		for k: int in 3:
			var lb2: WorldMeshBuilder = lamp_builders[axis][k]
			if lb2.is_empty():
				continue
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.name = "Lamps_%d_%d" % [axis, k]
			mi.mesh = lb2.commit()
			mi.material_override = _lamp_mats[axis][k]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)


## Basis whose +Y points along [param face] (so a cylinder's cap looks toward the traffic).
func _facing_basis(face: Vector3) -> Basis:
	var y: Vector3 = face.normalized()
	var x: Vector3 = Vector3.UP.cross(y).normalized()
	var z: Vector3 = x.cross(y).normalized()
	return Basis(x, y, z)
