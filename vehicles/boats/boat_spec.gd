class_name BoatSpec
extends Resource
## Every number of one kind of boat (partE §6.6, table §6.8). Values live in data/vehicles/special/boat_catalog.gd.
## Boat frame: forward = +Z, up = +Y, port = +X, starboard = -X, origin in the middle of the boat on the waterline.

@export var id: StringName = &""
@export var name_key: String = ""
@export_group("Hull")
@export var length_m: float = 9.0
@export var beam_m: float = 3.0
## Keel below the waterline.
@export var draft_m: float = 0.55
## Rim (gunwale) above the waterline amidships; the bow rises by [member sheer_m].
@export var freeboard_m: float = 0.95
@export var sheer_m: float = 0.45
## Walkable deck / cockpit floor above the waterline.
@export var deck_y: float = 0.35
## Where the bow starts to narrow (0 = stern, 1 = bow) and how full it is.
@export var bow_start: float = 0.42
@export var bow_power: float = 2.2
## The stem leans forward by this much (m) from the keel to the rim.
@export var stem_rake_m: float = 0.9
@export var stern_share: float = 0.9
## Flat-bottomed box hull (barge).
@export var box_hull: bool = false
@export var hull_paint: StringName = &"hull_white"
@export var bottom_paint: StringName = &"antifoul"
@export var stripe_paint: StringName = &"stripe_blue"
@export var deck_paint: StringName = &"deck_grey"
## Rails (m above the deck rim, 0 = none).
@export var rail_m: float = 0.0
## Tallest part above the water (does it pass under a closed Harbour Bridge?).
@export var air_draft_m: float = 3.2
@export_group("Motion")
@export var mass_kg: float = 3600.0
@export var max_speed_kmh: float = 75.0
@export var reverse_kmh: float = 14.0
## Acceleration at full throttle from rest (m/s²).
@export var accel: float = 2.4
## Seconds for the engine to follow the throttle.
@export var throttle_lag_s: float = 0.7
## Turning rate at cruising speed (deg/s).
@export var turn_deg_s: float = 34.0
## Sideways drag (1/s): low = drifts far in turns.
@export var lateral_drag: float = 0.85
## Above this speed the hull planes (0 = never, a displacement hull).
@export var plane_kmh: float = 26.0
@export var plane_pitch_deg: float = 6.5
## Share of the top speed lost in 2.5 m waves.
@export var wave_loss: float = 0.35
## How strongly the wind pushes (side area, m²).
@export var wind_area_m2: float = 10.0
@export_group("Strength")
## 1..10, partE §6.8: divides collision damage.
@export var durability: float = 6.0
@export var engine_health: float = 100.0
@export var engine_position: Vector3 = Vector3(0.0, 0.3, -4.3)
@export var engine_size: Vector3 = Vector3(1.6, 1.1, 1.0)
@export var engine_count: int = 1
@export_group("People")
@export var helm: Vector3 = Vector3(0.0, 0.35, 0.4)
## Seats of people who ride along (partners, rescued, passengers): positions on the deck.
@export var seats: Array[Vector3] = []
## Seats kept for arrested people (police boat: 2).
@export var arrest_seats: int = 0
## How many passengers are drawn on board from the start.
@export var passengers: int = 0
@export_group("View")
@export var camera_distance: float = 11.0
@export var camera_height: float = 2.6
@export var camera_pitch: float = -0.2
@export_group("Equipment")
@export var has_siren: bool = false
@export var has_searchlight: bool = false
@export var searchlight_position: Vector3 = Vector3(0.0, 2.7, 0.6)
@export var has_life_ring: bool = false
@export var has_tow_bar: bool = false
@export var engine_low: String = "boat_diesel_idle"
@export var engine_high: String = "boat_diesel_high"
@export var horn: String = "boat_horn"
## Navigation lamps from the start (dark smuggler boats: false).
@export var lights_on: bool = true
## Wave of this boat at full speed, compared with the police boat = 1.
@export var wake_size: float = 1.0


func get_max_speed_mps() -> float:
	return max_speed_kmh / 3.6


## Distance from the middle to the side at [param z] (boat frame), on the rim.
func half_beam_at(z: float) -> float:
	return beam_m * 0.5 * BoatHull.width_share(self, clampf(z / length_m + 0.5, 0.0, 1.0))
