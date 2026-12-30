class_name CityMapData
extends Resource
## The whole-city outline for the map views (CLAUDE.md §7.2, partA): map limits, district areas (tint, name, crime
## number), sea and river, in WORLD metres (x = east, z = south). from_city() reads it from CityPlan; the streets, blocks
## and rails come from CityMapMesh.

## Everything the map may show (pan limit and the "whole city" zoom).
@export var map_bounds: Rect2 = Rect2(-450.0, 0.0, 3950.0, 3500.0)
## The city on land (the chunk grid).
@export var city_bounds: Rect2 = Rect2(0.0, 0.0, 3500.0, 3000.0)
## District areas: rectangle i belongs to district district_rect_index[i] (0 South Quarter ... 6 Outskirts).
## A district's first rectangle is its main area (its name goes there).
@export var district_rects: Array[Rect2] = []
@export var district_rect_index: Array[int] = []
## Sea (west).
@export var sea_rects: Array[Rect2] = []
## River band (flows east -> west into the sea).
@export var river_rects: Array[Rect2] = []


## The outline of the real city (CityPlan).
static func from_city() -> CityMapData:
	var d: CityMapData = CityMapData.new()
	for i: int in CityPlan.DISTRICT_RECTS.keys():
		d.district_rects.append(CityPlan.DISTRICT_RECTS[i])
		d.district_rect_index.append(i)
	# The Outskirts: the strip south of the ring road first (their name goes there), the old base, the east wing.
	for r: Rect2 in [Rect2(0.0, 2500.0, 3500.0, 500.0), Rect2(1500.0, 3000.0, 1000.0, 500.0), Rect2(2940.0, 0.0, 560.0, 1380.0), Rect2(2940.0, 1500.0, 560.0, 1000.0)]:
		d.district_rects.append(r)
		d.district_rect_index.append(CityPlan.OUTSKIRTS)
	d.sea_rects = [Rect2(d.map_bounds.position.x, d.map_bounds.position.y, CityPlan.SHORE_X - d.map_bounds.position.x, d.map_bounds.size.y)]
	d.river_rects = [Rect2(CityPlan.RIVER_X0, CityPlan.RIVER_Z0, d.map_bounds.end.x - CityPlan.RIVER_X0, CityPlan.RIVER_Z1 - CityPlan.RIVER_Z0)]
	return d


## Area rectangles of [param district].
func get_district_rects(district: int) -> Array[Rect2]:
	var result: Array[Rect2] = []
	for i: int in mini(district_rects.size(), district_rect_index.size()):
		if district_rect_index[i] == district:
			result.append(district_rects[i])
	return result


## Main area of [param district]: its first rectangle in district_rects (where its name and number go;
## e.g. the Outskirts' strip south of the ring road, CLAUDE.md §7.2). Empty Rect2 when it has none.
func get_district_label_rect(district: int) -> Rect2:
	var rects: Array[Rect2] = get_district_rects(district)
	return rects[0] if not rects.is_empty() else Rect2()


## Middle of the main area of [param district] (see [method get_district_label_rect]).
func get_district_label_point(district: int) -> Vector2:
	return get_district_label_rect(district).get_center()


## District that holds the world point [param world_xz] (-1 when none: sea, river or outside).
func district_at(world_xz: Vector2) -> int:
	for rect: Rect2 in river_rects:
		if rect.has_point(world_xz):
			return -1
	for i: int in mini(district_rects.size(), district_rect_index.size()):
		if district_rects[i].has_point(world_xz):
			return district_rect_index[i]
	return -1


## The street layouts of all districts.
func load_layouts() -> Array[DistrictLayout]:
	return CityLayout.get_city().layouts
