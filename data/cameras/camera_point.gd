class_name CameraPoint
extends Resource
## One fixed security-camera point of the city (CLAUDE.md §7.11, partA "camera points"): 6 per district,
## 42 in all. A pole or wall that is ready for a camera. The world places the real pose when its chunk is
## loaded (CameraSystem.set_point_transform); [member position] / [member yaw_deg] are the data pose used
## before that (far "bubble" cameras, tests). Text is a translation key only.

## Unique id, e.g. &"south_station_entrance" (mission data refers to it in cameras_granted).
@export var id: StringName = &""
## District index (CrimeSystem order: 0 south quarter ... 6 outskirts).
@export var district: int = 0
## Number of the camera inside its district, 1..6 (shown as "South 2").
@export var number: int = 1
## Translation key of the place name ("station entrance").
@export var name_key: String = ""
## World location id (the world generator / landmarks resolve it to a pole), e.g. &"loc_station_entrance".
@export var location_id: StringName = &""
## Data pose (metres, world space) until the world registers the real one.
@export var position: Vector3 = Vector3.ZERO
## Look direction around Y in degrees (0 = looking toward -Z).
@export var yaw_deg: float = 0.0
## Look down angle in degrees (negative = down).
@export var pitch_deg: float = -18.0
## Field of view at zoom x1, degrees.
@export var fov_deg: float = 62.0
## Chapter from which a camera may be bought here (the district's chapter).
@export var opens_in_chapter: int = 0
## Mission whose end installs this camera for free (&"m_0_4" for the four first ones), or &"".
@export var free_from_mission: StringName = &""
## Missions that use this camera (they grant it for free when it is missing).
@export var used_by_missions: Array[StringName] = []
## Build stage in which the district (and so the real pole) is built.
@export var build_stage: int = 1
## True when the point has full data for the current build (stage 1: the South Quarter only).
@export var full_data: bool = false
