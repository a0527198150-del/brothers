class_name GameWorldSettings
extends Resource
## Numbers of the playable world (GameWorld): where the police car parks, how street life is spread
## around the player, how often the world state is written for the save file.
## Defaults are proposals; data/world/game_world_settings.tres holds the values the game uses.

## District the game starts in (CityPlan order).
@export var district_index: int = 0
## Police car parking spot in the station's local frame (front of the station at z = 0 facing +Z, the back
## wall at z = -22): behind the garage's rear roller door, in the back lot.
@export var car_park_local: Vector3 = Vector3(6.5, 0.05, -28.0)
## Yaw of the parked car relative to the station (PI = nose to the north, toward the yard and Street 3).
@export var car_park_yaw: float = PI
## Interaction radius of the car door and the pause that keeps one E press from entering and leaving.
@export var car_interact_range_m: float = 3.2
@export var enter_exit_cooldown_s: float = 0.4
## Where the officer steps out of the car (car-local; +X = driver side, the car faces +Z).
@export var car_exit_offset: Vector3 = Vector3(1.9, 0.2, 0.2)
## Where partner Rafi appears when the officer leaves the car far from him (car-local, passenger side); a new
## partner from spawn_partner appears there too (beside the officer or the car).
@export var partner_ride_offset: Vector3 = Vector3(-2.0, 0.2, 0.4)
## Where spawn_suspect puts a suspect whose config has no position (from the player, world axes).
@export var suspect_default_offset: Vector3 = Vector3(0.0, 0.0, -6.0)
## spawn_suspect: the AI archetype for dispatch's suspect_type when the config names no archetype.
@export var suspect_type_archetypes: Dictionary[StringName, StringName] = {
	&"petty": &"thief",
	&"gang_member": &"gang_member",
	&"armed_soldier": &"boss_guard",
}
## spawn_suspect with is_child: the look of the boy when the config gives no look_seed.
@export var kid_default_look_seed: int = 7
## Rafi "rode along" when he is farther than this from the car when the officer steps out (m).
@export var partner_catch_up_m: float = 25.0
## Seconds between two writes of the world state (player position, car, in-car) into GameState.
@export var world_state_interval_s: float = 0.5
## New traffic cars appear on lanes this far from the player (m): out of the near view, inside the
## traffic radius (Constants.TRAFFIC_RADIUS_M).
@export var spawn_min_distance_m: float = 140.0
@export var spawn_max_distance_m: float = 380.0
## Where the player looks, cars only appear farther away than this (m).
@export var spawn_in_view_m: float = 270.0
## The first fill puts cars this far from the player at most (the start view may show them).
@export var fill_max_distance_m: float = 300.0
## Seconds between two population checks of the spawn ring.
@export var spawn_interval_s: float = 0.6
## Hanging traffic lights are drawn only within this distance of the camera (m), per quality preset
## (low / medium / high).
@export var traffic_light_view_by_quality: Array[float] = [75.0, 95.0, 140.0]
## People of the street crowd are drawn only within this distance of the camera (m), per quality preset.
@export var pedestrian_view_by_quality: Array[float] = [70.0, 110.0, 160.0]
## Half length of the sidewalk the crowd walks, measured from its junction (m).
@export var crowd_half_length_m: float = 120.0
## Lot of the station in the district layout (its front centre and facing place the StationBuilding).
@export var station_lot_id: StringName = &"lot_station"
## Added to the layout seed for the random choices of street life.
@export var life_seed_offset: int = 4100
## Saved positions this far above or below the ground (or outside the map) are not restored (m).
@export var world_margin_m: float = 60.0
## In the water: this far under the surface counts (m), and only down to this far under it (below that it is the tunnel or
## a fall out of the world).
@export var water_depth_m: float = 0.55
@export var water_search_m: float = 12.0
## The black fade when somebody is taken out of the water.
@export var fade_layer: int = 28
@export var fade_hold_s: float = 0.45
@export var fade_out_s: float = 0.8
## Below this height (m) the officer (or the car he drives) has fallen out of the world and is put back:
## on foot at the station door, in the car at its parking place behind the station.
@export var fall_reset_y: float = -60.0

@export_group("Pictures")
## Eye-level shots for world/test/world_capture.gd (draw calls at street level).
@export var capture_shots: Array[Dictionary] = [
	{"name": "street4_day", "from": Vector3(1584.0, 1.7, 1800.0), "to": Vector3(1480.0, 1.7, 1791.0), "fov": 70.0,
			"night": false, "rain": false, "wet": 0.0},
	{"name": "street4_night_rain", "from": Vector3(1584.0, 1.7, 1800.0), "to": Vector3(1480.0, 1.7, 1791.0),
			"fov": 70.0, "night": true, "rain": true, "wet": 1.0},
	{"name": "liberty_day", "from": Vector3(1567.0, 1.7, 1800.0), "to": Vector3(1567.0, 1.7, 1650.0), "fov": 70.0,
			"night": false, "rain": false, "wet": 0.0},
	{"name": "liberty_night_rain", "from": Vector3(1567.0, 1.7, 1800.0), "to": Vector3(1567.0, 1.7, 1650.0),
			"fov": 70.0, "night": true, "rain": true, "wet": 1.0},
	{"name": "street3_grocery_day", "from": Vector3(1552.0, 1.7, 1700.0), "to": Vector3(1460.0, 1.7, 1712.0),
			"fov": 70.0, "night": false, "rain": false, "wet": 0.0},
]
## Officer for the "station_front" picture: in Street 4, looking north at the station front.
@export var shot_station_front_pos: Vector3 = Vector3(1599.0, 0.0, 1795.0)
@export var shot_station_front_yaw: float = 0.0
## Officer for the "night_rain" picture: on the south sidewalk of Street 4, looking west to Liberty Avenue.
@export var shot_night_pos: Vector3 = Vector3(1590.0, 0.15, 1800.0)
@export var shot_night_yaw: float = PI * 0.5
## Police car for the "driving" picture: Street 4, west-bound lane, heading west to the station.
@export var shot_drive_pos: Vector3 = Vector3(1720.0, 0.6, 1789.25)
@export var shot_drive_yaw: float = -PI * 0.5
@export var shot_drive_kmh: float = 30.0
## Officer for the "hud" picture (0.1 running): Street 4 north sidewalk by the station door, looking west.
@export var shot_hud_pos: Vector3 = Vector3(1592.0, 0.15, 1783.0)
@export var shot_hud_yaw: float = PI * 0.5
## "chase" picture: taken when the running thief is at least shot_chase_from_door_m from the grocery and at
## most shot_chase_distance_m in front of the officer (m); camera pitch (rad).
@export var shot_chase_from_door_m: float = 10.0
@export var shot_chase_distance_m: float = 10.0
@export var shot_chase_pitch: float = -0.12
## "chase" picture: the scripted officer tackles only this far past shot_chase_from_door_m (m).
@export var shot_chase_tackle_margin_m: float = 6.0


## The AI archetype for a dispatch suspect_type (&"" when unknown: SuspectConfig then uses its default).
func archetype_for_suspect_type(suspect_type: StringName) -> StringName:
	if suspect_type_archetypes.has(suspect_type):
		return suspect_type_archetypes[suspect_type]
	return &""
