class_name CameraHeads
extends Node3D
## What one sees of a security camera from the street: a sunshield and a small red light on a working one, a torn
## housing with a hanging cable on a broken one, an empty yellow bracket where one may be mounted. Only near ones.

const VIEW_M: float = 60.0
const BLINK_S: float = 1.6

var shown: Dictionary[StringName, MeshInstance3D] = {}
var _states: Dictionary[StringName, StringName] = {}

static var _meshes: Dictionary[StringName, ArrayMesh] = {}


## Shows the cameras near [param at] as they are now.
func refresh(at: Vector3) -> void:
	for point: CameraPoint in CameraSystem.points:
		var id: StringName = point.id
		var near: bool = CameraSystem.has_world_pose(id) and CameraSystem.get_point_position(id).distance_to(at) < VIEW_M
		var state: StringName = CameraSystem.get_state(id)
		if shown.has(id) and (not near or _states[id] != state):
			shown[id].queue_free()
			shown.erase(id)
		if near and not shown.has(id):
			var mesh: MeshInstance3D = MeshInstance3D.new()
			mesh.name = "Head_%s" % id
			mesh.mesh = _mesh_for(state)
			mesh.layers = Constants.RENDER_LAYER_SMALL_DETAILS
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mesh.visibility_range_end = VIEW_M
			add_child(mesh)
			mesh.global_transform = CameraSystem.get_point_transform(id)
			shown[id] = mesh
			_states[id] = state


static func _mesh_for(state: StringName) -> ArrayMesh:
	if _meshes.has(state):
		return _meshes[state]
	var mb: WorldMeshBuilder = WorldMeshBuilder.new()
	match state:
		CameraSystem.STATE_INSTALLED:
			mb.add_box(&"st_steel", Transform3D(Basis.IDENTITY, Vector3(0.0, 0.125, -0.04)), Vector3(0.28, 0.02, 0.56), Color.WHITE, false)
			mb.add_cylinder(&"st_bars", Vector3(0.0, -0.05, -0.2), 0.07, 0.07, 0.1, 12)
			mb.add_box(&"st_led_red", Transform3D(Basis.IDENTITY, Vector3(0.08, -0.07, -0.215)), Vector3(0.03, 0.03, 0.01), Color.WHITE, false)
		CameraSystem.STATE_BROKEN:
			mb.add_box(&"st_steel", Transform3D(Basis(Vector3.FORWARD, 0.7), Vector3(0.12, 0.06, -0.05)), Vector3(0.26, 0.02, 0.5), Color(0.6, 0.6, 0.6), false)
			mb.add_box(&"st_rubber", Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0.03, -0.3, -0.1)), Vector3(0.02, 0.5, 0.02), Color.WHITE, false)
			mb.add_box(&"st_flag_blue", Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.215)), Vector3(0.2, 0.18, 0.012), Color(0.4, 0.4, 0.4), false)
		_:
			mb.add_box(&"st_yellow", Transform3D(Basis.IDENTITY, Vector3(0.0, 0.115, 0.0)), Vector3(0.24, 0.03, 0.44), Color.WHITE, false)
	var made: MeshInstance3D = StationMaterials.commit(mb, "Head", false)
	var mesh: ArrayMesh = made.mesh as ArrayMesh
	made.free()
	_meshes[state] = mesh
	return mesh
