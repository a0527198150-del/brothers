class_name DistrictLook
extends Node
## Makes a district look like its crime level (partA): how many street lamps are broken, how many shops are open,
## how much graffiti is on the walls. Sets the per-district materials (shop_mix:<d>, graffiti:<d>) every few
## seconds from the hour and the crime tier, and tells the loaded chunks when a tier changed (lamps).

## Emitted when the lamps of a district must be sorted anew.
signal lamps_changed(district: int)

const UPDATE_S: float = 2.0
## By crime tier (0 = in the hands of crime ... 4 = clean): share of broken lamps, of open shops by day.
const BROKEN_LAMPS: Array[float] = [0.35, 0.2, 0.08, 0.02, 0.0]
const OPEN_SHOPS: Array[float] = [0.42, 0.58, 0.75, 0.9, 0.97]
const OPEN_AT_NIGHT: float = 0.07
const OPEN_HOUR: float = 8.0
const CLOSE_HOUR: float = 20.0
const HOUR_BLEND: float = 0.5

var _timer: float = 0.0


func _ready() -> void:
	var crime: Node = get_node_or_null(^"/root/CrimeSystem")
	if crime != null:
		crime.connect(&"tier_changed", _on_tier_changed)
	apply()


func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = UPDATE_S
		apply()


func _on_tier_changed(district: int, _old: int, _new: int) -> void:
	apply()
	lamps_changed.emit(district)


## Crime tier of a district as an index into the tables above (0 = worst).
static func tier_of(district: int) -> int:
	return clampi(CrimeSystem.get_tier(district), 0, BROKEN_LAMPS.size() - 1)


static func broken_lamp_share(district: int) -> float:
	return BROKEN_LAMPS[tier_of(district)]


## Share of the shops that are open at [param hour] in crime tier [param tier].
static func open_shop_share(tier: int, hour: float) -> float:
	var day: float = smoothstep(OPEN_HOUR - HOUR_BLEND, OPEN_HOUR, hour) * (1.0 - smoothstep(CLOSE_HOUR, CLOSE_HOUR + HOUR_BLEND, hour))
	return lerpf(OPEN_AT_NIGHT, OPEN_SHOPS[clampi(tier, 0, OPEN_SHOPS.size() - 1)], day)


## Sets the materials of all districts now.
func apply() -> void:
	var hour: float = TimeWeather.hour
	for d: int in CityPlan.DISTRICT_COUNT:
		(WorldMaterials.get_material(StringName("shop_mix:%d" % d)) as ShaderMaterial).set_shader_parameter(&"open_share", open_shop_share(tier_of(d), hour))
		(WorldMaterials.get_material(StringName("graffiti:%d" % d)) as ShaderMaterial).set_shader_parameter(&"crime_share", CrimeSystem.get_crime(d) / 100.0)
