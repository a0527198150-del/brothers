class_name PropKit
extends RefCounted
## Street furniture built from primitives and drawn with MultiMesh (one draw call per surface for all
## copies): cobra-head street lamps, fire hydrants, trash cans, mailboxes (no brands), newspaper boxes,
## parking meters. Also the green street-name sign posts (Hebrew text from tr() keys).

const LAMP_HEIGHT: float = 7.6
const LAMP_ARM: float = 2.1
## Where the light of a lamp sits relative to the lamp origin (arm points along local +X).
const LAMP_LIGHT_OFFSET: Vector3 = Vector3(LAMP_ARM + 0.1, LAMP_HEIGHT - 0.25, 0.0)
const SMALL_DETAIL_RANGE_M: float = 60.0


static func lamp_mesh() -> ArrayMesh:
	var mb: WorldMeshBuilder = WorldMeshBuilder.new()
	mb.add_cylinder(&"lamp_pole", Vector3.ZERO, 0.16, 0.16, 0.5, 8)
	mb.add_cylinder(&"lamp_pole", Vector3(0.0, 0.5, 0.0), 0.11, 0.07, LAMP_HEIGHT - 0.5, 8)
	# Curved arm approximated by two tilted pieces.
	var arm1: Transform3D = Transform3D(Basis(Vector3.BACK, deg_to_rad(-60.0)), Vector3(0.35, LAMP_HEIGHT - 0.3, 0.0))
	mb.add_box(&"lamp_pole", arm1, Vector3(0.08, 0.9, 0.08))
	mb.add_box(&"lamp_pole", Transform3D(Basis.IDENTITY, Vector3(LAMP_ARM * 0.5 + 0.5, LAMP_HEIGHT + 0.08, 0.0)),
			Vector3(LAMP_ARM - 0.3, 0.07, 0.07))
	# Cobra head.
	var head: Array[Vector3] = []
	var hx0: float = LAMP_ARM - 0.45
	var hx1: float = LAMP_ARM + 0.45
	for k: int in 8:
		var x: float = hx1 if (k & 1) != 0 else hx0
		var y: float = LAMP_HEIGHT + (0.12 if (k & 2) != 0 else -0.12)
		var zz: float = 0.22 if (k & 4) != 0 else -0.22
		if (k & 1) != 0 and (k & 2) != 0:
			y -= 0.1
		head.append(Vector3(x, y, zz))
	mb.add_hexahedron(&"lamp_pole", head)
	mb.add_quad_auto(&"lamp_glow", Vector3(hx0 + 0.08, LAMP_HEIGHT - 0.125, -0.16), Vector3(hx1 - 0.05, LAMP_HEIGHT - 0.125, -0.16),
			Vector3(hx1 - 0.05, LAMP_HEIGHT - 0.125, 0.16), Vector3(hx0 + 0.08, LAMP_HEIGHT - 0.125, 0.16), Vector3.DOWN)
	return mb.commit()


static func hydrant_mesh() -> ArrayMesh:
	var mb: WorldMeshBuilder = WorldMeshBuilder.new()
	mb.add_cylinder(&"hydrant", Vector3.ZERO, 0.17, 0.17, 0.08, 8)
	mb.add_cylinder(&"hydrant", Vector3(0.0, 0.08, 0.0), 0.13, 0.12, 0.5, 8)
	mb.add_cylinder(&"hydrant", Vector3(0.0, 0.58, 0.0), 0.15, 0.06, 0.16, 8)
	mb.add_box(&"hydrant", Transform3D(Basis.IDENTITY, Vector3(0.0, 0.42, 0.0)), Vector3(0.42, 0.1, 0.1))
	mb.add_box(&"hydrant", Transform3D(Basis.IDENTITY, Vector3(0.0, 0.42, 0.12)), Vector3(0.12, 0.12, 0.12))
	return mb.commit()


static func trash_can_mesh() -> ArrayMesh:
	var mb: WorldMeshBuilder = WorldMeshBuilder.new()
	mb.add_cylinder(&"trash_can", Vector3.ZERO, 0.3, 0.33, 0.95, 10)
	mb.add_cylinder(&"metal_grey", Vector3(0.0, 0.95, 0.0), 0.35, 0.3, 0.06, 10)
	return mb.commit()


static func mailbox_mesh() -> ArrayMesh:
	var mb: WorldMeshBuilder = WorldMeshBuilder.new()
	for lx: float in [-0.2, 0.2]:
		for lz: float in [-0.2, 0.2]:
			mb.add_box(&"metal_dark", Transform3D(Basis.IDENTITY, Vector3(lx, 0.15, lz)), Vector3(0.05, 0.3, 0.05))
	mb.add_box(&"mailbox", Transform3D(Basis.IDENTITY, Vector3(0.0, 0.72, 0.0)), Vector3(0.5, 0.85, 0.52), Color.WHITE, false)
	mb.add_cylinder(&"mailbox", Vector3(0.0, 1.145, -0.26), 0.25, 0.25, 0.52, 10, Basis(Vector3.RIGHT, PI * 0.5))
	return mb.commit()


static func news_box_mesh() -> ArrayMesh:
	var mb: WorldMeshBuilder = WorldMeshBuilder.new()
	mb.add_box(&"metal_dark", Transform3D(Basis.IDENTITY, Vector3(0.0, 0.2, 0.0)), Vector3(0.05, 0.4, 0.05))
	mb.add_box(&"news_box", Transform3D(Basis.IDENTITY, Vector3(0.0, 0.75, 0.0)), Vector3(0.45, 0.7, 0.4), Color.WHITE, false)
	mb.add_box(&"car_glass", Transform3D(Basis.IDENTITY, Vector3(0.0, 0.85, 0.205)), Vector3(0.34, 0.3, 0.01))
	return mb.commit()


static func parking_meter_mesh() -> ArrayMesh:
	var mb: WorldMeshBuilder = WorldMeshBuilder.new()
	mb.add_cylinder(&"metal_grey", Vector3.ZERO, 0.04, 0.04, 1.1, 6)
	mb.add_box(&"metal_grey", Transform3D(Basis.IDENTITY, Vector3(0.0, 1.25, 0.0)), Vector3(0.2, 0.32, 0.14))
	mb.add_box(&"car_glass", Transform3D(Basis.IDENTITY, Vector3(0.0, 1.3, 0.071)), Vector3(0.12, 0.1, 0.01))
	return mb.commit()


## One MultiMeshInstance3D drawing [param mesh] at every transform.
static func make_multimesh(mesh: Mesh, transforms: Array[Transform3D], node_name: String,
		visibility_end: float = 0.0, layer: int = 1, cast_shadows: bool = true) -> MultiMeshInstance3D:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for k: int in transforms.size():
		mm.set_instance_transform(k, transforms[k])
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.layers = layer
	if visibility_end > 0.0:
		mmi.visibility_range_end = visibility_end
		mmi.visibility_range_end_margin = 5.0
	if not cast_shadows:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mmi


## Green street-name sign post: pole plus one blade per entry of [param blades]
## ({ "key": String, "yaw": float }). White letters, white border, both sides readable.
static func make_street_sign(holder: Node3D, blades: Array[Dictionary], node_name: String) -> Node3D:
	var post: Node3D = Node3D.new()
	post.name = node_name
	var mb: WorldMeshBuilder = WorldMeshBuilder.new()
	mb.add_cylinder(&"lamp_pole", Vector3.ZERO, 0.05, 0.05, 3.4, 8)
	mb.add_sphere(&"lamp_pole", Vector3(0.0, 3.42, 0.0), Vector3(0.07, 0.07, 0.07), 4, 6)
	post.add_child(mb.commit_instance("Pole"))
	holder.add_child(post)
	var y: float = 3.05
	for blade: Dictionary in blades:
		var key: String = blade.get("key", "")
		var yaw: float = blade.get("yaw", 0.0)
		var tex: Texture2D = WorldSignFactory.make_text_texture(post, key, Vector2i(480, 120),
				Color(0.04, 0.36, 0.19), Color(0.97, 0.97, 0.95), 70, Color(0.97, 0.97, 0.95))
		var quad: MeshInstance3D = WorldSignFactory.make_sign_quad(tex, Vector2(1.2, 0.3), 0.35, 0.0, true)
		quad.name = "Blade_%s" % key
		quad.rotation = Vector3(0.0, yaw, 0.0)
		quad.position = Vector3(0.0, y, 0.0) + Basis(Vector3.UP, yaw) * Vector3(0.62, 0.0, 0.0)
		post.add_child(quad)
		y -= 0.34
	return post
