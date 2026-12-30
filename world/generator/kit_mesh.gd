class_name KitMesh
extends RefCounted
## One-surface meshes in the shared "kit" material (or "foliage"): every flat-coloured part of a WorldMeshBuilder
## becomes one surface with vertex colours, so a prop, a barrier or a sign mast is one draw call and needs no
## material of its own. Example:
##     var mb := WorldMeshBuilder.new(); mb.add_box(&"steel_red", ...); mesh_instance.mesh = KitMesh.merge(mb)


## Single-surface mesh of [param mb]'s flat-coloured surfaces (MaterialPalette.KIT keys). Keys outside the kit
## family stay as surfaces of their own with their WorldMaterials material.
static func merge(mb: WorldMeshBuilder, tint: Color = Color.WHITE) -> ArrayMesh:
	var v: PackedVector3Array = PackedVector3Array()
	var n: PackedVector3Array = PackedVector3Array()
	var c: PackedColorArray = PackedColorArray()
	var idx: PackedInt32Array = PackedInt32Array()
	var rest: Array[StringName] = []
	for key: StringName in mb._order:
		var kit: int = MaterialPalette.kit_index(key)
		if kit < 0:
			rest.append(key)
			continue
		var s: WorldMeshBuilder.SurfaceData = mb._surfaces[key]
		var base: int = v.size()
		var col: Color = MaterialPalette.kit_color(kit)
		v.append_array(s.v)
		n.append_array(s.n)
		for sc: Color in s.c:
			c.append(Color(col.r * sc.r * tint.r, col.g * sc.g * tint.g, col.b * sc.b * tint.b, col.a))
		for i: int in s.i:
			idx.append(base + i)
	var mesh: ArrayMesh = ArrayMesh.new()
	if v.size() > 0:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays(v, n, c, idx))
		mesh.surface_set_material(0, WorldMaterials.get_material(&"kit"))
		mesh.surface_set_name(0, "kit")
	for key2: StringName in rest:
		var s2: WorldMeshBuilder.SurfaceData = mb._surfaces[key2]
		var a: Array = _arrays(s2.v, s2.n, s2.c, s2.i)
		a[Mesh.ARRAY_TEX_UV] = s2.uv
		a[Mesh.ARRAY_TEX_UV2] = s2.uv2
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		mesh.surface_set_material(mesh.get_surface_count() - 1, WorldMaterials.get_material(key2))
		mesh.surface_set_name(mesh.get_surface_count() - 1, String(key2))
	return mesh


static func _arrays(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, i: PackedInt32Array) -> Array:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_COLOR] = c
	arrays[Mesh.ARRAY_INDEX] = i
	return arrays


## The unit box (1 m, centred) that box MultiMeshes draw.
static func unit_box() -> ArrayMesh:
	var mb: WorldMeshBuilder = WorldMeshBuilder.new()
	var before: bool = WorldMeshBuilder.capture
	WorldMeshBuilder.capture = false
	mb.add_box(&"kit_box", Transform3D.IDENTITY, Vector3.ONE, Color.WHITE, false)
	WorldMeshBuilder.capture = before
	var s: WorldMeshBuilder.SurfaceData = mb._surfaces[&"kit_box"]
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = s.v
	arrays[Mesh.ARRAY_NORMAL] = s.n
	arrays[Mesh.ARRAY_INDEX] = s.i
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## A leafy blob: a rough low-poly ball with smooth normals. Colour alpha = sway.
static func add_blob(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, i: PackedInt32Array,
		center: Vector3, radius: Vector3, color: Color, seed_value: int, rings: int = 5, segments: int = 7) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var base: int = v.size()
	for r: int in rings + 1:
		var t: float = PI * float(r) / float(rings)
		for k: int in segments:
			var a: float = TAU * (float(k) + 0.5 * float(r % 2)) / float(segments)
			var d: Vector3 = Vector3(sin(t) * cos(a), cos(t), sin(t) * sin(a))
			var bump: float = 1.0 + (rng.randf_range(-0.16, 0.12) if r > 0 and r < rings else 0.0)
			v.append(center + d * radius * bump)
			n.append((d * Vector3(1.0 / radius.x, 1.0 / radius.y, 1.0 / radius.z)).normalized())
			var shade: float = 0.72 + 0.33 * (d.y * 0.5 + 0.5)
			c.append(Color(color.r * shade, color.g * shade, color.b * shade, color.a))
	for r2: int in rings:
		for k2: int in segments:
			var a0: int = base + r2 * segments + k2
			var a1: int = base + r2 * segments + (k2 + 1) % segments
			var b0: int = base + (r2 + 1) * segments + k2
			var b1: int = base + (r2 + 1) * segments + (k2 + 1) % segments
			i.append_array(PackedInt32Array([a0, a1, b0, a1, b1, b0]))
