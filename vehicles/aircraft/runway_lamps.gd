class_name RunwayLamps
extends Node3D
## White lamps along both sides of a runway, green at its beginning, red at its end; one mesh. Switch with
## [method set_on] (mission 5.6: dark; the emergency landing: all lit).

const STEP_M: float = 30.0

var _mesh: MeshInstance3D = null


static func create(from: Vector3, to: Vector3, half_width: float = 11.0) -> RunwayLamps:
	var r: RunwayLamps = RunwayLamps.new()
	r.name = "RunwayLamps"
	var kit: SpecialMeshKit = SpecialMeshKit.new()
	var d: Vector3 = to - from
	var side: Vector3 = Vector3.UP.cross(Vector3(d.x, 0.0, d.z).normalized())
	var n: int = int(d.length() / STEP_M)
	for i: int in n + 1:
		var id: StringName = &"nav_green" if i == 0 else (&"nav_red" if i == n else &"nav_white")
		for s: float in [-1.0, 1.0]:
			var at: Vector3 = from + d * float(i) / float(n) + side * s * half_width
			kit.add_cylinder(&"steel_dark", 0.05, 0.24, Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.12), 6)
			kit.add_ellipsoid(id, at + Vector3.UP * 0.3, Vector3(0.11, 0.11, 0.11), 8, 5)
	r._mesh = SpecialMaterials.commit(kit, "Lamps", false)
	r.add_child(r._mesh)
	return r


func set_on(on: bool) -> void:
	_mesh.visible = on
