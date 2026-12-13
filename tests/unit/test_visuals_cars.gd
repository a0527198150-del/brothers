extends TestCase
## VISUALS: rounded car shapes (CarShapeBuilder), the four traffic body types and the police car's look.

const MAX_TRAFFIC_DRAW_CALLS: int = 6
const TRAFFIC_IDS: Array[StringName] = [&"paint", &"glass", &"trim", &"chrome", &"head", &"tail"]
const BODIES: Array[int] = [TrafficCar.Variant.SEDAN, TrafficCar.Variant.HATCHBACK, TrafficCar.Variant.VAN,
		TrafficCar.Variant.PICKUP]
## Triangle budgets (LOD 0): a traffic car of any body, and the police car (body + four wheels). Before the
## VISUALS pass a traffic car had ~800 triangles; the rounded cars cost more up close and less far away (LODs).
const MAX_TRAFFIC_TRIANGLES: int = 4000
const MAX_POLICE_TRIANGLES: int = 8000
const MIN_CAR_LODS: int = 2
## Outward normals: share of vertices whose normal points away from the part's centre.
const MIN_OUTWARD_SHARE: float = 0.9


func test_chaikin_and_area() -> void:
	var square: PackedVector2Array = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	assert_true(CarShapeBuilder.signed_area2(square) > 0.0, "counter-clockwise square has a positive area")
	var smooth: PackedVector2Array = CarShapeBuilder.chaikin(square, 2)
	assert_eq(smooth.size(), 16, "each pass doubles the points")
	for p: Vector2 in smooth:
		assert_true(p.x >= 0.0 and p.x <= 1.0 and p.y >= 0.0 and p.y <= 1.0, "corner cutting stays inside")


func test_rounded_extrusion_faces_out() -> void:
	var outline: PackedVector2Array = PackedVector2Array([Vector2(2.0, 0.3), Vector2(2.0, 1.0), Vector2(-2.0, 1.0),
			Vector2(-2.0, 0.3)])
	var mesh: ArrayMesh = CarShapeBuilder.rounded_extrusion(outline, 0.9, 0.85, 0.08)
	assert_eq(mesh.get_surface_count(), 1, "one surface")
	var aabb: AABB = mesh.get_aabb()
	assert_near(aabb.size.x, 1.8, 0.02, "full width = 2 x half_bottom")
	assert_true(aabb.size.z <= 4.0 + 0.001, "corner cutting never grows the outline")
	assert_true(_outward_share(mesh) >= MIN_OUTWARD_SHARE, "normals face out")
	var tire: ArrayMesh = CarShapeBuilder.lathe(CarShapeBuilder.chaikin(PackedVector2Array([Vector2(0.1, 0.2),
			Vector2(0.1, 0.34), Vector2(-0.1, 0.34), Vector2(-0.1, 0.2)]), 2), 16)
	var t_aabb: AABB = tire.get_aabb()
	assert_true(t_aabb.size.y <= 0.68 + 0.001 and t_aabb.size.y > 0.6, "lathe radius kept: %.3f" % t_aabb.size.y)


func test_traffic_body_types() -> void:
	for body: int in BODIES:
		var ids: Array[StringName] = []
		var mesh: ArrayMesh = TrafficCar.build_body_mesh(body, false, ids)
		assert_true(mesh.get_surface_count() <= MAX_TRAFFIC_DRAW_CALLS, "body %d: %d draw calls" % [body,
				mesh.get_surface_count()])
		for id: StringName in ids:
			assert_true(TRAFFIC_IDS.has(id), "body %d: known material id %s" % [body, id])
		var aabb: AABB = mesh.get_aabb()
		assert_true(aabb.size.z > 3.8 and aabb.size.z < 5.4, "body %d length %.2f" % [body, aabb.size.z])
		assert_true(aabb.size.x < 2.25, "body %d width %.2f" % [body, aabb.size.x])
		if body == TrafficCar.Variant.VAN:
			assert_true(aabb.end.y > 1.8, "the van is tall: %.2f" % aabb.end.y)
		else:
			assert_true(aabb.end.y < 1.7, "body %d height %.2f" % [body, aabb.end.y])


func test_triangle_budget_and_lods() -> void:
	for body: int in BODIES:
		for taxi: bool in [false, true]:
			if taxi and body != TrafficCar.Variant.SEDAN:
				continue
			var ids: Array[StringName] = []
			var mesh: ArrayMesh = TrafficCar.build_body_mesh(body, taxi, ids)
			var tris: int = _triangles(mesh)
			assert_true(tris <= MAX_TRAFFIC_TRIANGLES, "body %d taxi %s: %d triangles" % [body, taxi, tris])
			var paint: int = ids.find(&"paint")
			var lods: Array = RenderingServer.mesh_get_surface(mesh.get_rid(), maxi(paint, 0)).get("lods", [])
			assert_true(lods.size() >= MIN_CAR_LODS, "body %d: %d LODs on the paint" % [body, lods.size()])
	var police_ids: Array[StringName] = []
	var police: int = _triangles(PoliceCarBuilder.get_body_mesh(police_ids)) + 4 * _triangles(
			PoliceCarBuilder.get_wheel_mesh())
	assert_true(police <= MAX_POLICE_TRIANGLES, "police car %d triangles" % police)


func test_body_choice() -> void:
	assert_eq(TrafficCar.resolve_body(TrafficCar.Variant.TAXI, TrafficCar.BODY_AUTO, "Car001"),
			TrafficCar.Variant.SEDAN, "a taxi is a sedan")
	assert_eq(TrafficCar.resolve_body(TrafficCar.Variant.SEDAN, TrafficCar.Variant.VAN, "Car001"),
			TrafficCar.Variant.VAN, "a fixed body wins")
	assert_eq(TrafficCar.resolve_body(TrafficCar.Variant.PICKUP, TrafficCar.BODY_AUTO, "Car001"),
			TrafficCar.Variant.PICKUP, "a body variant is its own body")
	var seen: Dictionary = {}
	for i: int in 60:
		var name: String = "Car%03d" % i
		var body: int = TrafficCar.resolve_body(TrafficCar.Variant.SEDAN, TrafficCar.BODY_AUTO, name)
		assert_eq(body, TrafficCar.resolve_body(TrafficCar.Variant.SEDAN, TrafficCar.BODY_AUTO, name), "stable")
		assert_true(BODIES.has(body), "auto body is a real body")
		seen[body] = true
	assert_eq(seen.size(), BODIES.size(), "a street of plain sedans shows every body type")


func test_police_car_look() -> void:
	var ids: Array[StringName] = []
	var body: ArrayMesh = PoliceCarBuilder.get_body_mesh(ids)
	var badge_index: int = ids.find(&"badge")
	assert_true(badge_index >= 0, "badge surface")
	if badge_index >= 0:
		var arrays: Array = body.surface_get_arrays(badge_index)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var behind: int = 0
		for v: Vector3 in verts:
			if v.z < PoliceCarBuilder.WHEEL_REAR_Z - 1.0:
				behind += 1
		assert_true(verts.size() >= 12, "three badges (two doors and the trunk)")
		assert_true(behind >= 4, "one badge on the trunk")
	var wheel: ArrayMesh = PoliceCarBuilder.get_wheel_mesh()
	assert_eq(wheel.get_surface_count(), 2, "wheel = tire + hubcap")
	var w_aabb: AABB = wheel.get_aabb()
	assert_near(w_aabb.size.y, PoliceCarBuilder.WHEEL_REST_Y * 2.0, 0.02, "wheel diameter")


func _triangles(mesh: ArrayMesh) -> int:
	var total: int = 0
	for s: int in mesh.get_surface_count():
		total += (mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return total


func _outward_share(mesh: ArrayMesh) -> float:
	var arrays: Array = mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var centre: Vector3 = mesh.get_aabb().get_center()
	var outward: int = 0
	for i: int in verts.size():
		if normals[i].dot(verts[i] - centre) > 0.0:
			outward += 1
	return float(outward) / float(maxi(verts.size(), 1))
