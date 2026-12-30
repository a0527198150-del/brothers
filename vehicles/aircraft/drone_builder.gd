class_name DroneBuilder
extends RefCounted
## The observation drone: folding quadcopter, 60 cm across, camera on a gimbal, blue and red lamps, landing legs.

const ARM: Vector2 = Vector2(0.26, 0.24)
const PROP_R: float = 0.15
const CAMERA_AT: Vector3 = Vector3(0.0, 0.055, 0.14)


static func mesh() -> ArrayMesh:
	var cached: Variant = VehicleCache.get_value(&"drone_mesh")
	if cached is ArrayMesh:
		return cached
	var kit: SpecialMeshKit = SpecialMeshKit.new()
	var rings: Array[PackedVector3Array] = []
	for r: Array in [[-0.19, 0.035, 0.018], [-0.16, 0.062, 0.034], [-0.05, 0.074, 0.044], [0.08, 0.07, 0.042], [0.16, 0.052, 0.032], [0.19, 0.03, 0.018]]:
		rings.append(SpecialMeshKit.ellipse_ring(r[0], 0.0, 0.12, r[1], r[2], 16, 0.7))
	kit.add_skin(&"drone_shell", rings, true, true, true)
	kit.add_box(&"stripe_blue", Vector3(0.09, 0.006, 0.12), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.162, 0.02)))
	kit.add_box(&"drone_shell", Vector3(0.08, 0.03, 0.14), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.165, -0.08)))
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var tip: Vector3 = Vector3(x * ARM.x, 0.135, z * ARM.y)
			kit.add_tube(&"drone_shell", PackedVector3Array([Vector3(x * 0.05, 0.12, z * 0.1), tip]), 0.013, 8)
			kit.add_cylinder(&"steel_dark", 0.024, 0.045, Transform3D(Basis.IDENTITY, tip + Vector3.UP * 0.012), 12)
			kit.add_tube(&"drone_shell", PackedVector3Array([tip, tip + Vector3(x * 0.01, -0.13, 0.0)]), 0.008, 6)
			kit.add_box(&"nav_red" if x > 0.0 else &"nav_green", Vector3(0.018, 0.012, 0.018), Transform3D(Basis.IDENTITY, tip + Vector3(0.0, -0.022, 0.0)))
	kit.add_box(&"plane_dark", Vector3(0.05, 0.02, 0.04), Transform3D(Basis.IDENTITY, CAMERA_AT + Vector3(0.0, 0.03, -0.01)))
	kit.add_ellipsoid(&"plane_dark", CAMERA_AT, Vector3(0.03, 0.03, 0.03), 12, 8)
	kit.add_cylinder(&"glass", 0.017, 0.02, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), CAMERA_AT + Vector3(0.0, 0.0, 0.026)), 12)
	var m: ArrayMesh = SpecialMaterials.commit_mesh(kit)
	VehicleCache.set_value(&"drone_mesh", m)
	return m


static func props_mesh(blurred: bool) -> ArrayMesh:
	var key: StringName = &"drone_blur" if blurred else &"drone_props"
	var cached: Variant = VehicleCache.get_value(key)
	if cached is ArrayMesh:
		return cached
	var kit: SpecialMeshKit = SpecialMeshKit.new()
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var at: Transform3D = Transform3D(Basis(Vector3.UP, x * 0.7 + z * 0.4), Vector3(x * ARM.x, 0.175, z * ARM.y))
			if blurred:
				kit.add_cylinder(&"rotor_blur", PROP_R, 0.002, at, 20)
			else:
				kit.add_box(&"blade", Vector3(PROP_R * 2.0, 0.004, 0.022), at)
	var m: ArrayMesh = SpecialMaterials.commit_mesh(kit)
	VehicleCache.set_value(key, m)
	return m
