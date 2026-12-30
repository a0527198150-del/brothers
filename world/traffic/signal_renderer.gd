class_name SignalRenderer
extends Node3D
## Draws the traffic lights of the junctions near the camera: masts, span wire and four hanging heads as one mesh per
## junction (shared by junctions of the same widths), and every burning lamp of all of them as one MultiMesh.

const REFRESH_S: float = 0.5
const MAX_JUNCTIONS: int = 12
const HEADS: int = 4
const LAMP_R: float = 0.135
const WIRE_HEIGHT: float = 7.4
const HEAD_Y: float = 5.95
const LAMP_STEP: float = 0.38
const LAMP_COLORS: Array[Color] = [Color(0.12, 1.0, 0.4), Color(1.0, 0.62, 0.06), Color(1.0, 0.1, 0.05)]
const SHADER: String = "shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	ALBEDO = COLOR.rgb * mix(2.6, 1.1, smoothstep(0.0, 1.0, d));
}"

var lights: Array[CitySignal] = []
## Lights are drawn up to this distance (m).
var view_m: float = 95.0

static var _meshes: Dictionary[Vector2i, ArrayMesh] = {}

var _slots: Array[MeshInstance3D] = []
var _shown: Array[CitySignal] = []
var _lamps: MultiMesh = null
var _timer: float = 0.0
var _states: PackedInt32Array = PackedInt32Array()


func _ready() -> void:
	_lamps = MultiMesh.new()
	_lamps.transform_format = MultiMesh.TRANSFORM_3D
	_lamps.use_colors = true
	var quad: CylinderMesh = CylinderMesh.new()
	quad.top_radius = LAMP_R
	quad.bottom_radius = LAMP_R
	quad.height = 0.02
	quad.radial_segments = 12
	quad.rings = 0
	_lamps.mesh = quad
	_lamps.instance_count = MAX_JUNCTIONS * HEADS
	_lamps.visible_instance_count = 0
	_lamps.custom_aabb = AABB(Vector3(-20000.0, -200.0, -20000.0), Vector3(40000.0, 1000.0, 40000.0))
	var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mi.name = "Lamps"
	mi.multimesh = _lamps
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = SHADER
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Frees the shared meshes (end of the game, tests).
static func clear_cache() -> void:
	_meshes.clear()


func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = REFRESH_S
		_choose()
	_update_lamps()


## Picks the junctions near the camera.
func _choose() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	refresh_at(cam.global_position)


## Shows the junctions within view_m of [param eye].
func refresh_at(eye: Vector3) -> void:
	var near: Array[CitySignal] = []
	for l: CitySignal in lights:
		if l.position.distance_to(eye) < view_m:
			near.append(l)
	near.sort_custom(func(a: CitySignal, b: CitySignal) -> bool: return a.position.distance_squared_to(eye) < b.position.distance_squared_to(eye))
	if near.size() > MAX_JUNCTIONS:
		near.resize(MAX_JUNCTIONS)
	if near == _shown:
		return
	_shown = near
	_states.clear()
	for k: int in maxi(_slots.size(), near.size()):
		if k >= _slots.size():
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.name = "Signal_%d" % k
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			_slots.append(mi)
		_slots[k].visible = k < near.size()
		if k < near.size():
			_slots[k].mesh = mesh_for(near[k].half)
			_slots[k].transform = near[k].transform


## Junctions drawn now.
func get_shown() -> Array[CitySignal]:
	return _shown


func _update_lamps() -> void:
	var now: PackedInt32Array = PackedInt32Array()
	var blink_on: bool = fposmod(CitySignal.clock_s, 1.0) < 0.5
	for l: CitySignal in _shown:
		if l.is_flashing():
			var v: int = TrafficLight.LightState.YELLOW if blink_on else -1
			now.append_array(PackedInt32Array([v, v]))
		else:
			now.append_array(PackedInt32Array([l.get_state(StreetKit.AXIS_X), l.get_state(StreetKit.AXIS_Z)]))
	if now == _states:
		return
	_states = now
	var n: int = 0
	for k: int in _shown.size():
		for h: int in HEADS:
			var state: int = now[k * 2 + (0 if h < 2 else 1)]
			if state < 0:
				continue
			_lamps.set_instance_transform(n, _shown[k].transform * lamp_transform(h, state))
			_lamps.set_instance_color(n, LAMP_COLORS[state])
			n += 1
	_lamps.visible_instance_count = n


static func _face(h: int) -> Vector3:
	return [Vector3(-1, 0, 0), Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 0, 1)][h]


## Burning lamp of head [param h] (0, 1 = the X street, 2, 3 = the Z street) in the junction's frame.
static func lamp_transform(h: int, state: int) -> Transform3D:
	var f: Vector3 = _face(h)
	var y: Vector3 = f
	var x: Vector3 = Vector3.UP.cross(y).normalized()
	# Red on top, green at the bottom.
	var pos: Vector3 = Vector3(0.0, HEAD_Y - LAMP_STEP + LAMP_STEP * float(state), 0.0) + f * 0.4
	return Transform3D(Basis(x, y, x.cross(y)), pos)


## Masts, wire and heads for a junction whose streets have half widths [param half] (see CitySignal.half).
static func mesh_for(half: Vector2) -> ArrayMesh:
	var key: Vector2i = Vector2i(roundi(half.x * 2.0), roundi(half.y * 2.0))
	if _meshes.has(key):
		return _meshes[key]
	var before: bool = WorldMeshBuilder.capture
	WorldMeshBuilder.capture = false
	var mb: WorldMeshBuilder = WorldMeshBuilder.new()
	var a: Vector3 = Vector3(-half.x - 0.8, 0.0, -half.y - 0.8)
	var b: Vector3 = Vector3(half.x + 0.8, 0.0, half.y + 0.8)
	var rise: float = clampf((half.x + half.y - 12.0) * 0.12, 0.0, 1.4)
	for m: Vector3 in [a, b]:
		mb.add_cylinder(&"lamp_pole", m, 0.2, 0.2, 0.45, 8)
		mb.add_cylinder(&"lamp_pole", m + Vector3(0.0, 0.45, 0.0), 0.14, 0.1, WIRE_HEIGHT + rise + 0.3, 8)
	var top_a: Vector3 = a + Vector3(0.0, WIRE_HEIGHT + rise, 0.0)
	var top_b: Vector3 = b + Vector3(0.0, WIRE_HEIGHT + rise, 0.0)
	var sag: float = 0.45 + rise
	var segs: int = 8
	for k: int in segs:
		var t0: float = float(k) / float(segs)
		var t1: float = float(k + 1) / float(segs)
		var p0: Vector3 = top_a.lerp(top_b, t0) - Vector3(0.0, sag * sin(PI * t0), 0.0)
		var p1: Vector3 = top_a.lerp(top_b, t1) - Vector3(0.0, sag * sin(PI * t1), 0.0)
		mb.add_box(&"wire", Transform3D(Basis.looking_at((p1 - p0).normalized(), Vector3.UP), (p0 + p1) * 0.5), Vector3(0.035, 0.035, p0.distance_to(p1)))
	mb.add_box(&"wire", Transform3D(Basis.IDENTITY, Vector3(0.0, WIRE_HEIGHT - 0.6, 0.0)), Vector3(0.05, 0.75, 0.05))
	for h: int in HEADS:
		var f: Vector3 = _face(h)
		var rot: Basis = Basis.looking_at(-f, Vector3.UP)
		mb.add_box(&"signal_housing", Transform3D(rot, Vector3(0.0, HEAD_Y, 0.0) + f * 0.23), Vector3(0.42, 1.25, 0.3))
		mb.add_box(&"signal_housing", Transform3D(rot, Vector3(0.0, HEAD_Y, 0.0) + f * 0.375), Vector3(0.62, 1.42, 0.02))
		for s: int in 3:
			var c: Vector3 = Vector3(0.0, HEAD_Y - LAMP_STEP + LAMP_STEP * float(s), 0.0)
			mb.add_cylinder(&"wire", c + f * 0.385, LAMP_R, LAMP_R, 0.01, 10, lamp_transform(h, s).basis)
			mb.add_box(&"signal_housing", Transform3D(rot, c + f * 0.5 + Vector3(0.0, LAMP_R + 0.02, 0.0)), Vector3(0.3, 0.025, 0.24))
	WorldMeshBuilder.capture = before
	var mesh: ArrayMesh = KitMesh.merge(mb)
	_meshes[key] = mesh
	return mesh
