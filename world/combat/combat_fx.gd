class_name CombatFx
extends Node3D
## Short-lived effects of shooting: muzzle flash (with one shared light), tracers, puffs of dust or sparks by
## material, cartridge cases on the ground, small marks on walls, taser wires. Everything is pooled and
## pooled things that are not in use are hidden, so quiet moments cost no draw calls. Nothing graphic, ever: a person
## who is hit gives a small grey puff from his jacket.
##   CombatFx.get_fx(self).muzzle_flash(point, direction)

static var _current: CombatFx = null

const GROUP: StringName = &"combat_fx"
const FLASH_S: float = 0.045
const TRACER_S: float = 0.07
const TRACER_LENGTH_M: float = 7.0
const PUFF_S: float = 0.55
const WIRE_S: float = 1.2
const CASE_COUNT: int = 24
const CASE_LIFE_S: float = 14.0
const MARK_COUNT: int = 40
const PUFF_COLORS: Dictionary[StringName, Color] = {
	&"concrete": Color(0.72, 0.7, 0.67, 0.75), &"metal": Color(1.0, 0.82, 0.45, 0.9), &"wood": Color(0.6, 0.47, 0.32, 0.8),
	&"glass": Color(0.85, 0.93, 0.98, 0.7), &"dirt": Color(0.42, 0.36, 0.29, 0.8), &"soft": Color(0.6, 0.6, 0.6, 0.45),
	&"rubber": Color(0.3, 0.3, 0.3, 0.4),
}
const IMPACT_SOUNDS: Dictionary[StringName, StringName] = {
	&"concrete": &"impact_concrete", &"metal": &"impact_metal", &"wood": &"impact_wood", &"glass": &"impact_glass",
	&"dirt": &"impact_dirt", &"soft": &"impact_soft",
}

## Numbers for tests.
var flashes: int = 0
var tracers: int = 0
var puffs: int = 0

var _flash_pool: Array[MeshInstance3D] = []
var _tracer_pool: Array[MeshInstance3D] = []
var _puff_pool: Array[MeshInstance3D] = []
var _wire: MeshInstance3D = null
var _light: OmniLight3D = null
var _flash_left: PackedFloat32Array = PackedFloat32Array()
var _tracer_left: PackedFloat32Array = PackedFloat32Array()
var _puff_left: PackedFloat32Array = PackedFloat32Array()
var _puff_velocity: Array[Vector3] = []
var _wire_left: float = 0.0
var _cases: MultiMeshInstance3D = null
var _case_pos: Array[Vector3] = []
var _case_vel: Array[Vector3] = []
var _case_spin: Array[Vector3] = []
var _case_left: PackedFloat32Array = PackedFloat32Array()
var _case_floor: PackedFloat32Array = PackedFloat32Array()
var _next_case: int = 0
var _marks: MultiMeshInstance3D = null
var _next_mark: int = 0
var _mark_total: int = 0
var _active: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


## The effects node of [param node]'s tree (made on first use).
static func get_fx(node: Node) -> CombatFx:
	if node == null or not node.is_inside_tree():
		return null
	if is_instance_valid(_current) and not _current.is_queued_for_deletion():
		# Added to the tree at the end of the frame it was made in: nothing to draw with before that.
		return _current if _current.is_inside_tree() else null
	var fx: CombatFx = CombatFx.new()
	_current = fx
	fx.name = "CombatFx"
	fx.add_to_group(GROUP)
	node.get_tree().root.add_child.call_deferred(fx)
	return null


func _enter_tree() -> void:
	if not _flash_pool.is_empty():
		return
	var flash_mesh: ArrayMesh = _make_flash_mesh()
	for i: int in 4:
		_flash_pool.append(_add_mesh(flash_mesh))
		_flash_left.append(0.0)
	var tracer_mesh: BoxMesh = BoxMesh.new()
	tracer_mesh.size = Vector3(0.018, 0.018, 1.0)
	tracer_mesh.material = _glow_material(Color(1.0, 0.86, 0.5, 0.75))
	for i: int in 10:
		_tracer_pool.append(_add_mesh(tracer_mesh))
		_tracer_left.append(0.0)
	var puff_quad: QuadMesh = QuadMesh.new()
	puff_quad.size = Vector2.ONE
	for i: int in 12:
		var puff: MeshInstance3D = _add_mesh(puff_quad)
		puff.material_override = _puff_material()
		_puff_pool.append(puff)
		_puff_left.append(0.0)
		_puff_velocity.append(Vector3.ZERO)
	_light = OmniLight3D.new()
	_light.omni_range = 7.0
	_light.light_color = Color(1.0, 0.82, 0.55)
	_light.light_energy = 2.2
	_light.shadow_enabled = false
	_light.visible = false
	add_child(_light)
	_wire = _add_mesh(ImmediateMesh.new())
	_wire.material_override = _glow_material(Color(0.8, 0.88, 1.0, 0.9))
	_cases = _add_multimesh(_case_mesh(), CASE_COUNT)
	for i: int in CASE_COUNT:
		_case_pos.append(Vector3.ZERO)
		_case_vel.append(Vector3.ZERO)
		_case_spin.append(Vector3.ZERO)
		_case_left.append(0.0)
		_case_floor.append(0.0)
	_marks = _add_multimesh(_mark_mesh(), MARK_COUNT)


# --- public effects ----------------------------------------------------------------------------------------

func muzzle_flash(at: Vector3, direction: Vector3, scale_factor: float = 1.0) -> void:
	flashes += 1
	if not is_inside_tree():
		return
	var i: int = _oldest(_flash_left)
	var flash: MeshInstance3D = _flash_pool[i]
	flash.global_transform = Transform3D(_look_basis(direction).rotated(direction.normalized(), _rng.randf() * TAU), at)
	flash.scale = Vector3.ONE * scale_factor
	flash.visible = true
	_flash_left[i] = FLASH_S
	_light.global_position = at + direction.normalized() * 0.25
	_light.visible = not _reduced_flashing()
	_active = true


## A streak from [param from] to [param to].
func tracer(from: Vector3, to: Vector3) -> void:
	tracers += 1
	var length: float = from.distance_to(to)
	if not is_inside_tree() or length < 1.5:
		return
	var i: int = _oldest(_tracer_left)
	var streak: MeshInstance3D = _tracer_pool[i]
	var visible_length: float = minf(length, TRACER_LENGTH_M)
	var start: float = _rng.randf_range(0.0, length - visible_length)
	var direction: Vector3 = (to - from) / length
	streak.global_transform = Transform3D(_look_basis(direction), from + direction * (start + visible_length * 0.5))
	streak.scale = Vector3(1.0, 1.0, visible_length)
	streak.visible = true
	_tracer_left[i] = TRACER_S
	_active = true


## Dust, sparks or splinters where a round lands, with its sound and (on walls) a small mark.
func impact(at: Vector3, normal: Vector3, material: StringName) -> void:
	puffs += 1
	if not is_inside_tree():
		return
	puff(at + normal * 0.05, normal, PUFF_COLORS.get(material, PUFF_COLORS[&"concrete"]), 0.16 if material == &"metal" else 0.26)
	if IMPACT_SOUNDS.has(material):
		CombatAudio.play_at(self, IMPACT_SOUNDS[material], at, -4.0)
	if material != &"soft" and material != &"glass" and material != &"rubber":
		_add_mark(at, normal)


func puff(at: Vector3, normal: Vector3, color: Color, size: float) -> void:
	if not is_inside_tree():
		return
	var i: int = _oldest(_puff_left)
	var node: MeshInstance3D = _puff_pool[i]
	node.global_position = at
	node.scale = Vector3.ONE * size
	node.visible = true
	(node.material_override as StandardMaterial3D).albedo_color = color
	_puff_left[i] = PUFF_S
	_puff_velocity[i] = normal * 0.8 + Vector3.UP * 0.35
	_active = true


## A cartridge case thrown out to the right.
func eject_case(at: Vector3, right: Vector3, shell: bool = false) -> void:
	var i: int = _next_case
	_next_case = (_next_case + 1) % CASE_COUNT
	_case_pos[i] = at
	_case_vel[i] = right * _rng.randf_range(1.6, 2.4) + Vector3.UP * _rng.randf_range(1.3, 2.0)
	_case_spin[i] = Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * 9.0
	_case_left[i] = CASE_LIFE_S
	_case_floor[i] = _floor_under(at)
	_cases.visible = true
	_active = true
	if is_inside_tree():
		var pool: CombatAudio = CombatAudio.get_pool(self)
		if pool != null:
			get_tree().create_timer(0.42, false).timeout.connect(_on_case_landed.bind(at, shell))


## Two thin wires of the taser.
func taser_wires(from: Vector3, to: Vector3) -> void:
	var mesh: ImmediateMesh = _wire.mesh as ImmediateMesh
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for side: float in [-0.02, 0.02]:
		var last: Vector3 = from + Vector3.UP * side
		for k: int in range(1, 9):
			var t: float = float(k) / 8.0
			var point: Vector3 = from.lerp(to, t) + Vector3.UP * (side - sin(t * PI) * 0.12)
			mesh.surface_add_vertex(last)
			mesh.surface_add_vertex(point)
			last = point
	mesh.surface_end()
	_wire.global_transform = Transform3D.IDENTITY
	_wire.visible = true
	_wire_left = WIRE_S
	_active = true


## Everything gone (new world, tests).
func clear() -> void:
	for pool: Array in [_flash_pool, _tracer_pool, _puff_pool]:
		for node: Variant in pool:
			(node as MeshInstance3D).visible = false
	_cases.visible = false
	_marks.visible = false
	_mark_total = 0
	_wire.visible = false
	_light.visible = false
	_active = false


# --- per frame ----------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not _active:
		return
	var busy: bool = false
	for i: int in _flash_pool.size():
		if _flash_left[i] > 0.0:
			_flash_left[i] -= delta
			busy = true
			if _flash_left[i] <= 0.0:
				_flash_pool[i].visible = false
				_light.visible = false
	for i: int in _tracer_pool.size():
		if _tracer_left[i] > 0.0:
			_tracer_left[i] -= delta
			busy = true
			if _tracer_left[i] <= 0.0:
				_tracer_pool[i].visible = false
	for i: int in _puff_pool.size():
		if _puff_left[i] > 0.0:
			_puff_left[i] -= delta
			busy = true
			var puff_node: MeshInstance3D = _puff_pool[i]
			puff_node.global_position += _puff_velocity[i] * delta
			puff_node.scale += Vector3.ONE * delta * 0.7
			var material: StandardMaterial3D = puff_node.material_override as StandardMaterial3D
			material.albedo_color.a = maxf(0.0, material.albedo_color.a - delta * 1.6)
			if _puff_left[i] <= 0.0:
				puff_node.visible = false
	if _wire_left > 0.0:
		_wire_left -= delta
		busy = true
		if _wire_left <= 0.0:
			_wire.visible = false
	busy = _update_cases(delta) or busy
	_active = busy


func _update_cases(delta: float) -> bool:
	var busy: bool = false
	var any_visible: bool = false
	for i: int in CASE_COUNT:
		if _case_left[i] <= 0.0:
			_cases.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3.ZERO))
			continue
		any_visible = true
		_case_left[i] -= delta
		busy = true
		if _case_vel[i] == Vector3.ZERO:
			continue
		_case_vel[i].y -= 9.8 * delta
		_case_pos[i] += _case_vel[i] * delta
		if _case_pos[i].y <= _case_floor[i] + 0.008:
			_case_pos[i].y = _case_floor[i] + 0.008
			_case_vel[i] = Vector3(_case_vel[i].x * 0.4, -_case_vel[i].y * 0.35, _case_vel[i].z * 0.4)
			_case_spin[i] *= 0.4
			if _case_vel[i].length() < 0.35:
				_case_vel[i] = Vector3.ZERO
				_case_spin[i] = Vector3.ZERO
		var turn: Basis = Basis.from_euler(_case_spin[i] * (CASE_LIFE_S - _case_left[i]))
		_cases.multimesh.set_instance_transform(i, Transform3D(turn, _case_pos[i]))
	_cases.visible = any_visible
	return busy


func _add_mark(at: Vector3, normal: Vector3) -> void:
	var i: int = _next_mark
	_next_mark = (_next_mark + 1) % MARK_COUNT
	_mark_total = mini(_mark_total + 1, MARK_COUNT)
	var basis: Basis = _look_basis(normal).scaled_local(Vector3.ONE * _rng.randf_range(0.7, 1.2))
	_marks.multimesh.set_instance_transform(i, Transform3D(basis, at + normal * 0.012))
	_marks.multimesh.visible_instance_count = _mark_total
	_marks.visible = true


# --- building -----------------------------------------------------------------------------------------------

func _add_mesh(mesh: Mesh) -> MeshInstance3D:
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = mesh
	node.top_level = true
	node.visible = false
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _add_multimesh(mesh: Mesh, count: int) -> MultiMeshInstance3D:
	var multi: MultiMesh = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = count
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.multimesh = multi
	node.top_level = true
	node.visible = false
	node.custom_aabb = AABB(Vector3(-5000.0, -100.0, -5000.0), Vector3(10000.0, 400.0, 10000.0))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _glow_material(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_color = color
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


func _puff_material() -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	material.albedo_texture = get_puff_texture()
	return material


static var _puff_texture: ImageTexture = null


## Soft round cloud with a ragged edge (also used by the smoke grenade).
## Flash, tracer and the puff where it ended, for a shot of anybody who holds a gun in [param rig] (nothing headless).
static func show_shot(node: Node3D, rig: GearRig, end: Vector3, trace: Dictionary, flash_size: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var fx: CombatFx = get_fx(node)
	if fx == null:
		return
	var from: Vector3 = rig.get_muzzle()
	fx.muzzle_flash(from, end - from, flash_size)
	fx.tracer(from, end)
	if not bool(trace["missed"]) and trace["person"] == null:
		fx.impact(end, trace["normal"] as Vector3, trace["material"] as StringName)


static func get_puff_texture() -> ImageTexture:
	if _puff_texture != null:
		return _puff_texture
	var size: int = 64
	var image: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.06
	for y: int in size:
		for x: int in size:
			var p: Vector2 = (Vector2(float(x), float(y)) + Vector2(0.5, 0.5)) / float(size) * 2.0 - Vector2.ONE
			var edge: float = 0.78 + noise.get_noise_2d(float(x), float(y)) * 0.42
			var alpha: float = clampf((edge - p.length()) / 0.55, 0.0, 1.0)
			alpha *= clampf((1.0 - p.length()) * 5.0, 0.0, 1.0)
			var shade: float = 0.86 + noise.get_noise_2d(float(x) + 90.0, float(y)) * 0.24
			image.set_pixel(x, y, Color(shade, shade, shade, alpha))
	_puff_texture = ImageTexture.create_from_image(image)
	return _puff_texture


func _make_flash_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# A flat star across the barrel and two blades along it.
	for i: int in 6:
		var a: float = TAU * float(i) / 6.0
		var length: float = 0.15 if i % 2 == 0 else 0.09
		var tip: Vector3 = Vector3(cos(a), sin(a), 0.0) * length
		var side: Vector3 = Vector3(-sin(a), cos(a), 0.0) * 0.024
		_star_blade(st, side, tip)
	for a: float in [0.0, PI * 0.5]:
		var side_z: Vector3 = Vector3(cos(a), sin(a), 0.0) * 0.045
		_star_blade(st, side_z, Vector3(0.0, 0.0, -0.3))
	st.set_material(_glow_material(Color(1.0, 0.84, 0.5, 0.95)))
	return st.commit()


func _star_blade(st: SurfaceTool, side: Vector3, tip: Vector3) -> void:
	for p: Vector3 in [-side, side, tip]:
		st.set_color(Color.WHITE)
		st.add_vertex(p)


func _case_mesh() -> Mesh:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3(0.011, 0.011, 0.026)
	var brass: StandardMaterial3D = StandardMaterial3D.new()
	brass.albedo_color = Color(0.78, 0.6, 0.25)
	brass.metallic = 0.7
	brass.roughness = 0.35
	mesh.material = brass
	return mesh


func _mark_mesh() -> Mesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count: int = 7
	for i: int in count:
		var a0: float = TAU * float(i) / float(count)
		var a1: float = TAU * float(i + 1) / float(count)
		var r0: float = 0.026 if i % 2 == 0 else 0.019
		var r1: float = 0.026 if (i + 1) % 2 == 0 else 0.019
		for p: Vector3 in [Vector3.ZERO, Vector3(cos(a0) * r0, sin(a0) * r0, 0.0), Vector3(cos(a1) * r1, sin(a1) * r1, 0.0)]:
			st.add_vertex(p)
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.08, 0.075, 0.07)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(material)
	return st.commit()


func _floor_under(at: Vector3) -> float:
	if not is_inside_tree():
		return at.y - 1.3
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 4.0, Constants.PHYSICS_LAYER_WORLD)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return (hit["position"] as Vector3).y if not hit.is_empty() else at.y - 1.3


func _on_case_landed(at: Vector3, shell: bool) -> void:
	if is_inside_tree():
		CombatAudio.play_at(self, &"shell_drop" if shell else &"casing", at + Vector3.DOWN * 1.2, -8.0)


static func _look_basis(direction: Vector3) -> Basis:
	var forward: Vector3 = direction.normalized()
	var up: Vector3 = Vector3.UP if absf(forward.y) < 0.98 else Vector3.RIGHT
	return Basis.looking_at(forward, up) if forward.length() > 0.5 else Basis.IDENTITY


static func _oldest(left: PackedFloat32Array) -> int:
	var best: int = 0
	for i: int in left.size():
		if left[i] < left[best]:
			best = i
	return best


static func _reduced_flashing() -> bool:
	return GameSettings.get_current().get_bool(GameSettings.SECTION_SUBTITLES, "reduced_flashing")
