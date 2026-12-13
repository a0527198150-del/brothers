class_name WorldEnvironmentRig
extends Node3D
## Sky, sun / moon, fog and rain for a world scene, driven by the TimeWeather autoload (read only).
## Compatibility renderer: procedural sky, depth fog, one directional light (shadows optional,
## 2 splits), rain as CPUParticles3D in a box that follows the active camera.

const DAY_SKY_TOP: Color = Color(0.32, 0.5, 0.78)
const DAY_SKY_HORIZON: Color = Color(0.72, 0.76, 0.8)
const NIGHT_SKY_TOP: Color = Color(0.015, 0.025, 0.065)
const NIGHT_SKY_HORIZON: Color = Color(0.1, 0.1, 0.14)
const RAIN_SKY_TOP: Color = Color(0.36, 0.39, 0.43)
const RAIN_SKY_HORIZON: Color = Color(0.5, 0.52, 0.55)
const SUN_COLOR: Color = Color(1.0, 0.93, 0.82)
const MOON_COLOR: Color = Color(0.55, 0.65, 0.9)
const SUN_ENERGY: float = 1.25
const MOON_ENERGY: float = 0.22
const MOON_ELEVATION_DEG: float = 38.0
const SUN_YAW_DEG: float = -35.0
const FOG_BASE_DENSITY: float = 0.0025
const FOG_HEAVY_DENSITY: float = 0.03
const FOG_RAIN_DENSITY: float = 0.006
const UPDATE_INTERVAL_S: float = 0.2
const RAIN_AMOUNT: int = 2200
const RAIN_BOX_HEIGHT: float = 14.0

var environment: Environment
var sun: DirectionalLight3D
var rain: CPUParticles3D
var shadows_enabled: bool = true
var _sky_mat: ProceduralSkyMaterial
var _timer: float = 0.0
var _last_key: Vector3 = Vector3(-1.0, -1.0, -1.0)


func _ready() -> void:
	_build()
	update_now()


func _process(delta: float) -> void:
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


func update_now() -> void:
	var night: float = _tw_float(&"night_factor")
	var rain_amount: float = _tw_float(&"rain_intensity")
	var fog_amount: float = _tw_float(&"fog_amount")
	var elevation: float = 45.0
	var tw: Node = get_node_or_null(^"/root/TimeWeather")
	if tw != null and tw.has_method(&"get_sun_elevation_degrees"):
		var elev_value: float = tw.call(&"get_sun_elevation_degrees")
		elevation = elev_value
	var key: Vector3 = Vector3(snappedf(night, 0.01), snappedf(rain_amount, 0.02), snappedf(fog_amount, 0.02))
	if key == _last_key and absf(elevation) > 0.0 and _last_key.x >= 0.0:
		_update_rain(rain_amount)
		return
	_last_key = key
	# Sky colours.
	var top: Color = DAY_SKY_TOP.lerp(RAIN_SKY_TOP, rain_amount).lerp(NIGHT_SKY_TOP, night)
	var horizon: Color = DAY_SKY_HORIZON.lerp(RAIN_SKY_HORIZON, rain_amount).lerp(NIGHT_SKY_HORIZON, night)
	_sky_mat.sky_top_color = top
	_sky_mat.sky_horizon_color = horizon
	_sky_mat.ground_horizon_color = horizon
	_sky_mat.ground_bottom_color = horizon.darkened(0.6)
	_sky_mat.sun_angle_max = 30.0 if night < 0.5 else 8.0
	# Sun by day, moon by night (same light, smooth swap at dusk / dawn).
	var day_light: float = 1.0 - night
	var sun_elev: float = maxf(elevation, 6.0) if night < 0.5 else MOON_ELEVATION_DEG
	sun.rotation_degrees = Vector3(-sun_elev, SUN_YAW_DEG, 0.0)
	sun.light_color = SUN_COLOR.lerp(MOON_COLOR, night)
	sun.light_energy = lerpf(MOON_ENERGY, SUN_ENERGY * (1.0 - 0.55 * rain_amount), day_light)
	# Ambient light from the sky, lower at night.
	environment.ambient_light_energy = lerpf(0.55, 1.0, day_light) * (1.0 - 0.2 * rain_amount)
	environment.ambient_light_sky_contribution = lerpf(0.4, 1.0, day_light)
	environment.ambient_light_color = Color(0.1, 0.12, 0.2).lerp(Color(0.6, 0.62, 0.65), day_light)
	# Fog: light haze always, thicker in rain, heavy with the fog toggle.
	environment.fog_density = FOG_BASE_DENSITY + FOG_RAIN_DENSITY * rain_amount + FOG_HEAVY_DENSITY * fog_amount
	environment.fog_light_color = Color(0.62, 0.66, 0.72).lerp(Color(0.08, 0.085, 0.12), night)
	environment.fog_light_energy = 1.0
	environment.fog_sky_affect = 0.6 + 0.4 * fog_amount
	environment.glow_intensity = lerpf(0.35, 0.9, night)
	_update_rain(rain_amount)


func _update_rain(rain_amount: float) -> void:
	var on: bool = rain_amount > 0.05
	if rain.emitting != on:
		rain.emitting = on


func _build() -> void:
	environment = Environment.new()
	_sky_mat = ProceduralSkyMaterial.new()
	_sky_mat.sky_curve = 0.12
	_sky_mat.ground_curve = 0.05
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
	environment.glow_bloom = 0.05
	environment.glow_hdr_threshold = 1.0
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
	sun.directional_shadow_max_distance = shadow_distance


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
