class_name PlayerTools
extends Node
## What the officer does with his eyes and hands on foot, with or without a mission: marks with T (what the crosshair
## points at: a person, a vehicle, a place; holding T clears), binoculars with B (zoom by wheel; marks work through
## them), the evidence camera with Z (viewfinder; left mouse / Enter takes the picture), the flashlight with L and a
## thrown can (weapon 1 = bare hands, left mouse) that draws guards away. Reports "marked" (RadioSystem), "spotted",
## "photographed", "noise". Public functions do the same without keys (bot, tests, pad). When the combat area is there
## (StageCombat), its PlayerGear has the keys, the lens and the torch; this class then only looks through its camera for
## what the mission wants to know.

signal photo_taken(ids: Array[StringName])
signal view_changed()

const MARK_RANGE_M: float = 90.0
const MARK_FAR_RANGE_M: float = 260.0
const MARK_CONE_DEG: float = 3.2
const MARK_CONE_CLOSE_DEG: float = 9.0
const MARK_HOLD_CLEAR_S: float = 0.6
const BINOCULARS_FOV: float = 14.0
const BINOCULARS_FOV_MIN: float = 5.0
const BINOCULARS_FOV_MAX: float = 26.0
const CAMERA_FOV: float = 38.0
const CAMERA_FOV_MIN: float = 12.0
const PHOTO_RANGE_M: float = 70.0
const PHOTO_COOLDOWN_S: float = 0.7
const PHOTO_MIN_SIZE: float = 0.012
const SPOT_DWELL_S: float = 0.9
const SPOT_CONE_DEG: float = 4.5
const SPOT_RANGE_M: float = 40.0
const SPOT_FAR_RANGE_M: float = 260.0
const THROW_RANGE_M: float = 16.0
const THROW_NOISE_M: float = 14.0
const THROW_COOLDOWN_S: float = 1.4
const THROW_S: float = 0.7
const FLASH_LIGHT_RANGE_M: float = 24.0
const LOOK_SPEED_PAD: float = 0.6

enum View { NONE, BINOCULARS, CAMERA }

var stage: MissionStage = null
var view: View = View.NONE
var fov: float = BINOCULARS_FOV
var flashlight_on: bool = false
## Photos taken in this mission (ids of what was in the picture).
var photos: Array[StringName] = []
var _last_photo: Array[StringName] = []

var _camera: Camera3D = null
var _light: SpotLight3D = null
var _mark_held_s: float = -1.0
var _photo_wait_s: float = 0.0
var _throw_wait_s: float = 0.0
var _spot_s: float = 0.0
var _spot_id: StringName = &""
var _saved_sensitivity: float = 0.0
var _hands_empty: bool = true


func setup(owner_stage: MissionStage) -> void:
	stage = owner_stage
	_camera = Camera3D.new()
	_camera.name = "ToolCamera"
	_camera.cull_mask = Constants.PLAYER_CAMERA_CULL_MASK
	_camera.current = false
	add_child(_camera)
	_light = SpotLight3D.new()
	_light.name = "Flashlight"
	_light.spot_range = FLASH_LIGHT_RANGE_M
	_light.spot_angle = 26.0
	_light.light_energy = 3.0
	_light.light_color = Color(1.0, 0.97, 0.88)
	_light.shadow_enabled = false
	_light.visible = false
	add_child(_light)
	if stage.combat.is_there():
		stage.combat.gear.connect(&"view_changed", _on_gear_view)
		stage.combat.gear.connect(&"photo_done", _on_gear_photo)


## The officer took the binoculars or the camera up or down (PlayerGear.View has the same order as View).
func _on_gear_view(mode: int) -> void:
	view = mode as View
	view_changed.emit()
	if view != View.NONE:
		stage.report(&"binoculars" if view == View.BINOCULARS else &"camera_up")


func _on_gear_photo(_subjects: Array[StringName], _quality: int) -> void:
	_last_photo = _judge_photo(get_eye())


## Everything off (a mission ended, a cut-scene starts).
func close() -> void:
	close_view()
	photos.clear()


# --- Views -----------------------------------------------------------------------------------------------------------------

func is_open() -> bool:
	return view != View.NONE


## B: binoculars before the eyes, or down.
func toggle_binoculars() -> bool:
	if stage.combat.is_there():
		return bool(stage.combat.gear.call(&"toggle_binoculars"))
	return _open_view(View.BINOCULARS, BINOCULARS_FOV)


## Z: the evidence camera up, or down.
func toggle_camera() -> bool:
	if stage.combat.is_there():
		return bool(stage.combat.gear.call(&"toggle_camera"))
	return _open_view(View.CAMERA, CAMERA_FOV)


func _open_view(wanted: View, start_fov: float) -> bool:
	if view == wanted:
		close_view()
		return false
	if not _can_use():
		return false
	view = wanted
	fov = start_fov
	_camera.fov = fov
	_place_camera()
	_camera.make_current()
	stage.world.player.model.visible = false
	view_changed.emit()
	stage.report(&"binoculars" if wanted == View.BINOCULARS else &"camera_up")
	return true


func close_view() -> void:
	if view == View.NONE:
		return
	if stage.combat.is_there():
		stage.combat.gear.call(&"set_view", StageCombat.VIEW_NONE)
		return
	view = View.NONE
	var player: PlayerController = stage.world.player
	player.model.visible = true
	if not stage.world.driving and not stage.scenes.is_playing():
		player.camera.make_current()
	view_changed.emit()


## Zooms the open view (+ = nearer).
func zoom(steps: float) -> void:
	if view == View.NONE:
		return
	var low: float = BINOCULARS_FOV_MIN if view == View.BINOCULARS else CAMERA_FOV_MIN
	var high: float = BINOCULARS_FOV_MAX if view == View.BINOCULARS else CAMERA_FOV
	fov = clampf(fov * pow(0.85, steps), low, high)
	_camera.fov = fov


func _can_use() -> bool:
	var player: PlayerController = stage.world.player
	return not stage.world.driving and player.input_enabled and not player.health.is_wounded and player.mode == PlayerController.Mode.NORMAL


func _place_camera() -> void:
	var player: PlayerController = stage.world.player
	var height: float = 1.62 if not player.crouching else 1.05
	_camera.global_transform = Transform3D(Basis.from_euler(Vector3(player.get_view_pitch(), player.get_view_yaw(), 0.0)),
		player.global_position + Vector3.UP * height)


## The camera the officer looks through now.
func get_eye() -> Camera3D:
	if view != View.NONE and not stage.combat.is_there():
		return _camera
	var current: Camera3D = get_viewport().get_camera_3d()
	return current if current != null else stage.world.player.camera


# --- T: marking --------------------------------------------------------------------------------------------------------------

## Marks what is under the crosshair: a person or vehicle near the middle of the picture, else the ground / building it
## points at. Returns the marked id (&"" = a place), or &"none" when there is nothing.
func mark() -> StringName:
	var eye: Camera3D = get_eye()
	var target: Node3D = _pick(eye)
	if target != null:
		var id: StringName = target_id(target)
		RadioSystem.place_mark(target.global_position + Vector3.UP * 1.0, id, &"vehicle" if target is StageCar or target is VehicleBody3D else &"person")
		return id
	var from: Vector3 = eye.global_position
	var to: Vector3 = from - eye.global_basis.z * (MARK_FAR_RANGE_M if view == View.BINOCULARS else MARK_RANGE_M)
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, Constants.PHYSICS_LAYER_WORLD)
	query.exclude = [stage.world.player.get_rid()]
	var hit: Dictionary = stage.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return &"none"
	var is_ground: bool = (hit["normal"] as Vector3).y > 0.6
	RadioSystem.place_mark(hit["position"] as Vector3, &"", &"ground" if is_ground else &"building")
	return &""


## The id a node is marked and photographed by.
func target_id(node: Node3D) -> StringName:
	if node is Suspect:
		return (node as Suspect).suspect_id
	if node is StagePerson:
		return (node as StagePerson).person_id
	if node is StageCar:
		return (node as StageCar).car_id
	return StringName(node.name)


## The person / vehicle / spot target nearest to the middle of the picture, in sight.
func _pick(eye: Camera3D) -> Node3D:
	var best: Node3D = null
	var best_deg: float = INF
	var forward: Vector3 = -eye.global_basis.z
	var reach: float = MARK_FAR_RANGE_M if view != View.NONE else MARK_RANGE_M
	for node: Node3D in _candidates():
		var at: Vector3 = node.global_position + Vector3.UP * 1.0
		var to_node: Vector3 = at - eye.global_position
		var distance: float = to_node.length()
		if distance > reach or distance < 0.5:
			continue
		var deg: float = rad_to_deg(forward.angle_to(to_node))
		var allowed: float = MARK_CONE_CLOSE_DEG if distance < 12.0 else MARK_CONE_DEG
		if view != View.NONE:
			allowed = minf(allowed, fov * 0.28)
		if deg > allowed or deg >= best_deg:
			continue
		if not _is_visible(eye.global_position, at, node):
			continue
		best_deg = deg
		best = node
	return best


## True while he has this in the picture of his binoculars or camera (or, without them, near the crosshair) and in sight.
func is_watching(node: Node3D) -> bool:
	if node == null or not node.is_inside_tree():
		return false
	var eye: Camera3D = get_eye()
	var at: Vector3 = node.global_position + Vector3.UP
	var way: Vector3 = at - eye.global_position
	var cone: float = eye.fov * 0.8 if is_open() else SPOT_CONE_DEG * 2.0
	return way.length() < SPOT_FAR_RANGE_M and rad_to_deg((-eye.global_basis.z).angle_to(way)) < cone and _is_visible(eye.global_position, at, node)


func _candidates() -> Array[Node3D]:
	var list: Array[Node3D] = []
	for group: StringName in [Suspect.GROUP, &"markable", &"suspect_vehicles"]:
		for node: Node in get_tree().get_nodes_in_group(group):
			var body: Node3D = node as Node3D
			if body == null or not body.is_visible_in_tree() or list.has(body):
				continue
			var guard: GuardBehaviour = stage.behaviour(target_id(body)) as GuardBehaviour
			if guard != null and guard.is_hidden:
				continue
			list.append(body)
	return list


## True when nothing stands between a point and a cast member or a thing.
func can_see(from: Vector3, node: Node3D) -> bool:
	return _is_visible(from, node.global_position + (Vector3.UP * 1.1 if not node.has_meta(&"size") else Vector3.ZERO), node)


func _is_visible(from: Vector3, to: Vector3, target: Node3D) -> bool:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, Constants.PHYSICS_LAYER_WORLD)
	query.exclude = [stage.world.player.get_rid()]
	var hit: Dictionary = stage.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return true
	# A point on its own body or right at it counts as seen.
	return hit["collider"] == target or (hit["position"] as Vector3).distance_to(to) < maxf(0.9, float(target.get_meta(&"size", 0.0)) * 0.6)


# --- Z: evidence photos ------------------------------------------------------------------------------------------------------------

## Takes a picture. Reports "photographed" for every photo target, suspect and vehicle that is big enough and in sight
## in it. Returns their ids.
func take_photo() -> Array[StringName]:
	var ids: Array[StringName] = []
	if stage.combat.is_there():
		# The picture comes back through photo_done.
		_last_photo.clear()
		stage.combat.gear.call(&"take_photo")
		return _last_photo
	if view != View.CAMERA or _photo_wait_s > 0.0:
		return ids
	_photo_wait_s = PHOTO_COOLDOWN_S
	return _judge_photo(_camera)


## What is in the picture of this lens, big enough and in sight.
func _judge_photo(lens: Camera3D) -> Array[StringName]:
	var ids: Array[StringName] = []
	for node: Node3D in _photo_candidates():
		var size: float = float(node.get_meta(&"size", 1.7))
		var middle: Vector3 = node.global_position + (Vector3.UP * (1.0 if not node.has_meta(&"size") else 0.0))
		var distance: float = lens.global_position.distance_to(middle)
		if distance > PHOTO_RANGE_M or not lens.is_position_in_frustum(middle):
			continue
		if size / maxf(distance, 0.1) / (2.0 * tan(deg_to_rad(lens.fov) * 0.5)) < PHOTO_MIN_SIZE * 4.0:
			continue
		if _is_visible(lens.global_position, middle, node):
			ids.append(StringName(str(node.get_meta(&"cast_id", target_id(node)))))
	for id: StringName in ids:
		if not photos.has(id):
			photos.append(id)
		stage.report(&"photographed", id)
	photo_taken.emit(ids)
	return ids


func _photo_candidates() -> Array[Node3D]:
	# The things first: a man in the same picture may end the step, and its checkpoint must know of them already.
	var list: Array[Node3D] = []
	for node: Node in get_tree().get_nodes_in_group(&"stage_photo"):
		list.append(node as Node3D)
	list.append_array(_candidates())
	return list


# --- Throwing, flashlight ---------------------------------------------------------------------------------------------------------------

## Throws an empty can where the officer looks (partE 1.9): guards near it go and look. False while the hand is empty.
func throw_can() -> bool:
	if _throw_wait_s > 0.0 or not _can_use():
		return false
	_throw_wait_s = THROW_COOLDOWN_S
	var eye: Camera3D = get_eye()
	var from: Vector3 = stage.world.player.global_position + Vector3.UP * 1.5
	var way: Vector3 = -eye.global_basis.z
	way.y = 0.0
	way = way.normalized() if way.length() > 0.05 else stage.world.player.get_facing()
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + way * THROW_RANGE_M, Constants.PHYSICS_LAYER_WORLD)
	var hit: Dictionary = stage.get_world_3d().direct_space_state.intersect_ray(query)
	var land: Vector3 = from + way * THROW_RANGE_M if hit.is_empty() else (hit["position"] as Vector3) - way * 0.4
	land.y = stage.world.player.global_position.y
	throw_can_to(land)
	return true


## The can flies to a point and clatters there.
func throw_can_to(land: Vector3) -> void:
	var can: MeshInstance3D = StageProps.make(&"can")
	stage.add_child(can)
	var from: Vector3 = stage.world.player.global_position + Vector3.UP * 1.5
	can.global_position = from
	var tween: Tween = can.create_tween()
	tween.tween_method(func(t: float) -> void:
		can.global_position = from.lerp(land, t) + Vector3.UP * sin(t * PI) * 1.6
		can.rotation.x = t * 14.0, 0.0, 1.0, THROW_S)
	tween.tween_callback(func() -> void:
		stage.hud.play_clatter(land)
		stage.noise(land, THROW_NOISE_M))
	tween.tween_interval(6.0)
	tween.tween_callback(can.queue_free)


func toggle_flashlight() -> void:
	if stage.combat.is_there():
		stage.combat.gear.call(&"toggle_torch")
		return
	flashlight_on = not flashlight_on
	_light.visible = flashlight_on


# --- Input and frame ------------------------------------------------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if stage == null or stage.world == null or not stage.world.player.input_enabled or stage.world.driving or stage.combat.is_there():
		return
	if view != View.NONE and event is InputEventMouseButton and event.is_pressed():
		match (event as InputEventMouseButton).button_index:
			MOUSE_BUTTON_WHEEL_UP:
				zoom(1.0)
			MOUSE_BUTTON_WHEEL_DOWN:
				zoom(-1.0)


func _physics_process(delta: float) -> void:
	_photo_wait_s = maxf(0.0, _photo_wait_s - delta)
	_throw_wait_s = maxf(0.0, _throw_wait_s - delta)
	if stage == null or stage.world == null:
		return
	if stage.combat.is_there():
		fov = get_eye().fov
		if Input.is_action_just_pressed(&"fire") and view == View.NONE and stage.world.player.input_enabled and not stage.world.driving \
				and stage.combat.has_bare_hands() and player_sneaks():
			throw_can()
		_update_spotting(delta)
		return
	var player: PlayerController = stage.world.player
	if stage.world.driving or player.health.is_wounded or (view != View.NONE and player.mode != PlayerController.Mode.NORMAL):
		close_view()
	if player.input_enabled and not stage.world.driving:
		_read_input(delta)
	if view != View.NONE:
		_place_camera()
	if flashlight_on:
		_light.visible = not stage.world.driving and not player.health.is_wounded
		_light.global_transform = Transform3D(Basis.from_euler(Vector3(player.get_view_pitch(), player.get_view_yaw(), 0.0)),
			player.global_position + Vector3.UP * 1.45)
	_update_spotting(delta)


func _read_input(delta: float) -> void:
	if Input.is_action_just_pressed(&"binoculars"):
		toggle_binoculars()
	if Input.is_action_just_pressed(&"evidence_camera"):
		toggle_camera()
	if Input.is_action_just_pressed(&"flashlight"):
		toggle_flashlight()
	if Input.is_action_just_pressed(&"mark"):
		_mark_held_s = 0.0
	if _mark_held_s >= 0.0:
		_mark_held_s += delta
		if _mark_held_s >= MARK_HOLD_CLEAR_S:
			_mark_held_s = -1.0
			RadioSystem.clear_all_marks()
		elif not Input.is_action_pressed(&"mark"):
			_mark_held_s = -1.0
			mark()
	if Input.is_action_just_pressed(&"weapon_1"):
		_hands_empty = true
	elif Input.is_action_just_pressed(&"weapon_2") or Input.is_action_just_pressed(&"weapon_3") or Input.is_action_just_pressed(&"weapon_4"):
		_hands_empty = false
	if Input.is_action_just_pressed(&"fire"):
		if view == View.CAMERA:
			take_photo()
		elif view == View.NONE and _hands_empty and (player_sneaks() or Input.is_action_pressed(&"aim")):
			throw_can()


## Crouching: the empty hand holds a can to throw.
func player_sneaks() -> bool:
	return stage.world.player.crouching


## Something of the cast (spot_target) in the middle of the picture long enough: event "spotted".
func _update_spotting(delta: float) -> void:
	var found: StringName = &""
	if stage.story != null and MissionManager.has_active_mission():
		var eye: Camera3D = get_eye()
		for node: Node in get_tree().get_nodes_in_group(&"stage_spot"):
			var spot: Node3D = node as Node3D
			var to_spot: Vector3 = spot.global_position - eye.global_position
			if to_spot.length() > (SPOT_FAR_RANGE_M if view != View.NONE else SPOT_RANGE_M):
				continue
			# Near by the thing itself fills more of the picture.
			var own: float = rad_to_deg(atan2(float(spot.get_meta(&"size", 1.0)) * 0.4, to_spot.length()))
			var allowed: float = maxf(SPOT_CONE_DEG if view == View.NONE else fov * 0.3, own)
			if rad_to_deg((-eye.global_basis.z).angle_to(to_spot)) <= allowed and _is_visible(eye.global_position, spot.global_position, spot):
				found = spot.get_meta(&"cast_id") as StringName
				break
	if found != _spot_id:
		_spot_id = found
		_spot_s = 0.0
		return
	if found == &"":
		return
	_spot_s += delta
	if _spot_s >= SPOT_DWELL_S and _spot_s - delta < SPOT_DWELL_S:
		stage.marked[found] = true
		stage.report(&"spotted", found)
