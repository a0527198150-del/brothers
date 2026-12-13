class_name SliceSettings
extends Resource
## Numbers of the first playable slice (stage 1): where people stand on the stage-0 street, how the partner
## follows, enter / exit timing. Kept here (not in code) per CLAUDE.md §6; the lead may move them to data/.

## Game hour when a new game starts (mission 0.1 is a day mission).
@export var new_game_hour: float = 10.0
## Road wetness at a new game (0.1 is "cloudy, after a night of rain"; the road dries by itself).
@export var new_game_wetness: float = 0.6
## Building of the stage-0 street that holds Shaul's grocery (Stage0Street: segment 3, first building).
@export var grocery_building_name: String = "Buildings/Building15"
## Player start: metres from the grocery front along the street (+X) and how far onto the sidewalk.
@export var player_start_offset_x: float = 6.5
## Thief start: in the grocery doorway, metres from the building front onto the sidewalk.
@export var thief_door_offset_m: float = 0.9
## How far the thief may run from the grocery before he turns (TestSuspect.flee_area_radius).
@export var thief_flee_radius_m: float = 45.0
## Thief running speed (the officer sprints at 6.2 m/s).
@export var thief_flee_speed: float = 4.6
## Station stand-in on the north sidewalk (no station building in the stage-0 street yet): x of each room.
@export var staff_room_x: float = -64.0
@export var cells_x: float = -76.0
@export var locker_x: float = -80.0
@export var garage_x: float = -52.0
## Meir stands by the staff room, Buddy by the garage marker: metres along +X from the marker.
@export var meir_offset_x: float = 2.5
@export var buddy_offset_x: float = -2.0
## Partner Rafi: distance he keeps behind the player and his speeds.
@export var partner_follow_distance_m: float = 2.6
@export var partner_walk_speed: float = 2.4
@export var partner_run_speed: float = 6.0
@export var partner_run_distance_m: float = 7.0
## Where Rafi waits when the player drives off (he stays on the sidewalk in this slice).
@export var partner_start_offset: Vector3 = Vector3(-1.9, 0.0, -0.7)
## E on the car: interaction radius around the car centre, and the pause that keeps one E press from
## entering and leaving at once.
@export var car_interact_range_m: float = 3.2
@export var enter_exit_cooldown_s: float = 0.4
## Where the officer steps out: car-local offset (+X = driver side, the car faces +Z).
@export var car_exit_offset: Vector3 = Vector3(1.9, 0.2, 0.2)
## Marker rings of mission locations.
@export var marker_radius_m: float = 1.3
@export var marker_label_height_m: float = 2.4
## Demo / test run: seconds between scripted actions.
@export var demo_action_delay_s: float = 0.5
## HUD refresh interval (clock and crime value).
@export var hud_refresh_s: float = 0.25
