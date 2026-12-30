class_name LampLightPool
extends Node3D
## A small pool of OmniLight3D (no shadows) that sits on the street lamps nearest the active camera.
## Lamp heads glow by their material everywhere; only the closest few really light the street.

const REFRESH_INTERVAL_S: float = 0.25
const LIGHT_RANGE_M: float = 21.0
const LIGHT_ENERGY: float = 3.8
const LIGHT_COLOR: Color = Color(1.0, 0.66, 0.34)
const NIGHT_THRESHOLD: float = 0.05
const BEHIND_PENALTY: float = 6.0
## Lamps after the real lights get a fake pool + wet reflection in the road shader.
const FAKE_LAMPS: int = 12
## Size of the road shader's `fake_lamps` array: the real-light lamps (reflection streak only, w = 0)
## followed by the fake ones (pool + streak, w = 1).
const STREAK_SLOTS: int = 18
const FAKE_LAMP_KEYS: Array[StringName] = [&"asphalt", &"sidewalk", &"curb", &"ground", &"paint_white", &"paint_yellow", &"ground_mix"]

## Size of the soft halo billboard around every lamp head (meters).
const HALO_SIZE_M: float = 2.4

var light_positions: PackedVector3Array = PackedVector3Array()
## One MultiMesh of halo billboards for all lamps (1 draw call), shown at night only.
var halos: MultiMeshInstance3D = null
var max_lights: int = 6
var _lights: Array[OmniLight3D] = []
var _timer: float = 0.0
var _night: float = 0.0


func setup(positions: PackedVector3Array, count: int) -> void:
	light_positions = positions
	max_lights = count
	for l: OmniLight3D in _lights:
		l.queue_free()
	_lights.clear()
	for k: int in max_lights:
		var l: OmniLight3D = OmniLight3D.new()
		l.name = "PoolLight%d" % k
		l.omni_range = LIGHT_RANGE_M
		l.omni_attenuation = 1.3
		l.light_color = LIGHT_COLOR
		l.light_energy = 0.0
		l.light_specular = 1.0
		l.shadow_enabled = false
		l.visible = false
		add_child(l)
		_lights.append(l)
	_build_halos()
	refresh()


func _build_halos() -> void:
	if halos != null:
		halos.queue_free()
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = light_positions.size()
	for k: int in light_positions.size():
		mm.set_instance_transform(k, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * HALO_SIZE_M), light_positions[k]))
	halos = MultiMeshInstance3D.new()
	halos.name = "LampHalos"
	halos.multimesh = mm
	halos.material_override = WorldMaterials.get_material(&"lamp_halo")
	halos.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halos.extra_cull_margin = HALO_SIZE_M
	halos.visible = false
	add_child(halos)


func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = REFRESH_INTERVAL_S
		refresh()


func refresh() -> void:
	_night = _read_night_factor()
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var origin: Vector3 = cam.global_position if cam != null else Vector3.ZERO
	var forward: Vector3 = -cam.global_basis.z if cam != null else Vector3.FORWARD
	# Score: squared distance, lamps behind the camera count as BEHIND_PENALTY times farther.
	var scores: PackedFloat32Array = PackedFloat32Array()
	var order: Array[int] = []
	for k: int in light_positions.size():
		order.append(k)
		var to_lamp: Vector3 = light_positions[k] - origin
		var d2: float = to_lamp.length_squared()
		var ahead: bool = to_lamp.dot(forward) > -LIGHT_RANGE_M * 0.5
		scores.append(d2 if ahead else d2 * BEHIND_PENALTY)
	order.sort_custom(func(a: int, b: int) -> bool:
		return scores[a] < scores[b])
	if halos != null:
		halos.visible = _night > NIGHT_THRESHOLD
	for k: int in _lights.size():
		var l: OmniLight3D = _lights[k]
		if k < order.size() and _night > NIGHT_THRESHOLD:
			l.global_position = light_positions[order[k]]
			l.light_energy = LIGHT_ENERGY * _night
			l.visible = true
		else:
			l.visible = false
	var fake: PackedVector4Array = PackedVector4Array()
	fake.resize(STREAK_SLOTS)
	var fake_count: int = 0
	for k: int in order.size():
		if fake_count >= STREAK_SLOTS or k >= _lights.size() + FAKE_LAMPS:
			break
		var p: Vector3 = light_positions[order[k]]
		var has_real_light: bool = k < _lights.size()
		fake[fake_count] = Vector4(p.x, p.y, p.z, 0.0 if has_real_light else 1.0)
		fake_count += 1
	for key: StringName in FAKE_LAMP_KEYS:
		var mat: ShaderMaterial = WorldMaterials.get_material(key) as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter(&"fake_lamps", fake)
			mat.set_shader_parameter(&"fake_lamp_count", float(fake_count))


func _read_night_factor() -> float:
	var tw: Node = get_node_or_null(^"/root/TimeWeather")
	if tw != null:
		var value: float = tw.get(&"night_factor")
		return value
	return 0.0
