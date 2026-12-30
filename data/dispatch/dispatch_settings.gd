class_name DispatchSettings
extends Resource
## Every number of the dispatch system (CLAUDE.md §7.3 / §7.6 / §7.7 / §7.11, partA, partD, partE §8.2).
## The values live in res://data/dispatch/dispatch_settings.tres. Distances in metres, times in real
## seconds unless the name says otherwise. All values are [proposal] unless the plan gives them.

## The call types (res://data/dispatch/<id>.tres), in pick order.
@export var call_type_paths: Array[String] = []
## GameState flag that opens random dispatch calls (set at the end of mission 0.4).
@export var feature_flag: StringName = &"unlock_dispatch_calls"
## A mission step waiting for this event gets the scripted first call (mission 0.4).
@export var tutorial_event_id: StringName = &"call_accepted"
## Call type of the scripted first call.
@export var tutorial_type_id: StringName = &"blocked_driveway"
## Street (layout street id) of the scripted first call (mission 0.4: a car blocking a driveway on Street 6).
@export var tutorial_street_id: StringName = &"street_6"
## Seconds before the first call is offered again when the player said no in mission 0.4.
@export var tutorial_retry_s: float = 8.0
## Seconds after the flag turns on (or after loading) before the first random call.
@export var first_call_delay_s: float = 45.0
## Real minutes between two calls by crime tier (partC): controlled 3, dangerous 5, recovering 8, almost clean 12, clean 15.
@export var clock_minutes: Array[float] = [3.0, 5.0, 8.0, 12.0, 15.0]
## Open calls at the same time in the city (partC: 3); an urgent one pushes the least urgent waiting call out.
@export var max_open_calls: int = 3
## Seconds after a "no" until the dispatcher sends a free unit by himself (partC: 20).
@export var auto_send_s: float = 20.0
## Chance that an ignored reckless driver, traffic light or animal ends in an accident call. [proposal]
@export var follow_up_chance: float = 0.35
@export var follow_up_delay_s: float = 45.0
## A unit gets this share of a call's money for the station (partC: half).
@export var unit_money_share: float = 0.5
## Random spread of an interval (0.2 = +/-20 %).
@export var interval_jitter: float = 0.2
## Calls come this much more often at night (partA: x1.5).
@export var night_rate_factor: float = 1.5
## Seconds to wait before trying again when no call could be made (no place, player outside the district).
@export var retry_s: float = 20.0
## A call place is at least / at most this far from the player.
@export var min_distance_m: float = 120.0
@export var max_distance_m: float = 650.0
## Seconds the Y / N request stays open (partF: 10 s ring; a bit longer for a call).
@export var offer_timeout_s: float = 15.0
## Suspects are spawned when the player comes this close (saves work on the weak PC).
@export var spawn_radius_m: float = 160.0
## The player is "on scene" this close to the call place.
@export var arrive_radius_m: float = 35.0
## Arriving within this many seconds after accepting raises trust (+1, partA: arrival within 2 minutes).
@export var fast_response_s: float = 120.0
## A running suspect this far from the player for escape_grace_s seconds has escaped.
@export var escape_distance_m: float = 90.0
@export var escape_grace_s: float = 6.0
## Suspects stand this far from the call point (spread around it).
@export var suspect_spread_m: float = 3.0
## How far from his spot a running suspect may go (spawn config "flee_area_radius"): more than
## escape_distance_m, so one who outruns the player can get away.
@export var suspect_flee_area_m: float = 140.0
## After the arrests: seconds to drive the arrested to the station yourself (+25 % XP) before a unit
## takes them.
@export var transport_window_s: float = 240.0
## Getting into a vehicle this close to the arrested puts them in the car (stand-in until the arrest /
## vehicle system loads suspects through the back door).
@export var load_radius_m: float = 15.0
## Arriving this close to the station location in a vehicle with the arrested = self transport.
@export var station_radius_m: float = 30.0
## World location id of the station drop-off.
@export var station_location_id: StringName = &"loc_station_garage"
## Leaving the scene this far without loading anyone ends the call (a unit takes the arrested).
@export var leave_radius_m: float = 250.0
## Seconds the call result stays on the card.
@export var result_show_s: float = 7.0
## XP of a call is rounded to this step, money to money_round.
@export var xp_round: int = 5
@export var money_round: int = 25
## Seconds to wait for CameraSystem to turn a reported crime into its camera call before the director
## opens its own request.
@export var camera_adopt_wait_s: float = 2.5
## What a camera saw (CAM_WHAT_* key) -> call type id, for camera calls the director did not create.
@export var camera_what_to_type: Dictionary = {}
## Call type for a camera call whose what-key is unknown.
@export var camera_default_type_id: StringName = &"suspicious_vehicle"
## Crimes the player sees in the street (open-world arrests): on / off.
@export var street_crime_enabled: bool = true
## Mean seconds between two chances of a street crime.
@export var street_crime_interval_s: float = 300.0
## Chance of a street crime at each chance at crime 100 (scaled down with the crime meter).
@export var street_crime_chance: float = 0.6
## A street crime happens this far in front of the player.
@export var street_crime_min_m: float = 25.0
@export var street_crime_max_m: float = 45.0
## Seconds before an ignored street thief is gone.
@export var street_crime_lifetime_s: float = 120.0
## Suspect type of a street crime (open-world reward table, partE §4.3).
@export var street_crime_suspect_type: StringName = &"petty"
## Surrender chance of a street thief.
@export var street_crime_surrender_chance: float = 0.35
## Height of the waypoint beam over a call place.
@export var marker_height_m: float = 30.0
## Suspects of a finished call (and street-crime thieves) vanish once the player is this far (m).
@export var despawn_radius_m: float = 70.0
## Seconds before the first street crime the player can see, after the world is bound.
@export var street_crime_first_delay_s: float = 120.0
## AI suspect archetype (SuspectConfig "archetype") for each reward suspect type of a call [proposal].
@export var archetype_by_suspect_type: Dictionary = {&"petty": &"thief", &"gang_member": &"gang_member", &"armed_soldier": &"gang_member"}
## Armed call suspects may shoot (SuspectConfig "may_shoot"). Off until the player's weapons and the
## weapons area's incident reports exist [proposal]; armed suspects still fight hand to hand.
@export var armed_may_shoot: bool = false
## Where the boy of a gang-kid call walks after the talk (the youth club; layout location id).
@export var kid_home_location_id: StringName = &"loc_club"
