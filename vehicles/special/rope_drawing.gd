class_name RopeDrawing
extends RefCounted
## Draws a sagging rope as a thin crossed ribbon into an ImmediateMesh (two quads per segment, one draw call).


static func draw(mesh: ImmediateMesh, a: Vector3, b: Vector3, sag: float, radius: float, segments: int) -> void:
	if a.distance_to(b) < 0.05:
		return
	var along: Vector3 = (b - a).normalized()
	var side: Vector3 = along.cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.01 else Vector3.RIGHT
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for dir: Vector3 in [side * radius, Vector3.UP * radius]:
		var last: Vector3 = a
		for i: int in range(1, segments + 1):
			var u: float = float(i) / float(segments)
			var p: Vector3 = a.lerp(b, u) + Vector3.DOWN * sag * 4.0 * u * (1.0 - u)
			for v: Vector3 in [last - dir, last + dir, p + dir, last - dir, p + dir, p - dir, last - dir, p + dir, last + dir, last - dir, p - dir, p + dir]:
				mesh.surface_set_normal(Vector3.UP)
				mesh.surface_add_vertex(v)
			last = p
	mesh.surface_end()
