class_name FleetSettings
extends Resource
## Numbers of the station's vehicle fleet (partD "חניית התחנה", "מוסך באדי", "גרר"). data/vehicles/fleet_settings.tres.

const PATH: String = "res://data/vehicles/fleet_settings.tres"

## Parking places in the station's local frame (front at z = 0 facing +Z), noses to Street 3. The first four are
## free, the rest opens with the parking upgrades.
@export var yard_places: PackedVector3Array = PackedVector3Array([
	Vector3(-19.5, 0.0, -52.0), Vector3(-15.8, 0.0, -52.0), Vector3(-12.1, 0.0, -52.0), Vector3(-8.4, 0.0, -52.0),
	Vector3(-4.7, 0.0, -52.0), Vector3(-1.0, 0.0, -52.0), Vector3(12.0, 0.0, -52.0), Vector3(15.7, 0.0, -52.0),
	Vector3(19.4, 0.0, -52.0), Vector3(-19.5, 0.0, -40.0), Vector3(-15.8, 0.0, -40.0), Vector3(-12.1, 0.0, -40.0),
	Vector3(-8.4, 0.0, -40.0), Vector3(-4.7, 0.0, -40.0), Vector3(12.0, 0.0, -40.0), Vector3(15.7, 0.0, -40.0),
	Vector3(19.4, 0.0, -40.0), Vector3(-1.0, 0.0, -40.0), Vector3(-19.5, 0.0, -29.0), Vector3(-15.8, 0.0, -29.0)])
@export var yard_yaw: float = PI
@export var free_places: int = 4
## Shop items that open more places -> places in all.
@export var place_items: Dictionary[StringName, int] = {&"parking_1": 10, &"parking_2": 20}
## An ordered vehicle arrives after this many game hours.
@export var delivery_hours: float = 1.0
@export var repair_hours_per_stage: float = 1.0
@export var tire_price: int = 80
@export var tow_item: StringName = &"tow"
## Real seconds a tow takes when nobody watches.
@export var tow_seconds: float = 120.0
@export var tow_spawn_min_m: float = 110.0
@export var tow_spawn_max_m: float = 230.0
@export var enter_range_m: float = 1.6
@export var state_interval_s: float = 2.0


static func get_default() -> FleetSettings:
	return load(PATH) as FleetSettings if ResourceLoader.exists(PATH) else FleetSettings.new()
