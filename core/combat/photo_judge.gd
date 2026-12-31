class_name PhotoJudge
extends RefCounted
## Decides what is in a photo of the evidence camera and how good it is (size in the frame, how central, hidden or
## not, blur, light), and saves a small picture for the evidence card.

const MAX_RANGE_M: float = 120.0
const THUMB_SIZE: Vector2i = Vector2i(256, 144)
const PERSON_HEIGHT_M: float = 1.78
const MIN_GOOD_PERSON: int = 45
const MAX_PANES: int = 4


## {subjects: Array[StringName] best first, quality: int, good: ids that reach their minimum}.
static func judge(player: Node3D, camera: Camera3D, _zoom: float, blur: float) -> Dictionary:
	var found: Array[Dictionary] = []
	var tree: SceneTree = player.get_tree()
	for node: Node in tree.get_nodes_in_group(&"suspects"):
		var suspect: Node3D = node as Node3D
		if suspect != null and suspect.is_visible_in_tree():
			_score(player, camera, suspect, PlayerGear._id_of(suspect), suspect.global_position + Vector3.UP * 0.95, PERSON_HEIGHT_M, MIN_GOOD_PERSON, blur, found)
	for node: Node in tree.get_nodes_in_group(PhotoTarget.GROUP):
		var target: PhotoTarget = node as PhotoTarget
		if target != null and target.enabled and target.is_inside_tree() and target.faces(camera.global_position):
			_score(player, camera, target, target.target_id, target.global_position, target.height_m, target.min_quality, blur, found)
	for node: Node in tree.get_nodes_in_group(&"markable"):
		var thing: Node3D = node as Node3D
		if thing != null and thing.is_visible_in_tree():
			_score(player, camera, thing, PlayerGear._id_of(thing), thing.global_position + Vector3.UP * 0.8, 1.6, MIN_GOOD_PERSON, blur, found)
	# What a mission wants photographed (MissionScript.photo_target).
	for node: Node in tree.get_nodes_in_group(&"stage_photo"):
		var wanted: Node3D = node as Node3D
		if wanted != null and wanted.is_visible_in_tree():
			var id: StringName = StringName(str(wanted.get_meta(&"cast_id", wanted.name)))
			_score(player, camera, wanted, id, wanted.global_position, float(wanted.get_meta(&"size", 1.0)), MIN_GOOD_PERSON, blur, found)
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["quality"]) > int(b["quality"]))
	var subjects: Array[StringName] = []
	var good: Array[StringName] = []
	for entry: Dictionary in found:
		subjects.append(entry["id"] as StringName)
		if int(entry["quality"]) >= int(entry["min"]):
			good.append(entry["id"] as StringName)
	return {"subjects": subjects, "quality": int(found[0]["quality"]) if not found.is_empty() else 0, "good": good}


## Where a point is in the picture: Vector3(x -1..1, y -1..1, distance); z < 0 = behind the camera.
static func project(camera: Camera3D, point: Vector3, aspect: float = 16.0 / 9.0) -> Vector3:
	var local: Vector3 = camera.global_transform.affine_inverse() * point
	if local.z >= -0.05:
		return Vector3(9.0, 9.0, -1.0)
	var half: float = tan(deg_to_rad(camera.fov) * 0.5)
	return Vector3(local.x / (-local.z * half * aspect), local.y / (-local.z * half), -local.z)


static func _score(player: Node3D, camera: Camera3D, node: Node3D, id: StringName, center: Vector3, height: float, minimum: int,
		blur: float, out: Array[Dictionary]) -> void:
	if camera.global_position.distance_to(center) > MAX_RANGE_M:
		return
	var at: Vector3 = project(camera, center)
	if at.z < 0.0 or absf(at.x) > 1.0 or absf(at.y) > 1.0:
		return
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var exclude: Array[RID] = []
	if player is CollisionObject3D:
		exclude.append((player as CollisionObject3D).get_rid())
	if node is CollisionObject3D:
		exclude.append((node as CollisionObject3D).get_rid())
	var visible_share: float = 0.0
	for part: float in [-0.35, 0.0, 0.38]:
		var point: Vector3 = center + Vector3.UP * height * part
		var to_point: Vector3 = point - camera.global_position
		# Stop a little before it, so the desk it lies on does not hide it.
		if _has_view(space, camera.global_position, point - to_point.normalized() * 0.12, exclude):
			visible_share += 1.0 / 3.0
	var fill: float = height / maxf(2.0 * at.z * tan(deg_to_rad(camera.fov) * 0.5), 0.001)
	var quality: int = CombatMath.photo_quality(fill, Vector2(at.x, at.y).length() / 1.2, visible_share, blur, get_light(player))
	if quality > 0:
		out.append({"id": id, "quality": quality, "min": minimum})


## Like Ballistics.has_line with smoke, but a picture is also taken through the panes and bars of a building
## (InteriorKit.SEE_THROUGH_LAYER).
static func _has_view(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, exclude: Array[RID]) -> bool:
	if SmokeCloud.is_between(from, to):
		return false
	var skipped: Array[RID] = exclude.duplicate()
	for i: int in MAX_PANES:
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, Ballistics.MASK_COVER, skipped))
		if hit.is_empty():
			return true
		var pane: StaticBody3D = hit["collider"] as StaticBody3D
		if pane == null or pane.collision_layer != InteriorKit.SEE_THROUGH_LAYER:
			return false
		skipped.append(hit["rid"] as RID)
	return false


## Light for photos 0..1: day 1, night 0.35 (street lamps), the torch helps.
static func get_light(player: Node3D) -> float:
	var night: float = TimeWeather.night_factor if is_instance_valid(TimeWeather) else 0.0
	var light: float = lerpf(1.0, 0.35, night)
	var gear: PlayerGear = player.get("gear") as PlayerGear
	if gear != null and gear.torch_on:
		light = maxf(light, 0.75)
	return light


## Renders a small copy of the picture once and writes it to user://evidence (not in headless runs).
static func save_thumbnail(player: Node3D, camera: Camera3D, entry: Dictionary) -> void:
	if DisplayServer.get_name() == "headless" or not player.is_inside_tree():
		return
	var viewport: SubViewport = SubViewport.new()
	viewport.size = THUMB_SIZE
	viewport.world_3d = player.get_world_3d()
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	viewport.positional_shadow_atlas_size = 0
	var copy: Camera3D = Camera3D.new()
	copy.fov = camera.fov
	copy.cull_mask = camera.cull_mask
	copy.far = camera.far
	viewport.add_child(copy)
	player.add_child(viewport)
	copy.global_transform = camera.global_transform
	copy.current = true
	await RenderingServer.frame_post_draw
	if not is_instance_valid(viewport) or not viewport.is_inside_tree():
		return
	var image: Image = viewport.get_texture().get_image()
	viewport.queue_free()
	if image == null:
		return
	DirAccess.make_dir_recursive_absolute(EvidenceLog.PHOTO_DIR)
	var path: String = EvidenceLog.PHOTO_DIR.path_join(str(entry["id"]).validate_filename() + ".png")
	if image.save_png(path) == OK:
		entry["photo"] = path
