class_name StationMesh
extends InteriorMesh
## Mesh of the station's old ground floor: takes the "st_*" keys of StationBuilding, gives them the interior
## materials (walls with a painted dado, tiles, stained concrete) and puts every piece into the light zone of the room
## it stands in, so the whole building has one look and its light can be switched room by room.

## st_* key -> [interior key, tint].
const KEYS: Dictionary = {
	&"st_wall": [&"in_wall_dado_green", Color.WHITE], &"st_wall_white": [&"in_plaster_grey", Color(1.15, 1.13, 1.08)],
	&"st_floor": [&"in_floor_checker", Color(0.86, 0.86, 0.84)], &"st_concrete": [&"in_floor_concrete", Color.WHITE],
	&"st_ceiling": [&"in_ceiling_old", Color(1.1, 1.1, 1.1)], &"st_wood": [&"in_wood", Color(0.36, 0.22, 0.12)],
	&"st_wood_top": [&"in_wood", Color(0.52, 0.33, 0.18)], &"st_locker": [&"in_metal", Color(0.34, 0.43, 0.39)],
	&"st_steel": [&"in_metal", Color(0.5, 0.51, 0.52)], &"st_bars": [&"in_metal", Color(0.15, 0.155, 0.16)],
	&"st_box": [&"in_solid", Color(0.56, 0.41, 0.25)], &"st_plank": [&"in_crate", Color(0.8, 0.76, 0.7)],
	&"st_board": [&"in_solid", Color(0.86, 0.87, 0.85)],
	&"st_chair": [&"in_fabric", Color(0.17, 0.23, 0.36)], &"st_fabric": [&"in_fabric", Color(0.18, 0.2, 0.22)],
	&"st_screen_off": [&"in_gloss", Color(0.03, 0.035, 0.04)], &"st_screen_on": [&"in_glow", Color(0.1, 0.19, 0.22)],
	&"st_tube": [&"in_lamp", Color(0.95, 0.98, 1.0)], &"st_tube_dead": [&"in_solid", Color(0.45, 0.46, 0.46)],
	&"st_radio": [&"in_metal", Color(0.2, 0.23, 0.19)], &"st_led": [&"in_glow", Color(0.2, 0.9, 0.35)],
	&"st_led_red": [&"in_glow", Color(0.95, 0.18, 0.1)], &"st_rubber": [&"in_solid", Color(0.06, 0.06, 0.06)],
	&"st_paper": [&"in_solid", Color(0.8, 0.78, 0.7)], &"st_flag_blue": [&"in_metal", Color(0.12, 0.2, 0.42)],
	&"st_yellow": [&"in_solid", Color(0.75, 0.6, 0.12)],
}
## Light zones of the ground floor: id -> [x / z rectangle, level, share of daylight].
const ZONES: Dictionary = {
	&"lobby": [Rect2(-5.0, -7.6, 10.0, 7.6), 0.62, 0.3], &"staff_room": [Rect2(-13.0, -7.6, 8.0, 7.6), 0.55, 0.25],
	&"locker_room": [Rect2(5.0, -7.6, 8.0, 7.6), 0.55, 0.12], &"corridor": [Rect2(-13.0, -10.0, 26.0, 2.4), 0.5, 0.05],
	&"cells": [Rect2(-13.0, -22.0, 7.0, 12.0), 0.5, 0.05], &"garage": [Rect2(0.0, -22.0, 13.0, 12.0), 0.62, 0.1],
	&"stairs": [Rect2(-6.0, -22.0, 6.0, 12.0), 0.4, 0.0],
}

## Off: everything stays in [member zone] (things outside: 0).
var by_room: bool = true


## Zones of the ground floor as a light set (the same index order as [method zone_at]).
static func make_lights() -> LandmarkLights:
	var l: LandmarkLights = LandmarkLights.new(InteriorMaterials.new())
	for id: StringName in ZONES.keys():
		l.add_zone(id, InteriorKit.LAMP_COLD.lerp(InteriorKit.LAMP_NEUTRAL, 0.5), float(ZONES[id][1]), float(ZONES[id][2]), 0, ZONES[id][0])
	return l


## Index of the room at a point (0 = outside).
static func zone_at(p: Vector3) -> int:
	var k: int = 0
	for id: StringName in ZONES.keys():
		k += 1
		if (ZONES[id][0] as Rect2).grow(0.02).has_point(Vector2(p.x, p.z)):
			return k
	return 0


func _place(at: Vector3) -> void:
	if by_room:
		zone = zone_at(at)
	floor_y = StationMaterials.FLOOR_Y


func add_quad(mat_key: StringName, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3,
		uvs: PackedVector2Array, uv2s: PackedVector2Array, color: Color = DEFAULT_COLOR) -> void:
	if KEYS.has(mat_key):
		_place((a + c) * 0.5)
		super(KEYS[mat_key][0], a, b, c, d, normal, uvs, uv2s, color * (KEYS[mat_key][1] as Color))
	else:
		super(mat_key, a, b, c, d, normal, uvs, uv2s, color)


func add_box(mat_key: StringName, xform: Transform3D, size: Vector3, color: Color = DEFAULT_COLOR,
		skip_bottom: bool = true) -> void:
	if KEYS.has(mat_key):
		_place(xform.origin)
		super(KEYS[mat_key][0], xform, size, color * (KEYS[mat_key][1] as Color), skip_bottom)
	else:
		super(mat_key, xform, size, color, skip_bottom)


## The mesh with the materials of [param lights].
func to_instance(node_name: String, lights: LandmarkLights, cast_shadows: bool = true) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = build_bare()
	lights.materials.apply_to(mi)
	if not cast_shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
