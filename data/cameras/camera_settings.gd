class_name CameraSettings
extends Resource
## Gameplay numbers of the security cameras that are not shared constants (CLAUDE.md §7.11, partA, partD,
## partF §13). Render budgets, ranges and hold times are in Constants.CAMERA_* / HOLD_CAMERA_*.
## Prices come from EconomySystem items (data/economy/services_prices.tres, station_rooms.tres).

## Shop item bought when a camera is installed ($1,000, needs the monitor corner).
@export var install_item_id: StringName = &"security_camera"
## Shop item bought when a broken camera is repaired ($200).
@export var repair_item_id: StringName = &"camera_repair"
## The monitor corner (given at the end of mission 0.4).
@export var monitor_corner_item_id: StringName = &"monitor_corner"
## The camera room (rank 12, $30,000): recording, automatic plates, REC.
@export var camera_room_item_id: StringName = &"camera_room"
## Missions whose granted cameras are installed only at the end (the rest at the start).
@export var grant_at_end_missions: Array[StringName] = [&"m_0_4"]
## Breakage only where the district's crime is above this.
@export var break_crime_threshold: float = 50.0
## On average one broken camera per this many game days in such a district.
@export var break_mean_interval_days: float = 2.0
## A camera installed or repaired less than this many game days ago is never broken.
@export var break_grace_days: float = 1.0
## Hours of a game day (breakage is rolled once per game hour).
@export var hours_per_day: float = 24.0
## Position samples per second in the event log ("positions 5 times a second").
@export var sample_hz: float = 5.0
## Seconds the log keeps without the camera room (the live screen remembers the last 20 s).
@export var buffer_seconds_without_room: float = 20.0
## Seconds the log keeps with the camera room (one game day = 48 real minutes).
@export var buffer_seconds_with_room: float = 2880.0
## Most vehicles kept in one sample (keeps a day of samples under ~10 MB).
@export var max_vehicles_per_sample: int = 25
## Clips kept in the evidence list.
@export var max_clips: int = 50
## A plate is sharp when the car is nearer than this (metres) at zoom x1; zoom divides the distance.
@export var plate_sharp_distance_m: float = 18.0
## ...and slower than this (metres per second) between two samples.
@export var plate_sharp_max_speed_mps: float = 3.0
## Night and rain shrink the sharp distance by these factors.
@export var plate_night_factor: float = 0.6
@export var plate_rain_factor: float = 0.75
## A car counts as inside a drawn rectangle when its projected centre is inside the rectangle grown by
## this many pixels of a 320×180 picture.
@export var plate_rect_margin_px: float = 6.0
## Seconds before the same wanted plate on the same camera alerts again (camera room only).
@export var plate_alert_cooldown_s: float = 60.0
## Most pinned cameras on a district page (6 of the district + 3 pinned).
@export var max_pinned: int = 3
## Look-up/down limit in the enlarged view, degrees.
@export var max_pitch_deg: float = 20.0
## Mouse rotation speed in the enlarged view, degrees per pixel.
@export var mouse_degrees_per_px: float = 0.15
## Stick rotation speed in the enlarged view, degrees per second.
@export var stick_degrees_per_s: float = 60.0
## Zoom step of one wheel click.
@export var zoom_step: float = 0.25
## Seconds a crime stays in the data list for the camera checks.
@export var crime_keep_seconds: float = 30.0
## Seconds that count as "hold" for T (clear marks) and Space (back to live).
@export var hold_threshold_s: float = 0.5
## Cameras farther than this from the player have no real traffic to record; their picture is made from the hour's number.
@export var record_range_m: float = 320.0
## Seconds of a clip cut from the recording (partF §13).
@export var clip_seconds_with_room: float = 30.0
