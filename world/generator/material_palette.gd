class_name MaterialPalette
extends RefCounted
## The palettes behind the merged materials of the city chunks. The kits name every surface by a material key;
## in a chunk all keys of one family share one material and one mesh surface (few draw calls), and the vertex
## colour says which entry of the family it is:
##   GROUND  -> surface "ground_mix"  (shaders/world_road.gdshader, palette mode)
##   FACADES -> surface "facade_mix"  (shaders/world_facade.gdshader, palette mode)
##   KIT     -> surface "kit" or a box MultiMesh (shaders/world_kit.gdshader)
##   SHOPS   -> surface "shop_mix"    (shaders/world_shop.gdshader)
## Keys outside the families keep their own WorldMaterials material and surface.
## Adding a colour: add one line here (at the END of its table: saved chunks store the index).

const SURFACE_GROUND: StringName = &"ground_mix"
const SURFACE_FACADE: StringName = &"facade_mix"
const SURFACE_KIT: StringName = &"kit"
const SURFACE_SHOP: StringName = &"shop_mix"
const PALETTE_SIZE: int = 24

const KIT_CLASS_MATTE: int = 0
const KIT_CLASS_PAINT: int = 1
const KIT_CLASS_DARK_METAL: int = 2
const KIT_CLASS_METAL: int = 3
const KIT_CLASS_GLOSS: int = 4
const KIT_CLASS_AWNING: int = 5
const KIT_CLASS_SHUTTER: int = 6
const KIT_CLASS_TILES: int = 7
const KIT_CLASS_GLASS: int = 8
const KIT_CLASS_NIGHT_LIGHT: int = 9
const KIT_CLASS_LIGHT: int = 10
const KIT_CLASS_PLANKS: int = 11
const KIT_CLASS_BLINK: int = 12
const KIT_CLASS_SCALE: float = 32.0

## Ground kinds: key, colour 1, colour 2, puddles, slab size (m), dry roughness, paint, street details, pattern.
const GROUND: Array[Array] = [
	[&"asphalt", Color(0.085, 0.085, 0.09), Color(0.15, 0.15, 0.155), 0.5, 0.0, 0.92, 0.0, 1.0, 0],
	[&"sidewalk", Color(0.42, 0.41, 0.39), Color(0.52, 0.51, 0.48), 0.35, 1.5, 0.85, 0.0, 0.0, 0],
	[&"curb", Color(0.5, 0.49, 0.46), Color(0.58, 0.57, 0.54), 0.0, 0.0, 0.8, 0.0, 0.0, 0],
	[&"ground", Color(0.1, 0.1, 0.1), Color(0.16, 0.15, 0.14), 0.6, 0.0, 0.95, 0.0, 0.0, 0],
	[&"paint_white", Color(0.75, 0.75, 0.72), Color(0.85, 0.85, 0.82), 0.0, 0.0, 0.7, 1.0, 0.0, 0],
	[&"paint_yellow", Color(0.78, 0.6, 0.12), Color(0.85, 0.68, 0.18), 0.0, 0.0, 0.7, 1.0, 0.0, 0],
	[&"asphalt_new", Color(0.07, 0.07, 0.075), Color(0.11, 0.11, 0.115), 0.35, 0.0, 0.9, 0.0, 0.0, 0],
	[&"asphalt_old", Color(0.13, 0.125, 0.12), Color(0.22, 0.21, 0.2), 0.7, 0.0, 0.95, 0.0, 1.0, 0],
	[&"cobble", Color(0.24, 0.22, 0.2), Color(0.36, 0.34, 0.31), 0.45, 0.0, 0.85, 0.0, 0.0, 1],
	[&"gravel", Color(0.38, 0.35, 0.3), Color(0.52, 0.48, 0.42), 0.4, 0.0, 0.97, 0.0, 0.0, 4],
	[&"dirt", Color(0.3, 0.22, 0.14), Color(0.4, 0.3, 0.2), 0.7, 0.0, 0.98, 0.0, 0.0, 4],
	[&"grass", Color(0.13, 0.22, 0.07), Color(0.24, 0.32, 0.12), 0.15, 0.0, 0.98, 0.0, 0.0, 3],
	[&"wheat", Color(0.58, 0.44, 0.18), Color(0.74, 0.6, 0.28), 0.0, 0.0, 0.98, 0.0, 0.0, 2],
	[&"corn", Color(0.2, 0.3, 0.09), Color(0.36, 0.44, 0.16), 0.0, 0.0, 0.98, 0.0, 0.0, 2],
	[&"concrete", Color(0.36, 0.36, 0.35), Color(0.47, 0.46, 0.44), 0.55, 4.0, 0.9, 0.0, 0.0, 0],
	[&"plaza", Color(0.5, 0.46, 0.4), Color(0.6, 0.56, 0.5), 0.35, 0.9, 0.7, 0.0, 0.0, 0],
	[&"sand", Color(0.62, 0.54, 0.38), Color(0.74, 0.66, 0.5), 0.2, 0.0, 0.98, 0.0, 0.0, 4],
	[&"ballast", Color(0.2, 0.19, 0.18), Color(0.34, 0.32, 0.3), 0.1, 0.0, 0.97, 0.0, 0.0, 4],
	[&"rock", Color(0.34, 0.3, 0.25), Color(0.5, 0.45, 0.38), 0.1, 0.0, 0.97, 0.0, 0.0, 4],
	[&"dry_grass", Color(0.36, 0.33, 0.15), Color(0.5, 0.45, 0.24), 0.1, 0.0, 0.98, 0.0, 0.0, 3],
	[&"planks", Color(0.3, 0.23, 0.16), Color(0.42, 0.34, 0.25), 0.1, 0.0, 0.9, 0.0, 0.0, 5],
	[&"court_red", Color(0.42, 0.16, 0.1), Color(0.5, 0.2, 0.13), 0.2, 0.0, 0.85, 0.0, 0.0, 0],
	[&"court_green", Color(0.1, 0.28, 0.16), Color(0.14, 0.34, 0.2), 0.2, 0.0, 0.85, 0.0, 0.0, 0],
]

## Facade kinds: key, colour 1, colour 2, mortar / rust, frame, pattern, lit share at night, roughness, reflection.
## Patterns: 0 brick, 1 stone blocks, 2 plaster, 3 sheet metal, 4 glass curtain wall, 5 planks, 6 concrete panels.
const FACADES: Array[Array] = [
	[&"facade_brick_red", Color(0.46, 0.17, 0.12), Color(0.34, 0.12, 0.09), Color(0.52, 0.49, 0.45), Color(0.74, 0.7, 0.62), 0, 0.45, 0.9, 0.35],
	[&"facade_brick_brown", Color(0.36, 0.2, 0.14), Color(0.27, 0.15, 0.11), Color(0.47, 0.44, 0.4), Color(0.8, 0.76, 0.68), 0, 0.45, 0.9, 0.35],
	[&"facade_brick_dark", Color(0.25, 0.12, 0.1), Color(0.19, 0.1, 0.08), Color(0.4, 0.38, 0.35), Color(0.85, 0.83, 0.78), 0, 0.4, 0.9, 0.35],
	[&"facade_brick_orange", Color(0.56, 0.27, 0.16), Color(0.45, 0.2, 0.13), Color(0.6, 0.56, 0.5), Color(0.32, 0.3, 0.27), 0, 0.45, 0.9, 0.35],
	[&"facade_stone_beige", Color(0.64, 0.57, 0.46), Color(0.56, 0.5, 0.4), Color(0.5, 0.46, 0.39), Color(0.3, 0.27, 0.23), 1, 0.45, 0.9, 0.35],
	[&"facade_stone_grey", Color(0.48, 0.47, 0.45), Color(0.4, 0.39, 0.38), Color(0.36, 0.35, 0.34), Color(0.8, 0.79, 0.75), 1, 0.45, 0.9, 0.35],
	[&"facade_stone_light", Color(0.74, 0.71, 0.65), Color(0.67, 0.64, 0.58), Color(0.55, 0.53, 0.48), Color(0.22, 0.22, 0.22), 1, 0.5, 0.85, 0.5],
	[&"facade_concrete", Color(0.52, 0.51, 0.49), Color(0.45, 0.44, 0.42), Color(0.33, 0.32, 0.31), Color(0.2, 0.2, 0.2), 6, 0.45, 0.92, 0.4],
	[&"facade_plaster_white", Color(0.84, 0.82, 0.77), Color(0.77, 0.74, 0.68), Color(0.6, 0.57, 0.52), Color(0.3, 0.2, 0.13), 2, 0.4, 0.92, 0.4],
	[&"facade_plaster_cream", Color(0.78, 0.68, 0.5), Color(0.7, 0.6, 0.44), Color(0.56, 0.5, 0.4), Color(0.36, 0.27, 0.2), 2, 0.4, 0.92, 0.35],
	[&"facade_plaster_blue", Color(0.42, 0.5, 0.56), Color(0.35, 0.43, 0.49), Color(0.4, 0.42, 0.42), Color(0.85, 0.84, 0.8), 2, 0.4, 0.92, 0.35],
	[&"facade_metal_grey", Color(0.46, 0.48, 0.49), Color(0.38, 0.4, 0.42), Color(0.36, 0.2, 0.11), Color(0.2, 0.21, 0.22), 3, 0.3, 0.6, 0.3],
	[&"facade_metal_blue", Color(0.2, 0.31, 0.42), Color(0.16, 0.25, 0.35), Color(0.34, 0.2, 0.12), Color(0.72, 0.73, 0.74), 3, 0.3, 0.6, 0.3],
	[&"facade_metal_rust", Color(0.38, 0.25, 0.17), Color(0.3, 0.19, 0.13), Color(0.32, 0.14, 0.06), Color(0.2, 0.18, 0.16), 3, 0.25, 0.75, 0.25],
	[&"facade_metal_green", Color(0.22, 0.34, 0.27), Color(0.17, 0.27, 0.22), Color(0.34, 0.2, 0.12), Color(0.7, 0.7, 0.68), 3, 0.3, 0.6, 0.3],
	[&"facade_glass_blue", Color(0.13, 0.2, 0.28), Color(0.1, 0.19, 0.29), Color(0.2, 0.22, 0.25), Color(0.36, 0.39, 0.42), 4, 0.55, 0.35, 1.0],
	[&"facade_glass_green", Color(0.12, 0.2, 0.19), Color(0.1, 0.21, 0.2), Color(0.2, 0.22, 0.22), Color(0.4, 0.42, 0.41), 4, 0.55, 0.35, 1.0],
	[&"facade_glass_dark", Color(0.06, 0.07, 0.085), Color(0.05, 0.065, 0.085), Color(0.12, 0.12, 0.13), Color(0.16, 0.17, 0.18), 4, 0.5, 0.35, 0.9],
	[&"facade_wood_red", Color(0.46, 0.11, 0.08), Color(0.38, 0.09, 0.07), Color(0.24, 0.07, 0.05), Color(0.84, 0.82, 0.78), 5, 0.2, 0.92, 0.3],
	[&"facade_wood_brown", Color(0.36, 0.26, 0.17), Color(0.29, 0.21, 0.14), Color(0.16, 0.11, 0.08), Color(0.78, 0.75, 0.68), 5, 0.3, 0.92, 0.3],
	[&"facade_wood_white", Color(0.8, 0.79, 0.75), Color(0.73, 0.72, 0.68), Color(0.5, 0.49, 0.46), Color(0.24, 0.27, 0.3), 5, 0.4, 0.9, 0.35],
]

## Flat-coloured parts: key -> [colour, class].
const KIT: Dictionary[StringName, Array] = {
	&"trim_stone": [Color(0.72, 0.67, 0.58), 0], &"trim_dark": [Color(0.2, 0.19, 0.18), 0],
	&"roof": [Color(0.13, 0.13, 0.14), 0], &"wood_tank": [Color(0.33, 0.24, 0.16), 11],
	&"metal_dark": [Color(0.09, 0.09, 0.095), 2], &"metal_grey": [Color(0.42, 0.43, 0.44), 3],
	&"steel_green": [Color(0.12, 0.26, 0.17), 1], &"door_wood": [Color(0.2, 0.12, 0.07), 1],
	&"bulkhead": [Color(0.16, 0.1, 0.07), 1], &"sign_board": [Color(0.08, 0.09, 0.1), 1],
	&"lamp_pole": [Color(0.1, 0.11, 0.1), 1], &"sign_green": [Color(0.05, 0.33, 0.18), 1],
	&"signal_housing": [Color(0.12, 0.12, 0.08), 1], &"wire": [Color(0.05, 0.05, 0.05), 0],
	&"rail": [Color(0.36, 0.34, 0.33), 3], &"shutter": [Color(0.62, 0.63, 0.64), 6],
	&"awning_red": [Color(0.55, 0.08, 0.07), 5], &"awning_green": [Color(0.08, 0.3, 0.16), 5],
	&"awning_blue": [Color(0.1, 0.18, 0.42), 0], &"awning_brown": [Color(0.33, 0.2, 0.1), 5],
	&"hydrant": [Color(0.62, 0.07, 0.05), 1], &"trash_can": [Color(0.14, 0.2, 0.15), 1],
	&"mailbox": [Color(0.08, 0.2, 0.48), 1], &"news_box": [Color(0.7, 0.62, 0.1), 1],
	&"camera_body": [Color(0.85, 0.86, 0.87), 1], &"car_glass": [Color(0.04, 0.05, 0.06), 8],
	&"car_trim": [Color(0.05, 0.05, 0.05), 1], &"car_chrome": [Color(0.7, 0.7, 0.72), 3],
	&"car_tire": [Color(0.03, 0.03, 0.03), 0], &"train_red": [Color(0.55, 0.08, 0.06), 1],
	&"concrete_light": [Color(0.56, 0.55, 0.52), 0], &"concrete_dark": [Color(0.36, 0.35, 0.33), 0],
	&"stone_wall": [Color(0.55, 0.5, 0.42), 0], &"roof_tiles_red": [Color(0.6, 0.24, 0.14), 7],
	&"roof_metal": [Color(0.34, 0.36, 0.38), 2], &"roof_rust": [Color(0.4, 0.22, 0.14), 1],
	&"iron_black": [Color(0.05, 0.05, 0.055), 2], &"steel_red": [Color(0.55, 0.1, 0.08), 1],
	&"steel_white": [Color(0.82, 0.82, 0.8), 1], &"steel_blue": [Color(0.12, 0.25, 0.42), 1],
	&"steel_yellow": [Color(0.8, 0.6, 0.08), 1], &"steel_rust": [Color(0.36, 0.2, 0.12), 1],
	&"steel_grey": [Color(0.4, 0.42, 0.44), 2], &"wood_light": [Color(0.5, 0.38, 0.25), 11],
	&"wood_dark": [Color(0.22, 0.15, 0.1), 11], &"window_dark": [Color(0.05, 0.065, 0.08), 8],
	&"light_warm": [Color(1.0, 0.72, 0.4), 9], &"light_white": [Color(0.9, 0.95, 1.0), 9],
	&"light_orange": [Color(1.0, 0.55, 0.16), 10], &"light_red": [Color(1.0, 0.1, 0.06), 12],
	&"neon_blue": [Color(0.2, 0.5, 1.0), 10], &"neon_red": [Color(1.0, 0.16, 0.12), 10],
	&"container_red": [Color(0.5, 0.12, 0.09), 1], &"container_blue": [Color(0.1, 0.24, 0.42), 1],
	&"container_green": [Color(0.12, 0.32, 0.2), 1], &"container_orange": [Color(0.68, 0.32, 0.08), 1],
	&"container_grey": [Color(0.5, 0.51, 0.52), 1], &"hazard_yellow": [Color(0.86, 0.66, 0.06), 1],
	&"barrier_white": [Color(0.85, 0.85, 0.82), 1], &"hedge": [Color(0.12, 0.22, 0.09), 0],
	&"awning_white": [Color(0.8, 0.78, 0.72), 0], &"brass": [Color(0.55, 0.42, 0.18), 3],
	&"copper_green": [Color(0.3, 0.48, 0.42), 1], &"paint_red": [Color(0.7, 0.07, 0.05), 1],
}

## Shop windows (open or shut by hour and crime).
const SHOPS: Array[StringName] = [&"shop_glass_lit", &"shop_glass_dark"]

static var _ground_index: Dictionary[StringName, int] = {}
static var _facade_index: Dictionary[StringName, int] = {}
static var _kit_keys: Array[StringName] = []
static var _kit_index: Dictionary[StringName, int] = {}


static func _prepare() -> void:
	if not _ground_index.is_empty():
		return
	for i: int in GROUND.size():
		_ground_index[GROUND[i][0]] = i
	for i: int in FACADES.size():
		_facade_index[FACADES[i][0]] = i
	for k: StringName in KIT.keys():
		_kit_index[k] = _kit_keys.size()
		_kit_keys.append(k)


## Index of a ground kind (-1 = not a ground key).
static func ground_index(key: StringName) -> int:
	_prepare()
	return _ground_index.get(key, -1)


static func facade_index(key: StringName) -> int:
	_prepare()
	return _facade_index.get(key, -1)


static func kit_index(key: StringName) -> int:
	_prepare()
	return _kit_index.get(key, -1)


## Vertex / instance colour of kit entry [param index].
static func kit_color(index: int) -> Color:
	_prepare()
	var e: Array = KIT[_kit_keys[clampi(index, 0, _kit_keys.size() - 1)]]
	var c: Color = e[0]
	c.a = float(int(e[1])) / KIT_CLASS_SCALE
	return c


static func kit_count() -> int:
	_prepare()
	return _kit_keys.size()


## Vertex colour of a ground surface.
static func ground_color(key: StringName, brightness: float = 1.0) -> Color:
	return Color(float(maxi(ground_index(key), 0)) / 255.0, clampf(brightness * 0.5, 0.0, 1.0), 0.0, 1.0)


## BuildingKit's facade vertex colour (window size, windowed flag, random) with the facade kind packed in.
static func facade_color(key: StringName, c: Color) -> Color:
	var code: int = maxi(facade_index(key), 0) * 8 + (1 if c.b > 0.5 else 0)
	return Color(c.r, c.g, float(code) / 255.0, c.a)


## Average wall colour of a facade for the far boxes; alpha says what windows the far shader draws.
static func facade_far_color(key: StringName) -> Color:
	var i: int = facade_index(key)
	if i < 0:
		return Color(0.45, 0.4, 0.36, 1.0)
	var e: Array = FACADES[i]
	var c: Color = (e[1] as Color).lerp(e[2], 0.5)
	c.a = 0.5 if int(e[5]) == 4 else (0.0 if int(e[5]) == 3 else 1.0)
	return c


static func _lin(c: Color, w: float) -> Vector4:
	var l: Color = c.srgb_to_linear()
	return Vector4(l.r, l.g, l.b, w)


static func _pad(list: PackedVector4Array) -> PackedVector4Array:
	list.resize(PALETTE_SIZE)
	return list


## Fills the palette uniforms of the merged ground material.
static func apply_ground(m: ShaderMaterial) -> void:
	var a: PackedVector4Array = PackedVector4Array()
	var b: PackedVector4Array = PackedVector4Array()
	var c: PackedVector4Array = PackedVector4Array()
	for e: Array in GROUND:
		a.append(_lin(e[1], float(e[3])))
		b.append(_lin(e[2], float(e[5])))
		c.append(Vector4(float(e[4]), float(e[6]), float(e[7]), float(int(e[8]))))
	m.set_shader_parameter(&"use_palette", 1.0)
	m.set_shader_parameter(&"pal_a", _pad(a))
	m.set_shader_parameter(&"pal_b", _pad(b))
	m.set_shader_parameter(&"pal_c", _pad(c))


## Fills the palette uniforms of the merged facade material.
static func apply_facades(m: ShaderMaterial) -> void:
	var a: PackedVector4Array = PackedVector4Array()
	var b: PackedVector4Array = PackedVector4Array()
	var mo: PackedVector4Array = PackedVector4Array()
	var f: PackedVector4Array = PackedVector4Array()
	for e: Array in FACADES:
		a.append(_lin(e[1], float(int(e[5]))))
		b.append(_lin(e[2], float(e[6])))
		mo.append(_lin(e[3], float(e[7])))
		f.append(_lin(e[4], float(e[8])))
	m.set_shader_parameter(&"use_palette", 1.0)
	m.set_shader_parameter(&"pal_a", _pad(a))
	m.set_shader_parameter(&"pal_b", _pad(b))
	m.set_shader_parameter(&"pal_m", _pad(mo))
	m.set_shader_parameter(&"pal_f", _pad(f))
