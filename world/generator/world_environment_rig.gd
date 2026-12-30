class_name WorldEnvironmentRig
extends Node3D
## Sky, sun / moon, fog, glow and rain for a world scene, driven by the TimeWeather autoload (read only).
## Works in both graphics levels (GraphicsLevel):
##  - REGULAR (Compatibility): city sky shader (gradient, warm city glow, clouds, moon), depth + height
##    fog, glow, one directional light (shadows optional, 2 splits), CPU rain around the camera.
##  - HIGH (only when Forward+ really runs): adds SSR (wet streets), SSAO, SDFGI, volumetric fog,
##    softer and longer sun shadows (4 splits) and stronger glow. Nothing HIGH-only is ever switched on
##    under the Compatibility renderer, so a fallback looks exactly like REGULAR.

const SKY_SHADER: Shader = preload("res://shaders/world_sky.gdshader")

# Sky colours: day / rain / night / rainy night. The night sky over a city is never black:
# a warm band of light pollution at the horizon, lit cloud bases, a faint moon.
const DAY_SKY_TOP: Color = Color(0.22, 0.42, 0.75)
const DAY_SKY_HORIZON: Color = Color(0.66, 0.73, 0.82)
const RAIN_SKY_TOP: Color = Color(0.3, 0.32, 0.36)
const RAIN_SKY_HORIZON: Color = Color(0.48, 0.5, 0.53)
const NIGHT_SKY_TOP: Color = Color(0.012, 0.02, 0.048)
const NIGHT_SKY_HORIZON: Color = Color(0.06, 0.065, 0.088)
const NIGHT_RAIN_SKY_TOP: Color = Color(0.03, 0.03, 0.038)
const NIGHT_RAIN_SKY_HORIZON: Color = Color(0.08, 0.07, 0.068)
const NIGHT_CITY_GLOW: Color = Color(0.12, 0.07, 0.035)
const NIGHT_RAIN_CITY_GLOW: Color = Color(0.2, 0.11, 0.06)
const DAY_CLOUD_LIT: Color = Color(0.96, 0.96, 0.98)
const DAY_CLOUD_DARK: Color = Color(0.6, 0.64, 0.7)
const RAIN_CLOUD_LIT: Color = Color(0.5, 0.52, 0.55)
const RAIN_CLOUD_DARK: Color = Color(0.3, 0.32, 0.35)
const NIGHT_CLOUD_LIT: Color = Color(0.1, 0.105, 0.13)
const NIGHT_CLOUD_DARK: Color = Color(0.022, 0.026, 0.04)
const DAY_CLOUD_COVER: float = 0.38
const NIGHT_CLOUD_COVER: float = 0.5
const RAIN_CLOUD_COVER: float = 0.97
const SUN_COLOR: Color = Color(1.0, 0.93, 0.82)
const MOON_COLOR: Color = Color(0.55, 0.65, 0.9)
const MOON_DISC_COLOR: Color = Color(0.82, 0.86, 0.95)
const SUN_ENERGY: float = 1.35
const MOON_ENERGY: float = 0.2
const MOON_ELEVATION_DEG: float = 32.0
const SUN_YAW_DEG: float = -35.0
# Night ambient: cool blue so the warm lamps stand out against it.
const DAY_AMBIENT: Color = Color(0.6, 0.62, 0.65)
## A little less sky light by day than before, so sun and shade read with more depth.
const DAY_AMBIENT_ENERGY: float = 0.85
const NIGHT_AMBIENT: Color = Color(0.1, 0.12, 0.2)
# Fog / haze: grey-blue by day, the colour of the city glow by night.
const DAY_FOG: Color = Color(0.62, 0.67, 0.74)
const NIGHT_FOG: Color = Color(0.05, 0.055, 0.07)
## Haze on a clear and on a grey day; in rain, fog and storm the density follows TimeWeather.get_visibility_m().
const FOG_BASE_DENSITY: float = 0.0013
const FOG_CLOUDY_DENSITY: float = 0.0018
## Nine tenths of the light are gone at the visibility distance.
const FOG_VISIBILITY_K: float = 2.3
const FOG_HEAVY_DENSITY: float = 0.03
const MIST_HEIGHT_M: float = 1.6
const MIST_DENSITY: float = 0.05
const GLOW_DAY_INTENSITY: float = 0.3
const GLOW_NIGHT_INTENSITY: float = 0.85
const GLOW_HDR_THRESHOLD: float = 0.9
const GLOW_BLOOM: float = 0.04
const NIGHT_EXPOSURE: float = 1.2
const UPDATE_INTERVAL_S: float = 0.2
const RAIN_AMOUNT: int = 2200
const RAIN_BOX_HEIGHT: float = 14.0
const CLOUD_NOISE_SIZE: int = 256
## A closed sky takes this much of the colours of the rain sky; a storm darkens everything a little more.
const CLOUDY_OVERCAST: float = 0.75
const STORM_DARK: float = 0.35
const STORM_RAIN_SPEED: float = 1.35
const FLASH_FADE_PER_S: float = 3.2
const FLASH_AMBIENT: float = 2.6
const FLASH_SKY: Color = Color(0.72, 0.78, 0.95)
const CAVE_AMBIENT: float = 0.3
const CAVE_FOG: Color = Color(0.12, 0.075, 0.035)
## Road material keys that get the sky colour for their wet sheen.
const ROAD_MATERIAL_KEYS: Array[StringName] = [&"asphalt", &"sidewalk", &"curb", &"ground", &"paint_white", &"paint_yellow", &"ground_mix"]

# HIGH (Forward+ only).
const HIGH_SHADOW_DISTANCE_M: float = 140.0
const HIGH_SUN_ANGULAR_DISTANCE_DEG: float = 0.6
const HIGH_VOLUMETRIC_DENSITY: float = 0.012
const HIGH_VOLUMETRIC_RAIN_DENSITY: float = 0.02
const HIGH_STREAK_STRENGTH: float = 1.2
const REGULAR_STREAK_STRENGTH: float = 2.4
## Street lamps with a real OmniLight3D near the camera, per running renderer.
const HIGH_SSR_MAX_STEPS: int = 48
const HIGH_SSR_FADE_IN: float = 0.15
const HIGH_SSR_FADE_OUT: float = 2.0
const HIGH_SSR_DEPTH_TOLERANCE: float = 0.3
const HIGH_SSAO_RADIUS: float = 1.2
const HIGH_SSAO_INTENSITY: float = 1.6
const HIGH_SDFGI_CASCADES: int = 4
const HIGH_SDFGI_MIN_CELL_SIZE: float = 0.2
const HIGH_VOLUMETRIC_LENGTH_M: float = 96.0
const HIGH_VOLUMETRIC_DETAIL_SPREAD: float = 2.0
## Glow level weights under HIGH (index = glow level 0..6).
const HIGH_GLOW_LEVELS: Array[float] = [0.5, 0.0, 1.0, 0.0, 0.6, 0.3, 0.0]
const POOL_LIGHTS_REGULAR: int = 6
const POOL_LIGHTS_HIGH: int = 14

var environment: Environment
var sun: DirectionalLight3D
var rain: CPUParticles3D
var shadows_enabled: bool = true
## True when the HIGH-only effects are on (Forward+ really running).
var high_features: bool = false
## The water gets the sky's colour for its reflections (CityFrameRuntime sets it).
var water: WaterSurface = null
## 0..1: the camera is in the tunnel; 0..1: it is in the harbour or on the river, where fog is thick.
var cave_factor: float = 0.0
var harbor_fog: float = 0.0
var _flash: float = 0.0
var _sky_mat: ShaderMaterial
var _timer: float = 0.0
var _last_key: PackedFloat32Array = PackedFloat32Array()


## Number of real lamp lights a builder should give its LampLightPool for the renderer that runs.
static func get_pool_light_count() -> int:
	return POOL_LIGHTS_HIGH if GraphicsLevel.is_forward_plus_running() else POOL_LIGHTS_REGULAR


func _ready() -> void:
	_build()
	apply_high_features(GraphicsLevel.is_forward_plus_running())
	update_now()


## A flash of lightning ([param strength] 0..1).
func flash(strength: float) -> void:
	_flash = maxf(_flash, strength)


func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - FLASH_FADE_PER_S * delta * (0.4 + _flash))
		_last_key.clear()
		_timer = 0.0
	if rain.emitting:
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam != null:
			rain.global_position = cam.global_position + Vector3(0.0, RAIN_BOX_HEIGHT * 0.5, 0.0) \
					- cam.global_basis.z * Constants.RAIN_BOX_SIZE_M * 0.25
	_timer -= delta
	if _timer <= 0.0:
		_timer = UPDATE_INTERVAL_S
		update_now()


func set_shadows(enabled: bool) -> void:
	shadows_enabled = enabled
	_apply_shadow_settings()


## Turns the Forward+ effects on or off. Ignored (stays off) unless Forward+ really runs.
func apply_high_features(enabled: bool) -> void:
	high_features = enabled and GraphicsLevel.is_forward_plus_running()
	if environment == null:
		return
	environment.ssr_enabled = high_features
	environment.ssao_enabled = high_features
	environment.sdfgi_enabled = high_features
	environment.volumetric_fog_enabled = high_features
	if high_features:
		environment.ssr_max_steps = HIGH_SSR_MAX_STEPS
		environment.ssr_fade_in = HIGH_SSR_FADE_IN
		environment.ssr_fade_out = HIGH_SSR_FADE_OUT
		environment.ssr_depth_tolerance = HIGH_SSR_DEPTH_TOLERANCE
		environment.ssao_radius = HIGH_SSAO_RADIUS
		environment.ssao_intensity = HIGH_SSAO_INTENSITY
		environment.sdfgi_use_occlusion = true
		environment.sdfgi_cascades = HIGH_SDFGI_CASCADES
		environment.sdfgi_min_cell_size = HIGH_SDFGI_MIN_CELL_SIZE
		environment.volumetric_fog_length = HIGH_VOLUMETRIC_LENGTH_M
		environment.volumetric_fog_detail_spread = HIGH_VOLUMETRIC_DETAIL_SPREAD
		environment.glow_normalized = false
		for glow_level: int in HIGH_GLOW_LEVELS.size():
			environment.set_glow_level(glow_level, HIGH_GLOW_LEVELS[glow_level])
	# Soft (PCSS-style) shadow filtering only under Forward+; the Compatibility project default stays.
	if high_features:
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
		RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	_apply_shadow_settings()
	for key: StringName in ROAD_MATERIAL_KEYS:
		var mat: ShaderMaterial = WorldMaterials.get_material(key) as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter(&"streak_strength", HIGH_STREAK_STRENGTH if high_features else REGULAR_STREAK_STRENGTH)
	_last_key.clear()


func update_now() -> void:
	var night: float = _tw_float(&"night_factor")
	var rain_amount: float = _tw_float(&"rain_intensity")
	var fog_amount: float = _tw_float(&"fog_amount")
	var wet: float = _tw_float(&"wetness")
	var elevation: float = 45.0
	var tw: Node = get_node_or_null(^"/root/TimeWeather")
	if tw != null and tw.has_method(&"get_sun_elevation_degrees"):
		var elev_value: float = tw.call(&"get_sun_elevation_degrees")
		elevation = elev_value
	var cloud: float = _tw_float(&"cloud_amount")
	var storm: float = _tw_float(&"storm_amount")
	var key: PackedFloat32Array = PackedFloat32Array([snappedf(night, 0.01), snappedf(rain_amount, 0.02), snappedf(fog_amount, 0.02), snappedf(wet, 0.05),
			snappedf(cloud, 0.02), snappedf(storm, 0.02), snappedf(cave_factor, 0.02), snappedf(harbor_fog, 0.02) * float(fog_amount > 0.0), _flash])
	if key == _last_key:
		_update_rain(rain_amount)
		return
	_last_key = key
	# How closed the sky is: a grey day looks like rain without rain.
	var overcast: float = maxf(rain_amount, cloud * CLOUDY_OVERCAST)
	var dark: float = 1.0 - STORM_DARK * storm
	var day_light: float = 1.0 - night
	# Sky colours.
	var top: Color = (DAY_SKY_TOP.lerp(RAIN_SKY_TOP, overcast) * dark).lerp(NIGHT_SKY_TOP.lerp(NIGHT_RAIN_SKY_TOP, overcast), night)
	var horizon: Color = (DAY_SKY_HORIZON.lerp(RAIN_SKY_HORIZON, overcast) * dark).lerp(
			NIGHT_SKY_HORIZON.lerp(NIGHT_RAIN_SKY_HORIZON, overcast), night)
	var city_glow: Color = NIGHT_CITY_GLOW.lerp(NIGHT_RAIN_CITY_GLOW, maxf(overcast, fog_amount)) * night
	var cloud_lit: Color = (DAY_CLOUD_LIT.lerp(RAIN_CLOUD_LIT, overcast) * dark).lerp(NIGHT_CLOUD_LIT, night)
	var cloud_dark: Color = (DAY_CLOUD_DARK.lerp(RAIN_CLOUD_DARK, overcast) * dark).lerp(NIGHT_CLOUD_DARK, night)
	var cover: float = lerpf(lerpf(DAY_CLOUD_COVER, NIGHT_CLOUD_COVER, night), RAIN_CLOUD_COVER, maxf(maxf(rain_amount, fog_amount), cloud))
	if _flash > 0.0:
		top = top.lerp(FLASH_SKY, _flash * 0.6)
		horizon = horizon.lerp(FLASH_SKY, _flash * 0.75)
		cloud_lit = cloud_lit.lerp(FLASH_SKY, _flash)
		cloud_dark = cloud_dark.lerp(FLASH_SKY, _flash * 0.7)
	_sky_mat.set_shader_parameter(&"top_color", top)
	_sky_mat.set_shader_parameter(&"horizon_color", horizon)
	_sky_mat.set_shader_parameter(&"city_glow_color", city_glow)
	_sky_mat.set_shader_parameter(&"ground_color", horizon.darkened(0.6))
	_sky_mat.set_shader_parameter(&"cloud_lit_color", cloud_lit)
	_sky_mat.set_shader_parameter(&"cloud_dark_color", cloud_dark)
	_sky_mat.set_shader_parameter(&"cloud_cover", cover)
	_sky_mat.set_shader_parameter(&"sun_amount", day_light * (1.0 - overcast))
	_sky_mat.set_shader_parameter(&"moon_amount", night * (1.0 - overcast))
	_sky_mat.set_shader_parameter(&"moon_color", MOON_DISC_COLOR)
	_sky_mat.set_shader_parameter(&"sun_color", SUN_COLOR)
	# Sun by day, moon by night (same light, smooth swap at dusk / dawn).
	var sun_elev: float = maxf(elevation, 6.0) if night < 0.5 else MOON_ELEVATION_DEG
	sun.rotation_degrees = Vector3(-sun_elev, SUN_YAW_DEG, 0.0)
	sun.light_color = SUN_COLOR.lerp(MOON_COLOR, night)
	sun.light_energy = lerpf(MOON_ENERGY, SUN_ENERGY * (1.0 - 0.55 * overcast) * dark, day_light) * (1.0 - cave_factor)
	sun.visible = cave_factor < 0.98
	_sky_mat.set_shader_parameter(&"light_dir", sun.transform.basis.z)
	# Ambient light from the sky, lower at night.
	environment.ambient_light_energy = lerpf(0.6, DAY_AMBIENT_ENERGY, day_light) * (1.0 - 0.2 * overcast) * dark
	environment.ambient_light_energy = lerpf(environment.ambient_light_energy, CAVE_AMBIENT, cave_factor) + FLASH_AMBIENT * _flash * (1.0 - cave_factor)
	environment.ambient_light_sky_contribution = lerpf(0.35, 1.0, day_light)
	environment.ambient_light_color = NIGHT_AMBIENT.lerp(DAY_AMBIENT, day_light)
	# Fog: light haze always, thicker in rain, heavy with the fog toggle; a low mist over wet streets at night.
	var fog_col: Color = (DAY_FOG.lerp(RAIN_SKY_HORIZON, overcast * 0.6) * dark).lerp(NIGHT_FOG + city_glow * 0.35, night)
	if _flash > 0.0:
		fog_col = fog_col.lerp(FLASH_SKY, _flash * 0.5)
	fog_col = fog_col.lerp(CAVE_FOG, cave_factor)
	environment.fog_density = _fog_density(cloud, maxf(maxf(rain_amount, fog_amount), storm))
	environment.fog_light_color = fog_col
	environment.fog_light_energy = 1.0
	environment.fog_sky_affect = lerpf(0.3, 0.08, night) + 0.7 * fog_amount
	environment.fog_height = MIST_HEIGHT_M
	environment.fog_height_density = MIST_DENSITY * night * clampf(wet + fog_amount, 0.0, 1.0)
	environment.glow_intensity = lerpf(GLOW_DAY_INTENSITY, GLOW_NIGHT_INTENSITY, night)
	environment.tonemap_exposure = lerpf(1.0, NIGHT_EXPOSURE, night)
	if high_features:
		environment.volumetric_fog_density = HIGH_VOLUMETRIC_DENSITY + HIGH_VOLUMETRIC_RAIN_DENSITY * rain_amount \
				+ FOG_HEAVY_DENSITY * fog_amount
		environment.volumetric_fog_albedo = fog_col.lightened(0.2)
	for road_key: StringName in ROAD_MATERIAL_KEYS:
		var mat: ShaderMaterial = WorldMaterials.get_material(road_key) as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter(&"sky_reflect_color", horizon + city_glow)
	if water != null and is_instance_valid(water):
		water.set_sky_color(horizon + city_glow)
	_update_rain(rain_amount)


## Fog density for the weather now ([param weight] = how much rain, fog or storm there is).
func _fog_density(cloud: float, weight: float) -> float:
	var haze: float = lerpf(FOG_BASE_DENSITY, FOG_CLOUDY_DENSITY, cloud)
	var tw: Node = get_node_or_null(^"/root/TimeWeather")
	if tw == null or weight <= 0.0:
		return haze
	var far: float = lerpf(float(tw.call(&"get_visibility_m", false)), float(tw.call(&"get_visibility_m", true)), harbor_fog)
	return lerpf(haze, FOG_VISIBILITY_K / maxf(far, 20.0), weight)


func _update_rain(rain_amount: float) -> void:
	var on: bool = rain_amount > 0.05 and cave_factor < 0.5
	if rain.emitting != on:
		rain.emitting = on
	if not on:
		return
	# In a storm the rain is driven sideways by the wind from the sea.
	var storm: float = _tw_float(&"storm_amount")
	rain.direction = Vector3(0.08 + 0.55 * storm, -1.0, 0.03 + 0.1 * storm)
	rain.speed_scale = lerpf(1.0, STORM_RAIN_SPEED, storm)


func _build() -> void:
	environment = Environment.new()
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = SKY_SHADER
	_sky_mat.set_shader_parameter(&"cloud_tex", _make_cloud_texture())
	var sky: Sky = Sky.new()
	sky.sky_material = _sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	environment.sky = sky
	environment.background_mode = Environment.BG_SKY
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_white = 6.0
	environment.fog_enabled = true
	environment.glow_enabled = true
	environment.glow_bloom = GLOW_BLOOM
	environment.glow_hdr_threshold = GLOW_HDR_THRESHOLD
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	var we: WorldEnvironment = WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = environment
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.name = "SunMoon"
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_bias = 0.05
	add_child(sun)
	_apply_shadow_settings()
	rain = CPUParticles3D.new()
	rain.name = "Rain"
	rain.amount = int(float(RAIN_AMOUNT) * _rain_density())
	rain.lifetime = 1.1
	rain.preprocess = 1.0
	rain.local_coords = false
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(Constants.RAIN_BOX_SIZE_M * 0.5, RAIN_BOX_HEIGHT * 0.5, Constants.RAIN_BOX_SIZE_M * 0.5)
	rain.direction = Vector3(0.08, -1.0, 0.03)
	rain.spread = 3.0
	rain.initial_velocity_min = 14.0
	rain.initial_velocity_max = 17.0
	rain.gravity = Vector3(0.0, -9.8, 0.0)
	rain.particle_flag_align_y = true
	var drop: QuadMesh = QuadMesh.new()
	drop.size = Vector2(0.012, 0.42)
	var drop_mat: StandardMaterial3D = StandardMaterial3D.new()
	drop_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop_mat.albedo_color = Color(0.75, 0.8, 0.88, 0.35)
	drop_mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	drop_mat.billboard_keep_scale = true
	drop_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	drop.material = drop_mat
	rain.mesh = drop
	rain.emitting = false
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rain)


func _make_cloud_texture() -> NoiseTexture2D:
	var fn: FastNoiseLite = FastNoiseLite.new()
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.frequency = 0.012
	fn.fractal_octaves = 5
	fn.fractal_gain = 0.55
	fn.seed = 7
	var tex: NoiseTexture2D = NoiseTexture2D.new()
	tex.width = CLOUD_NOISE_SIZE
	tex.height = CLOUD_NOISE_SIZE
	tex.seamless = true
	tex.generate_mipmaps = true
	tex.noise = fn
	return tex


func _apply_shadow_settings() -> void:
	if sun == null:
		return
	var level: int = Constants.QUALITY_DEFAULT
	var gs: Node = get_node_or_null(^"/root/GameState")
	if gs != null:
		var level_value: int = gs.get(&"quality_level")
		level = level_value
	var preset: Dictionary = Constants.get_quality_preset(level)
	sun.shadow_enabled = shadows_enabled
	var shadow_distance: float = preset.get("shadow_distance_m", Constants.QUALITY_SHADOW_DISTANCE_M[Constants.QUALITY_DEFAULT])
	if high_features:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun.directional_shadow_max_distance = maxf(shadow_distance, HIGH_SHADOW_DISTANCE_M)
		sun.light_angular_distance = HIGH_SUN_ANGULAR_DISTANCE_DEG
	else:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = shadow_distance
		sun.light_angular_distance = 0.0


func _rain_density() -> float:
	var level: int = Constants.QUALITY_DEFAULT
	var gs: Node = get_node_or_null(^"/root/GameState")
	if gs != null:
		var level_value: int = gs.get(&"quality_level")
		level = level_value
	return Constants.QUALITY_RAIN_DENSITY[clampi(level, 0, Constants.QUALITY_LEVEL_COUNT - 1)]


func _tw_float(prop: StringName) -> float:
	var tw: Node = get_node_or_null(^"/root/TimeWeather")
	if tw == null:
		return 0.0
	var value: float = tw.get(prop)
	return value
