class_name CameraBubble
extends Node3D
## Low-detail "bubble" around a security camera (CLAUDE.md §7.11): what a camera outside the loaded chunks sees, and
## the street of a recording. Where the real street is loaded its own meshes are shown again (no copy); elsewhere the
## far meshes of the city (HLOD), and on them the streets of the district layout with lanes, crossings and lamps. Drawn only on the camera_bubble render
## layer (security cameras see it, the player's never does); no physics.
## A hand-made or baked res://world/cameras/<id>_bubble.tscn is used instead when it exists.

## Lots of a layout without a house.
const OPEN_LOTS: Array[StringName] = [&"yard", &"park", &"plaza", &"parking", &"gravel", &"concrete", &"containers", &"forest", &"field_wheat", &"field_corn", &"court"]
const BUBBLE_SCENE_FORMAT: String = "res://world/cameras/%s_bubble.tscn"
const FAR_WHOLE: String = "res://world/hlod/hlod_%d_%d.res"
const FAR_TILE: String = "res://world/hlod/hlod_%d_%d_t%d.res"
const TILES_PER_SIDE: int = 4
const CHUNK_M: float = 500.0
const ROAD_Y: float = 0.04
const LINE_Y: float = 0.05
const WALK_Y: float = 0.16
const DASH_M: float = 3.0
const DASH_GAP_M: float = 6.0
const LINE_W: float = 0.14
const LAMP_EVERY_M: float = 28.0
const LAMP_H: float = 7.2
const LAMP_LIGHTS: int = 5
const LAMP_LIGHT_COLOR: Color = Color(1.0, 0.78, 0.5)
const FACADES: Array[StringName] = [&"facade_brick_red", &"facade_brick_brown", &"facade_stone_beige", &"facade_brick_dark"]
const FLOOR_M: float = 3.3
const LOADED_REACH_M: float = 110.0

var camera_id: StringName = &""
## True for the live screen's bubble (only that one shows moving people and cars).
var live: bool = false
## Places of the lamps, nearest to the middle of the picture first.
var lamps: Array[Vector3] = []
var layer: int = Constants.RENDER_LAYER_CAMERA_BUBBLE

## The world sets this: (focus: Vector3, reach: float) -> Array[GeometryInstance3D] of the loaded street there.
static var loaded_street: Callable = Callable()

static var _far_material: StandardMaterial3D = null


## Builds the street of [param point]. World coordinates: the bubble stands where the camera is.
func setup(point: CameraPoint, is_live: bool) -> void:
	if point == null:
		return
	camera_id = point.id
	live = is_live
	name = "Bubble_%s" % String(point.id)
	var baked_path: String = BUBBLE_SCENE_FORMAT % String(point.id)
	if ResourceLoader.exists(baked_path):
		var scene: PackedScene = load(baked_path) as PackedScene
		if scene != null:
			add_child(scene.instantiate())
			return
	var focus: Vector3 = CameraSites.get_focus(CameraSystem.get_point_transform(point.id))
	var real: bool = _add_loaded_street(focus)
	var found: bool = real or _add_far_city(focus)
	_add_streets(focus, not found, not real)


## The meshes of the street itself, when its chunk is in memory.
func _add_loaded_street(focus: Vector3) -> bool:
	if not loaded_street.is_valid():
		return false
	var sources: Array = loaded_street.call(focus, LOADED_REACH_M)
	for source: GeometryInstance3D in sources:
		var copy: GeometryInstance3D = null
		if source is MeshInstance3D:
			copy = MeshInstance3D.new()
			(copy as MeshInstance3D).mesh = (source as MeshInstance3D).mesh
			for surface: int in (source as MeshInstance3D).get_surface_override_material_count():
				(copy as MeshInstance3D).set_surface_override_material(surface, (source as MeshInstance3D).get_surface_override_material(surface))
		elif source is MultiMeshInstance3D:
			copy = MultiMeshInstance3D.new()
			(copy as MultiMeshInstance3D).multimesh = (source as MultiMeshInstance3D).multimesh
		else:
			continue
		copy.material_override = source.material_override
		copy.layers = layer
		copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		copy.transform = source.global_transform
		add_child(copy)
	return not sources.is_empty()


## The far meshes of the city that touch the bubble. False when the city has none there.
func _add_far_city(focus: Vector3) -> bool:
	var reach: float = Constants.CAMERA_BUBBLE_RADIUS_M
	var found: bool = false
	for cx: int in range(floori((focus.x - reach) / CHUNK_M), floori((focus.x + reach) / CHUNK_M) + 1):
		for cz: int in range(floori((focus.z - reach) / CHUNK_M), floori((focus.z + reach) / CHUNK_M) + 1):
			var origin: Vector3 = Vector3(float(cx) * CHUNK_M, 0.0, float(cz) * CHUNK_M)
			if ResourceLoader.exists(FAR_WHOLE % [cx, cz]):
				_add_far_mesh(FAR_WHOLE % [cx, cz], origin, true)
				found = true
				continue
			var tile_m: float = CHUNK_M / float(TILES_PER_SIDE)
			for tile: int in TILES_PER_SIDE * TILES_PER_SIDE:
				var rect: Rect2 = Rect2(origin.x + float(tile % TILES_PER_SIDE) * tile_m, origin.z + floorf(float(tile) / float(TILES_PER_SIDE)) * tile_m, tile_m, tile_m)
				if rect.grow(reach).has_point(Vector2(focus.x, focus.z)) and ResourceLoader.exists(FAR_TILE % [cx, cz, tile]):
					_add_far_mesh(FAR_TILE % [cx, cz, tile], origin, false)
					found = true
	return found


func _add_far_mesh(path: String, origin: Vector3, whole: bool) -> void:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = load(path) as Mesh
	instance.position = origin
	var material: Material = WorldMaterials.get_material(&"hlod") if whole else null
	if material == null:
		if _far_material == null:
			_far_material = StandardMaterial3D.new()
			_far_material.vertex_color_use_as_albedo = true
			_far_material.roughness = 1.0
		material = _far_material
	instance.material_override = material
	_place(instance)


func _place(instance: MeshInstance3D) -> void:
	instance.layers = layer
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


func _add_streets(focus: Vector3, with_houses: bool, with_roads: bool) -> void:
	var mb: WorldMeshBuilder = WorldMeshBuilder.new()
	var roads: Array = CameraSites.get_paths(camera_id)["roads"]
	var crossings: Array[Rect2] = _find_crossings(roads)
	for road: Dictionary in roads:
		_add_road(mb, road, crossings)
	if with_houses:
		_add_houses(mb, focus, roads)
	lamps.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(focus) < b.distance_squared_to(focus))
	if with_roads:
		_place(mb.commit_instance("Streets", false))


static func _find_crossings(roads: Array) -> Array[Rect2]:
	var result: Array[Rect2] = []
	for a: Dictionary in roads:
		for b: Dictionary in roads:
			var a_x: bool = _is_along_x(a)
			if not a_x or _is_along_x(b):
				continue
			var center: Vector2 = Vector2((b["a"] as Vector3).x, (a["a"] as Vector3).z)
			var half: Vector2 = Vector2(float(b["half"]), float(a["half"]))
			result.append(Rect2(center - half, half * 2.0))
	return result


static func _is_along_x(road: Dictionary) -> bool:
	return absf((road["b"] as Vector3).x - (road["a"] as Vector3).x) > absf((road["b"] as Vector3).z - (road["a"] as Vector3).z)


func _add_road(mb: WorldMeshBuilder, road: Dictionary, crossings: Array[Rect2]) -> void:
	var a: Vector3 = road["a"]
	var b: Vector3 = road["b"]
	var half: float = road["half"]
	var walk: float = road["walk"]
	var dir: Vector3 = (b - a).normalized()
	var side: Vector3 = dir.cross(Vector3.UP)
	var length: float = a.distance_to(b)
	_flat(mb, &"asphalt", a, b, side * half, ROAD_Y)
	for sign_: float in [-1.0, 1.0]:
		var edge: Vector3 = side * sign_ * (half + walk * 0.5)
		var step: float = 0.0
		while step < length:
			var piece: float = minf(12.0, length - step)
			var from: Vector3 = a + dir * step + edge
			if not _in_any(from + dir * piece * 0.5, crossings, 0.5 + walk):
				mb.add_box(&"sidewalk", Transform3D(Basis.looking_at(dir), from + dir * piece * 0.5 + Vector3(0.0, WALK_Y * 0.5, 0.0)), Vector3(walk, WALK_Y, piece), Color.WHITE, false)
			step += piece
	var at: float = 0.0
	while at < length:
		var from: Vector3 = a + dir * at
		if not _in_any(from, crossings, 3.0):
			_flat(mb, &"paint_yellow", from, from + dir * minf(DASH_M, length - at), side * LINE_W, LINE_Y)
		at += DASH_M + DASH_GAP_M
	for crossing: Rect2 in crossings:
		var center: Vector3 = Vector3(crossing.get_center().x, 0.0, crossing.get_center().y)
		if absf((center - a).dot(side)) > 1.0:
			continue
		var along_half: float = absf(dir.x) * crossing.size.x * 0.5 + absf(dir.z) * crossing.size.y * 0.5
		for end: float in [-1.0, 1.0]:
			for stripe: int in int(half * 2.0 / 1.1):
				var across: Vector3 = side * (-half + 0.55 + float(stripe) * 1.1)
				var start: Vector3 = center + dir * end * (along_half + 1.2) + across
				_flat(mb, &"paint_white", start, start + dir * end * 3.0, side * 0.28, LINE_Y)
	var lamp_at: float = LAMP_EVERY_M * 0.5
	var left: bool = false
	while lamp_at < length:
		left = not left
		var foot: Vector3 = a + dir * lamp_at + side * (half + 0.6) * (-1.0 if left else 1.0)
		if not _in_any(foot, crossings, 2.0):
			var arm: Vector3 = side * (1.0 if left else -1.0)
			mb.add_cylinder(&"lamp_pole", foot, 0.1, 0.06, LAMP_H, 6)
			mb.add_box(&"lamp_pole", Transform3D(Basis.looking_at(arm), foot + arm * 0.7 + Vector3(0.0, LAMP_H, 0.0)), Vector3(0.08, 0.08, 1.4), Color.WHITE)
			mb.add_box(&"lamp_glow", Transform3D(Basis.looking_at(arm), foot + arm * 1.3 + Vector3(0.0, LAMP_H - 0.08, 0.0)), Vector3(0.24, 0.06, 0.5), Color.WHITE)
			lamps.append(foot + arm * 1.3 + Vector3(0.0, LAMP_H - 0.4, 0.0))
		lamp_at += LAMP_EVERY_M


static func _flat(mb: WorldMeshBuilder, key: StringName, a: Vector3, b: Vector3, half: Vector3, y: float) -> void:
	var up: Vector3 = Vector3(0.0, y, 0.0)
	mb.add_quad_auto(key, a - half + up, b - half + up, b + half + up, a + half + up, Vector3.UP)


static func _in_any(p: Vector3, rects: Array[Rect2], grow: float) -> bool:
	for rect: Rect2 in rects:
		if rect.grow(grow).has_point(Vector2(p.x, p.z)):
			return true
	return false


## No far mesh there yet: the lots of the layout as plain houses, or a row of houses along the road.
func _add_houses(mb: WorldMeshBuilder, focus: Vector3, roads: Array) -> void:
	mb.add_quad_auto(&"ground", focus + Vector3(-150, 0, -150), focus + Vector3(150, 0, -150), focus + Vector3(150, 0, 150), focus + Vector3(-150, 0, 150), Vector3.UP)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(camera_id)
	var lots: int = 0
	for layout: DistrictLayout in CameraSites.get_layouts():
		for lot: Dictionary in layout.lots:
			var rect: Rect2 = lot["rect"]
			if rect.get_center().distance_to(Vector2(focus.x, focus.z)) < Constants.CAMERA_BUBBLE_RADIUS_M and int(lot.get("floors_max", 5)) > 0 \
					and not StringName(str(lot["kind"])) in OPEN_LOTS:
				_house(mb, rng, rect, rng.randi_range(int(lot.get("floors_min", 2)), maxi(int(lot.get("floors_max", 5)), 2)))
				lots += 1
	if lots > 0:
		return
	for road: Dictionary in roads:
		var a: Vector3 = road["a"]
		var dir: Vector3 = ((road["b"] as Vector3) - a).normalized()
		var out: Vector3 = dir.cross(Vector3.UP) * (float(road["half"]) + float(road["walk"]) + 9.0)
		var at: float = 0.0
		while at < a.distance_to(road["b"]):
			var wide: float = rng.randf_range(16.0, 26.0)
			for side: float in [-1.0, 1.0]:
				var center: Vector3 = a + dir * (at + wide * 0.5) + out * side
				var size: Vector2 = Vector2(wide - 1.0, 18.0) if absf(dir.x) > absf(dir.z) else Vector2(18.0, wide - 1.0)
				_house(mb, rng, Rect2(Vector2(center.x, center.z) - size * 0.5, size), rng.randi_range(2, 6))
			at += wide


static func _house(mb: WorldMeshBuilder, rng: RandomNumberGenerator, rect: Rect2, floors: int) -> void:
	var high: float = float(floors) * FLOOR_M
	var center: Vector3 = Vector3(rect.get_center().x, high * 0.5, rect.get_center().y)
	var facade: StringName = FACADES[rng.randi_range(0, FACADES.size() - 1)]
	mb.add_box(facade, Transform3D(Basis.IDENTITY, center), Vector3(rect.size.x, high, rect.size.y), Color.WHITE, false)


## Real lights for the nearest lamps (only where the bubble has a world of its own: a recording at night).
func add_lamp_lights() -> void:
	for index: int in mini(LAMP_LIGHTS, lamps.size()):
		var light: OmniLight3D = OmniLight3D.new()
		light.position = lamps[index]
		light.light_color = LAMP_LIGHT_COLOR
		light.light_energy = 6.0
		light.omni_range = 22.0
		light.name = "LampLight%d" % index
		light.add_to_group(&"bubble_lamps")
		add_child(light)
