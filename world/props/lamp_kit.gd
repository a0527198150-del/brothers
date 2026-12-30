class_name LampKit
extends RefCounted
## Street lamps of the chunks: kind 0 = cobra head on a tall mast, 1 = old iron lantern. Every kind has a working
## and a broken (dark) mesh, one surface each. The arm points along local +X.

const COBRA: int = 0
const LANTERN: int = 1
## No mesh, only a place for a real light (tunnel).
const LIGHT_ONLY: int = 2
const LANTERN_H: float = 3.9
const LANTERN_LIGHT: Vector3 = Vector3(0.0, 3.75, 0.0)

static var _meshes: Dictionary[int, ArrayMesh] = {}


static func mesh(kind: int, lit: bool) -> ArrayMesh:
	var key: int = kind * 2 + (1 if lit else 0)
	if not _meshes.has(key):
		_meshes[key] = _build(kind, lit)
	return _meshes[key]


## Where the light sits, in the lamp's local frame.
static func light_offset(kind: int) -> Vector3:
	if kind == LIGHT_ONLY:
		return Vector3.ZERO
	return LANTERN_LIGHT if kind == LANTERN else PropKit.LAMP_LIGHT_OFFSET


static func _build(kind: int, lit: bool) -> ArrayMesh:
	var before: bool = WorldMeshBuilder.capture
	WorldMeshBuilder.capture = false
	var mb: WorldMeshBuilder = WorldMeshBuilder.new()
	var glow: StringName = &"light_warm" if lit else &"window_dark"
	if kind == LANTERN:
		mb.add_cylinder(&"iron_black", Vector3.ZERO, 0.2, 0.16, 0.35, 8)
		mb.add_cylinder(&"iron_black", Vector3(0.0, 0.35, 0.0), 0.085, 0.055, LANTERN_H - 0.85, 8)
		mb.add_box(&"iron_black", _at(0.0, LANTERN_H - 0.72, 0.0), Vector3(0.7, 0.05, 0.05))
		mb.add_cylinder(&"iron_black", Vector3(0.0, LANTERN_H - 0.52, 0.0), 0.08, 0.17, 0.08, 6)
		mb.add_cylinder(glow, Vector3(0.0, LANTERN_H - 0.44, 0.0), 0.13, 0.2, 0.42, 6)
		mb.add_cylinder(&"iron_black", Vector3(0.0, LANTERN_H - 0.02, 0.0), 0.25, 0.05, 0.2, 6)
		mb.add_cylinder(&"iron_black", Vector3(0.0, LANTERN_H + 0.18, 0.0), 0.03, 0.0, 0.14, 6)
	else:
		var h: float = PropKit.LAMP_HEIGHT
		var arm: float = PropKit.LAMP_ARM
		mb.add_cylinder(&"lamp_pole", Vector3.ZERO, 0.16, 0.16, 0.5, 6)
		mb.add_cylinder(&"lamp_pole", Vector3(0.0, 0.5, 0.0), 0.11, 0.07, h - 0.5, 6)
		mb.add_box(&"lamp_pole", Transform3D(Basis(Vector3.BACK, deg_to_rad(-60.0)), Vector3(0.35, h - 0.3, 0.0)), Vector3(0.08, 0.9, 0.08))
		mb.add_box(&"lamp_pole", _at(arm * 0.5 + 0.5, h + 0.08, 0.0), Vector3(arm - 0.3, 0.07, 0.07))
		mb.add_box(&"lamp_pole", _at(arm, h + 0.02, 0.0), Vector3(0.9, 0.2, 0.42), Color.WHITE, false)
		mb.add_box(glow, _at(arm, h - 0.1, 0.0), Vector3(0.74, 0.07, 0.32), Color.WHITE, false)
	WorldMeshBuilder.capture = before
	return KitMesh.merge(mb)


static func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))
