class_name OverheadBeam
extends Node3D
## A low steel beam over the track (portal of a bridge, signal gantry): whoever stands upright on a roof is knocked
## down, whoever crouches passes under it (mission 2.5). FreightLine puts it on the track; the clearance is measured
## from the rail heads.

## Fits a crouched man (1.2 m) on the highest roof (4.2 m), not a standing one.
const DEFAULT_CLEARANCE_M: float = 5.6
const HALF_WIDTH_M: float = 2.9

@export var clearance_m: float = DEFAULT_CLEARANCE_M
var s: float = 0.0


## Portal of steel lattice with a yellow-black warning beam.
static func create(at: RailTrack, at_s: float, clearance: float = DEFAULT_CLEARANCE_M) -> OverheadBeam:
	var b: OverheadBeam = OverheadBeam.new()
	b.name = "OverheadBeam"
	b.s = at_s
	b.clearance_m = clearance
	var xf: Transform3D = at.get_transform(at_s)
	b.transform = Transform3D(Basis(Vector3.UP, atan2(xf.basis.z.x, xf.basis.z.z)), xf.origin)
	return b


func _ready() -> void:
	var kit: SpecialMeshKit = SpecialMeshKit.new()
	var top: float = clearance_m + 0.35
	for side: float in [-1.0, 1.0]:
		for z: float in [-0.35, 0.35]:
			kit.add_box(&"steel_green", Vector3(0.12, top + 1.0, 0.12), Transform3D(Basis.IDENTITY, Vector3(side * HALF_WIDTH_M, top * 0.5 - 0.5, z)))
		for i: int in 6:
			var y: float = 0.4 + float(i) * top / 6.0
			kit.add_tube(&"steel_green", PackedVector3Array([Vector3(side * HALF_WIDTH_M, y, -0.35), Vector3(side * HALF_WIDTH_M, y + top / 6.0, 0.35)]), 0.03, 4)
	for z: float in [-0.35, 0.35]:
		kit.add_box(&"steel_green", Vector3(HALF_WIDTH_M * 2.0 + 0.3, 0.14, 0.12), Transform3D(Basis.IDENTITY, Vector3(0.0, top + 0.9, z)))
		for i: int in 8:
			var x0: float = -HALF_WIDTH_M + HALF_WIDTH_M * 2.0 * float(i) / 8.0
			kit.add_tube(&"steel_green", PackedVector3Array([Vector3(x0, top, z), Vector3(x0 + HALF_WIDTH_M * 0.25, top + 0.86, z)]), 0.03, 4)
	# The low beam itself, striped.
	for i: int in 10:
		var w: float = HALF_WIDTH_M * 2.0 / 10.0
		kit.add_box(&"paint_yellow" if i % 2 == 0 else &"steel_dark", Vector3(w, 0.35, 0.8), Transform3D(Basis.IDENTITY, Vector3(-HALF_WIDTH_M + w * (float(i) + 0.5), clearance_m + 0.175, 0.0)))
	add_child(SpecialMaterials.commit(kit, "Portal"))
