class_name WorldMaterials
extends RefCounted
## Cached procedural materials of the world kit (StandardMaterial3D or the small world_* shaders).
## Keys are StringNames; unknown keys fall back to a grey material (and print a warning once).

const FACADE_SHADER: Shader = preload("res://shaders/world_facade.gdshader")
const ROAD_SHADER: Shader = preload("res://shaders/world_road.gdshader")
const GLOW_SHADER: Shader = preload("res://shaders/world_glow.gdshader")
const AWNING_SHADER: Shader = preload("res://shaders/world_awning.gdshader")
const HALO_SHADER: Shader = preload("res://shaders/world_halo.gdshader")
const KIT_SHADER: Shader = preload("res://shaders/world_kit.gdshader")
const SHOP_SHADER: Shader = preload("res://shaders/world_shop.gdshader")
const FOLIAGE_SHADER: Shader = preload("res://shaders/world_foliage.gdshader")
const FENCE_SHADER: Shader = preload("res://shaders/world_fence.gdshader")
const GRAFFITI_SHADER: Shader = preload("res://shaders/world_graffiti.gdshader")
const STEAM_SHADER: Shader = preload("res://shaders/world_steam.gdshader")
const HLOD_SHADER: Shader = preload("res://shaders/city_hlod.gdshader")

const NOISE_SIZE: int = 256
## Roll-up shutter ribs (texture size and ribs per metre).
const SHUTTER_TEX_W: int = 4
const SHUTTER_TEX_H: int = 16
const SHUTTER_RIBS_PER_M: float = 9.0
const PUDDLE_NOISE_SIZE: int = 256

## Facade keys that BuildingKit picks from.
const FACADE_KEYS: Array[StringName] = [&"facade_brick_red", &"facade_brick_brown", &"facade_brick_dark",
		&"facade_brick_orange", &"facade_stone_beige", &"facade_stone_grey"]
const AWNING_KEYS: Array[StringName] = [&"awning_red", &"awning_green", &"awning_blue", &"awning_brown"]
const CAR_PAINT_KEYS: Array[StringName] = [&"car_paint_maroon", &"car_paint_navy", &"car_paint_grey",
		&"car_paint_green", &"car_paint_beige", &"car_paint_black", &"car_paint_white"]

static var _cache: Dictionary = {}
static var _noise: NoiseTexture2D = null
static var _puddles: NoiseTexture2D = null


static func get_material(key: StringName) -> Material:
	if _cache.has(key):
		return _cache[key]
	# Interior keys ("in_*": plaster, tiles, linoleum, carpet, wood panels, corrugated metal...) live in the kit.
	var mat: Material = InteriorMaterials.create(key) if InteriorMaterials.is_interior_key(key) else _create(key)
	_cache[key] = mat
	return mat


static func get_noise_texture() -> NoiseTexture2D:
	if _noise == null:
		var fn: FastNoiseLite = FastNoiseLite.new()
		fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		fn.frequency = 0.02
		fn.fractal_octaves = 4
		_noise = NoiseTexture2D.new()
		_noise.width = NOISE_SIZE
		_noise.height = NOISE_SIZE
		_noise.seamless = true
		_noise.noise = fn
	return _noise


static func get_puddle_texture() -> NoiseTexture2D:
	if _puddles == null:
		var fn2: FastNoiseLite = FastNoiseLite.new()
		_puddles = NoiseTexture2D.new()
		_puddles.width = PUDDLE_NOISE_SIZE
		_puddles.height = PUDDLE_NOISE_SIZE
		_puddles.seamless = true
		fn2.noise_type = FastNoiseLite.TYPE_SIMPLEX
		fn2.frequency = 0.03
		fn2.fractal_octaves = 3
		fn2.seed = 11
		_puddles.noise = fn2
	return _puddles


## Rib profile of a roll-up shutter: one rib per texture repeat (light face, dark groove).
static func _shutter_texture() -> ImageTexture:
	var img: Image = Image.create_empty(SHUTTER_TEX_W, SHUTTER_TEX_H, true, Image.FORMAT_RGB8)
	for y: int in SHUTTER_TEX_H:
		var t: float = float(y) / float(SHUTTER_TEX_H)
		var v: float = 0.78 + 0.22 * sin(t * PI)
		if t > 0.85:
			v = 0.42
		for x: int in SHUTTER_TEX_W:
			img.set_pixel(x, y, Color(v, v, v))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _std(color: Color, roughness: float, metallic: float = 0.0) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	return m


static func _facade(brick: Color, brick2: Color, mortar: Color, stone: float, frame: Color) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = FACADE_SHADER
	m.set_shader_parameter(&"brick_color", brick)
	m.set_shader_parameter(&"brick_color_2", brick2)
	m.set_shader_parameter(&"mortar_color", mortar)
	m.set_shader_parameter(&"stone_mode", stone)
	m.set_shader_parameter(&"frame_color", frame)
	return m


static func _road(c1: Color, c2: Color, puddles: float, slab: float, dry_rough: float, paint: float) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = ROAD_SHADER
	m.set_shader_parameter(&"base_color", c1)
	m.set_shader_parameter(&"base_color_2", c2)
	m.set_shader_parameter(&"noise_tex", get_noise_texture())
	m.set_shader_parameter(&"puddle_tex", get_puddle_texture())
	m.set_shader_parameter(&"puddle_amount", puddles)
	m.set_shader_parameter(&"slab_size", slab)
	m.set_shader_parameter(&"dry_roughness", dry_rough)
	m.set_shader_parameter(&"paint", paint)
	return m


static func make_glow(albedo: Color, glow: Color, day_energy: float, night_energy: float,
		texture: Texture2D = null, blink_rate: float = 0.0, blink_phase: float = 0.0) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = GLOW_SHADER
	m.set_shader_parameter(&"albedo_color", albedo)
	m.set_shader_parameter(&"glow_color", glow)
	m.set_shader_parameter(&"day_energy", day_energy)
	m.set_shader_parameter(&"night_energy", night_energy)
	m.set_shader_parameter(&"blink_rate", blink_rate)
	m.set_shader_parameter(&"blink_phase", blink_phase)
	if texture != null:
		m.set_shader_parameter(&"albedo_tex", texture)
		m.set_shader_parameter(&"use_texture", 1.0)
	return m


## Additive billboard halo (lamp heads, light bar). One material per colour / blink.
static func make_halo(color: Color, strength: float, blink_rate: float = 0.0, blink_phase: float = 0.0,
		day_strength: float = 0.0) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = HALO_SHADER
	m.set_shader_parameter(&"halo_color", color)
	m.set_shader_parameter(&"strength", strength)
	m.set_shader_parameter(&"day_strength", day_strength)
	m.set_shader_parameter(&"blink_rate", blink_rate)
	m.set_shader_parameter(&"blink_phase", blink_phase)
	return m


static func _awning(a: Color, b: Color, striped: float) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = AWNING_SHADER
	m.set_shader_parameter(&"color_a", a)
	m.set_shader_parameter(&"color_b", b)
	m.set_shader_parameter(&"striped", striped)
	return m


static func _plain(shader: Shader) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter(&"srgb_probe", Color(0.5, 0.5, 0.5))
	return m


static func _create(key: StringName) -> Material:
	var frame_light: Color = Color(0.74, 0.7, 0.62)
	match key:
		# Merged materials of the city chunks (MaterialPalette). "shop_mix:<district>" = one per district.
		&"ground_mix":
			var ground_mix: ShaderMaterial = _road(Color.BLACK, Color.BLACK, 0.5, 0.0, 0.9, 0.0)
			MaterialPalette.apply_ground(ground_mix)
			return ground_mix
		&"facade_mix":
			var facade_mix: ShaderMaterial = _plain(FACADE_SHADER)
			MaterialPalette.apply_facades(facade_mix)
			return facade_mix
		&"kit":
			return _plain(KIT_SHADER)
		&"foliage":
			return _plain(FOLIAGE_SHADER)
		&"hlod":
			return _plain(HLOD_SHADER)
		&"steam":
			return _plain(STEAM_SHADER)
		&"chain_link":
			return _plain(FENCE_SHADER)
		&"facade_brick_red":
			return _facade(Color(0.46, 0.17, 0.12), Color(0.34, 0.12, 0.09), Color(0.52, 0.49, 0.45), 0.0, frame_light)
		&"facade_brick_brown":
			return _facade(Color(0.36, 0.2, 0.14), Color(0.27, 0.15, 0.11), Color(0.47, 0.44, 0.4), 0.0, Color(0.8, 0.76, 0.68))
		&"facade_brick_dark":
			return _facade(Color(0.25, 0.12, 0.1), Color(0.19, 0.1, 0.08), Color(0.4, 0.38, 0.35), 0.0, Color(0.85, 0.83, 0.78))
		&"facade_brick_orange":
			return _facade(Color(0.56, 0.27, 0.16), Color(0.45, 0.2, 0.13), Color(0.6, 0.56, 0.5), 0.0, Color(0.32, 0.3, 0.27))
		&"facade_stone_beige":
			return _facade(Color(0.64, 0.57, 0.46), Color(0.56, 0.5, 0.4), Color(0.5, 0.46, 0.39), 1.0, Color(0.3, 0.27, 0.23))
		&"facade_stone_grey":
			return _facade(Color(0.48, 0.47, 0.45), Color(0.4, 0.39, 0.38), Color(0.36, 0.35, 0.34), 1.0, Color(0.8, 0.79, 0.75))
		&"trim_stone":
			return _std(Color(0.72, 0.67, 0.58), 0.85)
		&"trim_dark":
			return _std(Color(0.2, 0.19, 0.18), 0.8)
		&"roof":
			return _std(Color(0.13, 0.13, 0.14), 0.95)
		&"wood_tank":
			return _std(Color(0.33, 0.24, 0.16), 0.9)
		&"metal_dark":
			return _std(Color(0.06, 0.06, 0.065), 0.55, 0.6)
		&"metal_grey":
			return _std(Color(0.38, 0.39, 0.4), 0.5, 0.7)
		&"shutter":
			# Roll-up steel shutter: horizontal ribs from a tiny generated texture (UV = metres).
			var shutter: StandardMaterial3D = _std(Color(0.62, 0.63, 0.64), 0.55, 0.6)
			shutter.albedo_texture = _shutter_texture()
			shutter.uv1_scale = Vector3(1.0, SHUTTER_RIBS_PER_M, 1.0)
			shutter.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			return shutter
		&"steel_green":
			return _std(Color(0.12, 0.26, 0.17), 0.6, 0.45)
		&"door_wood":
			return _std(Color(0.2, 0.12, 0.07), 0.6)
		&"bulkhead":
			return _std(Color(0.16, 0.1, 0.07), 0.55)
		&"shop_glass_lit":
			var shop: ShaderMaterial = make_glow(Color(0.06, 0.075, 0.09), Color(1.0, 0.74, 0.42), 0.1, 1.3)
			shop.set_shader_parameter(&"pattern", 1.0)
			shop.set_shader_parameter(&"roughness", 0.1)
			return shop
		&"shop_glass_dark":
			return make_glow(Color(0.05, 0.06, 0.07), Color(0.4, 0.5, 0.7), 0.0, 0.08)
		&"sign_board":
			return _std(Color(0.08, 0.09, 0.1), 0.6)
		&"awning_red":
			return _awning(Color(0.55, 0.08, 0.07), Color(0.86, 0.83, 0.75), 1.0)
		&"awning_green":
			return _awning(Color(0.08, 0.3, 0.16), Color(0.86, 0.83, 0.75), 1.0)
		&"awning_blue":
			return _awning(Color(0.1, 0.18, 0.42), Color(0.86, 0.83, 0.75), 0.0)
		&"awning_brown":
			return _awning(Color(0.33, 0.2, 0.1), Color(0.75, 0.6, 0.35), 1.0)
		&"asphalt":
			var asphalt: ShaderMaterial = _road(Color(0.085, 0.085, 0.09), Color(0.15, 0.15, 0.155), 0.5, 0.0, 0.92, 0.0)
			asphalt.set_shader_parameter(&"street_details", 1.0)
			return asphalt
		&"sidewalk":
			return _road(Color(0.42, 0.41, 0.39), Color(0.52, 0.51, 0.48), 0.35, 1.5, 0.85, 0.0)
		&"curb":
			return _road(Color(0.5, 0.49, 0.46), Color(0.58, 0.57, 0.54), 0.0, 0.0, 0.8, 0.0)
		&"ground":
			return _road(Color(0.1, 0.1, 0.1), Color(0.16, 0.15, 0.14), 0.6, 0.0, 0.95, 0.0)
		&"paint_white":
			return _road(Color(0.75, 0.75, 0.72), Color(0.85, 0.85, 0.82), 0.0, 0.0, 0.7, 1.0)
		&"paint_yellow":
			return _road(Color(0.78, 0.6, 0.12), Color(0.85, 0.68, 0.18), 0.0, 0.0, 0.7, 1.0)
		&"lamp_pole":
			return _std(Color(0.1, 0.11, 0.1), 0.6, 0.5)
		&"lamp_glow":
			return make_glow(Color(0.85, 0.8, 0.7), Color(1.0, 0.68, 0.32), 0.0, 6.0)
		&"lamp_halo":
			return make_halo(Color(1.0, 0.6, 0.28), 0.5)
		&"lamp_glow_green":
			return make_glow(Color(0.2, 0.5, 0.25), Color(0.35, 1.0, 0.45), 0.2, 3.5)
		&"hydrant":
			return _std(Color(0.62, 0.07, 0.05), 0.5, 0.2)
		&"trash_can":
			return _std(Color(0.14, 0.2, 0.15), 0.6, 0.4)
		&"mailbox":
			return _std(Color(0.08, 0.2, 0.48), 0.45, 0.3)
		&"news_box":
			return _std(Color(0.7, 0.62, 0.1), 0.5, 0.2)
		&"sign_green":
			return _std(Color(0.05, 0.33, 0.18), 0.5)
		&"signal_housing":
			return _std(Color(0.12, 0.12, 0.08), 0.6, 0.3)
		&"wire":
			return _std(Color(0.05, 0.05, 0.05), 0.7)
		&"camera_body":
			return _std(Color(0.85, 0.86, 0.87), 0.4, 0.2)
		&"rail":
			return _std(Color(0.32, 0.3, 0.29), 0.4, 0.8)
		&"train_red":
			return _std(Color(0.55, 0.08, 0.06), 0.45, 0.3)
		&"train_window":
			return make_glow(Color(0.05, 0.05, 0.06), Color(1.0, 0.9, 0.7), 0.0, 2.2)
		&"car_glass":
			return _std(Color(0.04, 0.05, 0.06), 0.08, 0.3)
		&"car_trim":
			return _std(Color(0.05, 0.05, 0.05), 0.6)
		&"car_chrome":
			return _std(Color(0.7, 0.7, 0.72), 0.2, 1.0)
		&"car_tire":
			return _std(Color(0.03, 0.03, 0.03), 0.9)
		&"car_headlight":
			return make_glow(Color(0.9, 0.9, 0.85), Color(1.0, 0.95, 0.8), 0.3, 4.0)
		&"car_taillight":
			return make_glow(Color(0.5, 0.02, 0.02), Color(1.0, 0.05, 0.03), 0.3, 2.5)
		&"car_paint_taxi":
			return _std(Color(0.85, 0.62, 0.05), 0.3, 0.2)
		&"car_paint_maroon":
			return _std(Color(0.3, 0.05, 0.06), 0.3, 0.3)
		&"car_paint_navy":
			return _std(Color(0.06, 0.1, 0.22), 0.3, 0.3)
		&"car_paint_grey":
			return _std(Color(0.4, 0.41, 0.42), 0.3, 0.4)
		&"car_paint_green":
			return _std(Color(0.1, 0.22, 0.14), 0.3, 0.3)
		&"car_paint_beige":
			return _std(Color(0.62, 0.55, 0.42), 0.35, 0.2)
		&"car_paint_black":
			return _std(Color(0.02, 0.02, 0.025), 0.25, 0.3)
		&"car_paint_white":
			return _std(Color(0.86, 0.87, 0.88), 0.3, 0.1)
		&"lightbar_red":
			return make_glow(Color(0.6, 0.05, 0.05), Color(1.0, 0.05, 0.04), 2.0, 6.0, null, 2.0, 0.0)
		&"lightbar_blue":
			return make_glow(Color(0.05, 0.1, 0.6), Color(0.1, 0.25, 1.0), 2.0, 6.0, null, 2.0, 0.5)
		&"signal_red":
			return make_glow(Color(0.25, 0.03, 0.02), Color(1.0, 0.08, 0.04), 0.0, 0.0)
		&"person":
			var pm: StandardMaterial3D = _std(Color.WHITE, 0.8)
			pm.vertex_color_use_as_albedo = true
			return pm
	if String(key).begins_with("shop_mix"):
		return _plain(SHOP_SHADER)
	if String(key).begins_with("graffiti"):
		return _plain(GRAFFITI_SHADER)
	if MaterialPalette.KIT.has(key):
		return _std((MaterialPalette.KIT[key] as Array)[0], 0.8)
	if MaterialPalette.facade_index(key) >= 0:
		var e: Array = MaterialPalette.FACADES[MaterialPalette.facade_index(key)]
		return _facade(e[1], e[2], e[3], 1.0 if int(e[5]) == 1 else 0.0, e[4])
	if MaterialPalette.ground_index(key) >= 0:
		var g: Array = MaterialPalette.GROUND[MaterialPalette.ground_index(key)]
		return _road(g[1], g[2], float(g[3]), float(g[4]), float(g[5]), float(g[6]))
	push_warning("WorldMaterials: unknown material key %s" % key)
	return _std(Color(0.5, 0.5, 0.5), 0.8)
