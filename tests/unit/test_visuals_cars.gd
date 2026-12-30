extends TestCase
## VISUALS: rounded car shapes (CarShapeBuilder), the four traffic body types and the police car's look.

## Triangle budgets of one vehicle near (seen by the player up close, at most a few at a time) and far.
const MAX_NEAR_TRIANGLES: int = 12500
const MAX_FAR_TRIANGLES: int = 2600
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


func test_every_type_builds_within_its_budget() -> void:
	for id: StringName in VehicleCatalog.IDS:
		var spec: VehicleSpec = VehicleCatalog.get_spec(id)
		assert_eq(spec.id, id, "spec of %s" % id)
		assert_true(has_hebrew_letter(tr(spec.name_key)), "%s has a Hebrew name" % id)
		var near: ArrayMesh = VehicleModel.get_mesh(spec, false)
		var far: ArrayMesh = VehicleModel.get_mesh(spec, true)
		assert_true(near.get_surface_count() <= 2, "%s near: %d draw calls" % [id, near.get_surface_count()])
		assert_eq(far.get_surface_count(), 1, "%s far: one draw call" % id)
		assert_true(_triangles(near) <= MAX_NEAR_TRIANGLES, "%s near %d triangles" % [id, _triangles(near)])
		assert_true(_triangles(far) <= MAX_FAR_TRIANGLES, "%s far %d triangles" % [id, _triangles(far)])
		var box: AABB = near.get_aabb()
		assert_near(box.size.z, spec.length, maxf(spec.length * 0.12, 0.3), "%s length" % id)
		assert_true(box.size.x >= spec.width * 0.75 and box.size.x <= spec.width * 1.35 + 0.1, "%s width %.2f" % [id, box.size.x])
		assert_true(box.position.y > -0.05 and box.position.y < 0.12, "%s stands on the ground (%.2f)" % [id, box.position.y])
		assert_true(spec.seat_count() >= 1 and spec.tuning != null and not spec.boxes.is_empty(), "%s is complete" % id)
		for seat: Vector3 in spec.seats:
			assert_true(absf(seat.x) < spec.width * 0.5 and absf(seat.z) < spec.length * 0.5 and seat.y < spec.height + 0.7, "%s seat inside" % id)


func test_police_types_and_their_prices() -> void:
	for id: StringName in VehicleCatalog.in_group(&"police"):
		var spec: VehicleSpec = VehicleCatalog.get_spec(id)
		if spec.price_item == &"":
			continue
		var item: ShopItemData = EconomySystem.get_item(spec.price_item)
		assert_not_null(item, "%s is in the price table" % id)
		if item != null:
			assert_eq(spec.rank_required, item.rank_required, "%s rank" % id)
	assert_eq(VehicleCatalog.get_spec(&"prisoner_van").prisoner_seats.size(), 6, "six prisoners in the van")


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
