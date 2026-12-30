class_name SmokeCloud
extends Node3D
## The cloud of a smoke grenade (partE §7.2): grows in two seconds, hides everybody inside and behind it for
## 20 s, then thins out. Suspects who shoot through it fire blind. A handful of soft billboards in one
## MultiMesh (one draw call).

const GROUP: StringName = &"smoke_clouds"
const PUFFS: int = 16
const GROW_S: float = 2.0
const FADE_S: float = 3.0

var radius_m: float = 5.0
var duration_s: float = 20.0
var age_s: float = 0.0

var _multi: MultiMeshInstance3D = null
var _offsets: Array[Vector3] = []
var _sizes: PackedFloat32Array = PackedFloat32Array()
var _material: StandardMaterial3D = null


static func spawn(parent: Node, at: Vector3, radius: float, seconds: float) -> SmokeCloud:
	var cloud: SmokeCloud = SmokeCloud.new()
	cloud.name = "SmokeCloud"
	cloud.radius_m = radius
	cloud.duration_s = seconds
	parent.add_child(cloud)
	cloud.global_position = at
	return cloud


## True when a cloud lies between two points (or one of them stands in it).
static func is_between(from: Vector3, to: Vector3) -> bool:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null:
		return false
	for node: Node in tree.get_nodes_in_group(GROUP):
		var cloud: SmokeCloud = node as SmokeCloud
		if cloud == null or not cloud.is_thick():
			continue
		var center: Vector3 = cloud.global_position + Vector3.UP * 1.0
		var closest: Vector3 = Geometry3D.get_closest_point_to_segment(center, from, to)
		if closest.distance_to(center) <= cloud.get_radius() * 0.8:
			return true
	return false


## True when [param point] is inside a cloud.
static func is_inside(point: Vector3) -> bool:
	return is_between(point, point + Vector3.UP * 0.01)


func get_radius() -> float:
	return radius_m * clampf(age_s / GROW_S, 0.15, 1.0)


func is_thick() -> bool:
	return age_s > 0.4 and age_s < duration_s


func _ready() -> void:
	add_to_group(GROUP)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11
	for i: int in PUFFS:
		var angle: float = TAU * float(i) / float(PUFFS) * 2.4
		var ring: float = sqrt(float(i) / float(PUFFS)) * 0.78
		_offsets.append(Vector3(cos(angle) * ring, rng.randf_range(0.12, 0.42), sin(angle) * ring))
		_sizes.append(rng.randf_range(0.75, 1.15))
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_material.billboard_keep_scale = true
	_material.albedo_texture = CombatFx.get_puff_texture()
	_material.albedo_color = Color(0.82, 0.83, 0.85, 0.0)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = _material
	var multi: MultiMesh = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = quad
	multi.instance_count = PUFFS
	_multi = MultiMeshInstance3D.new()
	_multi.multimesh = multi
	_multi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_multi)
	_update(0.0)
	CombatAudio.play_at(self, &"smoke_hiss", global_position)


func _physics_process(delta: float) -> void:
	_update(delta)


func _update(delta: float) -> void:
	age_s += delta
	if age_s > duration_s + FADE_S:
		queue_free()
		return
	var grown: float = get_radius()
	for i: int in PUFFS:
		var wobble: float = sin(age_s * 0.6 + float(i)) * 0.05
		var at: Vector3 = _offsets[i] * grown + Vector3(wobble, 0.35 + absf(wobble), wobble) * grown * 0.5
		_multi.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * grown * _sizes[i]), at))
	var night: float = TimeWeather.night_factor if is_instance_valid(TimeWeather) else 0.0
	var light: float = lerpf(0.84, 0.16, night)
	var alpha: float = clampf(age_s / 0.8, 0.0, 1.0) * clampf((duration_s + FADE_S - age_s) / FADE_S, 0.0, 1.0)
	_material.albedo_color = Color(light, light, light * 1.02, alpha * 0.92)
