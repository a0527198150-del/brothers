class_name SceneProps
extends RefCounted
## Things several call scenes put into the street: a clipped hedge, a tongue of fire. One draw call each.

const LEAF_DARK: Color = Color(0.035, 0.085, 0.03)
const LEAF_LIGHT: Color = Color(0.13, 0.25, 0.08)
const FLAME_SHADER: String = "res://shaders/flame.gdshader"
const HEDGE_VIEW_M: float = 90.0
const LEAVES_PER_M: int = 90

static var _hedge_material: StandardMaterial3D = null


## A hedge [param size] metres big, its long side along X, standing on the ground.
static func make_hedge(size: Vector3 = Vector3(2.9, 1.25, 0.8), seed_value: int = 1) -> MeshInstance3D:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 1.7
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half: Vector3 = Vector3(size.x * 0.5, size.y, size.z * 0.5)
	# Walls and top, bumpy, darker near the ground.
	for face: Array in [[Vector3(-half.x, 0, half.z), Vector3(size.x, 0, 0), Vector3(0, half.y, 0)], [Vector3(half.x, 0, -half.z), Vector3(-size.x, 0, 0), Vector3(0, half.y, 0)],
			[Vector3(half.x, 0, half.z), Vector3(0, 0, -size.z), Vector3(0, half.y, 0)], [Vector3(-half.x, 0, -half.z), Vector3(0, 0, size.z), Vector3(0, half.y, 0)],
			[Vector3(-half.x, half.y, half.z), Vector3(size.x, 0, 0), Vector3(0, 0, -size.z)]]:
		var from: Vector3 = face[0] as Vector3
		var u: Vector3 = face[1] as Vector3
		var v: Vector3 = face[2] as Vector3
		var n: Vector3 = u.cross(v).normalized()
		var nu: int = maxi(roundi(u.length() / 0.24), 2)
		var nv: int = maxi(roundi(v.length() / 0.24), 2)
		for i: int in nu:
			for j: int in nv:
				var quad: Array[Vector3] = []
				for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
					quad.append(_bump(from + u * (i + c.x) / float(nu) + v * (j + c.y) / float(nv), half, noise))
				for index: int in [0, 2, 1, 0, 3, 2]:
					var p: Vector3 = quad[index]
					st.set_color(LEAF_DARK.lerp(LEAF_LIGHT, clampf(0.25 * p.y / half.y + 0.25 + 0.5 * noise.get_noise_3dv(p * 3.1), 0.0, 1.0)))
					st.set_normal((n + Vector3.UP * 0.25).normalized())
					st.add_vertex(p)
	# Leaves that stick out break the outline.
	for i: int in int(size.x * float(LEAVES_PER_M)):
		var p: Vector3 = Vector3(rng.randf_range(-half.x, half.x), rng.randf_range(0.1, half.y), rng.randf_range(-half.z, half.z))
		var out: Vector3 = Vector3.UP
		match rng.randi_range(0, 3):
			0:
				p.z = half.z
				out = Vector3.BACK
			1:
				p.z = -half.z
				out = Vector3.FORWARD
			2:
				p.y = half.y
			3:
				p.x = half.x * (1.0 if rng.randf() < 0.5 else -1.0)
				out = Vector3(signf(p.x), 0.0, 0.0)
		p = _bump(p, half, noise)
		var basis: Basis = Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU))
		var length: float = rng.randf_range(0.05, 0.11)
		st.set_color(LEAF_DARK.lerp(LEAF_LIGHT, rng.randf_range(0.35, 1.0)))
		st.set_normal((out + Vector3.UP * 0.4).normalized())
		for q: Vector3 in [Vector3(-0.35, 0, 0), Vector3(0, 0, 1), Vector3(0.35, 0, 0)]:
			st.add_vertex(p + out * 0.02 + basis * q * length)
	var node: MeshInstance3D = MeshInstance3D.new()
	node.name = "Hedge"
	node.mesh = st.commit()
	if _hedge_material == null:
		_hedge_material = StandardMaterial3D.new()
		_hedge_material.vertex_color_use_as_albedo = true
		_hedge_material.vertex_color_is_srgb = false
		_hedge_material.roughness = 0.95
		_hedge_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = _hedge_material
	node.visibility_range_end = HEDGE_VIEW_M
	return node


static func _bump(p: Vector3, half: Vector3, noise: FastNoiseLite) -> Vector3:
	var out: Vector3 = Vector3(p.x / half.x, 0.0, p.z / half.z)
	# Rounded edges above, a little noise everywhere.
	var edge: float = clampf(p.y / half.y - 0.7, 0.0, 0.3) / 0.3
	var q: Vector3 = p - Vector3(out.x * 0.16, 0.0, out.z * 0.16) * edge * edge
	var amount: float = noise.get_noise_3dv(p * 2.2) * 0.12
	return q + (out + Vector3.UP * (1.0 if p.y > 0.05 else 0.0)) * amount


## A flame about [param size] metres (width, height) with its foot at the node. set_flame() changes its strength.
static func make_flame(size: Vector2) -> MeshInstance3D:
	var node: MeshInstance3D = MeshInstance3D.new()
	node.name = "Flame"
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	quad.center_offset = Vector3(0.0, 0.5, 0.0)
	node.mesh = quad
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load(FLAME_SHADER) as Shader
	mat.set_shader_parameter(&"pace", 0.9 + 0.3 * randf())
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.scale = Vector3(size.x, size.y, size.x)
	node.extra_cull_margin = 2.0
	return node


static func set_flame(flame: MeshInstance3D, strength: float) -> void:
	flame.visible = strength > 0.02
	(flame.material_override as ShaderMaterial).set_shader_parameter(&"strength", clampf(strength, 0.0, 1.0))
