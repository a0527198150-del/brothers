class_name PedestrianKit
extends RefCounted
## Stylised adult men built from primitives (vertex colours, one shared material): torso with jacket or
## shirt, head, short hair, beard on some, hats and caps of several kinds, arms and legs as separate
## meshes so they can swing while walking. Origin at the feet, forward = -Z.

const HIP_HEIGHT: float = 0.92
const SHOULDER_HEIGHT: float = 1.47
const LEG_LENGTH: float = 0.9
const ARM_LENGTH: float = 0.66

const SKIN_TONES: Array[Color] = [Color(0.87, 0.7, 0.58), Color(0.76, 0.58, 0.44), Color(0.6, 0.43, 0.32),
		Color(0.45, 0.31, 0.22), Color(0.93, 0.78, 0.66)]
const JACKET_COLORS: Array[Color] = [Color(0.12, 0.14, 0.2), Color(0.3, 0.22, 0.15), Color(0.2, 0.2, 0.21),
		Color(0.45, 0.42, 0.36), Color(0.15, 0.25, 0.18), Color(0.4, 0.12, 0.1), Color(0.05, 0.05, 0.06),
		Color(0.55, 0.55, 0.58)]
const TROUSER_COLORS: Array[Color] = [Color(0.08, 0.08, 0.1), Color(0.2, 0.2, 0.22), Color(0.12, 0.15, 0.25),
		Color(0.3, 0.24, 0.17)]
const HAIR_COLORS: Array[Color] = [Color(0.06, 0.05, 0.04), Color(0.2, 0.13, 0.08), Color(0.45, 0.42, 0.4),
		Color(0.12, 0.09, 0.06)]
const HAT_COLORS: Array[Color] = [Color(0.06, 0.06, 0.07), Color(0.25, 0.2, 0.15), Color(0.35, 0.35, 0.37),
		Color(0.12, 0.16, 0.3)]


## Builds a man under [param parent]. Returns a Dictionary with "root", "leg_l", "leg_r", "arm_l", "arm_r".
static func build_man(rng: RandomNumberGenerator, node_name: String) -> Dictionary:
	var root: Node3D = Node3D.new()
	root.name = node_name
	var skin: Color = SKIN_TONES[rng.randi() % SKIN_TONES.size()]
	var jacket: Color = JACKET_COLORS[rng.randi() % JACKET_COLORS.size()]
	var trousers: Color = TROUSER_COLORS[rng.randi() % TROUSER_COLORS.size()]
	var hair: Color = HAIR_COLORS[rng.randi() % HAIR_COLORS.size()]
	var hat_color: Color = HAT_COLORS[rng.randi() % HAT_COLORS.size()]
	var hat_kind: int = rng.randi() % 5  # 0 none, 1 flat cap, 2 fedora, 3 baseball cap, 4 beanie
	var long_coat: bool = rng.randf() < 0.35
	var beard: bool = rng.randf() < 0.4
	var scale_y: float = rng.randf_range(0.95, 1.06)
	var body: WorldMeshBuilder = WorldMeshBuilder.new()
	var key: StringName = &"person"
	# Torso (broad shoulders), coat skirt, neck, head, hair.
	var torso_c: Array[Vector3] = []
	for k: int in 8:
		var top: bool = (k & 2) != 0
		var x: float = (0.25 if top else 0.2) * (1.0 if (k & 1) != 0 else -1.0)
		var y: float = SHOULDER_HEIGHT if top else HIP_HEIGHT - 0.05
		var z: float = (0.13 if top else 0.12) * (1.0 if (k & 4) != 0 else -1.0)
		torso_c.append(Vector3(x, y, z))
	body.add_hexahedron(key, torso_c, jacket, false)
	if long_coat:
		body.add_box(key, Transform3D(Basis.IDENTITY, Vector3(0.0, HIP_HEIGHT - 0.25, 0.0)), Vector3(0.42, 0.4, 0.25), jacket)
	body.add_box(key, Transform3D(Basis.IDENTITY, Vector3(0.0, SHOULDER_HEIGHT + 0.05, 0.0)), Vector3(0.11, 0.1, 0.11), skin)
	var head_c: Vector3 = Vector3(0.0, SHOULDER_HEIGHT + 0.2, 0.0)
	body.add_sphere(key, head_c, Vector3(0.1, 0.12, 0.11), 5, 8, skin)
	body.add_sphere(key, head_c + Vector3(0.0, 0.035, 0.012), Vector3(0.104, 0.1, 0.108), 3, 8, hair)
	if beard:
		body.add_box(key, Transform3D(Basis.IDENTITY, head_c + Vector3(0.0, -0.07, -0.06)), Vector3(0.15, 0.09, 0.07), hair)
	# Collar / shirt front.
	body.add_box(key, Transform3D(Basis.IDENTITY, Vector3(0.0, SHOULDER_HEIGHT - 0.1, -0.125)), Vector3(0.1, 0.16, 0.02),
			Color(0.85, 0.85, 0.82))
	match hat_kind:
		1:
			body.add_cylinder(key, head_c + Vector3(0.0, 0.06, 0.0), 0.115, 0.11, 0.06, 8, Basis.IDENTITY, hat_color)
			body.add_box(key, Transform3D(Basis.IDENTITY, head_c + Vector3(0.0, 0.07, -0.12)), Vector3(0.18, 0.02, 0.07), hat_color)
		2:
			body.add_cylinder(key, head_c + Vector3(0.0, 0.07, 0.0), 0.2, 0.2, 0.015, 10, Basis.IDENTITY, hat_color)
			body.add_cylinder(key, head_c + Vector3(0.0, 0.08, 0.0), 0.11, 0.095, 0.12, 8, Basis.IDENTITY, hat_color)
		3:
			body.add_sphere(key, head_c + Vector3(0.0, 0.05, 0.0), Vector3(0.112, 0.085, 0.118), 3, 8, hat_color)
			body.add_box(key, Transform3D(Basis.IDENTITY, head_c + Vector3(0.0, 0.05, -0.15)), Vector3(0.15, 0.015, 0.11), hat_color)
		4:
			body.add_sphere(key, head_c + Vector3(0.0, 0.06, 0.0), Vector3(0.112, 0.1, 0.118), 3, 8, hat_color)
	var body_mi: MeshInstance3D = body.commit_instance("Body")
	root.add_child(body_mi)
	var parts: Dictionary = {"root": root}
	for side: float in [-1.0, 1.0]:
		var leg_pivot: Node3D = Node3D.new()
		leg_pivot.position = Vector3(side * 0.1, HIP_HEIGHT, 0.0)
		var leg: WorldMeshBuilder = WorldMeshBuilder.new()
		leg.add_box(key, Transform3D(Basis.IDENTITY, Vector3(0.0, -LEG_LENGTH * 0.5 + 0.04, 0.0)), Vector3(0.15, LEG_LENGTH - 0.06, 0.16), trousers, false)
		leg.add_box(key, Transform3D(Basis.IDENTITY, Vector3(0.0, -LEG_LENGTH + 0.04, -0.05)), Vector3(0.13, 0.09, 0.28),
				Color(0.05, 0.04, 0.04), false)
		leg_pivot.add_child(leg.commit_instance("Leg"))
		root.add_child(leg_pivot)
		parts["leg_l" if side < 0.0 else "leg_r"] = leg_pivot
		var arm_pivot: Node3D = Node3D.new()
		arm_pivot.position = Vector3(side * 0.29, SHOULDER_HEIGHT - 0.05, 0.0)
		var arm: WorldMeshBuilder = WorldMeshBuilder.new()
		arm.add_box(key, Transform3D(Basis.IDENTITY, Vector3(0.0, -ARM_LENGTH * 0.5, 0.0)), Vector3(0.1, ARM_LENGTH, 0.11), jacket, false)
		arm.add_box(key, Transform3D(Basis.IDENTITY, Vector3(0.0, -ARM_LENGTH - 0.04, 0.0)), Vector3(0.08, 0.09, 0.09), skin, false)
		arm_pivot.add_child(arm.commit_instance("Arm"))
		root.add_child(arm_pivot)
		parts["arm_l" if side < 0.0 else "arm_r"] = arm_pivot
	root.scale = Vector3(1.0, scale_y, 1.0)
	return parts
