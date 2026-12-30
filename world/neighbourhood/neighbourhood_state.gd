class_name NeighbourhoodState
extends Node3D
## How one chunk of the city looks at the crime level of its district (partA): every thing that can come or go - a tag on
## a wall, a shutter, a dead lamp, a flower box, a bench, the mural - has its own crime value at which it changes. The
## player never sees it happen: a thing changes only far from him, behind him, or at dawn. Built on a loaded
## DistrictChunk (any district, any format): it reads its lamps and the lots of the district layout.
## Chunks that already colour their own walls, lamps and shops (ChunkData) get only the things of the street.

const TAG: StringName = &"tag"
const SHUTTER: StringName = &"shutter"
const LAMP: StringName = &"dead_lamp"
const ALL_LAMPS: StringName = &"all_lamps"
const TAG_SHADER: String = "res://shaders/street_tag.gdshader"
const VIEW_M: float = 95.0
const FAR_VIEW_M: float = 190.0
const TAG_VIEW_M: float = 120.0
const LAMP_STRIDE: int = 6
const LAMP_SIDE_M: float = 2.2
const WALL_KINDS: Array[StringName] = [&"building", &"warehouse", &"tower", &"garage", &"lookout"]
const SHOP_KINDS: Array[StringName] = [&"building", &"grocery"]
const MIN_WALL_M: float = 9.0
const MURAL_AT_Y: float = 0.5
const LANTERN_Y: float = 2.9
## Seen from far too: lights, flags, the mural.
const FAR_PROPS: Array[StringName] = [&"mural", &"string_lights", &"city_flag", &"court_net", &"bunting", &"wreck", &"food_stall", &"market_stall"]
const EPSILON_M: float = 0.06
const SHUTTER_TAG_SHARE: float = 0.6
const SHUTTER_BOTTOM_M: float = 0.14
const SHUTTER_TOP_M: float = 2.98
const SHUTTER_SLATS: int = 15
## The things of the street are joined into one mesh for every square of this size, so only the near ones are drawn.
const CELL_M: float = 100.0
const CELL_HALF_DIAGONAL_M: float = 71.0


class Item:
	var prop: StringName
	var row: Dictionary
	var threshold: float
	var at: Transform3D
	var on: bool = false
	var data: Color = Color.BLACK


var chunk: Node3D = null
var district: int = 0
var layout: DistrictLayout = null
var items: Array[Item] = []

var _by_prop: Dictionary[StringName, Array] = {}
var _nodes: Dictionary[StringName, MultiMeshInstance3D] = {}
## (cell x, cell z, 1 = seen from far) -> its things, its mesh, and the cells that wait for a new mesh.
var _cells: Dictionary[Vector3i, Array] = {}
var _cell_nodes: Dictionary[Vector3i, MeshInstance3D] = {}
var _dirty: Array[Vector3i] = []
var _body: StaticBody3D = null
var _all_lamps: Array[Transform3D] = []
var _cursor: int = 0
var _lamps_asked: bool = false
var _origin: Vector3 = Vector3.ZERO

static var _lamp_dead: ArrayMesh = null
static var _tag_mesh: QuadMesh = null
static var _shutter_mesh: ArrayMesh = null


## Reads the chunk and puts everything in the state of the present crime level at once.
func setup(loaded_chunk: Node3D, coord: Vector2i, district_layout: DistrictLayout, district_index: int) -> void:
	chunk = loaded_chunk
	layout = district_layout
	district = district_index
	name = "Neighbourhood"
	_origin = layout.chunk_origin(coord)
	_body = StaticBody3D.new()
	_body.name = "Solid"
	_body.collision_layer = Constants.PHYSICS_LAYER_WORLD
	_body.collision_mask = 0
	add_child(_body)
	_plan(coord)
	var crime: float = CrimeSystem.get_crime(district)
	for item: Item in items:
		item.on = is_wanted(item, crime)
	for prop: StringName in _by_prop:
		_rebuild(prop)
	_dirty.assign(_cells.keys())


## True when the chunk paints its own walls, lamps and shops (the cooked chunks of the whole city).
func has_own_look() -> bool:
	return chunk.get(&"data") != null


# --- what can stand where ----------------------------------------------------------------------------------

func _get_lamps() -> Array[Transform3D]:
	var result: Array[Transform3D] = []
	if has_own_look():
		var data: PackedFloat32Array = (chunk.get(&"data") as Resource).get(&"lamps")
		for index: int in floori(float(data.size()) / float(LAMP_STRIDE)):
			var o: int = index * LAMP_STRIDE
			result.append(Transform3D(Basis(Vector3.UP, data[o + 3]), Vector3(data[o], data[o + 1], data[o + 2])))
	elif chunk.get(&"lamp_transforms") is Array:
		# The chunk's own list loses the dead lamps later, so the full one is kept on it.
		if not chunk.has_meta(ALL_LAMPS):
			chunk.set_meta(ALL_LAMPS, (chunk.get(&"lamp_transforms") as Array).duplicate())
		for lamp: Transform3D in chunk.get_meta(ALL_LAMPS):
			result.append(lamp)
	return result


## Front of a lot, chunk-local: origin on the ground in the middle of the facade, +Z out to the street.
func get_front(lot: Dictionary) -> Transform3D:
	var rect: Rect2 = lot["rect"]
	var turn: Basis = Basis(Vector3.UP, float(lot["facing"]))
	var out: Vector3 = turn * Vector3.BACK
	var half: float = absf(out.x) * rect.size.x * 0.5 + absf(out.z) * rect.size.y * 0.5
	return Transform3D(turn, Vector3(rect.get_center().x, 0.0, rect.get_center().y) + out * half - _origin)


static func get_front_width(lot: Dictionary) -> float:
	var rect: Rect2 = lot["rect"]
	return rect.size.x if absf(sin(float(lot["facing"]))) < 0.5 else rect.size.y


func _plan(coord: Vector2i) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash("%s|%s" % [layout.district_id, coord])
	_all_lamps = _get_lamps()
	var lots: Array[Dictionary] = []
	var area: Rect2 = layout.chunk_rect(coord)
	for lot: Dictionary in layout.lots:
		if area.has_point((lot["rect"] as Rect2).get_center()):
			lots.append(lot)
	if not has_own_look():
		_plan_walls(rng, lots, coord)
	for row: Dictionary in NeighbourhoodRules.get_props(district):
		_plan_row(rng, row, lots, area)


func _add(prop: StringName, row: Dictionary, threshold: float, at: Transform3D, data: Color = Color.BLACK) -> void:
	var item: Item = Item.new()
	item.prop = prop
	item.row = row
	item.threshold = threshold
	item.at = at
	item.data = data
	items.append(item)
	if not _by_prop.has(prop):
		_by_prop[prop] = []
	_by_prop[prop].append(item)
	if not _is_on_the_house(prop):
		var cell: Vector3i = _get_cell(item)
		if not _cells.has(cell):
			_cells[cell] = []
		_cells[cell].append(item)


## Tags, shutters and lamps repeat one mesh; everything else is joined by cells.
static func _is_on_the_house(prop: StringName) -> bool:
	return prop == TAG or prop == SHUTTER or prop == LAMP


static func _get_cell(item: Item) -> Vector3i:
	return Vector3i(floori(item.at.origin.x / CELL_M), floori(item.at.origin.z / CELL_M), 1 if FAR_PROPS.has(item.prop) else 0)


## Old chunk format: tags on the walls, shutters on the shops, lamps that do not burn.
func _plan_walls(rng: RandomNumberGenerator, lots: Array[Dictionary], coord: Vector2i) -> void:
	var rules: Dictionary = NeighbourhoodRules.get_data()
	var shops: Dictionary[String, bool] = {}
	for plan: Dictionary in DistrictGenerator.plan_chunk(layout, coord):
		if bool(plan.get("shop", false)):
			shops[str(plan["id"])] = bool(plan.get("shop_open", true))
	var tags: int = 0
	for lot: Dictionary in lots:
		var kind: StringName = lot["kind"]
		var front: Transform3D = get_front(lot)
		var wide: float = get_front_width(lot)
		if SHOP_KINDS.has(kind) and kind != &"grocery" and shops.get(str(lot["id"]), false):
			var opens_at: float = rng.randf()
			_add(SHUTTER, {"look": "shops"}, opens_at, front * Transform3D(Basis.IDENTITY.scaled(Vector3(maxf(wide - 1.6, 2.0), 1.0, 1.0)), Vector3(0.0, 0.0, EPSILON_M)))
			if rng.randf() < SHUTTER_TAG_SHARE:
				var broad: float = clampf(wide * rng.randf_range(0.3, 0.55), 2.2, 5.0)
				var spot: Vector3 = Vector3(rng.randf_range(-0.5, 0.5) * (wide - 1.6 - broad), rng.randf_range(1.3, 1.7), EPSILON_M * 2.6)
				_add(TAG, {"look": "graffiti"}, _tag_threshold(opens_at), front * Transform3D(Basis.IDENTITY.scaled(Vector3(broad, broad * 0.42, 1.0)), spot), Color(rng.randf(), rng.randf() * 0.6, 0.0))
		if not WALL_KINDS.has(kind) or tags >= StationData.i(rules["graffiti_max_per_chunk"]) or rng.randf() > StationData.f(rules["graffiti_per_wall"]):
			continue
		var count: int = rng.randi_range(1, 2)
		for _tag: int in count:
			var broad: float = minf(rng.randf_range(2.0, 4.4), wide * 0.7)
			var size: Vector2 = Vector2(broad, broad * rng.randf_range(0.38, 0.48))
			var x: float = rng.randf_range(-wide * 0.5 + size.x * 0.6, wide * 0.5 - size.x * 0.6)
			var at: Transform3D = front * Transform3D(Basis.IDENTITY.scaled(Vector3(size.x, size.y, 1.0)), Vector3(x, size.y * 0.5 + rng.randf_range(0.35, 0.8), EPSILON_M * 2.0))
			_add(TAG, {"look": "graffiti"}, rng.randf(), at, Color(rng.randf(), rng.randf(), 0.0))
			tags += 1
	for index: int in _all_lamps.size():
		_add(LAMP, {"look": "lamps"}, rng.randf(), _all_lamps[index])


## The paint on a shutter goes before (or with) the shutter itself: the threshold of a tag that is gone at the crime level
## where the shop with [param opens_at] opens.
static func _tag_threshold(opens_at: float) -> float:
	for crime: int in range(100, -1, -1):
		if NeighbourhoodRules.get_share(&"shops", float(crime)) > opens_at:
			return NeighbourhoodRules.get_share(&"graffiti", float(crime))
	return 0.0


func _plan_row(rng: RandomNumberGenerator, row: Dictionary, lots: Array[Dictionary], area: Rect2) -> void:
	var prop: StringName = StringName(str(row["prop"]))
	match str(row["place"]):
		"lamp":
			for lamp: Transform3D in _all_lamps:
				if rng.randf() < StationData.f(row["share"]):
					_add(prop, row, NeighbourhoodRules.get_threshold(row, rng.randf()), _beside_lamp(prop, lamp, rng))
		"shop":
			for lot: Dictionary in lots:
				if SHOP_KINDS.has(lot["kind"]) and rng.randf() < StationData.f(row["share"]):
					var side: float = (get_front_width(lot) * 0.5 - 1.7) * (1.0 if rng.randf() < 0.5 else -1.0)
					_add(prop, row, NeighbourhoodRules.get_threshold(row, rng.randf()), get_front(lot) * Transform3D(Basis.IDENTITY, Vector3(side, 0.0, 0.75 if StreetProps.SOLID_SIZES.has(prop) else 0.1)))
		"wall":
			_plan_wall_row(rng, row, prop, lots)
		"loc":
			var spot: Dictionary = layout.get_location(StringName(str(row["loc"])))
			if not spot.is_empty() and area.has_point(Vector2((spot["position"] as Vector3).x, (spot["position"] as Vector3).z)):
				_add(prop, row, NeighbourhoodRules.get_threshold(row, 0.5), Transform3D(Basis(Vector3.UP, float(spot.get("yaw", 0.0))), (spot["position"] as Vector3) - _origin))
		"at":
			var point: Array = StationData.list(row["at"])
			var at: Vector2 = Vector2(StationData.f(point[0]), StationData.f(point[1]))
			if area.has_point(at):
				_add(prop, row, NeighbourhoodRules.get_threshold(row, 0.0), Transform3D(Basis(Vector3.UP, StationData.f(row.get("yaw", 0.0))), Vector3(at.x, 0.12, at.y) - _origin))


## Free side walls for a mural, fronts for lanterns.
func _plan_wall_row(rng: RandomNumberGenerator, row: Dictionary, prop: StringName, lots: Array[Dictionary]) -> void:
	var walls: Array[Dictionary] = lots.filter(func(lot: Dictionary) -> bool: return WALL_KINDS.has(lot["kind"]) and get_front_width(lot) >= MIN_WALL_M)
	var left: int = StationData.i(row["count"])
	while left > 0 and not walls.is_empty():
		var lot: Dictionary = walls.pop_at(rng.randi_range(0, walls.size() - 1))
		var front: Transform3D = get_front(lot)
		var at: Transform3D = front * Transform3D(Basis.IDENTITY, Vector3(rng.randf_range(-0.3, 0.3) * get_front_width(lot), LANTERN_Y, EPSILON_M))
		if prop == &"mural":
			var side: Transform3D = _side_wall(lot, lots)
			if side == Transform3D.IDENTITY:
				continue
			at = side
		_add(prop, row, NeighbourhoodRules.get_threshold(row, rng.randf()), at)
		left -= 1


## A side of the house with nothing in front of it (a street or a yard), or IDENTITY.
func _side_wall(lot: Dictionary, lots: Array[Dictionary]) -> Transform3D:
	var rect: Rect2 = lot["rect"]
	var front: Transform3D = get_front(lot)
	for sign_: float in [-1.0, 1.0]:
		var out: Vector3 = front.basis.x * sign_
		var half: float = absf(out.x) * rect.size.x * 0.5 + absf(out.z) * rect.size.y * 0.5
		var deep: float = absf(out.x) * rect.size.y + absf(out.z) * rect.size.x
		var center: Vector3 = Vector3(rect.get_center().x, 0.0, rect.get_center().y)
		var look: Vector3 = center + out * (half + 4.0)
		var open: bool = deep > 8.0
		for other: Dictionary in lots:
			open = open and not (other["rect"] as Rect2).has_point(Vector2(look.x, look.z))
		if open:
			return Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), center + out * (half + EPSILON_M) + Vector3(0.0, MURAL_AT_Y, 0.0) - _origin)
	return Transform3D.IDENTITY


static func _beside_lamp(prop: StringName, lamp: Transform3D, rng: RandomNumberGenerator) -> Transform3D:
	# The lamp's arm (+X) reaches over the road, so -X looks at the houses.
	match prop:
		&"string_lights", &"city_flag":
			return lamp * Transform3D(Basis(Vector3.UP, PI * 0.5) if prop == &"city_flag" else Basis.IDENTITY, Vector3.ZERO)
		&"wreck":
			return lamp * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.08, 0.08)), Vector3(1.9, -0.12, LAMP_SIDE_M * 2.0))
	var side: float = LAMP_SIDE_M if rng.randf() < 0.5 else -LAMP_SIDE_M
	return lamp * Transform3D(Basis(Vector3.UP, -PI * 0.5 + (rng.randf_range(-0.3, 0.3) if prop in [&"trash_bags", &"sofa", &"barrel"] else 0.0)), Vector3(-0.35, 0.0, side))


# --- the present state --------------------------------------------------------------------------------------

func is_wanted(item: Item, crime: float) -> bool:
	if item.row.has("look"):
		var share: float = NeighbourhoodRules.get_share(StringName(str(item.row["look"])), crime)
		# Tags are there below their share; a shutter is down and a lamp dead above the share of open shops / burning lamps.
		return item.threshold < share if item.prop == TAG else item.threshold >= share
	return NeighbourhoodRules.is_wanted(item.row, item.threshold, crime)


## Changes up to [param budget] things that [param can_change] allows. Returns how many changed.
func refresh(can_change: Callable, budget: int) -> int:
	if items.is_empty():
		return 0
	var crime: float = CrimeSystem.get_crime(district)
	var touched: Dictionary[StringName, bool] = {}
	var changed: int = 0
	for _step: int in items.size():
		var item: Item = items[_cursor]
		_cursor = (_cursor + 1) % items.size()
		if is_wanted(item, crime) == item.on or not can_change.call(global_transform * item.at.origin):
			continue
		item.on = not item.on
		touched[item.prop] = true
		if not _is_on_the_house(item.prop) and not _dirty.has(_get_cell(item)):
			_dirty.append(_get_cell(item))
		changed += 1
		if changed >= budget:
			break
	for prop: StringName in touched:
		_rebuild(prop)
	return changed


## Things of [param prop] that stand now.
func count_on(prop: StringName) -> int:
	var count: int = 0
	for item: Item in _by_prop.get(prop, []):
		count += 1 if item.on else 0
	return count


func count_all(prop: StringName) -> int:
	return _by_prop.get(prop, []).size()


func _rebuild(prop: StringName) -> void:
	var shown: Array = _by_prop[prop].filter(func(item: Item) -> bool: return item.on)
	if prop == LAMP:
		_apply_lamps(shown)
	if _nodes.has(prop):
		_nodes[prop].queue_free()
		_nodes.erase(prop)
	_rebuild_solids(prop, shown)
	if shown.is_empty() or not _is_on_the_house(prop):
		return
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = prop == TAG
	mm.mesh = _get_mesh(prop)
	mm.instance_count = shown.size()
	for index: int in shown.size():
		mm.set_instance_transform(index, (shown[index] as Item).at)
		if prop == TAG:
			mm.set_instance_custom_data(index, (shown[index] as Item).data)
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.name = "Look_%s" % prop
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.layers = Constants.RENDER_LAYER_WORLD
	# Measured to the middle of the chunk's things, so the range covers the whole chunk.
	node.visibility_range_end = (FAR_VIEW_M if prop == LAMP else TAG_VIEW_M) + layout.chunk_size * 0.5
	add_child(node)
	_nodes[prop] = node


## Joins the things of one waiting cell, the nearest to [param eye] first. False when nothing waits.
func build_next(eye: Vector3) -> bool:
	if _dirty.is_empty():
		return false
	var best: int = 0
	var nearest: float = INF
	for index: int in _dirty.size():
		var middle: Vector3 = global_position + Vector3((float(_dirty[index].x) + 0.5) * CELL_M, eye.y - global_position.y, (float(_dirty[index].y) + 0.5) * CELL_M)
		var distance: float = middle.distance_squared_to(eye)
		if distance < nearest:
			nearest = distance
			best = index
	_build_cell(_dirty.pop_at(best))
	return true


func _build_cell(cell: Vector3i) -> void:
	if _cell_nodes.has(cell):
		_cell_nodes[cell].queue_free()
		_cell_nodes.erase(cell)
	var tools: Dictionary[StringName, SurfaceTool] = {}
	for item: Item in _cells[cell]:
		if not item.on:
			continue
		var mesh: ArrayMesh = StreetProps.get_mesh(item.prop)
		for surface: int in mesh.get_surface_count():
			var key: StringName = StringName(mesh.surface_get_name(surface))
			if not tools.has(key):
				tools[key] = SurfaceTool.new()
				tools[key].begin(Mesh.PRIMITIVE_TRIANGLES)
			tools[key].append_from(mesh, surface, item.at)
	if tools.is_empty():
		return
	var joined: ArrayMesh = ArrayMesh.new()
	for key: StringName in tools:
		tools[key].commit(joined)
		joined.surface_set_material(joined.get_surface_count() - 1, WorldMaterials.get_material(key))
	var node: MeshInstance3D = MeshInstance3D.new()
	node.name = "Street_%d_%d_%d" % [cell.x, cell.y, cell.z]
	node.mesh = joined
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.layers = Constants.RENDER_LAYER_WORLD
	node.visibility_range_end = (FAR_VIEW_M if cell.z == 1 else VIEW_M) + CELL_HALF_DIAGONAL_M
	add_child(node)
	_cell_nodes[cell] = node


static func _get_mesh(prop: StringName) -> Mesh:
	match prop:
		TAG:
			if _tag_mesh == null:
				_tag_mesh = QuadMesh.new()
				_tag_mesh.size = Vector2.ONE
				var paint: ShaderMaterial = ShaderMaterial.new()
				paint.shader = load(TAG_SHADER) as Shader
				_tag_mesh.material = paint
			return _tag_mesh
		SHUTTER:
			if _shutter_mesh == null:
				_shutter_mesh = _make_shutter()
			return _shutter_mesh
		LAMP:
			if _lamp_dead == null:
				_lamp_dead = PropKit.lamp_mesh().duplicate() as ArrayMesh
				for surface: int in _lamp_dead.get_surface_count():
					var key: StringName = StringName(_lamp_dead.surface_get_name(surface))
					_lamp_dead.surface_set_material(surface, WorldMaterials.get_material(&"metal_dark" if key == &"lamp_glow" else key))
			return _lamp_dead
	return null


## A rolled-down shutter one metre wide (stretched to the shop): slats and a lock bar.
static func _make_shutter() -> ArrayMesh:
	var mb: WorldMeshBuilder = WorldMeshBuilder.new()
	var steel: Color = Color(0.4, 0.42, 0.44)
	var high: float = (SHUTTER_TOP_M - SHUTTER_BOTTOM_M) / float(SHUTTER_SLATS)
	for slat: int in SHUTTER_SLATS:
		var low: float = SHUTTER_BOTTOM_M + float(slat) * high
		mb.add_quad_auto(&"person", Vector3(-0.5, low, 0.03), Vector3(0.5, low, 0.03), Vector3(0.5, low + high, 0.0), Vector3(-0.5, low + high, 0.0), Vector3(0.0, 0.16, 1.0).normalized(), steel.darkened(0.06 * float(slat % 2)))
	mb.add_box(&"person", Transform3D(Basis.IDENTITY, Vector3(0.0, SHUTTER_BOTTOM_M, 0.02)), Vector3(1.0, 0.07, 0.06), steel.darkened(0.45))
	mb.add_box(&"person", Transform3D(Basis.IDENTITY, Vector3(0.0, SHUTTER_TOP_M + 0.04, 0.0)), Vector3(1.0, 0.16, 0.12), steel.darkened(0.3))
	var instance: MeshInstance3D = mb.commit_instance("Shutter", false)
	var mesh: ArrayMesh = instance.mesh as ArrayMesh
	mesh.surface_set_material(0, WorldMaterials.get_material(&"person"))
	instance.free()
	return mesh


## The chunk's own lamps burn only where no dead one stands (and only they give light).
func _apply_lamps(dead: Array) -> void:
	var off: Dictionary[Vector3, bool] = {}
	for item: Item in dead:
		off[item.at.origin.snappedf(0.01)] = true
	var lit: Array[Transform3D] = _all_lamps.filter(func(lamp: Transform3D) -> bool: return not off.has(lamp.origin.snappedf(0.01)))
	chunk.set(&"lamp_transforms", lit)
	for node: Node in chunk.get_children():
		var lamps: MultiMeshInstance3D = node as MultiMeshInstance3D
		if lamps == null or not String(lamps.name).begins_with("Lamps"):
			continue
		if not lamps.has_meta(&"all"):
			var all: Array[Transform3D] = []
			for index: int in lamps.multimesh.instance_count:
				all.append(lamps.multimesh.get_instance_transform(index))
			lamps.set_meta(&"all", all)
		var burning: int = 0
		for lamp: Transform3D in lamps.get_meta(&"all"):
			if not off.has(lamp.origin.snappedf(0.01)):
				lamps.multimesh.set_instance_transform(burning, lamp)
				burning += 1
		lamps.multimesh.visible_instance_count = burning
	if not _lamps_asked:
		_lamps_asked = true
		_refresh_light_pool.call_deferred()


func _refresh_light_pool() -> void:
	_lamps_asked = false
	var streamer: Node = chunk.get_parent() if is_instance_valid(chunk) else null
	if streamer != null and streamer.is_inside_tree() and streamer.has_method(&"_refresh_lamps"):
		streamer.call(&"_refresh_lamps")


func _rebuild_solids(prop: StringName, shown: Array) -> void:
	for node: Node in _body.get_children():
		if node.get_meta(&"prop") == prop:
			node.queue_free()
	if not StreetProps.SOLID_SIZES.has(prop):
		return
	var size: Vector3 = StreetProps.SOLID_SIZES[prop]
	for item: Item in shown:
		var shape: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = size
		shape.shape = box
		shape.set_meta(&"prop", prop)
		shape.transform = item.at * Transform3D(Basis.IDENTITY, Vector3(0.0, size.y * 0.5, 0.0))
		_body.add_child(shape)
