class_name MapSettings
extends Resource
## Tunable numbers of the city map (M), the tablet map tab and the minimap. Values in
## ui/map/data/map_settings.tres.

## Full map: closest and farthest zoom (screen pixels per world metre) and one wheel step.
@export var min_pixels_per_meter: float = 0.12
@export var max_pixels_per_meter: float = 3.0
@export var zoom_step: float = 1.25
## Zoom the full map opens at, centred on the player.
@export var open_pixels_per_meter: float = 0.6
## Street names show from this zoom on; lots (building blocks) from this zoom on.
@export var street_label_min_ppm: float = 0.35
@export var lot_min_ppm: float = 0.2
## District names and crime numbers show while zoomed out below this (close up they would cover streets).
@export var district_label_max_ppm: float = 0.6
## Pad: map pan speed (screen pixels per second at full stick) and zoom speed (factor per second).
@export var pad_pan_speed_px: float = 700.0
@export var pad_zoom_speed: float = 2.0
## Minimap: diameter on screen (pixels at 1280x720), zoom standing still and at full speed, and the speed
## where it is farthest out (partF: at high speed it shows two more streets ahead).
@export var minimap_size_px: float = 168.0
@export var minimap_near_ppm: float = 0.8
@export var minimap_far_ppm: float = 0.37
@export var minimap_full_speed_kmh: float = 90.0
## Margin of the minimap from the bottom-right corner (pixels). Size + margin stay under 190 px so the
## minimap clears the radio subtitle panel (900 px wide, centred) at the 1280x720 base size.
@export var minimap_margin_px: float = 18.0
## The minimap moves this often (real seconds; 0 = every frame) – it only moves a node, no extra 3D render.
@export var minimap_redraw_s: float = 0.0
## The waypoint is cleared when the player gets this close (m, ground plane).
@export var waypoint_reached_m: float = 15.0
## Mission objective marker is refreshed this often (real seconds).
@export var objective_refresh_s: float = 0.5
