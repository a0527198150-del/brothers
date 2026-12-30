class_name PlayerTuning
extends Resource
## Player on-foot numbers (proposals for balancing; the lead may move them to data/ or Constants).

@export_group("Movement")
@export var walk_speed: float = 2.6
@export var sprint_speed: float = 6.2
@export var crouch_speed: float = 1.4
@export var cover_speed: float = 1.6
@export var crawl_speed: float = 0.5
@export var acceleration: float = 14.0
@export var deceleration: float = 18.0
@export var air_control: float = 0.3
@export var turn_rate: float = 12.0
@export var jump_velocity: float = 4.6
@export var gravity: float = 9.8
@export_group("Climb")
## Obstacles up to this height (m) are climbed with Space instead of jumping (partE §3.5: fences to 1.2 m).
@export var climb_max_height: float = 1.25
@export var climb_min_height: float = 0.35
@export var climb_probe_distance: float = 0.9
@export var climb_time_s: float = 0.6
@export_group("Falls")
## A deeper fall than this puts him on the ground for a moment, then he limps for a few seconds (partC 1.4). Never hurt.
@export var stumble_fall_m: float = 4.0
@export var stumble_s: float = 0.9
@export var limp_s: float = 4.5
@export var limp_speed_factor: float = 0.55
@export_group("Body")
@export var capsule_radius: float = 0.3
@export var stand_height: float = 1.8
@export var crouch_height: float = 1.2
@export_group("Camera")
@export var camera_distance: float = 2.7
@export var camera_height: float = 1.6
@export var crouch_camera_height: float = 1.15
## The wounded officer sits on the ground: the camera looks down at him from further away.
@export var wounded_camera_height: float = 1.5
@export var wounded_camera_distance: float = 3.3
@export var wounded_camera_tilt_deg: float = -16.0
@export var shoulder_offset: float = 0.55
@export var shoulder_swap_rate: float = 8.0
@export var camera_follow_rate: float = 16.0
@export var mouse_sensitivity: float = 0.0025
@export var pad_look_speed_deg: float = 160.0
@export var pitch_min_deg: float = -70.0
@export var pitch_max_deg: float = 55.0
@export var fov_deg: float = 70.0
## Closer over the shoulder while aiming (partE §1.1).
@export var aim_camera_distance: float = 1.45
@export var aim_zoom_rate: float = 13.0
@export_group("Cover")
@export var cover_probe_distance: float = 1.6
@export var cover_low_height: float = 1.3
@export var cover_snap_rate: float = 12.0
## Farthest wall edge he leans round, and farthest next cover C runs to (partE §1.4: 8 m).
@export var cover_edge_reach: float = 1.4
@export var next_cover_max_m: float = 8.0
@export var cover_run_speed: float = 4.2
@export_group("Interact")
@export var interact_cone_dot: float = 0.25
@export var target_scan_interval_s: float = 0.1
@export var shout_pose_s: float = 0.7
## Shout prompt shows when a free suspect is this close and in front.
@export var shout_prompt_range_m: float = 12.0
@export var revive_health: float = 40.0

static var _default: PlayerTuning = null


## The shared default tuning.
static func get_default() -> PlayerTuning:
	if _default == null:
		_default = PlayerTuning.new()
	return _default
