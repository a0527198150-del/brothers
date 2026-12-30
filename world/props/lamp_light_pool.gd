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

## Lamps farther than this from the camera are not looked at when the nearest are picked.
const SEARCH_M: float = 130.0
const CELL_M: float = 65.0

## Size of the soft halo billboard around every lamp head (meters).
const HALO_SIZE_M: float = 2.4

var light_positions: PackedVector3Array = PackedVector3Array()
## One MultiMesh of halo billboards for all lamps (1 draw call), shown at night only.
var halos: MultiMeshInstance3D = null
var max_lights: int = 6
## 0..1: the camera is in a dark place by day (the river tunnel): the lamps there burn too.
var cave: float = 0.0
var _lights: Array[OmniLight3D] = []
var _timer: float = 0.0
var _cells: Dictionary = {}
var _night: float = 0.0


func setup(positions: PackedVector3Array, count: int) -> void:
	light_positions = positions
	max_lights = count
	_cells.clear()
	for i: int in positions.size():
		var cell: Vector2i = Vector2i(floori(positions[i].x / CELL_M), floori(positions[i].z / CELL_M))
		var list: PackedInt32Array = _cells.get(cell, PackedInt32Array())
		list.append(i)
		_cells[cell] = list
	while _lights.size() > max_lights:
		(_lights.pop_back() as OmniLight3D).queue_free()
	for k: int in range(_lights.size(), max_lights):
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
	if halos == null:
		var quad: QuadMesh = QuadMesh.new()
		quad.size = Vector2.ONE
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = quad
		halos = MultiMeshInstance3D.new()
		halos.name = "LampHalos"
		halos.multimesh = mm
		halos.material_override = WorldMaterials.get_material(&"lamp_halo")
		halos.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		halos.extra_cull_margin = HALO_SIZE_M
		halos.visible = false
		add_child(halos)
	var buffer: PackedFloat32Array = PackedFloat32Array()
	buffer.resize(light_positions.size() * 12)
	for k: int in light_positions.size():
		var o: int = k * 12
		var p: Vector3 = light_positions[k]
		buffer[o] = HALO_SIZE_M
		buffer[o + 3] = p.x
		buffer[o + 5] = HALO_SIZE_M
		buffer[o + 7] = p.y
		buffer[o + 10] = HALO_SIZE_M
		buffer[o + 11] = p.z
	halos.multimesh.instance_count = light_positions.size()
	if light_positions.size() > 0:
		halos.multimesh.buffer = buffer


func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = REFRESH_INTERVAL_S
		refresh()


func refresh() -> void:
	_night = maxf(_read_night_factor(), cave)
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var origin: Vector3 = cam.global_position if cam != null else Vector3.ZERO
	var forward: Vector3 = -cam.global_basis.z if cam != null else Vector3.FORWARD
	# Score: squared distance, lamps behind the camera count as BEHIND_PENALTY times farther.
	var scores: Dictionary[int, float] = {}
	var order: Array[int] = []
	var from: Vector2i = Vector2i(floori((origin.x - SEARCH_M) / CELL_M), floori((origin.z - SEARCH_M) / CELL_M))
	var to: Vector2i = Vector2i(floori((origin.x + SEARCH_M) / CELL_M), floori((origin.z + SEARCH_M) / CELL_M))
	for cz: int in range(from.y, to.y + 1):
		for cx: int in range(from.x, to.x + 1):
			for k: int in (_cells.get(Vector2i(cx, cz), PackedInt32Array()) as PackedInt32Array):
				var to_lamp: Vector3 = light_positions[k] - origin
				var d2: float = to_lamp.length_squared()
				if d2 > SEARCH_M * SEARCH_M:
					continue
				var ahead: bool = to_lamp.dot(forward) > -LIGHT_RANGE_M * 0.5
				order.append(k)
				scores[k] = d2 if ahead else d2 * BEHIND_PENALTY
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
