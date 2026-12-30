class_name CityLayout
extends RefCounted
## The whole city as data: all seven DistrictLayouts joined. Answers "which district is this", "where is this
## location", "which layout owns this chunk", and holds the shared RoadNetwork. Cheap to keep; built once by
## CityLayout.get_city() (the saved layouts in data/districts/layout/, or the layout builders when a file is missing).

const DIR: String = "res://data/districts/layout/"
const BUILDER_DIR: String = "res://world/generator/layouts/"
const LANDMARK_LOCATION: String = "loc_%s_%s"

## Layouts by district index (CityPlan order; never null).
var layouts: Array[DistrictLayout] = []
var _net: RoadNetwork = null
var _by_chunk: Dictionary[Vector2i, DistrictLayout] = {}
var _locations: Dictionary[StringName, Dictionary] = {}

static var _city: CityLayout = null


## The shared instance.
static func get_city() -> CityLayout:
	if _city == null:
		_city = CityLayout.new()
		_city.load_all()
	return _city


## Drops the shared instance (after a layout was rebuilt; tests).
static func clear_cache() -> void:
	_city = null


static func path_of(id: StringName) -> String:
	return DIR + "%s_layout.tres" % String(id)


## Runs the layout builder of district [param id] (world/generator/layouts/layout_<id>.gd).
static func build_district(id: StringName, seed_value: int = -1) -> DistrictLayout:
	var script: GDScript = load(BUILDER_DIR + "layout_%s.gd" % String(id)) as GDScript
	if script == null:
		push_error("CityLayout: no layout builder for %s" % id)
		return LayoutKit.start(maxi(CityPlan.DISTRICT_IDS.find(id), 0), 0, &"south_brick")
	return (script.call(&"build") if seed_value < 0 else script.call(&"build", seed_value)) as DistrictLayout


func load_all() -> void:
	var list: Array[DistrictLayout] = []
	for id: StringName in CityPlan.DISTRICT_IDS:
		var lay: DistrictLayout = null
		if ResourceLoader.exists(path_of(id)):
			lay = load(path_of(id)) as DistrictLayout
		list.append(lay if lay != null else build_district(id))
	set_layouts(list)


## Uses these layouts (by district index).
func set_layouts(list: Array[DistrictLayout]) -> void:
	layouts = list
	_net = null
	_by_chunk.clear()
	_locations.clear()
	for lay: DistrictLayout in layouts:
		for c: Vector2i in lay.chunks:
			_by_chunk[c] = lay
		for loc: Dictionary in lay.locations:
			_add_location(loc.get("id", &""), loc.get("position", Vector3.ZERO), float(loc.get("yaw", 0.0)), lay.district_index,
					str(loc.get("provided_by", "district")))
		for lm: Dictionary in lay.landmarks:
			_add_landmark_spots(lm, lay.district_index)


func _add_location(id: StringName, at: Vector3, yaw: float, district: int, owner_name: String) -> void:
	_locations[id] = {"id": id, "position": at, "yaw": yaw, "district": district, "provided_by": owner_name}


func _add_landmark_spots(lm: Dictionary, district: int) -> void:
	var path: String = str(lm.get("script", ""))
	if not ResourceLoader.exists(path):
		return
	var script: GDScript = load(path) as GDScript
	if script == null:
		return
	var xf: Transform3D = Transform3D(Basis(Vector3.UP, float(lm.get("yaw", 0.0))), lm["position"])
	var spots: Dictionary = script.call(&"get_spots")
	var yaws: Dictionary = script.call(&"get_spot_yaws")
	for spot: Variant in spots.keys():
		_add_location(StringName(LANDMARK_LOCATION % [String(lm["id"]), str(spot)]), xf * (spots[spot] as Vector3),
				float(lm.get("yaw", 0.0)) + float(yaws.get(spot, 0.0)), district, "landmark")


## Layout of district [param index].
func get_layout(index: int) -> DistrictLayout:
	return layouts[clampi(index, 0, layouts.size() - 1)]


## Layout that owns chunk [param c] (null = no chunk there).
func layout_of_chunk(c: Vector2i) -> DistrictLayout:
	return _by_chunk.get(c, null)


## Every chunk that a layout owns.
func all_chunks() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c: Vector2i in _by_chunk.keys():
		out.append(c)
	return out


## District index at a world position.
func district_at(p: Vector3) -> int:
	return CityPlan.district_at(p)


## The roads of the city (built at the first call, some tens of milliseconds).
func get_network() -> RoadNetwork:
	if _net == null:
		_net = RoadNetwork.build(layouts, CityFrame.roads())
	return _net


## Location ids of all districts and landmarks.
func get_location_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in _locations.keys():
		out.append(id)
	return out


## {id, position, yaw, district, provided_by} or an empty dictionary.
func get_location(id: StringName) -> Dictionary:
	return _locations.get(id, {})


## The lot with [param id] in any district (empty = none).
func get_lot(id: StringName) -> Dictionary:
	for lay: DistrictLayout in layouts:
		var l: Dictionary = lay.get_lot(id)
		if not l.is_empty():
			return l
	return {}
