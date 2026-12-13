class_name CityMapData
extends Resource
## The whole-city outline for the map views (CLAUDE.md §7.2, partA): district areas, sea, river, bridges,
## ring road, coast road and the river tunnel, in WORLD metres (x = east, z = south), on the same grid as
## DistrictLayout (chunk (cx, cy) = x cx*500.., z cy*500..; the South Quarter = x 1000-2000, z 1500-2500).
## Only the South Quarter has real streets yet (its DistrictLayout); the other districts are areas with
## their name until their layouts exist. Values are a map proposal in ui/map/data/city_map_data.tres.

## Everything the map may show (pan limit and the "whole city" zoom).
@export var map_bounds: Rect2 = Rect2(-300.0, 0.0, 3800.0, 3000.0)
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
## Bridges over the river (drawn as road over water).
@export var bridge_rects: Array[Rect2] = []
## Ring road polyline (x, z).
@export var ring_road: PackedVector2Array = PackedVector2Array()
## Coast road polyline (x, z).
@export var coast_road: PackedVector2Array = PackedVector2Array()
## River tunnel (dashed) polyline (x, z).
@export var tunnel_line: PackedVector2Array = PackedVector2Array()
## Width of the ring and coast roads on the map (m).
@export var main_road_width_m: float = 24.0
## Paths of the district street layouts drawn in detail (DistrictLayout resources).
@export var layout_paths: Array[String] = []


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


## The DistrictLayout resources listed in layout_paths that exist.
func load_layouts() -> Array[DistrictLayout]:
	var result: Array[DistrictLayout] = []
	for path: String in layout_paths:
		if not ResourceLoader.exists(path):
			continue
		var layout: DistrictLayout = load(path) as DistrictLayout
		if layout != null:
			result.append(layout)
	return result
