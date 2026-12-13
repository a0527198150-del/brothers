class_name CameraBubble
extends Node3D
## Low-detail "bubble" around a far security camera (CLAUDE.md §7.11): what a camera outside the loaded
## 3×3 chunks sees, Constants.CAMERA_BUBBLE_RADIUS_M around its point. Drawn only on the camera_bubble
## render layer (security cameras see it, the player camera never does), no physics, no HLOD.
## Stage 1 placeholder: a ground disc, a road cross and a ring of simple block buildings; the world
## generator will bake real bubbles into world/cameras/<id>_bubble.tscn and the wall will prefer those.

const BUBBLE_SCENE_FORMAT: String = "res://world/cameras/%s_bubble.tscn"
const GROUND_COLOR: Color = Color(0.26, 0.27, 0.28)
const ROAD_COLOR: Color = Color(0.13, 0.135, 0.14)
const BUILDING_COLORS: Array[Color] = [Color(0.45, 0.33, 0.27), Color(0.55, 0.52, 0.47), Color(0.36, 0.38, 0.42)]
const ROAD_WIDTH_M: float = 14.0
const BUILDING_RING_M: float = 34.0
const BUILDING_COUNT: int = 10
const BUILDING_SIZE_M: Vector3 = Vector3(14.0, 16.0, 14.0)

var camera_id: StringName = &""
## True for the live screen's bubble (only that one may show moving people and cars).
var live: bool = false


## Builds the placeholder for [param point]. A baked bubble scene, when it exists, replaces it.
func setup(point: CameraPoint, is_live: bool) -> void:
	if point == null:
		return
	camera_id = point.id
	live = is_live
	name = "Bubble_%s" % String(point.id)
	position = Vector3(point.position.x, 0.0, point.position.z)
	var baked_path: String = BUBBLE_SCENE_FORMAT % String(point.id)
	if ResourceLoader.exists(baked_path):
		var scene: PackedScene = load(baked_path) as PackedScene
		if scene != null:
			add_child(scene.instantiate())
			return
	_build_placeholder(hash(point.id))


func _build_placeholder(seed_value: int) -> void:
	var ground: MeshInstance3D = _mesh(_plane(Vector2.ONE * Constants.CAMERA_BUBBLE_RADIUS_M * 2.0), GROUND_COLOR)
	add_child(ground)
	var road_x: MeshInstance3D = _mesh(_plane(Vector2(Constants.CAMERA_BUBBLE_RADIUS_M * 2.0, ROAD_WIDTH_M)), ROAD_COLOR)
	road_x.position.y = 0.02
	add_child(road_x)
	var road_z: MeshInstance3D = _mesh(_plane(Vector2(ROAD_WIDTH_M, Constants.CAMERA_BUBBLE_RADIUS_M * 2.0)), ROAD_COLOR)
	road_z.position.y = 0.03
	add_child(road_z)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	for i: int in BUILDING_COUNT:
		var angle: float = TAU * (float(i) + 0.5) / float(BUILDING_COUNT)
		var size_m: Vector3 = BUILDING_SIZE_M * Vector3(rng.randf_range(0.8, 1.3), rng.randf_range(0.6, 1.8), rng.randf_range(0.8, 1.3))
		var box: BoxMesh = BoxMesh.new()
		box.size = size_m
		var building: MeshInstance3D = _mesh(box, BUILDING_COLORS[i % BUILDING_COLORS.size()])
		building.position = Vector3(cos(angle), 0.0, sin(angle)) * BUILDING_RING_M + Vector3(0.0, size_m.y * 0.5, 0.0)
		add_child(building)


func _plane(size_m: Vector2) -> PlaneMesh:
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = size_m
	return plane


func _mesh(mesh: Mesh, color: Color) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.layers = Constants.RENDER_LAYER_CAMERA_BUBBLE
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.95
	instance.material_override = material
	return instance
