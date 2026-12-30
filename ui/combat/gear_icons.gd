class_name GearIcons
extends RefCounted
## Pictures of the gear for the HUD, the wheel and the locker: the real 3D models (GearModelBuilder) flattened to a
## side view, shaded a little by their own surfaces. Made once per item, one 2D mesh each (one draw call).

## Items whose best view is not from the side: the view angles (yaw, pitch in degrees).
const VIEWS: Dictionary = {&"shield": Vector2(20.0, 8.0), &"spikes": Vector2(60.0, 40.0), &"binoculars": Vector2(35.0, 25.0),
	&"camera": Vector2(30.0, 12.0), &"medkit": Vector2(28.0, 18.0), &"drone": Vector2(35.0, 35.0), &"can": Vector2(20.0, 10.0),
	&"smoke": Vector2(20.0, 5.0), &"stun": Vector2(20.0, 5.0), &"spray": Vector2(20.0, 5.0), &"ram": Vector2(80.0, 12.0),
	&"magazine": Vector2(70.0, 6.0), &"big_magazine": Vector2(70.0, 6.0), &"vest": Vector2(-160.0, 6.0), &"vest_heavy": Vector2(-160.0, 6.0), &"vest_helmet": Vector2(-160.0, 6.0),
	&"cuffs": Vector2(12.0, 10.0), &"ties": Vector2(12.0, 10.0), &"lockpick": Vector2(-166.0, 8.0), &"kit": Vector2(-158.0, 16.0), &"kit_uv": Vector2(-158.0, 16.0),
	&"weapon_light": Vector2(60.0, 14.0), &"dot": Vector2(40.0, 14.0), &"radio": Vector2(-160.0, 8.0)}
const DEFAULT_VIEW: Vector2 = Vector2(88.0, 6.0)
## Long thin things lie across their field, so they can be bigger.
const TURNS: Dictionary = {&"baton": 38.0, &"shotgun": 24.0, &"rubber_rifle": 24.0, &"rifle": 24.0, &"ram": 20.0, &"flashlight": 30.0, &"club": 38.0}
const SCALES: Dictionary = {&"shotgun": 1.28, &"rubber_rifle": 1.28, &"rifle": 1.2, &"ram": 1.05, &"spray": 0.86, &"smoke": 0.86, &"stun": 0.86,
	&"medkit": 0.92, &"shield": 1.0, &"magazine": 0.86, &"cuffs": 0.9, &"spikes": 0.95}
const LIGHT: Vector3 = Vector3(-0.32, 0.72, 0.62)

static var _meshes: Dictionary = {}


## 2D mesh of [param model_id], fitted into a box of 1 x 1 around the middle (longest side = 1), or null.
static func get_mesh(model_id: StringName) -> ArrayMesh:
	if not _meshes.has(model_id):
		_meshes[model_id] = _build(model_id)
	return _meshes[model_id] as ArrayMesh


## Draws the picture of [param model_id] on [param canvas] with its longest side [param size_px] long.
static func draw(canvas: CanvasItem, model_id: StringName, center: Vector2, size_px: float, tint: Color = Color.WHITE, turn_deg: float = 0.0) -> void:
	if model_id == &"hands" or model_id == &"":
		_draw_hand(canvas, center, size_px * 0.42, tint)
		return
	var mesh: ArrayMesh = get_mesh(model_id)
	if mesh == null:
		return
	var turn: float = turn_deg + float(TURNS.get(model_id, 0.0))
	canvas.draw_mesh(mesh, null, Transform2D(deg_to_rad(turn), Vector2(size_px, size_px) * float(SCALES.get(model_id, 1.0)), 0.0, center), tint)


static func _build(model_id: StringName) -> ArrayMesh:
	var source: ArrayMesh = GearModelBuilder.get_mesh(model_id)
	if source == null:
		return null
	var view: Vector2 = VIEWS.get(model_id, DEFAULT_VIEW) as Vector2
	var turn: Basis = Basis(Vector3.RIGHT, deg_to_rad(view.y)) * Basis(Vector3.UP, deg_to_rad(view.x))
	var triangles: Array[Dictionary] = []
	var low: Vector2 = Vector2(INF, INF)
	var high: Vector2 = Vector2(-INF, -INF)
	for surface: int in source.get_surface_count():
		var arrays: Array = source.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var count: int = indices.size() if not indices.is_empty() else points.size()
		for i: int in range(0, count - 2, 3):
			var ids: Array[int] = []
			for k: int in 3:
				ids.append(indices[i + k] if not indices.is_empty() else i + k)
			var a: Vector3 = turn * points[ids[0]]
			var b: Vector3 = turn * points[ids[1]]
			var c: Vector3 = turn * points[ids[2]]
			var face: Vector3 = (c - a).cross(b - a)
			if face.z <= 0.0:
				continue
			var base: Color = colors[ids[0]] if colors.size() > ids[0] else Color(0.7, 0.72, 0.75)
			# Dark steel and plastic are lifted, so the picture reads on the dark panel.
			base = base.lerp(Color(0.86, 0.89, 0.93), 0.5)
			var shades: Array[Color] = []
			for k: int in 3:
				var normal: Vector3 = (turn * normals[ids[k]]).normalized() if normals.size() > ids[k] else face.normalized()
				var light: float = 0.42 + 0.58 * clampf(normal.dot(LIGHT), 0.0, 1.0)
				shades.append(Color(base.r * light, base.g * light, base.b * light))
			triangles.append({"z": (a.z + b.z + c.z) / 3.0, "p": [Vector2(a.x, -a.y), Vector2(b.x, -b.y), Vector2(c.x, -c.y)], "c": shades})
			for point: Vector3 in [a, b, c]:
				low = low.min(Vector2(point.x, -point.y))
				high = high.max(Vector2(point.x, -point.y))
	if triangles.is_empty():
		return null
	triangles.sort_custom(func(first: Dictionary, second: Dictionary) -> bool: return float(first["z"]) < float(second["z"]))
	var middle: Vector2 = (low + high) * 0.5
	var span: float = maxf(maxf(high.x - low.x, high.y - low.y), 0.001)
	var out_points: PackedVector2Array = PackedVector2Array()
	var out_colors: PackedColorArray = PackedColorArray()
	for triangle: Dictionary in triangles:
		for k: int in 3:
			out_points.append(((triangle["p"] as Array)[k] - middle) / span)
			out_colors.append((triangle["c"] as Array)[k])
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = out_points
	out[Mesh.ARRAY_COLOR] = out_colors
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	return mesh


# An open hand (nothing in the hands).
static func _draw_hand(canvas: CanvasItem, center: Vector2, size: float, tint: Color) -> void:
	var skin: Color = Color(0.86, 0.89, 0.93) * tint
	skin.a = tint.a
	canvas.draw_rect(Rect2(center + Vector2(-0.38, -0.05) * size, Vector2(0.76, 0.75) * size), skin)
	for i: int in 4:
		var x: float = -0.29 + 0.195 * float(i)
		var top: float = [-0.72, -0.9, -0.84, -0.62][i]
		canvas.draw_line(center + Vector2(x, 0.0) * size, center + Vector2(x, top) * size, skin, 0.16 * size)
		canvas.draw_circle(center + Vector2(x, top) * size, 0.08 * size, skin)
	canvas.draw_line(center + Vector2(0.32, 0.42) * size, center + Vector2(0.72, -0.05) * size, skin, 0.19 * size)
	canvas.draw_circle(center + Vector2(0.72, -0.05) * size, 0.095 * size, skin)
